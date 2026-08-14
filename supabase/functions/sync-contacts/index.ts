import { createClient } from "npm:@supabase/supabase-js@2.112.2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

type PhoneContact = {
  name?: string | string[];
  tel?: string | string[];
  phone?: string;
  email?: string | string[];
};

const first = (value?: string | string[]) =>
  Array.isArray(value) ? value[0] ?? "" : value ?? "";
const normalizePhone = (value: string) => value.replace(/\D/g, "").slice(-10);
const parseVcards = (text: string): PhoneContact[] =>
  text
    .replace(/\r?\n[ \t]/g, "")
    .split(/END:VCARD/i)
    .map((card) => {
      const name = card.match(/(?:^|\n)FN(?:;[^:]*)?:(.*)/i)?.[1]?.trim() ?? "";
      const tel = [...card.matchAll(/(?:^|\n)TEL(?:;[^:]*)?:(.*)/gi)].map((m) => m[1].trim());
      const email = [...card.matchAll(/(?:^|\n)EMAIL(?:;[^:]*)?:(.*)/gi)].map((m) => m[1].trim());
      return { name, tel, email };
    })
    .filter((contact) => first(contact.name));

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (request.method !== "POST") {
    return Response.json({ error: "Use POST" }, { status: 405, headers: cors });
  }

  try {
    const authorization = request.headers.get("authorization") ?? "";
    const token = authorization.replace(/^Bearer\s+/i, "");
    if (!token) {
      return Response.json({ error: "Authentication required" }, { status: 401, headers: cors });
    }

    const contentType = request.headers.get("content-type") ?? "";
    let incoming: PhoneContact[] = [];
    if (contentType.includes("application/json")) {
      const body = await request.json();
      incoming = Array.isArray(body) ? body : body.contacts ?? [];
    } else if (contentType.includes("multipart/form-data")) {
      const form = await request.formData();
      for (const value of form.values()) {
        const text = value instanceof File ? await value.text() : value;
        incoming.push(...parseVcards(text));
      }
    } else {
      incoming = parseVcards(await request.text());
    }
    if (!Array.isArray(incoming) || incoming.length > 500) {
      return Response.json({ error: "Send an array of up to 500 contacts" }, { status: 400, headers: cors });
    }

    const secretKeys = JSON.parse(Deno.env.get("SUPABASE_SECRET_KEYS") ?? "{}");
    const key = secretKeys.default ?? Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    const supabase = createClient(Deno.env.get("SUPABASE_URL")!, key, {
      auth: { persistSession: false },
    });
    const { data: authData, error: authError } = await supabase.auth.getUser(token);
    if (authError || !authData.user) {
      return Response.json({ error: "Invalid session" }, { status: 401, headers: cors });
    }
    const userId = authData.user.id;

    let added = 0;
    let updated = 0;
    let skipped = 0;

    for (const raw of incoming) {
      const name = first(raw.name).trim();
      const phone = first(raw.tel) || raw.phone || "";
      const email = first(raw.email).trim().toLowerCase();
      const phoneKey = normalizePhone(phone);
      if (!name || (!phoneKey && !email)) {
        skipped++;
        continue;
      }

      let existing: { id: string } | null = null;
      if (phoneKey) {
        const { data } = await supabase
          .from("contacts")
          .select("id")
          .eq("user_id", userId)
          .eq("phone_key", phoneKey)
          .maybeSingle();
        existing = data;
      }
      if (!existing && email) {
        const { data } = await supabase
          .from("contacts")
          .select("id")
          .eq("user_id", userId)
          .eq("email_key", email)
          .maybeSingle();
        existing = data;
      }

      if (existing) {
        const { error } = await supabase
          .from("contacts")
          .update({ name, phone, email, updated_at: new Date().toISOString() })
          .eq("user_id", userId)
          .eq("id", existing.id);
        if (error) throw error;
        updated++;
      } else {
        const { error } = await supabase.from("contacts").insert({
          id: crypto.randomUUID(),
          user_id: userId,
          name,
          phone,
          email,
          status: "New",
          need: "General follow-up",
          preferred_channel: phone ? "Text" : "Email",
          notes: "Imported from phone contacts",
        });
        if (error) throw error;
        added++;
      }
    }

    return Response.json({ ok: true, added, updated, skipped, synced_at: new Date().toISOString() }, { headers: cors });
  } catch (error) {
    console.error(error);
    return Response.json({ error: "Contacts could not be synced" }, { status: 500, headers: cors });
  }
});
