<#
  Prüft einen Gast-Auftrag mit der Lese-App und schreibt vorher.json.
  Auftrag zum Sperren: Liste von Mail-Adressen oder IDs (beispiele\auftrag-sperren.json).
  Auftrag zum Einladen: eine Mail-Adresse (beispiele\auftrag-einladen.json).
  Beispiel: pwsh -NoProfile -File Get-MceGaesteIstStand.ps1 -Ordner ausgaben\aenderungen\<ordner>
#>
param([Parameter(Mandatory)][string]$Ordner)
$ErrorActionPreference = 'Stop'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..\..\..')
. (Join-Path $root '.claude\skills\m365-verbinden\scripts\Connect-MceGraph.ps1')
. (Join-Path $root '.claude\skills\m365-verbinden\scripts\MceGraphHilfe.ps1')
$a = Get-Content (Join-Path $Ordner 'auftrag.json') -Raw | ConvertFrom-Json
$probleme = [System.Collections.Generic.List[string]]::new(); $hinweise = [System.Collections.Generic.List[string]]::new()
$felder = 'id,displayName,mail,userPrincipalName,userType,accountEnabled,externalUserState,signInActivity'

function Finde-Gast($wert) {
  $w = $wert.Replace("'", "''")
  $f = if ($wert -match '^[0-9a-f-]{36}$') { "id eq '$w'" } else { "mail eq '$w' or otherMails/any(x:x eq '$w')" }
  @(Get-MceAlle -Uri "v1.0/users?`$filter=$f&`$select=$felder&`$count=true" -Eventual)
}

if ($a.Gaeste) {
  $liste = foreach ($wert in @($a.Gaeste)) {
    $t = Finde-Gast $wert
    if ($t.Count -ne 1) { $probleme.Add("'$wert' gibt es $($t.Count)-mal."); continue }
    $g = $t[0]
    if ($g.userType -ne 'Guest') { $probleme.Add("$($g.displayName) ist kein Gast, sondern $($g.userType). Mitglieder laufen über m365-offboarding."); continue }
    if (-not $g.accountEnabled) { $hinweise.Add("$($g.displayName) ist schon gesperrt und wird übersprungen."); continue }
    $rollen = @(Get-MceAlle -Uri "v1.0/roleManagement/directory/roleAssignments?`$filter=principalId eq '$($g.id)'")
    if ($rollen.Count) { $probleme.Add("$($g.displayName) hat eine Adminrolle. Solche Konten bearbeitet ein Mensch."); continue }
    [ordered]@{ Id = $g.id; Anzeigename = $g.displayName; Mail = $g.mail; Status = $g.externalUserState
                LetzteAnmeldung = $g.signInActivity.lastSuccessfulSignInDateTime; AnmeldungAktiv = $g.accountEnabled }
  }
  $stand = [ordered]@{ Art = 'Sperren'; Grund = $a.Grund; Gaeste = @($liste) }
} else {
  $t = Finde-Gast $a.Mail
  if ($t.Count) { $probleme.Add("Zu $($a.Mail) gibt es schon ein Konto: $($t[0].displayName) ($($t[0].userType)).") }
  $gruppen = foreach ($n in @($a.Gruppen)) {
    $g = @(Get-MceAlle -Uri "v1.0/groups?`$filter=displayName eq '$($n.Replace("'","''"))'&`$select=id,displayName,groupTypes,isAssignableToRole")
    if ($g.Count -ne 1) { $probleme.Add("Gruppe '$n' gibt es $($g.Count)-mal."); continue }
    if ($g[0].groupTypes -contains 'DynamicMembership' -or $g[0].isAssignableToRole) { $probleme.Add("Gruppe '$n' ist dynamisch oder trägt Adminrollen."); continue }
    [ordered]@{ Id = $g[0].id; Name = $g[0].displayName }
  }
  # Einstellungen für externe Zusammenarbeit lesen (wer darf einladen, gesperrte Domains)
  $auth = Invoke-MgGraphRequest -Method GET -Uri 'https://graph.microsoft.com/v1.0/policies/authorizationPolicy' -OutputType PSObject
  $hinweise.Add("Einladungen erlaubt für: $($auth.allowInvitesFrom). Gäste sehen: $($auth.guestUserRoleId).")
  if (-not $a.EinladungSenden) { $hinweise.Add('Es geht keine Einladungsmail raus. Den Einlösungslink gibt das Skript nicht aus, ihr findet ihn im Entra Admin Center.') }
  $stand = [ordered]@{ Art = 'Einladen'; Mail = $a.Mail; Anzeigename = $a.Anzeigename; EinladungSenden = [bool]$a.EinladungSenden; Gruppen = @($gruppen) }
}
$stand.Zeit = (Get-Date).ToString('s'); $stand.Probleme = @($probleme); $stand.Hinweise = @($hinweise)
$stand | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $Ordner 'vorher.json') -Encoding UTF8
$stand | ConvertTo-Json -Depth 5
if ($probleme.Count) { Write-Warning "Auftrag gestoppt: $($probleme -join ' | ')" }
