-- Verteilerplanung: Sperren (Tobi 01.12.2026)
-- Einmal im Supabase SQL Editor ausführen, kann mehrmals laufen.
-- Danach gilt auf dem Server (nicht nur in der App):
-- gesperrte App, gesperrte Personen und gesperrte
-- Baustellen sind nur noch für die Verwaltung da.
-- Planer sehen nur eigene und freigegebene Baustellen.

alter table public.people
  add column if not exists gesperrt boolean
  not null default false;

create table if not exists public.app_state (
  id int primary key default 1 check (id = 1),
  gesperrt boolean not null default false,
  text text
);
insert into public.app_state (id) values (1)
  on conflict (id) do nothing;
alter table public.app_state enable row level security;
grant select on public.app_state to anon, authenticated;
grant update on public.app_state to authenticated;
drop policy if exists app_read on public.app_state;
drop policy if exists app_upd on public.app_state;
create policy app_read on public.app_state
  for select to anon, authenticated using (true);
create policy app_upd on public.app_state
  for update to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- Wer gesperrt ist (oder bei gesperrter App), ist
-- für alle Regeln «niemand». Die Verwaltung nie.
create or replace function public.my_person()
returns text language sql stable
security definer set search_path = public as $$
  select p.id from public.people p
  where p.auth_uid = auth.uid()
    and (p.admin or (not p.gesperrt
      and not coalesce((select a.gesperrt
        from public.app_state a where a.id = 1),
        false)))
$$;

create or replace function public.site_locked(d jsonb)
returns boolean language sql immutable as $$
  select coalesce(d ->> 'gesperrt' = 'true', false)
$$;
grant execute on function public.site_locked(jsonb)
  to authenticated;

drop policy if exists sites_read on public.sites;
drop policy if exists sites_ins on public.sites;
drop policy if exists sites_upd on public.sites;
drop policy if exists sites_del on public.sites;
-- Planer sehen nur eigene und freigegebene Baustellen,
-- die Verwaltung sieht alle.
create policy sites_read on public.sites
  for select to authenticated using (
    public.is_admin() or (not public.site_locked(data)
      and (owner = public.my_person()
        or (data -> 'editors') ? public.my_person())));
create policy sites_ins on public.sites
  for insert to authenticated with check (
    public.is_admin() or (public.my_person() is not null
      and not public.site_locked(data)));
create policy sites_upd on public.sites
  for update to authenticated using (
    public.is_admin() or (not public.site_locked(data)
      and (owner = public.my_person()
        or (data -> 'editors') ? public.my_person())))
  with check (
    public.is_admin() or (public.my_person() is not null
      and not public.site_locked(data)));
create policy sites_del on public.sites
  for delete to authenticated using (
    public.is_admin() or (owner = public.my_person()
      and not public.site_locked(data)));
