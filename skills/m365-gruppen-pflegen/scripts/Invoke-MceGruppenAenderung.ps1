<#
  Führt einen geprüften Gruppenauftrag aus (vorher.json aus Get-MceGruppenIstStand.ps1).
  Mit -Rueckweg dreht es Mitglieder- und Besitzeränderungen um. Eine neue Gruppe löscht es nie.
  Immer zuerst mit -WhatIf.
  Beispiel: pwsh -NoProfile -File Invoke-MceGruppenAenderung.ps1 -Ordner ausgaben\aenderungen\<ordner> -WhatIf
  Rechte: Group.ReadWrite.All
#>
param([Parameter(Mandatory)][string]$Ordner, [switch]$WhatIf, [switch]$Rueckweg)
$ErrorActionPreference = 'Stop'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..\..\..')
. (Join-Path $root '.claude\skills\m365-aendern\scripts\Use-MceSchreibsitzung.ps1') -Scopes 'Group.ReadWrite.All'
Import-Module Microsoft.Graph.Groups

$v = Get-Content (Join-Path $Ordner 'vorher.json') -Raw | ConvertFrom-Json
if ($v.Probleme.Count) { throw "vorher.json enthält Probleme: $($v.Probleme -join ' | ')" }
$schritte = [System.Collections.Generic.List[object]]::new()
function Schritt($name, $info) { $schritte.Add([ordered]@{ Schritt = $name; Info = $info }) }
$ref = { param($id) @{ '@odata.id' = "https://graph.microsoft.com/v1.0/directoryObjects/$id" } }

if ($v.Art -eq 'NeueGruppe') {
  if ($Rueckweg) { throw 'Eine neue Gruppe wird nicht per Skript entfernt. Löschen macht ein Mensch im Admin Center.' }
  $nick = ($v.Name.ToLower() -replace '[^a-z0-9]+','-').Trim('-')
  $g = New-MgGroup -WhatIf:$WhatIf -BodyParameter @{
    DisplayName = $v.Name; Description = (Get-Content (Join-Path $Ordner 'auftrag.json') -Raw | ConvertFrom-Json).NeueGruppe.Beschreibung
    MailEnabled = $false; MailNickname = $nick; SecurityEnabled = $true
    GroupTypes = @('DynamicMembership'); MembershipRule = $v.Regel; MembershipRuleProcessingState = 'On'
  }
  $gid = if ($WhatIf) { '<neue-id>' } else { $g.Id }
  Schritt 'Dynamische Gruppe anlegen' "$($v.Name): $($v.Regel)"
  foreach ($o in @($v.Besitzer)) { New-MgGroupOwnerByRef -GroupId $gid -BodyParameter (& $ref $o.Id) -WhatIf:$WhatIf; Schritt 'Besitzer' $o.Upn }
} else {
  $gid = $v.GruppeId
  $hin  = if ($Rueckweg) { 'MitgliederEntfernen' } else { 'MitgliederHinzufuegen' }
  $weg  = if ($Rueckweg) { 'MitgliederHinzufuegen' } else { 'MitgliederEntfernen' }
  $bhin = if ($Rueckweg) { 'BesitzerEntfernen' } else { 'BesitzerHinzufuegen' }
  $bweg = if ($Rueckweg) { 'BesitzerHinzufuegen' } else { 'BesitzerEntfernen' }
  foreach ($b in @($v.Plan.$hin))  { New-MgGroupMember -GroupId $gid -DirectoryObjectId $b.Id -WhatIf:$WhatIf; Schritt 'Mitglied hinzufügen' $b.Upn }
  foreach ($b in @($v.Plan.$bhin)) { New-MgGroupOwnerByRef -GroupId $gid -BodyParameter (& $ref $b.Id) -WhatIf:$WhatIf; Schritt 'Besitzer hinzufügen' $b.Upn }
  # Die beiden folgenden Befehle entfernen nur Verweise (Mitgliedschaft, Besitz), keine Objekte.
  foreach ($b in @($v.Plan.$weg))  { Remove-MgGroupMemberDirectoryObjectByRef -GroupId $gid -DirectoryObjectId $b.Id -WhatIf:$WhatIf; Schritt 'Mitglied entfernen' $b.Upn }
  foreach ($b in @($v.Plan.$bweg)) { Remove-MgGroupOwnerDirectoryObjectByRef -GroupId $gid -DirectoryObjectId $b.Id -WhatIf:$WhatIf; Schritt 'Besitzer entfernen' $b.Upn }
}
$ergebnis = [ordered]@{ Zeit = (Get-Date).ToString('s'); WhatIf = [bool]$WhatIf; Rueckweg = [bool]$Rueckweg; GruppeId = $gid; Schritte = $schritte }
if (-not $WhatIf) {
  $name = if ($Rueckweg) { 'ergebnis-rueckweg.json' } else { 'ergebnis.json' }
  $ergebnis | ConvertTo-Json -Depth 5 | Set-Content -Path (Join-Path $Ordner $name) -Encoding UTF8
}
$ergebnis | ConvertTo-Json -Depth 5
