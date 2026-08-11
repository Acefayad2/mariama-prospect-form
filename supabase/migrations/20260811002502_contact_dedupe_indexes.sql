alter table public.contacts
  add column if not exists phone_key text generated always as (right(regexp_replace(phone, '[^0-9]', '', 'g'), 10)) stored,
  add column if not exists email_key text generated always as (lower(trim(email))) stored;

create unique index if not exists contacts_phone_key_unique
  on public.contacts (phone_key) where phone_key <> '';

create unique index if not exists contacts_email_key_unique
  on public.contacts (email_key) where email_key <> '';
