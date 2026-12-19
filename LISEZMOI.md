# Badminton — qui vient ?

Page web où les joueurs indiquent, heure par heure, s'ils viennent aux créneaux de la semaine.
Chaque joueur indique une fois **son prénom** (pas de compte, pas de code). Pendant la saisie, la page indique
si le nom est disponible ou **déjà pris** ; dans ce cas, le joueur choisit un autre nom, ou touche « C'est moi »
s'il s'agit bien de lui (par exemple sur un nouveau téléphone). Son téléphone s'en souvient ensuite. Plusieurs joueurs peuvent être connectés sur le même téléphone :
le bouton **Changer de joueur** permet de passer de l'un à l'autre (ex. un parent qui inscrit ses enfants),
et **Se déconnecter** retire le joueur de ce téléphone.

Fichiers :

| Fichier        | Rôle                                                        |
|----------------|-------------------------------------------------------------|
| `index.html`   | L'application                                               |
| `config.js`    | Vos réglages : clés Supabase et dates des vacances zone A   |
| `supabase.sql` | Création des tables et fonctions, à exécuter dans Supabase  |

Sans clés Supabase, la page fonctionne en **mode démonstration** (noms et réponses gardés sur l'appareil) :
ouvrez simplement `index.html` dans un navigateur pour l'essayer.

## 1. Créer la base de données (Supabase, gratuit) — 5 min

1. Créez un compte sur https://supabase.com puis **New project** (région : Europe, ex. Paris).
2. Dans le menu de gauche, **SQL Editor** → **New query**, collez le contenu de `supabase.sql`, cliquez **Run**.
3. **Project Settings → API** (ou **API Keys**) : copiez la **Project URL** et la clé **anon public** (ou **publishable**).
   N'utilisez jamais la clé `service_role` / `secret` dans la page.
4. Collez-les dans `config.js` :

   ```js
   supabaseUrl: "https://xxxxxxxx.supabase.co",
   supabaseKey: "eyJhbGciOi...",
   ```

À savoir : un projet Supabase gratuit est mis en pause après 7 jours **sans aucune visite** ;
avec des joueurs qui s'inscrivent chaque semaine, cela n'arrive pas. Sinon, un clic sur « Restore » dans Supabase le relance.

## 2. Mettre la page en ligne (GitHub Pages, gratuit) — 5 min

1. Créez un compte sur https://github.com puis un nouveau dépôt **public** (ex. `badminton`).
2. **Add file → Upload files** : déposez `index.html` et `config.js` → **Commit changes**.
3. **Settings → Pages** : *Source* = **Deploy from a branch**, *Branch* = `main` / `(root)` → **Save**.
4. Après une minute, la page est en ligne à l'adresse `https://VOTRE-NOM.github.io/badminton/`.
   Partagez ce lien aux joueurs (WhatsApp, mail…). Sur téléphone, « Ajouter à l'écran d'accueil » en fait une icône.

D'autres hébergeurs gratuits conviennent aussi (Netlify Drop, Cloudflare Pages) : il suffit d'y déposer les deux fichiers.

## Lieux et horaires

- Par défaut : **Collège** hors vacances et jusqu'au 1er dimanche des vacances inclus,
  puis **Palio** du 1er lundi des vacances jusqu'au dernier dimanche des vacances.
- Les horaires suivent le lieu :
  - Collège : lundi 19h30–22h30, mercredi 19h30–22h30, vendredi 17h30–20h30, dimanche 9h–12h ;
  - Palio : lundi 18h30–22h30, mercredi 20h30–22h30, dimanche 9h–12h (pas de séance le vendredi :
    un vendredi passé au Palio est annulé).

## Clés de la salle

Sur chaque séance, une ligne indique qui a les clés (ou « Personne n'a encore signalé avoir les clés »).
Chaque joueur peut toucher « J'ai les clés », puis « Je n'ai plus les clés » pour retirer l'indication.
Installation : dans Supabase, lancez `supabase-cles.sql` (après `supabase-gestion.sql`).

## Administrateur

Seul l'administrateur peut changer le lieu ou les horaires d'une séance, l'annuler, la rétablir ou ajouter une séance.

1. **Installer** (une fois) : dans Supabase, SQL Editor → New query, collez `supabase-admin.sql` → Run.
2. **Choisir le code** : dans une **nouvelle** requête, lancez (en remplaçant `mon-code`) :
   `select public.definir_code_admin('mon-code');`
   Ne l'écrivez dans aucun fichier du dépôt GitHub. La même commande permet de le changer.
3. **Utiliser** : en bas du site, « Accès administrateur », entrez le code. Chaque séance affiche alors
   « Modifier cette séance », et un bouton permet d'ajouter une séance dans la semaine.
   Le téléphone reste en mode administrateur jusqu'à « Quitter ».
   Après 5 codes faux, l'accès est bloqué 15 minutes.
4. **Joueurs** (bouton dans le bandeau administrateur) : liste des noms ; « Libérer » puis « Confirmer » supprime
   un nom (cochez « Supprimer aussi ses réponses » si besoin). Le nom disparaît aussi des téléphones où il était connecté.
5. **Vacances** (bouton dans le bandeau administrateur) : calendrier des vacances zone A.
   « Récupérer les dates officielles » remplit le tableau depuis le site du ministère ; vérifiez puis
   « Enregistrer le calendrier ». Vous pouvez aussi ajouter, corriger ou supprimer des périodes à la main.
   Ce calendrier remplace celui de `config.js` (qui ne sert plus que de secours).

Installation de ces deux fonctions : dans Supabase, lancez `supabase-gestion.sql` (après `supabase-admin.sql`).

## Entretien

- **Vacances** : chaque année, en mode administrateur → « Vacances » → « Récupérer les dates officielles » → « Enregistrer ».
- **Corriger ou supprimer une réponse** : Supabase → **Table Editor** → table `reponses`.
- **Libérer un nom** (faute de frappe, joueur parti) : en mode administrateur → « Joueurs ».
- **Mise à jour** : si vous aviez déjà lancé une ancienne version de `supabase.sql`, relancez simplement la nouvelle.
- **Ménage** : la dernière ligne (commentée) de `supabase.sql` supprime les réponses de plus de 3 mois.

## Limites

- Les noms ne distinguent pas majuscules et espaces (« paul » = « Paul ») : deux joueurs du même prénom
  doivent se distinguer (ex. « Paul B. »).
- Sans code, rien n'empêche quelqu'un de répondre sous le nom d'un autre (via « C'est moi ») :
  partagez le lien uniquement avec le club.
- Les jours fériés et séances annulées ne sont pas gérés.
