# Balade — mise en route (10 minutes)

## 1. La base de données (Supabase, gratuit)
1. Crée un compte et un projet sur https://supabase.com (choisis la région Europe).
2. Menu de gauche **SQL Editor** > **New query** : colle tout le fichier `supabase.sql`, puis **Run**.
3. Bouton **Connect** (ou **Project Settings > API Keys**) : copie
   - l'adresse du projet : `https://xxxxx.supabase.co`
   - la clé publique **anon** ou **publishable** (jamais la clé `service_role` / `secret`).

## 2. Brancher l'app
Ouvre `config.js` et colle les deux valeurs :
```js
window.BALADE = { url: "https://xxxxx.supabase.co", key: "ta-cle-publique" };
```

## 3. Mettre en ligne
Glisse le dossier `balade` sur https://app.netlify.com/drop.
Tu obtiens une adresse en https : ouvre-la sur ton téléphone, puis « Ajouter à l'écran d'accueil ».

## Utilisation
- **Créer ma carte**, puis bouton photo : la photo se place à ta position.
- Menu > **Partager la carte** :
  - le **lien de lecture** se donne à tout le monde : on voit les photos, sans rien pouvoir modifier ;
  - le **lien pour ajouter des photos** se garde pour toi ou se donne à ceux qui se baladent avec toi.
- Sans réseau, les photos attendent sur le téléphone et partent toutes seules au retour de la connexion.

## Bon à savoir
- L'offre gratuite de Supabase inclut 1 Go de stockage, soit environ 3 000 photos.
- Un projet gratuit sans activité pendant 7 jours est mis en pause. Il se réactive en un clic depuis supabase.com.
- Supprimer une photo dans l'app la retire de la carte. Le fichier reste dans le stockage Supabase, mais il n'est plus accessible depuis l'app.
