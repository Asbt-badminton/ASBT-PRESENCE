-- Accès administrateur : lieu, horaires, annulation et ajout de séances.
-- À exécuter dans Supabase : SQL Editor > New query > coller tout le fichier > Run
-- (Peut être relancé sans risque. Ne contient aucun code : le code se définit à part, voir en bas.)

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

-- ---------- ENSUITE : choisir le code administrateur ----------
-- Dans une NOUVELLE requête du SQL Editor (pour qu'il ne soit enregistré nulle part ailleurs),
-- lancez la ligne suivante en remplaçant mon-code par le code choisi :
--
--   select public.definir_code_admin('mon-code');
--
-- La même ligne permet de changer le code plus tard.
