#!/bin/sh
# Crée dist/ComptoirDeGuilde-<version>.zip, prêt à envoyer sur CurseForge.
# Le zip ne contient que le dossier de l'addon (pas les tests ni les fichiers du dépôt).
# Utilisation, depuis la racine du dépôt :  sh tools/package.sh
set -e
cd "$(dirname "$0")/.."
version=$(sed -n 's/^## Version:[[:space:]]*//p' ComptoirDeGuilde/ComptoirDeGuilde.toc | tr -d '\r')
mkdir -p dist
rm -f "dist/ComptoirDeGuilde-$version.zip"
zip -rq "dist/ComptoirDeGuilde-$version.zip" ComptoirDeGuilde -x '*/luac.out' '*.DS_Store'
echo "Paquet créé : dist/ComptoirDeGuilde-$version.zip"
