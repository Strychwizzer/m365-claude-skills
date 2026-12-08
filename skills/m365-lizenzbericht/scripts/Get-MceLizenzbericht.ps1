<#
  Lizenzbericht (nur lesen): gekaufte, verbrauchte und freie Lizenzen je Produkt,
  Lizenzen bei gesperrten Konten, bei inaktiven Konten und bei Gästen, Fehler bei gruppenbasierter Zuweisung,
  doppelte Zuweisung (direkt und über Gruppe).
  Schreibt lizenzen-produkte.csv, lizenzen-befunde.csv und lizenzbericht.json in den Ordner.
  Preise kennt das Skript nicht. Optional: preise.json im Ordner mit { "SKU_NAME": Preis_pro_Monat }.
  Beispiel: pwsh -NoProfile -File Get-MceLizenzbericht.ps1 -Ordner ausgaben\lizenzen-20261208 -InaktivTage 60
#>
param([Parameter(Mandatory)][string]$Ordner, [int]$InaktivTage = 60)
$ErrorActionPreference = 'Stop'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..\..\..')
. (Join-Path $root '.claude\skills\m365-verbinden\scripts\Connect-MceGraph.ps1')
. (Join-Path $root '.claude\skills\m365-verbinden\scripts\MceGraphHilfe.ps1')
New-Item -ItemType Directory -Force -Path $Ordner | Out-Null
$preise = @{}; $pf = Join-Path $Ordner 'preise.json'
if (Test-Path $pf) { (Get-Content $pf -Raw | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $preise[$_.Name] = [double]$_.Value } }

$skus = @(Get-MceAlle -Uri 'v1.0/subscribedSkus')
$skuName = @{}; $skus | ForEach-Object { $skuName[$_.skuId] = $_.skuPartNumber }
$produkte = foreach ($s in $skus) {
  [pscustomobject]@{ Produkt = $s.skuPartNumber; Status = $s.capabilityStatus; Gekauft = $s.prepaidUnits.enabled
    Warnung = $s.prepaidUnits.warning; Gesperrt = $s.prepaidUnits.suspended; Verbraucht = $s.consumedUnits
    Frei = $s.prepaidUnits.enabled - $s.consumedUnits; AnwendesTyp = $s.appliesTo }
}
$felder = 'id,displayName,userPrincipalName,userType,accountEnabled,assignedLicenses,licenseAssignmentStates,signInActivity,createdDateTime'
$nutzer = @(Get-MceAlle -Uri "v1.0/users?`$filter=assignedLicenses/`$count ne 0&`$select=$felder&`$count=true&`$top=120" -Eventual)

$befunde = [System.Collections.Generic.List[object]]::new()
function Befund($u, $art, $sku, $info) { $befunde.Add([pscustomobject]@{ Befund = $art; Name = $u.displayName; Upn = $u.userPrincipalName; Produkt = $sku; Info = $info; Preis = $preise[$sku] }) }
foreach ($u in $nutzer) {
  $namen = @($u.assignedLicenses | ForEach-Object { $skuName[$_.skuId] })
  $letzte = $u.signInActivity.lastSuccessfulSignInDateTime
  $tage = Get-MceTageSeit $letzte
  foreach ($n in $namen) {
    if (-not $u.accountEnabled) { Befund $u 'gesperrtes Konto mit Lizenz' $n '' }
    elseif ($u.userType -eq 'Guest') { Befund $u 'Gast mit Lizenz' $n '' }
    elseif ($null -eq $tage -and (Get-MceTageSeit $u.createdDateTime) -ge $InaktivTage) { Befund $u 'nie angemeldet' $n "angelegt vor $(Get-MceTageSeit $u.createdDateTime) Tagen" }
    elseif ($tage -ge $InaktivTage) { Befund $u "inaktiv" $n "seit $tage Tagen keine Anmeldung" }
  }
  foreach ($st in @($u.licenseAssignmentStates)) {
    if ($st.state -eq 'Error') { Befund $u 'Fehler bei Zuweisung' $skuName[$st.skuId] $st.error }
  }
  $doppelt = @($u.licenseAssignmentStates | Group-Object skuId | Where-Object { ($_.Group | Where-Object { -not $_.assignedByGroup }) -and ($_.Group | Where-Object { $_.assignedByGroup }) })
  foreach ($d in $doppelt) { Befund $u 'direkt und über Gruppe' $skuName[$d.Name] 'direkte Zuweisung kann entfallen' }
}
$produkte | Sort-Object Produkt | Export-Csv (Join-Path $Ordner 'lizenzen-produkte.csv') -NoTypeInformation -Encoding UTF8 -Delimiter ';'
$befunde | Sort-Object Befund, Produkt | Export-Csv (Join-Path $Ordner 'lizenzen-befunde.csv') -NoTypeInformation -Encoding UTF8 -Delimiter ';'
$proBefund = $befunde | Group-Object Befund | ForEach-Object { [ordered]@{ Befund = $_.Name; Anzahl = $_.Count
  Summe = if ($preise.Count) { [math]::Round((($_.Group | Measure-Object Preis -Sum).Sum), 2) } else { $null } } }
$bericht = [ordered]@{
  Zeit = (Get-Date).ToString('s'); InaktivTage = $InaktivTage; KontenMitLizenz = @($nutzer).Count
  Produkte = @($produkte | Sort-Object Verbraucht -Descending | Select-Object Produkt, Status, Gekauft, Verbraucht, Frei)
  Befunde = @($proBefund); PreiseHinterlegt = [bool]$preise.Count
}
$bericht | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $Ordner 'lizenzbericht.json') -Encoding UTF8
"Produkte:"; $bericht.Produkte | Format-Table -AutoSize | Out-String -Width 200
"Befunde:"; $bericht.Befunde | ForEach-Object { [pscustomobject]$_ } | Format-Table -AutoSize | Out-String -Width 200
