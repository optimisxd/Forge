#!/bin/bash
# ios-build.sh — compile un projet iOS XcodeGen en IPA non signée (même résultat que le workflow GitHub),
# sur Mac Intel ou Apple Silicon.
#
# Usage   : ios-build.sh [dossier_du_projet]
# Options : OUT_DIR=~/Desktop   dossier où écrire l'IPA
#           PULL=1              git pull avant de compiler
#           CLEAN=1             supprime le cache de compilation (build complet)
#
# Les lignes qui commencent par ## sont lues par l'app Forge Builder.

set -uo pipefail
export PATH="$HOME/Library/Application Support/ForgeBuilder/xcodegen/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:${PATH:-}"

PROJECT_DIR="${1:-$PWD}"
OUT_DIR="${OUT_DIR:-$HOME/Desktop}"
PULL="${PULL:-0}"
CLEAN="${CLEAN:-0}"
START=$(date +%s)

step() { echo "##STEP $1"; }
info() { echo "$*"; }
fail() { echo "##FAIL $*"; exit 1; }

# ─────────────────────────────────────────────── Vérifications
step checks
cd "$PROJECT_DIR" 2>/dev/null || fail "Dossier introuvable : $PROJECT_DIR"
[ -f project.yml ] || fail "Pas de project.yml dans $PROJECT_DIR (ce n'est pas un projet XcodeGen)"

NAME=$(awk -F': *' '/^name:/ {print $2; exit}' project.yml | tr -d "\"' \r")
[ -n "$NAME" ] || fail "Nom du projet introuvable dans project.yml"
info "Projet : $NAME"
info "Mac : $(uname -m) · macOS $(sw_vers -productVersion)"

# Si xcode-select pointe sur les Command Line Tools, on prend Xcode.app sans avoir besoin de sudo.
DEV_DIR=$(xcode-select -p 2>/dev/null || true)
case "$DEV_DIR" in
  ""|*CommandLineTools*)
    XCODE_APP=$(ls -d /Applications/Xcode*.app 2>/dev/null | head -1)
    [ -n "$XCODE_APP" ] || fail "Xcode n'est pas installé (App Store → Xcode)"
    export DEVELOPER_DIR="$XCODE_APP/Contents/Developer"
    info "Xcode utilisé : $XCODE_APP"
    ;;
esac

XCV=$(xcodebuild -version 2>&1 | head -1)
case "$XCV" in
  Xcode*) info "$XCV" ;;
  *license*|*agree*) fail "Licence Xcode pas acceptée. Dans le Terminal : sudo xcodebuild -license accept" ;;
  *) fail "xcodebuild ne répond pas : $XCV (ouvre Xcode une fois pour finir son installation)" ;;
esac
MAJOR=$(echo "$XCV" | awk '{print $2}' | cut -d. -f1)
[ "${MAJOR:-0}" -ge 15 ] || fail "Il faut Xcode 15 ou plus récent (tu as $XCV)"

xcodebuild -showsdks 2>/dev/null | grep -q "iphoneos" \
  || fail "Plateforme iOS absente : Xcode → Réglages → Composants (ou Plateformes) → télécharge iOS"

if ! command -v xcodegen >/dev/null 2>&1; then
  if command -v brew >/dev/null 2>&1; then
    info "XcodeGen manquant, installation avec Homebrew…"
    brew install xcodegen || fail "Installation de XcodeGen impossible (brew install xcodegen)"
  else
    fail "XcodeGen manquant : clique sur « Installer » à côté de XcodeGen dans Forge Builder (ou brew install xcodegen)"
  fi
fi
info "XcodeGen $(xcodegen --version 2>/dev/null | awk '{print $NF}')"

# ─────────────────────────────────────────────── Mise à jour
if [ "$PULL" = "1" ]; then
  step pull
  if [ -d .git ]; then
    git pull --ff-only 2>&1 || fail "git pull a échoué (modifs locales en conflit ?). Fais un git status dans le dossier."
  else
    info "Pas un dépôt git, mise à jour ignorée"
  fi
