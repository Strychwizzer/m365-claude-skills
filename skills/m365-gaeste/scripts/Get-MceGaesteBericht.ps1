<#
  Bericht über alle Gastkonten (nur lesen). Schreibt gaeste.csv und gaeste-bericht.json in den Ordner.
  Beispiel: pwsh -NoProfile -File Get-MceGaesteBericht.ps1 -Ordner ausgaben\gaeste-20261208 -InaktivTage 90 -OffenTage 30
  Inaktiv: letzte erfolgreiche Anmeldung älter als -InaktivTage oder nie angemeldet und Konto älter als -InaktivTage.
  Offen: Einladung nicht angenommen und älter als -OffenTage.
#>
param([Parameter(Mandatory)][string]$Ordner, [int]$InaktivTage = 90, [int]$OffenTage = 30)
$ErrorActionPreference = 'Stop'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..\..\..')
. (Join-Path $root '.claude\skills\m365-verbinden\scripts\Connect-MceGraph.ps1')
. (Join-Path $root '.claude\skills\m365-verbinden\scripts\MceGraphHilfe.ps1')
New-Item -ItemType Directory -Force -Path $Ordner | Out-Null

$felder = 'id,displayName,mail,userPrincipalName,accountEnabled,createdDateTime,externalUserState,externalUserStateChangeDateTime,signInActivity,companyName'
$gaeste = @(Get-MceAlle -Uri "v1.0/users?`$filter=userType eq 'Guest'&`$select=$felder&`$count=true&`$top=120" -Eventual)

$zeilen = foreach ($g in $gaeste) {
  $letzte = $g.signInActivity.lastSuccessfulSignInDateTime
  if (-not $letzte) { $letzte = $g.signInActivity.lastSignInDateTime }
  $tageAnmeldung = Get-MceTageSeit $letzte
  $tageKonto = Get-MceTageSeit $g.createdDateTime
  $status = if ($g.externalUserState -eq 'PendingAcceptance') { 'Einladung offen' } elseif (-not $g.accountEnabled) { 'gesperrt' } else { 'aktiv' }
  $befund = @()
  if ($g.externalUserState -eq 'PendingAcceptance' -and $tageKonto -ge $OffenTage) { $befund += "Einladung seit $tageKonto Tagen offen" }
  if ($g.accountEnabled -and $g.externalUserState -ne 'PendingAcceptance') {
    if ($null -eq $tageAnmeldung -and $tageKonto -ge $InaktivTage) { $befund += 'nie angemeldet' }
    elseif ($tageAnmeldung -ge $InaktivTage) { $befund += "seit $tageAnmeldung Tagen keine Anmeldung" }
  }
  [pscustomobject]@{
    Anzeigename = $g.displayName; Mail = $g.mail; Upn = $g.userPrincipalName; Id = $g.id
    Status = $status; Angelegt = $g.createdDateTime; LetzteAnmeldung = $letzte
    TageSeitAnmeldung = $tageAnmeldung; Befund = ($befund -join '; ')
  }
}
$zeilen | Sort-Object Befund -Descending | Export-Csv (Join-Path $Ordner 'gaeste.csv') -NoTypeInformation -Encoding UTF8 -Delimiter ';'
$domains = $zeilen | ForEach-Object { if ($_.Mail) { ($_.Mail -split '@')[-1] } } | Group-Object | Sort-Object Count -Descending | Select-Object -First 10 Name, Count
$bericht = [ordered]@{
  Zeit = (Get-Date).ToString('s'); InaktivTage = $InaktivTage; OffenTage = $OffenTage
  Gaeste = @($zeilen).Count
  Aktiv = @($zeilen | Where-Object Status -eq 'aktiv').Count
  Gesperrt = @($zeilen | Where-Object Status -eq 'gesperrt').Count
  EinladungOffen = @($zeilen | Where-Object Status -eq 'Einladung offen').Count
  MitBefund = @($zeilen | Where-Object Befund).Count
  TopDomains = @($domains)
  Kandidaten = @($zeilen | Where-Object Befund | Select-Object Anzeigename, Mail, Id, Status, TageSeitAnmeldung, Befund)
}
$bericht | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $Ordner 'gaeste-bericht.json') -Encoding UTF8
[pscustomobject]$bericht | Select-Object Zeit, Gaeste, Aktiv, Gesperrt, EinladungOffen, MitBefund | ConvertTo-Json
"Kandidaten (max. 25):"
$bericht.Kandidaten | Select-Object -First 25 | Format-Table Anzeigename, Status, TageSeitAnmeldung, Befund -AutoSize | Out-String -Width 200
