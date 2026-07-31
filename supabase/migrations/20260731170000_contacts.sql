create table if not exists public.contacts (
  id text primary key,
  name text not null,
  phone text not null default '',
  email text not null default '',
  status text not null default 'New',
  need text not null default 'General follow-up',
  preferred_channel text not null default 'Text',
  notes text not null default '',
  next_follow_up timestamptz,
  last_contacted timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.contacts enable row level security;

drop policy if exists "Mariama can read contacts without login" on public.contacts;
create policy "Mariama can read contacts without login"
on public.contacts for select to anon using (true);

drop policy if exists "Mariama can add contacts without login" on public.contacts;
create policy "Mariama can add contacts without login"
on public.contacts for insert to anon with check (true);

drop policy if exists "Mariama can update contacts without login" on public.contacts;
create policy "Mariama can update contacts without login"
on public.contacts for update to anon using (true) with check (true);

drop policy if exists "Mariama can delete contacts without login" on public.contacts;
create policy "Mariama can delete contacts without login"
on public.contacts for delete to anon using (true);

create index if not exists contacts_updated_at_idx on public.contacts (updated_at desc);
create index if not exists contacts_next_follow_up_idx on public.contacts (next_follow_up);

