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

-- ---------- Entretien (à lancer à la main si besoin) ----------
-- Libérer un nom (ses réponses restent) :
--   delete from public.joueurs where cle = lower('Prénom');
-- Supprimer les réponses de plus de 3 mois :
--   delete from public.reponses where creneau < to_char(now() - interval '3 months', 'YYYY-MM-DD');
