# Forge — app de muscu pour iPhone

App SwiftUI (iOS 17+), 100 % locale : tes données restent sur ton iPhone.

## Ce qu'il y a dedans

- **Accueil** : séance du jour avec bouton Go, anneau des séances faites ou prévues cette semaine, volume comparé à la semaine dernière, poids et tendance sur 30 jours, série de semaines d'affilée, planning des 7 prochains jours, records récents
- **Séances** : séance libre ou à partir d'une routine, historique regroupé par semaine, détail de chaque séance, bouton « Refaire cette séance »
- **Séance en cours** : chrono, série par série (kg × reps) avec les valeurs de la dernière fois (touche-les pour les recopier), séries d'échauffement, minuteur de repos (−15 / +15 / passer) avec notification même si l'app est fermée, réorganisation des exercices, notes
- **Programme** : planning semaine (une ou plusieurs routines par jour), routines (séries / reps / repos cibles, réordonnables), bibliothèque de ~95 exercices avec consignes, favoris, exercices perso
- **Fiche exercice** : 1RM estimé, charge max, reps max, courbe de progression (1RM, charge, volume), historique
- **Corps** : poids, masse grasse, masse maigre, IMC, FFMI, tour de taille, poitrine, épaules, bras, cuisses, mollets, hanches, cou. Courbes sur 1 mois, 3 mois, 1 an ou tout, ligne d'objectif de poids
- **Bilan hebdo** : verdict de la semaine, séances faites par rapport au plan, volume, séries, temps, variation de poids, records battus, séries par muscle (repère 10–20), tendance sur 12 semaines, meilleurs 1RM, partage du bilan en texte
- **Notifications** : rappel les jours de séance, bilan hebdo, pesée, relance après X jours sans séance, fin du repos
- **Réglages** : profil (taille, objectif), repos par défaut, export CSV, réinitialisation

Trois routines d'exemple (Push / Pull / Jambes) sont créées au premier lancement. Tu peux les modifier ou les supprimer.

## Compiler l'IPA (GitHub Actions, rien à installer)