fi
info "Dernier commit : $(git log -1 --format='%h %s' 2>/dev/null || echo '—')"

# ─────────────────────────────────────────────── Projet Xcode
step generate
xcodegen generate --quiet 2>&1 || fail "XcodeGen n'a pas pu générer le projet"
[ -d "$NAME.xcodeproj" ] || fail "$NAME.xcodeproj n'a pas été généré"
BUILD_NUM=$(date +%y%m%d%H%M)
sed -i '' "s/CURRENT_PROJECT_VERSION = 1;/CURRENT_PROJECT_VERSION = $BUILD_NUM;/g" "$NAME.xcodeproj/project.pbxproj" 2>/dev/null || true

# ─────────────────────────────────────────────── Compilation
step compile
DERIVED="$HOME/Library/Caches/ForgeBuilder/$NAME"
if [ "$CLEAN" = "1" ]; then
  rm -rf "$DERIVED"
  info "Build propre : cache supprimé"
fi
LOG_DIR="$HOME/Library/Logs/ForgeBuilder"
mkdir -p "$LOG_DIR"
LOG="$LOG_DIR/$NAME-$(date +%Y%m%d-%H%M%S).log"
echo "##LOG $LOG"

xcodebuild \
  -project "$NAME.xcodeproj" \
  -scheme "$NAME" \
  -configuration Release \
  -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  -derivedDataPath "$DERIVED" \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" \
  build 2>&1 \
| tee "$LOG" \
| awk '
    /error:/ { print "##ERR " $0; fflush(); next }
    /warning:/ { w++ }
    {
      i = index($0, "(in target ")
      if (i > 0) {
        t = substr($0, i + 12)
        j = index(t, " from")
        if (j > 1) t = substr(t, 1, j - 2)
        if (t != last) { print "##TARGET " t; last = t; fflush() }
      }
    }
    /\*\* BUILD (SUCCEEDED|FAILED) \*\*/ { print; fflush() }
    END { if (w > 0) print "##WARN " w }
  '

grep -q "BUILD SUCCEEDED" "$LOG" || fail "La compilation a échoué. Log complet : $LOG"

# ─────────────────────────────────────────────── IPA
step package
APP=$(find "$DERIVED/Build/Products/Release-iphoneos" -maxdepth 1 -name "*.app" -type d 2>/dev/null | head -1)
[ -n "$APP" ] || fail "App compilée introuvable dans $DERIVED"
APPNAME=$(basename "$APP" .app)

WORK=$(mktemp -d)
mkdir -p "$WORK/Payload"
cp -R "$APP" "$WORK/Payload/"
P="$WORK/Payload/$APPNAME.app"

# Signature ad hoc avec les entitlements (App Groups des widgets…) : AltStore les relit au re-signement.
if [ -d "$P/PlugIns" ]; then
  for ext in "$P"/PlugIns/*.appex; do
    [ -d "$ext" ] || continue
    n=$(basename "$ext" .appex)
    if [ -f "Config/$n.entitlements" ]; then
      codesign --force --sign - --entitlements "Config/$n.entitlements" "$ext" >/dev/null 2>&1 && info "Entitlements appliqués : $n"
    fi
  done
fi
if [ -f "Config/$APPNAME.entitlements" ]; then
  codesign --force --sign - --entitlements "Config/$APPNAME.entitlements" "$P" >/dev/null 2>&1 && info "Entitlements appliqués : $APPNAME"
fi

mkdir -p "$OUT_DIR" || fail "Impossible de créer $OUT_DIR"
OUT_DIR=$(cd "$OUT_DIR" && pwd)
OUT="$OUT_DIR/$APPNAME.ipa"
rm -f "$OUT"
(cd "$WORK" && zip -qry "$OUT" Payload) || fail "Création de l'IPA impossible"
rm -rf "$WORK"

SIZE=$(du -h "$OUT" | awk '{print $1}')
ELAPSED=$(( $(date +%s) - START ))
info "IPA prête : $OUT ($SIZE) en $((ELAPSED / 60)) min $((ELAPSED % 60)) s"
echo "##IPA $OUT"
