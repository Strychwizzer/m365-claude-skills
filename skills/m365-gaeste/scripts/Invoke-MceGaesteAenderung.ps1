<#
  Führt einen geprüften Gast-Auftrag aus (vorher.json aus Get-MceGaesteIstStand.ps1).
  Sperren: Anmeldung sperren und Sitzungen widerrufen. -Rueckweg entsperrt wieder.
  Einladen: Gast einladen (New-MgInvitation) und in statische Gruppen aufnehmen.
  Löschen macht ein Mensch. Immer zuerst mit -WhatIf.
  Rechte: User.ReadWrite.All, User.Invite.All, Group.ReadWrite.All
#>
param([Parameter(Mandatory)][string]$Ordner, [switch]$WhatIf, [switch]$Rueckweg)
$ErrorActionPreference = 'Stop'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..\..\..')
$v = Get-Content (Join-Path $Ordner 'vorher.json') -Raw | ConvertFrom-Json
if ($v.Probleme.Count) { throw "vorher.json enthält Probleme: $($v.Probleme -join ' | ')" }
$rechte = if ($v.Art -eq 'Einladen') { 'User.Invite.All','Group.ReadWrite.All' } else { @('User.ReadWrite.All') }
. (Join-Path $root '.claude\skills\m365-aendern\scripts\Use-MceSchreibsitzung.ps1') -Scopes $rechte
Import-Module Microsoft.Graph.Users, Microsoft.Graph.Users.Actions, Microsoft.Graph.Groups, Microsoft.Graph.Identity.SignIns
$schritte = [System.Collections.Generic.List[object]]::new()
function Schritt($n, $i) { $schritte.Add([ordered]@{ Schritt = $n; Info = $i }) }

if ($v.Art -eq 'Sperren') {
  foreach ($g in @($v.Gaeste)) {
    if ($Rueckweg) { Update-MgUser -UserId $g.Id -AccountEnabled:$true -WhatIf:$WhatIf; Schritt 'Entsperren' $g.Anzeigename }
    else {
      Update-MgUser -UserId $g.Id -AccountEnabled:$false -WhatIf:$WhatIf
      Revoke-MgUserSignInSession -UserId $g.Id -WhatIf:$WhatIf | Out-Null
      Schritt 'Sperren und Sitzungen widerrufen' $g.Anzeigename
    }
  }
} else {
  if ($Rueckweg) { throw 'Ein eingeladener Gast wird nicht per Skript entfernt. Sperren geht mit einem Sperr-Auftrag, Löschen macht ein Mensch.' }
  $inv = New-MgInvitation -WhatIf:$WhatIf -BodyParameter @{
    InvitedUserEmailAddress = $v.Mail; InvitedUserDisplayName = $v.Anzeigename
    InviteRedirectUrl = 'https://myapplications.microsoft.com'; SendInvitationMessage = [bool]$v.EinladungSenden
  }
  $gid = if ($WhatIf) { '<neue-id>' } else { $inv.InvitedUser.Id }
  Schritt 'Einladen' "$($v.Mail), Mail: $([bool]$v.EinladungSenden)"
  foreach ($gr in @($v.Gruppen)) {
    if (-not $WhatIf) { Start-Sleep -Seconds 5 }
    New-MgGroupMember -GroupId $gr.Id -DirectoryObjectId $gid -WhatIf:$WhatIf; Schritt 'Gruppe' $gr.Name
  }
}
$e = [ordered]@{ Zeit = (Get-Date).ToString('s'); WhatIf = [bool]$WhatIf; Rueckweg = [bool]$Rueckweg; Art = $v.Art; Schritte = $schritte }
if ($v.Art -eq 'Einladen' -and -not $WhatIf) { $e.GastId = $gid }
if (-not $WhatIf) { $e | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $Ordner ($(if($Rueckweg){'ergebnis-rueckweg.json'}else{'ergebnis.json'}))) -Encoding UTF8 }
$e | ConvertTo-Json -Depth 5