1. Crée un dépôt sur GitHub (privé, c'est très bien), par exemple `forge`.
2. Dans le Terminal de ton iMac, dans ce dossier :
   ```bash
   git init && git add . && git commit -m "Forge v1"
   git branch -M main
   git remote add origin https://github.com/<ton-pseudo>/forge.git
   git push -u origin main
   ```
3. Onglet **Actions** du dépôt : le workflow « Build IPA » se lance tout seul (environ 5 minutes).
4. Une fois terminé, **Releases** → `Forge build N` → `Forge.ipa`.

Chaque `git push` sur `main` recompile une nouvelle IPA, avec un numéro de build qui augmente.

Si le build échoue, télécharge l'artefact `xcodebuild-log` dans l'onglet Actions et envoie-le-moi.

## Installer et re-signer automatiquement (AltStore + AltServer sur l'iMac)

Avec un Apple ID gratuit, une app installée en dehors de l'App Store expire au bout de **7 jours**. AltServer, qui tourne sur l'iMac, la re-signe automatiquement quand l'iPhone est sur le même Wi-Fi.

### Installation (une seule fois, avec le câble)

1. Télécharge **AltServer pour macOS** sur altstore.io, mets-le dans Applications et lance-le (une icône apparaît dans la barre des menus).
2. Branche l'iPhone en USB, déverrouille-le et accepte « Faire confiance ».
3. Finder → ton iPhone → coche **« Afficher cet iPhone en Wi-Fi »** → Appliquer. Sans ça, il n'y a pas de refresh par Wi-Fi.
4. Icône AltServer → **Install AltStore** → ton iPhone → connecte-toi avec ton Apple ID.
5. Sur l'iPhone :
   - Réglages → Général → VPN et gestion de l'appareil → fais confiance à ton Apple ID
   - Réglages → Confidentialité et sécurité → **Mode développeur** → activé (l'iPhone redémarre)
6. Installe Forge :
   - **Depuis l'iPhone** : ouvre la release dans Safari → `Forge.ipa` → Télécharger. Ensuite AltStore → **Mes apps** → **+** → choisis `Forge.ipa` dans Fichiers.
   - **Ou depuis l'iMac** : télécharge `Forge.ipa`, maintiens **⌥ Option** en cliquant sur l'icône AltServer → **Sideload .ipa…** → choisis le fichier.

### Rendre le re-signement automatique

Côté **iMac** :
- Icône AltServer → coche **Launch at Login**
- Réglages Système → Économiseur d'énergie (ou Batterie / Options) → active **« Empêcher la suspension automatique quand l'écran est éteint »** et **« Réactiver pour l'accès au réseau »**. Si l'iMac dort, AltServer ne répond pas.

Côté **iPhone** :
- AltStore → Réglages → **Background Refresh** activé
- Réglages iOS → Général → **Actualisation en arrière-plan** → activée pour AltStore
- Le mode Économie d'énergie bloque l'actualisation en arrière-plan, garde-le désactivé quand c'est possible

AltStore essaie alors de rafraîchir tes apps plusieurs fois dans la semaine, dès que l'iPhone voit AltServer sur le Wi-Fi.

### Bonus : forcer un refresh une fois par semaine (Raccourcis)

Pour être sûr que ça se fait au moins une fois par semaine :
1. App **Raccourcis** → Automatisation → **+** → **Heure de la journée** → par exemple dimanche 21:00, **Hebdomadaire** → choisis **Exécuter immédiatement**.
2. Action : cherche **AltStore** → **Refresh All Apps** (ou « Actualiser toutes les apps »).

Choisis un moment où tu es chez toi, avec l'iMac allumé. Tu peux aussi utiliser le déclencheur **Wi-Fi** (« quand je rejoins mon réseau ») au lieu de l'heure.

Le widget AltStore sur l'écran d'accueil affiche le nombre de jours restants avant expiration.

### À savoir

- Avec un Apple ID gratuit : **3 apps sideloadées maximum** en même temps (AltStore compte pour une) et 10 identifiants d'app par semaine.
- Le refresh ou l'installation d'une nouvelle IPA par-dessus l'ancienne **garde tes données**. Si tu **supprimes** l'app, tu perds tout, donc fais un export CSV de temps en temps (Réglages → Données).
- Si Forge expire quand même (iMac éteint toute la semaine) : branche l'iPhone ou mets-le sur le Wi-Fi de l'iMac, puis AltStore → Mes apps → **Refresh All**. Tes données sont toujours là.
- Alternative sans ordinateur : AltStore Classic 2.3 (iOS 17.4+) sait aussi re-signer directement depuis l'iPhone (« Remote AltServer »).
- Avec un compte développeur payant (99 $/an), la signature dure 1 an au lieu de 7 jours.

## Structure du projet

```
project.yml                 → projet Xcode généré par XcodeGen
.github/workflows/build.yml → compile l'IPA non signée sur macOS et la publie en release
Forge/
  ForgeApp.swift            → point d'entrée, base SwiftData, notifs
  Models.swift              → Exercise, BodyEntry, WorkoutTemplate, WorkoutSession…
  Stats.swift               → 1RM (Epley), bilans hebdo, records, séries, tendances
  Services.swift            → démarrage et fin de séance, notifications, export CSV
  Seed.swift                → bibliothèque d'exercices et routines par défaut
  Theme.swift               → couleurs, formats, composants
  Views/                    → tous les écrans
```

Pour ouvrir le projet dans Xcode sur l'iMac : `brew install xcodegen && xcodegen generate`, puis ouvre `Forge.xcodeproj`.

## Module Facet (analyse du visage)

Onglet **Corps** → carte **Analyse du visage**. Ça ouvre Facet en plein écran : scan 3D Face ID (face + profil), note sur 100, points forts / défauts / conseils, potentiel, historique, routine visage et carte de partage. Tout est calculé sur l'iPhone.

- Code : `Forge/Facet/` (types préfixés `Facet…` pour éviter les conflits avec Forge).
- Le sexe utilisé pour les zones idéales est celui des réglages Forge (`Prefs.sex`).
- Seuils de notation : `Forge/Facet/Analysis/FacetScoringEngine.swift` → `spec(_:sex:)`.
