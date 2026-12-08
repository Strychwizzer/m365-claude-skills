<#
  Führt einen geprüften Lizenz-Auftrag aus (vorher.json aus Get-MceLizenzIstStand.ps1).
  Gruppe: Lizenz an der Gruppe hinzufügen oder entfernen. Direkt: direkte Lizenzen bei Benutzern entfernen.
  -Rueckweg stellt den Stand aus vorher.json wieder her. Immer zuerst mit -WhatIf.
  Rechte: LicenseAssignment.ReadWrite.All
#>
param([Parameter(Mandatory)][string]$Ordner, [switch]$WhatIf, [switch]$Rueckweg)
$ErrorActionPreference = 'Stop'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..\..\..')
. (Join-Path $root '.claude\skills\m365-aendern\scripts\Use-MceSchreibsitzung.ps1') -Scopes 'LicenseAssignment.ReadWrite.All'
Import-Module Microsoft.Graph.Groups, Microsoft.Graph.Users.Actions
$v = Get-Content (Join-Path $Ordner 'vorher.json') -Raw | ConvertFrom-Json
if ($v.Probleme.Count) { throw "vorher.json enthält Probleme: $($v.Probleme -join ' | ')" }
$schritte = [System.Collections.Generic.List[object]]::new()
function Schritt($n, $i) { $schritte.Add([ordered]@{ Schritt = $n; Info = $i }) }
function Lic($x) { @{ SkuId = $x.SkuId; DisabledPlans = @($x.DisabledPlans | Where-Object { $_ }) } }

if ($v.Art -eq 'Gruppe') {
  $add = @(); $rem = @()
  if (-not $Rueckweg) {
    if ($v.Hinzufuegen) { $add += Lic $v.Hinzufuegen }
    if ($v.Entfernen) { $rem += $v.Entfernen.SkuId }
  } else {
    if ($v.Hinzufuegen -and ($v.GruppeLizenzenVorher.SkuId -notcontains $v.Hinzufuegen.SkuId)) { $rem += $v.Hinzufuegen.SkuId }
    if ($v.Entfernen) { $add += Lic ($v.GruppeLizenzenVorher | Where-Object SkuId -eq $v.Entfernen.SkuId) }
  }
  Set-MgGroupLicense -GroupId $v.GruppeId -AddLicenses $add -RemoveLicenses $rem -WhatIf:$WhatIf | Out-Null
  Schritt $(if ($Rueckweg) { 'Gruppe zurück' } else { 'Gruppe' }) "$($v.Gruppe): +$(($add.SkuId) -join ',') -$($rem -join ',')"
} else {
  foreach ($e in @($v.Eintraege)) {
    if ($Rueckweg) { Set-MgUserLicense -UserId $e.Id -AddLicenses @(Lic $e) -RemoveLicenses @() -WhatIf:$WhatIf | Out-Null; Schritt 'Direkte Lizenz zurück' "$($e.Name): $($e.Lizenz)" }
    else { Set-MgUserLicense -UserId $e.Id -AddLicenses @() -RemoveLicenses @($e.SkuId) -WhatIf:$WhatIf | Out-Null; Schritt 'Direkte Lizenz entfernen' "$($e.Name): $($e.Lizenz)" }
  }
}
$erg = [ordered]@{ Zeit = (Get-Date).ToString('s'); WhatIf = [bool]$WhatIf; Rueckweg = [bool]$Rueckweg; Schritte = $schritte }
if (-not $WhatIf) { $erg | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $Ordner ($(if($Rueckweg){'ergebnis-rueckweg.json'}else{'ergebnis.json'}))) -Encoding UTF8 }
$erg | ConvertTo-Json -Depth 5
if (-not $WhatIf -and $v.Art -eq 'Gruppe') { 'Hinweis: Gruppenbasierte Lizenzen werden im Hintergrund verteilt. Den Stand nach einigen Minuten mit dem Lizenzbericht prüfen.' }
