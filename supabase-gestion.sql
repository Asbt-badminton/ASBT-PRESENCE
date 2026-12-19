-- Gestion par l'administrateur : libérer des noms, calendrier des vacances zone A.
-- À exécuter dans Supabase après supabase-admin.sql : SQL Editor > New query > coller > Run
-- (Peut être relancé sans risque.)

-- ---------- Vacances scolaires (remplace la liste de config.js dès qu'elle n'est pas vide) ----------
create table if not exists public.vacances (
  debut  text primary key check (debut ~ '^\d{4}-\d{2}-\d{2}$'),
  fin    text not null check (fin ~ '^\d{4}-\d{2}-\d{2}$'),
  nom    text not null check (char_length(nom) between 1 and 60),
  check (debut < fin)
);
alter table public.vacances enable row level security;
drop policy if exists "lecture" on public.vacances;
create policy "lecture" on public.vacances for select to anon, authenticated using (true);
revoke all on public.vacances from anon, authenticated;
grant select on public.vacances to anon, authenticated;

-- Remplace tout le calendrier : p_liste = [{"nom":"Noël 2027","debut":"2027-12-18","fin":"2028-01-03"}, ...]
create or replace function public.admin_vacances(p_code text, p_liste jsonb) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare v text := admin_check(p_code); e jsonb;
begin
  if v <> 'OK' then return json_build_object('erreur', v); end if;
  if jsonb_typeof(p_liste) <> 'array' or jsonb_array_length(p_liste) > 100 then
    return json_build_object('erreur', 'INVALIDE');
  end if;
  delete from vacances where true;
  for e in select * from jsonb_array_elements(p_liste) loop
    insert into vacances(debut, fin, nom) values (e->>'debut', e->>'fin', btrim(e->>'nom'));
  end loop;
  return json_build_object('ok', true);
exception when check_violation or not_null_violation or unique_violation then
  return json_build_object('erreur', 'INVALIDE');
end $$;

-- Libère un nom (et, si demandé, supprime aussi ses réponses)
create or replace function public.admin_supprimer_joueur(p_code text, p_cle text, p_reponses boolean) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare v text := admin_check(p_code);
begin
  if v <> 'OK' then return json_build_object('erreur', v); end if;
  delete from joueurs where cle = p_cle;
  if coalesce(p_reponses, false) then delete from reponses where cle = p_cle; end if;
  return json_build_object('ok', true);
end $$;

revoke all on function public.admin_vacances(text, jsonb), public.admin_supprimer_joueur(text, text, boolean)
  from public, anon, authenticated;
grant execute on function public.admin_vacances(text, jsonb), public.admin_supprimer_joueur(text, text, boolean)
  to anon, authenticated;

do $$ begin
  alter publication supabase_realtime add table public.vacances;
exception when duplicate_object then null; end $$;
