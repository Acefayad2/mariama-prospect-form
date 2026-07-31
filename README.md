# Savage Business HQ

Mariama Savage's personal contact and follow-up workspace. It has no login and
does not send authentication or marketing email. Contacts are stored in the
dedicated **Mariama App** Supabase project, with a local browser fallback.

For each contact, Mariama can record what the person needs, generate an editable
response draft, copy it, or open it in her text/email app. Nothing is sent
automatically.

- `public/index.html` — the complete mobile/desktop app
- `supabase/migrations/` — contacts table and no-login access policy
- Netlify publishes only `public/`
