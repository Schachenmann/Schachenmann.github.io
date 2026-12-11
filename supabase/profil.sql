-- Profile (Tobi 11.12.2026): Bild, E-Mail, Telefon
-- und eigenen Namen ändern. Einmal ausführen.
create table if not exists public.profiles (
  id text primary key
    references public.people(id) on delete cascade,
  email text,
  tel text,
  foto text,
  updated_at timestamptz default now()
);
alter table public.profiles enable row level security;
grant select, insert, update on public.profiles
  to authenticated;
drop policy if exists prof_read on public.profiles;
drop policy if exists prof_ins on public.profiles;
drop policy if exists prof_upd on public.profiles;
create policy prof_read on public.profiles
  for select to authenticated
  using (public.my_person() is not null);
create policy prof_ins on public.profiles
  for insert to authenticated
  with check (id = public.my_person()
    or public.is_admin());
create policy prof_upd on public.profiles
  for update to authenticated
  using (id = public.my_person()
    or public.is_admin());
create or replace function public.set_my_name(p_name text)
returns void language plpgsql security definer
set search_path = public as $$
begin
  if length(trim(p_name)) < 3 then
    raise exception 'Name zu kurz';
  end if;
  update public.people set name = trim(p_name)
    where id = public.my_person();
  if not found then
    raise exception 'nicht angemeldet';
  end if;
end $$;
grant execute on function public.set_my_name(text)
  to authenticated;
