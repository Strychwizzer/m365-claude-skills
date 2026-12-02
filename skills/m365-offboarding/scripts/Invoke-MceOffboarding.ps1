<#
  Offboarding nach auftrag.json, ohne etwas zu löschen:
  Anmeldung sperren, Sitzungen widerrufen, direkte Lizenzen entziehen, aus statischen Gruppen entfernen.
  Mit -Rueckweg stellt das Skript den Stand aus vorher.json wieder her (entsperren, Gruppen, Lizenzen).
  Immer zuerst mit -WhatIf.
  Beispiel: pwsh -NoProfile -File Invoke-MceOffboarding.ps1 -Ordner ausgaben\aenderungen\<ordner> -WhatIf
  Rechte: User.ReadWrite.All, Group.ReadWrite.All, LicenseAssignment.ReadWrite.All
#>
param([Parameter(Mandatory)][string]$Ordner, [switch]$WhatIf, [switch]$Rueckweg)
$ErrorActionPreference = 'Stop'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..\..\..')
$rechte = 'User.ReadWrite.All','Group.ReadWrite.All','LicenseAssignment.ReadWrite.All'
. (Join-Path $root '.claude\skills\m365-aendern\scripts\Use-MceSchreibsitzung.ps1') -Scopes $rechte
Import-Module Microsoft.Graph.Users, Microsoft.Graph.Users.Actions, Microsoft.Graph.Groups

$a = Get-Content (Join-Path $Ordner 'auftrag.json') -Raw | ConvertFrom-Json
$v = Get-Content (Join-Path $Ordner 'vorher.json') -Raw | ConvertFrom-Json
if ($v.Probleme.Count) { throw "vorher.json enthält Probleme: $($v.Probleme -join ' | ')" }
if ($v.Upn -eq (Get-MgContext).Account) { throw 'Das angemeldete Konto wird nie offboardet.' }

$schritte = [System.Collections.Generic.List[object]]::new()
function Schritt($name, $info) { $schritte.Add([ordered]@{ Schritt = $name; Info = $info }) }
$gruppen  = @($v.Gruppen  | Where-Object Art -eq 'entfernbar')
$lizenzen = @($v.Lizenzen | Where-Object Direkt)

if (-not $Rueckweg) {
  if ($a.AnmeldungSperren) { Update-MgUser -UserId $v.Id -AccountEnabled:$false -WhatIf:$WhatIf; Schritt 'Anmeldung sperren' $v.Upn }
  if ($a.SitzungenWiderrufen) { Revoke-MgUserSignInSession -UserId $v.Id -WhatIf:$WhatIf | Out-Null; Schritt 'Sitzungen widerrufen' 'alle Refresh-Tokens' }
  if ($a.LizenzenEntziehen -and $lizenzen) {
    Set-MgUserLicense -UserId $v.Id -AddLicenses @() -RemoveLicenses @($lizenzen.SkuId) -WhatIf:$WhatIf | Out-Null
    Schritt 'Lizenzen entziehen' ($lizenzen.Name -join ', ')
  }
  if ($a.AusGruppenEntfernen) {
    foreach ($g in $gruppen) {
      # Entfernt nur die Mitgliedschaft (Verweis), nicht die Gruppe und nicht den Benutzer.
      Remove-MgGroupMemberDirectoryObjectByRef -GroupId $g.Id -DirectoryObjectId $v.Id -WhatIf:$WhatIf
      Schritt 'Aus Gruppe entfernen' $g.Name
    }
  }
} else {
  if ($a.AusGruppenEntfernen) { foreach ($g in $gruppen) { New-MgGroupMember -GroupId $g.Id -DirectoryObjectId $v.Id -WhatIf:$WhatIf; Schritt 'Wieder in Gruppe' $g.Name } }
  if ($a.LizenzenEntziehen -and $lizenzen) {
    Set-MgUserLicense -UserId $v.Id -AddLicenses @($lizenzen | ForEach-Object { @{ SkuId = $_.SkuId } }) -RemoveLicenses @() -WhatIf:$WhatIf | Out-Null
    Schritt 'Lizenzen wieder zuweisen' ($lizenzen.Name -join ', ')
  }
  if ($a.AnmeldungSperren -and $v.AnmeldungAktiv) { Update-MgUser -UserId $v.Id -AccountEnabled:$true -WhatIf:$WhatIf; Schritt 'Anmeldung entsperren' $v.Upn }
}

$ergebnis = [ordered]@{ Zeit = (Get-Date).ToString('s'); WhatIf = [bool]$WhatIf; Rueckweg = [bool]$Rueckweg; Upn = $v.Upn; Schritte = $schritte }
if (-not $WhatIf) {
  $name = if ($Rueckweg) { 'ergebnis-rueckweg.json' } else { 'ergebnis.json' }
  $ergebnis | ConvertTo-Json -Depth 5 | Set-Content -Path (Join-Path $Ordner $name) -Encoding UTF8
}
$ergebnis | ConvertTo-Json -Depth 5
