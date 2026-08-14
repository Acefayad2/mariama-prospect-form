alter table public.contacts
  add column if not exists user_id uuid references auth.users(id) on delete cascade default auth.uid();

do $$
begin
  if exists (select 1 from public.contacts where user_id is null) then
    raise exception 'Cannot enable private contact ownership while unassigned contacts exist';
  end if;
end $$;

alter table public.contacts alter column user_id set not null;

drop index if exists public.contacts_phone_key_unique;
drop index if exists public.contacts_email_key_unique;

create unique index if not exists contacts_user_phone_key_unique
  on public.contacts (user_id, phone_key) where phone_key <> '';

create unique index if not exists contacts_user_email_key_unique
  on public.contacts (user_id, email_key) where email_key <> '';

create index if not exists contacts_user_updated_at_idx
  on public.contacts (user_id, updated_at desc);

drop policy if exists "Mariama can read contacts without login" on public.contacts;
drop policy if exists "Mariama can add contacts without login" on public.contacts;
drop policy if exists "Mariama can update contacts without login" on public.contacts;
drop policy if exists "Mariama can delete contacts without login" on public.contacts;

revoke all on table public.contacts from anon;
grant select, insert, update, delete on table public.contacts to authenticated;

create policy "Users can read their own contacts"
on public.contacts for select
to authenticated
using ((select auth.uid()) = user_id);

create policy "Users can add their own contacts"
on public.contacts for insert
to authenticated
with check ((select auth.uid()) = user_id);

create policy "Users can update their own contacts"
on public.contacts for update
to authenticated
using ((select auth.uid()) = user_id)
with check ((select auth.uid()) = user_id);

create policy "Users can delete their own contacts"
on public.contacts for delete
to authenticated
using ((select auth.uid()) = user_id);
