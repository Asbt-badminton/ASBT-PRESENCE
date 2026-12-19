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

## Lieux

- Par défaut : **Collège** hors vacances et jusqu'au 1er dimanche des vacances inclus,
  puis **Palio** du 1er lundi des vacances jusqu'au dernier dimanche des vacances.
- Le lieu s'affiche à côté de l'horaire de chaque séance ; en le touchant, n'importe quel joueur
  peut le changer pour cette séance (Collège ou Palio). Une séance modifiée apparaît en bleu.

## Entretien

- **Vacances** : chaque année, ajoutez les nouvelles périodes dans `config.js`
  (dates officielles : https://www.education.gouv.fr/calendrier-scolaire-100148).
  `debut` = premier jour de vacances, `fin` = jour de reprise des cours.
- **Corriger ou supprimer une réponse** : Supabase → **Table Editor** → table `reponses`.
- **Libérer un nom** (faute de frappe, joueur parti) : Supabase → **Table Editor** → table `joueurs` → supprimez la ligne.
- **Mise à jour** : si vous aviez déjà lancé une ancienne version de `supabase.sql`, relancez simplement la nouvelle.
- **Ménage** : la dernière ligne (commentée) de `supabase.sql` supprime les réponses de plus de 3 mois.

## Limites

- Les noms ne distinguent pas majuscules et espaces (« paul » = « Paul ») : deux joueurs du même prénom
  doivent se distinguer (ex. « Paul B. »).
- Sans code, rien n'empêche quelqu'un de répondre sous le nom d'un autre (via « C'est moi ») :
  partagez le lien uniquement avec le club.
- Les jours fériés et séances annulées ne sont pas gérés.
