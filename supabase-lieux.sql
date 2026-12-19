-- Ajout des lieux (Collège / Palio) à une installation existante.
-- À exécuter une fois dans Supabase : SQL Editor > New query > coller > Run

-- ---------- Lieu de chaque séance (seulement si modifié par rapport au lieu habituel) ----------
create table if not exists public.lieux (
  jour  text primary key check (jour ~ '^\d{4}-\d{2}-\d{2}$'),
  lieu  text not null check (lieu in ('Collège', 'Palio')),
  maj   timestamptz not null default now()
);
alter table public.lieux enable row level security;
drop policy if exists "lecture"     on public.lieux;
drop policy if exists "ajout"       on public.lieux;
drop policy if exists "modif"       on public.lieux;
drop policy if exists "suppression" on public.lieux;
create policy "lecture"     on public.lieux for select to anon, authenticated using (true);
create policy "ajout"       on public.lieux for insert to anon, authenticated with check (true);
create policy "modif"       on public.lieux for update to anon, authenticated using (true) with check (true);
create policy "suppression" on public.lieux for delete to anon, authenticated using (true);
revoke all on public.lieux from anon, authenticated;
grant select, insert, update, delete on public.lieux to anon, authenticated;
do $$ begin
  alter publication supabase_realtime add table public.lieux;
exception when duplicate_object then null; end $$;
