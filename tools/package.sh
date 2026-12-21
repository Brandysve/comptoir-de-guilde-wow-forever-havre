#!/bin/sh
# Crée dist/ComptoirDeGuilde-<version>.zip, prêt à envoyer sur CurseForge.
# Le zip ne contient que le dossier de l'addon (pas les tests ni les fichiers du dépôt),
# avec la licence (GPLv3) copiée dans ce dossier.
# Utilisation, depuis la racine du dépôt :  sh tools/package.sh
set -e
cd "$(dirname "$0")/.."
version=$(sed -n 's/^## Version:[[:space:]]*//p' ComptoirDeGuilde/ComptoirDeGuilde.toc | tr -d '\r')
mkdir -p dist
rm -f "dist/ComptoirDeGuilde-$version.zip"
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
cp -R ComptoirDeGuilde "$stage/ComptoirDeGuilde"
cp LICENSE "$stage/ComptoirDeGuilde/LICENSE"
root=$(pwd)
(cd "$stage" && zip -rq "$root/dist/ComptoirDeGuilde-$version.zip" ComptoirDeGuilde -x '*/luac.out' '*.DS_Store')
echo "Paquet créé : dist/ComptoirDeGuilde-$version.zip"
