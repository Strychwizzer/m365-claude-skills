<#
  Prüft einen Gruppenauftrag mit der Lese-App und schreibt vorher.json.
  Zwei Arten von Auftrag (siehe ..\beispiele):
   - Mitglieder oder Besitzer einer bestehenden Gruppe ändern
   - neue dynamische Sicherheitsgruppe mit Regel anlegen
  Beispiel: pwsh -NoProfile -File Get-MceGruppenIstStand.ps1 -Ordner ausgaben\aenderungen\<ordner>
#>
param([Parameter(Mandatory)][string]$Ordner)
$ErrorActionPreference = 'Stop'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..\..\..')
. (Join-Path $root '.claude\skills\m365-verbinden\scripts\Connect-MceGraph.ps1')
Import-Module Microsoft.Graph.Users, Microsoft.Graph.Groups, Microsoft.Graph.Identity.DirectoryManagement

$a = Get-Content (Join-Path $Ordner 'auftrag.json') -Raw | ConvertFrom-Json
$probleme = [System.Collections.Generic.List[string]]::new()
$hinweise = [System.Collections.Generic.List[string]]::new()
function Benutzer($upn) {
  $b = Get-MgUser -UserId $upn -Property id,userPrincipalName -ErrorAction SilentlyContinue
  if (-not $b) { $probleme.Add("Benutzer $upn nicht gefunden.") }
  $b
}

if ($a.NeueGruppe) {
  $n = $a.NeueGruppe
  if (@(Get-MgGroup -Filter "displayName eq '$($n.Name)'").Count) { $probleme.Add("Eine Gruppe '$($n.Name)' gibt es schon.") }
  # Dynamische Gruppen brauchen Microsoft Entra ID P1 (Serviceplan AAD_PREMIUM)
  $p1 = Get-MgSubscribedSku -All | Where-Object { $_.ServicePlans.ServicePlanName -contains 'AAD_PREMIUM' -and $_.CapabilityStatus -eq 'Enabled' }
  if (-not $p1) { $probleme.Add('Keine Lizenz mit Microsoft Entra ID P1 gefunden. Dynamische Gruppen brauchen P1.') }
  if ($n.Regel -notmatch '^\(?\s*(user|device)\.') { $probleme.Add("Die Regel '$($n.Regel)' beginnt nicht mit user. oder device.") }
  $besitzer = foreach ($o in @($n.Besitzer)) { Benutzer $o | ForEach-Object { [ordered]@{ Upn = $_.UserPrincipalName; Id = $_.Id } } }
  $hinweise.Add('Neue Mitglieder kommen über die Regel. Die erste Auswertung dauert je nach Tenant einige Minuten.')
  $stand = [ordered]@{ Art = 'NeueGruppe'; Name = $n.Name; Regel = $n.Regel; Besitzer = @($besitzer) }
} else {
  $treffer = @(Get-MgGroup -Filter "displayName eq '$($a.Gruppe)'" -Property id,displayName,groupTypes,isAssignableToRole,onPremisesSyncEnabled,mailEnabled,securityEnabled)
  if ($treffer.Count -ne 1) { throw "Gruppe '$($a.Gruppe)' gibt es $($treffer.Count)-mal." }
  $g = $treffer[0]
  if ($g.IsAssignableToRole) { $probleme.Add('Die Gruppe kann Adminrollen tragen. Solche Gruppen pflegt ein Mensch.') }
  if ($g.OnPremisesSyncEnabled) { $probleme.Add('Die Gruppe kommt aus dem lokalen Active Directory und wird dort gepflegt.') }
  $dyn = $g.GroupTypes -contains 'DynamicMembership'
  if ($dyn -and ($a.MitgliederHinzufuegen.Count -or $a.MitgliederEntfernen.Count)) { $probleme.Add('Dynamische Gruppe: Mitglieder kommen über die Regel, nicht von Hand.') }
  if ($g.MailEnabled -and -not ($g.GroupTypes -contains 'Unified')) { $probleme.Add('E-Mail-aktivierte Sicherheitsgruppe oder Verteilerliste: wird in Exchange Online gepflegt (Teil 9).') }

  $mitglieder = @(Get-MgGroupMember -GroupId $g.Id -All | ForEach-Object { $_.AdditionalProperties.userPrincipalName })
  $besitzerJetzt = @(Get-MgGroupOwner -GroupId $g.Id -All | ForEach-Object { $_.AdditionalProperties.userPrincipalName })
  $plan = [ordered]@{}
  foreach ($k in 'MitgliederHinzufuegen','MitgliederEntfernen','BesitzerHinzufuegen','BesitzerEntfernen') {
    $plan[$k] = @(foreach ($upn in @($a.$k)) {
      $b = Benutzer $upn; if (-not $b) { continue }
      $ist = if ($k -like 'Mitglieder*') { $mitglieder -contains $b.UserPrincipalName } else { $besitzerJetzt -contains $b.UserPrincipalName }
      if ($k -like '*Hinzufuegen' -and $ist) { $hinweise.Add("$upn ist schon $(if($k -like 'Mitglieder*'){'Mitglied'}else{'Besitzer'}), wird übersprungen."); continue }
      if ($k -like '*Entfernen' -and -not $ist) { $hinweise.Add("$upn ist nicht $(if($k -like 'Mitglieder*'){'Mitglied'}else{'Besitzer'}), wird übersprungen."); continue }
      [ordered]@{ Upn = $b.UserPrincipalName; Id = $b.Id }
    })
  }
  if ($plan.BesitzerEntfernen.Count -and ($besitzerJetzt.Count - $plan.BesitzerEntfernen.Count) -lt 1) { $probleme.Add('Die Gruppe hätte danach keinen Besitzer mehr.') }
  $stand = [ordered]@{ Art = 'Mitglieder'; Gruppe = $g.DisplayName; GruppeId = $g.Id; Dynamisch = $dyn
                       MitgliederJetzt = $mitglieder; BesitzerJetzt = $besitzerJetzt; Plan = $plan }
}
$stand.Zeit = (Get-Date).ToString('s'); $stand.Probleme = @($probleme); $stand.Hinweise = @($hinweise)
$stand | ConvertTo-Json -Depth 6 | Set-Content -Path (Join-Path $Ordner 'vorher.json') -Encoding UTF8
$stand | ConvertTo-Json -Depth 6
if ($probleme.Count) { Write-Warning "Auftrag gestoppt: $($probleme -join ' | ')" }
