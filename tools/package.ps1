# Crée dist\ComptoirDeGuilde-<version>.zip, prêt à envoyer sur CurseForge.
# Le zip ne contient que le dossier de l'addon (pas les tests ni les fichiers du dépôt).
# Utilisation, depuis la racine du dépôt :  powershell -ExecutionPolicy Bypass -File tools\package.ps1
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$addon = Join-Path $root "ComptoirDeGuilde"
$toc = Join-Path $addon "ComptoirDeGuilde.toc"
$version = (Select-String -Path $toc -Pattern '^## Version:\s*(.+)$').Matches[0].Groups[1].Value.Trim()
$dist = Join-Path $root "dist"
New-Item -ItemType Directory -Force -Path $dist | Out-Null
$zip = Join-Path $dist "ComptoirDeGuilde-$version.zip"
if (Test-Path $zip) { Remove-Item $zip }
Compress-Archive -Path $addon -DestinationPath $zip
Write-Host "Paquet créé : $zip"
