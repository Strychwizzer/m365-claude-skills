<#
  Legt den Ordner für eine neue Änderung an und gibt den Pfad zurück.
  Beispiel: pwsh -NoProfile -File New-MceAenderung.ps1 -Titel "Testgruppe anlegen"
#>
param([Parameter(Mandatory)][string]$Titel)
$slug = ($Titel.ToLower() -replace 'ä','ae' -replace 'ö','oe' -replace 'ü','ue' -replace 'ß','ss' -replace '[^a-z0-9]+','-').Trim('-')
$ordner = Join-Path (Get-Location) ("ausgaben\aenderungen\{0}-{1}" -f (Get-Date -Format 'yyyyMMdd-HHmm'), $slug)
New-Item -ItemType Directory -Force -Path $ordner | Out-Null
@"
# Änderung: $Titel

- Datum: $(Get-Date -Format 'yyyy-MM-dd HH:mm')
- Angefordert von: <Name>
- Status: geplant

## Was ändert sich?

## Warum?

## Betroffene Objekte

## Benötigte Rechte (Schreibsitzung)

## Ergebnis -WhatIf

## Freigabe

## Ergebnis

## Zurückrollen
"@ | Set-Content -Path (Join-Path $ordner 'plan.md') -Encoding UTF8
$ordner
