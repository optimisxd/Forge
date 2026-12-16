# Forge Builder

App Mac universelle (Apple Silicon + Intel) qui compile tes apps iOS **en local**, sans GitHub Actions. Même résultat que le workflow : une IPA non signée, prête pour AltServer / AltStore.

## Installation (une seule fois)

Il faut **Xcode 15 ou plus récent** (App Store), ouvert au moins une fois, avec la plateforme iOS téléchargée.

```bash
cd ~/chemin/vers/Forge/tools/ForgeBuilder
./build-builder.sh
```

Le script compile l'app pour arm64 **et** x86_64, fusionne les deux avec `lipo`, ajoute l'icône, signe en ad hoc et installe **Forge Builder** dans `/Applications`.

## Utilisation

1. **Choisir…** → le dossier du projet (celui qui contient `project.yml`, par ex. ton clone de Forge).
2. **Compiler l'IPA** (⌘B).
3. iPhone branché → ⌥ Option + clic sur l'icône AltServer → *Sideload .ipa…* → choisis l'IPA (par défaut sur le Bureau).

Options : *Récupérer les modifs GitHub* (git pull avant), *Build propre* (repart de zéro).
Le cache de compilation est gardé dans `~/Library/Caches/ForgeBuilder` : après le premier build, les suivants sont beaucoup plus rapides.
Les logs complets sont dans `~/Library/Logs/ForgeBuilder`.

## Sans interface

```bash
tools/ForgeBuilder/Resources/ios-build.sh ~/chemin/vers/Forge
# options : OUT_DIR=~/Desktop PULL=1 CLEAN=1
```

Marche avec n'importe quel projet XcodeGen (Forge, Facet…).
