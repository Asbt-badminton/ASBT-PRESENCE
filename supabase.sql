-- À exécuter dans Supabase : SQL Editor > New query > coller tout le fichier > Run
-- (Peut être relancé sans risque : il met aussi à jour une installation d'une version précédente.)

-- ---------- Nettoyage de la version précédente (avec codes) ----------
drop function if exists public.nom_disponible(text);
drop function if exists public.inscrire(text, text);
drop function if exists public.connexion(text, text);
drop function if exists public.verifier(uuid);
drop function if exists public.deconnexion(uuid);
drop function if exists public.repondre(uuid, jsonb);
drop function if exists public.norm_nom(text);
drop table if exists public.jetons;

-- ---------- Tables ----------
-- Noms des joueurs : "cle" = nom en minuscules, pour refuser les doublons (Paul = paul)
create table if not exists public.joueurs (
  cle   text primary key check (char_length(cle) between 1 and 40),
  nom   text not null check (char_length(nom) between 1 and 40),
  cree  timestamptz not null default now()
);
alter table public.joueurs drop column if exists code_hash;
alter table public.joueurs drop column if exists echecs;
alter table public.joueurs drop column if exists bloque_jusqua;

create table if not exists public.reponses (
  cle      text not null check (char_length(cle) between 1 and 40),
  nom      text not null check (char_length(nom) between 1 and 40),
  creneau  text not null check (creneau ~ '^\d{4}-\d{2}-\d{2}_\d{4}$'),
  statut   text not null check (statut in ('y','n')),
  maj      timestamptz not null default now(),
  primary key (cle, creneau)
);

alter table public.joueurs  enable row level security;
alter table public.reponses enable row level security;

-- ---------- Droits ----------
-- Joueurs : tout le monde peut lire la liste et ajouter un nom (pas modifier ni supprimer).
drop policy if exists "lecture" on public.joueurs;
drop policy if exists "ajout"   on public.joueurs;
create policy "lecture" on public.joueurs for select to anon, authenticated using (true);
create policy "ajout"   on public.joueurs for insert to anon, authenticated with check (cle = lower(nom));

-- Réponses : tout le monde peut lire et répondre (pas de compte).
drop policy if exists "lecture"     on public.reponses;
drop policy if exists "ajout"       on public.reponses;
drop policy if exists "modif"       on public.reponses;
drop policy if exists "suppression" on public.reponses;
create policy "lecture"     on public.reponses for select to anon, authenticated using (true);
create policy "ajout"       on public.reponses for insert to anon, authenticated with check (true);
create policy "modif"       on public.reponses for update to anon, authenticated using (true) with check (true);
create policy "suppression" on public.reponses for delete to anon, authenticated using (true);

revoke all on public.joueurs, public.reponses from anon, authenticated;
grant select, insert on public.joueurs to anon, authenticated;
grant select, insert, update, delete on public.reponses to anon, authenticated;

-- Mises à jour en direct sur les écrans ouverts
do $$ begin
  alter publication supabase_realtime add table public.reponses;
exception when duplicate_object then null; end $$;

-- ---------- Administrateur : lieu, horaires, annulation et ajout de séances ----------
create extension if not exists pgcrypto with schema extensions;

-- ---------- Code administrateur (illisible depuis la page) ----------
create table if not exists public.admin (
  id            int primary key default 1 check (id = 1),
  code_hash     text not null,
  echecs        int not null default 0,
  bloque_jusqua timestamptz
);
alter table public.admin enable row level security;   -- aucune règle : personne ne le lit depuis la page
revoke all on public.admin from anon, authenticated;

-- ---------- Modifications des séances (une ligne par jour modifié) ----------
-- lieu    : 'Collège' ou 'Palio' (vide = lieu habituel)
-- debut/fin : horaires en heures décimales, ex. 19.5 = 19h30 (vides = horaires habituels du lieu)
-- annulee : séance annulée
create table if not exists public.seances (
  jour     text primary key check (jour ~ '^\d{4}-\d{2}-\d{2}$'),
  lieu     text check (lieu in ('Collège', 'Palio')),
  debut    numeric(4,2),
  fin      numeric(4,2),
  annulee  boolean not null default false,
  maj      timestamptz not null default now(),
  check ((debut is null and fin is null) or
         (debut >= 6 and fin <= 24 and debut < fin and debut * 2 = trunc(debut * 2) and fin * 2 = trunc(fin * 2)))
);
alter table public.seances enable row level security;
drop policy if exists "lecture" on public.seances;
create policy "lecture" on public.seances for select to anon, authenticated using (true);
revoke all on public.seances from anon, authenticated;
grant select on public.seances to anon, authenticated;   -- écriture uniquement via les fonctions ci-dessous

-- Reprise des lieux déjà modifiés avec la version précédente, puis suppression de l'ancienne table
do $$ begin
  if to_regclass('public.lieux') is not null then
    insert into public.seances(jour, lieu) select jour, lieu from public.lieux on conflict (jour) do nothing;
    drop table public.lieux;
  end if;
end $$;

-- ---------- Fonctions ----------
-- Vérifie le code (5 erreurs => blocage 15 min). Renvoie 'OK', 'CODE', 'BLOQUE' ou 'PAS_DE_CODE'.
create or replace function public.admin_check(p_code text) returns text
language plpgsql security definer set search_path = public, extensions as $$
declare r admin%rowtype;
begin
  select * into r from admin where id = 1 for update;
  if not found then return 'PAS_DE_CODE'; end if;
  if r.bloque_jusqua is not null and r.bloque_jusqua > now() then return 'BLOQUE'; end if;
  if r.code_hash <> crypt(coalesce(p_code, ''), r.code_hash) then
    if r.echecs + 1 >= 5 then
      update admin set echecs = 0, bloque_jusqua = now() + interval '15 minutes' where id = 1;
      return 'BLOQUE';
    end if;
    update admin set echecs = r.echecs + 1 where id = 1;
    return 'CODE';
  end if;
  update admin set echecs = 0, bloque_jusqua = null where id = 1;
  return 'OK';
end $$;

create or replace function public.admin_connexion(p_code text) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare v text := admin_check(p_code);
begin
  return case when v = 'OK' then json_build_object('ok', true) else json_build_object('erreur', v) end;
end $$;

-- Enregistre la modification d'un jour (lieu, horaires, annulation)
create or replace function public.admin_seance(p_code text, p_jour text, p_lieu text,
  p_debut numeric, p_fin numeric, p_annulee boolean) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare v text := admin_check(p_code);
begin
  if v <> 'OK' then return json_build_object('erreur', v); end if;
  insert into seances(jour, lieu, debut, fin, annulee, maj)
  values (p_jour, nullif(p_lieu, ''), p_debut, p_fin, coalesce(p_annulee, false), now())
  on conflict (jour) do update set lieu = excluded.lieu, debut = excluded.debut, fin = excluded.fin,
    annulee = excluded.annulee, maj = now();
  return json_build_object('ok', true);
exception when check_violation or invalid_text_representation then
  return json_build_object('erreur', 'INVALIDE');
end $$;

-- Rétablit la séance d'origine du jour (supprime la modification)
create or replace function public.admin_retablir(p_code text, p_jour text) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare v text := admin_check(p_code);
begin
  if v <> 'OK' then return json_build_object('erreur', v); end if;
  delete from seances where jour = p_jour;
  return json_build_object('ok', true);
end $$;

-- Définit ou change le code administrateur : à lancer uniquement depuis le SQL Editor de Supabase
create or replace function public.definir_code_admin(p_code text) returns text
language plpgsql security definer set search_path = public, extensions as $$
begin
  if coalesce(p_code, '') !~ '^\S{4,40}$' then raise exception 'Le code doit faire 4 à 40 caractères, sans espace'; end if;
  insert into admin(id, code_hash) values (1, crypt(p_code, gen_salt('bf')))
  on conflict (id) do update set code_hash = excluded.code_hash, echecs = 0, bloque_jusqua = null;
  return 'Code administrateur enregistré';
end $$;

revoke all on function public.admin_check(text), public.admin_connexion(text),
  public.admin_seance(text, text, text, numeric, numeric, boolean), public.admin_retablir(text, text),
  public.definir_code_admin(text) from public, anon, authenticated;
grant execute on function public.admin_connexion(text),
  public.admin_seance(text, text, text, numeric, numeric, boolean), public.admin_retablir(text, text)
  to anon, authenticated;

do $$ begin
  alter publication supabase_realtime add table public.seances;
exception when duplicate_object then null; end $$;

-- ---------- Gestion : vacances et noms ----------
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

-- ---------- Qui a les clés ----------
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

-- ---------- Code administrateur ----------
-- Dans une NOUVELLE requête du SQL Editor, lancez (en remplaçant mon-code) :
--   select public.definir_code_admin('mon-code');

-- ---------- Entretien (à lancer à la main si besoin) ----------
-- Libérer un nom (ses réponses restent) :
--   delete from public.joueurs where cle = lower('Prénom');
-- Supprimer les réponses de plus de 3 mois :
--   delete from public.reponses where creneau < to_char(now() - interval '3 months', 'YYYY-MM-DD');
