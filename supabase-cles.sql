-- Qui a les clés : une ligne par séance (jour) et par joueur.
-- À exécuter dans Supabase : SQL Editor > New query > coller > Run   (peut être relancé sans risque)

create table if not exists public.cles (
  jour  text not null check (jour ~ '^\d{4}-\d{2}-\d{2}$'),
  cle   text not null check (char_length(cle) between 1 and 40),
  nom   text not null check (char_length(nom) between 1 and 40),
  maj   timestamptz not null default now(),
  primary key (jour, cle)
);
alter table public.cles enable row level security;
drop policy if exists "lecture"     on public.cles;
drop policy if exists "ajout"       on public.cles;
drop policy if exists "suppression" on public.cles;
create policy "lecture"     on public.cles for select to anon, authenticated using (true);
create policy "ajout"       on public.cles for insert to anon, authenticated with check (true);
create policy "suppression" on public.cles for delete to anon, authenticated using (true);
revoke all on public.cles from anon, authenticated;
grant select, insert, delete on public.cles to anon, authenticated;

do $$ begin
  alter publication supabase_realtime add table public.cles;
exception when duplicate_object then null; end $$;

-- Libérer un nom avec « supprimer aussi ses réponses » efface aussi ses indications de clés
create or replace function public.admin_supprimer_joueur(p_code text, p_cle text, p_reponses boolean) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare v text := admin_check(p_code);
begin
  if v <> 'OK' then return json_build_object('erreur', v); end if;
  delete from joueurs where cle = p_cle;
  if coalesce(p_reponses, false) then
    delete from reponses where cle = p_cle;
    delete from cles where cle = p_cle;
  end if;
  return json_build_object('ok', true);
end $$;
