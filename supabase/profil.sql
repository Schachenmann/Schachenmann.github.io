-- Verteilerplanung: Profil (Tobi 04.12.2026)
-- Einmal im Supabase SQL Editor ausführen, kann mehrmals laufen.
-- Danach kann jede Person im Profil ihren Namen, ihre Telefonnummer und
-- E-Mail ändern, die Verwaltung kann das für alle Personen.
-- Telefon und E-Mail stehen in einer eigenen Tabelle: Die Namensliste ist
-- für die Anmeldung öffentlich lesbar, Telefon und E-Mail sehen nur Angemeldete.

create table if not exists public.kontakt (
  id text primary key references public.people(id) on delete cascade,
  tel text check (tel is null or length(tel) <= 30),
  mail text check (mail is null or length(mail) <= 100),
  updated_at timestamptz not null default now()
);
alter table public.kontakt enable row level security;
grant select, insert, update, delete on public.kontakt to authenticated;

drop policy if exists kontakt_read on public.kontakt;
drop policy if exists kontakt_ins on public.kontakt;
drop policy if exists kontakt_upd on public.kontakt;
drop policy if exists kontakt_del on public.kontakt;
-- lesen: alle Angemeldeten (für die Planmappe); ändern: man selbst oder die Verwaltung
create policy kontakt_read on public.kontakt for select to authenticated
  using (public.my_person() is not null);
create policy kontakt_ins on public.kontakt for insert to authenticated
  with check (id = public.my_person() or public.is_admin());
create policy kontakt_upd on public.kontakt for update to authenticated
  using (id = public.my_person() or public.is_admin())
  with check (id = public.my_person() or public.is_admin());
create policy kontakt_del on public.kontakt for delete to authenticated
  using (public.is_admin());

-- eigenen Namen ändern: nur der Name, nie Admin-Recht oder Sperre
-- (die Verwaltung ändert Namen direkt in people, das erlaubt people_upd schon)
create or replace function public.set_my_name(p_name text) returns void
language plpgsql security definer set search_path = public as $$
declare
  me text := public.my_person();
  n text := btrim(regexp_replace(coalesce(p_name, ''), '\s+', ' ', 'g'));
begin
  if me is null then raise exception 'nicht angemeldet'; end if;
  if length(n) < 3 or length(n) > 60 then raise exception 'Bitte Vor- und Nachnamen eingeben'; end if;
  update public.people set name = n where id = me;
end $$;
revoke execute on function public.set_my_name(text) from public, anon;
grant execute on function public.set_my_name(text) to authenticated;
