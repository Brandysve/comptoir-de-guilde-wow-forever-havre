# Crée dist\ComptoirDeGuilde-<version>.zip, prêt à envoyer sur CurseForge.
# Le zip ne contient que le dossier de l'addon (pas les tests ni les fichiers du dépôt),
# avec la licence (GPLv3) copiée dans ce dossier.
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
$stage = Join-Path ([System.IO.Path]::GetTempPath()) ("comptoir-" + [guid]::NewGuid())
New-Item -ItemType Directory -Force -Path $stage | Out-Null
try {
    Copy-Item -Recurse $addon (Join-Path $stage "ComptoirDeGuilde")
    Copy-Item (Join-Path $root "LICENSE") (Join-Path $stage "ComptoirDeGuilde\LICENSE")
    Compress-Archive -Path (Join-Path $stage "ComptoirDeGuilde") -DestinationPath $zip
} finally {
    Remove-Item -Recurse -Force $stage
}
Write-Host "Paquet créé : $zip"
