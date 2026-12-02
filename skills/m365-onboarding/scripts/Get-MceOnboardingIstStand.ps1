<#
  Prüft einen Onboarding-Auftrag mit der Lese-App, bevor etwas angelegt wird.
  Schreibt vorher.json in den Änderungsordner und gibt eine Zusammenfassung aus.
  Beispiel: pwsh -NoProfile -File Get-MceOnboardingIstStand.ps1 -Ordner ausgaben\aenderungen\<ordner>
  Erwartet auftrag.json im Änderungsordner (Vorlage: ..\beispiele\auftrag.json).
#>
param([Parameter(Mandatory)][string]$Ordner)
$ErrorActionPreference = 'Stop'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..\..\..')
. (Join-Path $root '.claude\skills\m365-verbinden\scripts\Connect-MceGraph.ps1')
Import-Module Microsoft.Graph.Users, Microsoft.Graph.Groups, Microsoft.Graph.Identity.DirectoryManagement, Microsoft.Graph.Identity.SignIns

$a = Get-Content (Join-Path $Ordner 'auftrag.json') -Raw | ConvertFrom-Json
$probleme = [System.Collections.Generic.List[string]]::new()
$hinweise = [System.Collections.Generic.List[string]]::new()

# Domain: angegeben oder Standarddomain
$domains = Get-MgDomain -All
$domain = if ($a.Domain) { $domains | Where-Object { $_.Id -eq $a.Domain -and $_.IsVerified } } else { $domains | Where-Object IsDefault }
if (-not $domain) { $probleme.Add("Domain '$($a.Domain)' ist nicht verifiziert.") }
$upn = "{0}@{1}" -f $a.Benutzername, $domain.Id

# Benutzername frei?
$vorhanden = Get-MgUser -Filter "userPrincipalName eq '$upn' or mailNickname eq '$($a.Benutzername)'" -ConsistencyLevel eventual -CountVariable n
if ($vorhanden) { $probleme.Add("Es gibt schon ein Konto mit $upn oder dem Alias $($a.Benutzername).") }

# Manager
$manager = $null
if ($a.Manager) {
  $manager = Get-MgUser -UserId $a.Manager -ErrorAction SilentlyContinue
  if (-not $manager) { $probleme.Add("Manager $($a.Manager) nicht gefunden.") }
}

# Gruppen: vorhanden, nicht dynamisch, nicht rollenzuweisbar
$gruppen = foreach ($g in @($a.Gruppen)) {
  $treffer = @(Get-MgGroup -Filter "displayName eq '$g'" -Property id,displayName,groupTypes,isAssignableToRole,securityEnabled,mailEnabled)
  if ($treffer.Count -ne 1) { $probleme.Add("Gruppe '$g' gibt es $($treffer.Count)-mal."); continue }
  $t = $treffer[0]
  if ($t.GroupTypes -contains 'DynamicMembership') { $probleme.Add("Gruppe '$g' ist dynamisch. Mitglieder kommen dort über die Regel.") }
  if ($t.IsAssignableToRole) { $probleme.Add("Gruppe '$g' kann Adminrollen tragen. Solche Gruppen pflegt ein Mensch.") }
  [ordered]@{ Name = $t.DisplayName; Id = $t.Id }
}

# Lizenz: vorhanden und frei?
$lizenz = $null
if ($a.Lizenz) {
  $sku = Get-MgSubscribedSku -All | Where-Object SkuPartNumber -eq $a.Lizenz
  if (-not $sku) { $probleme.Add("Lizenz $($a.Lizenz) gibt es im Tenant nicht.") }
  else {
    $frei = $sku.PrepaidUnits.Enabled - $sku.ConsumedUnits
    if ($frei -lt 1) { $probleme.Add("Von $($a.Lizenz) ist keine Lizenz frei ($($sku.ConsumedUnits)/$($sku.PrepaidUnits.Enabled)).") }
    $lizenz = [ordered]@{ Name = $sku.SkuPartNumber; SkuId = $sku.SkuId; Frei = $frei }
  }
  if (-not $a.Nutzungsort) { $probleme.Add('Für eine Lizenz braucht der Benutzer einen Nutzungsort (z. B. DE).') }
} else { $hinweise.Add('Keine Lizenz im Auftrag. Der Benutzer bekommt keine.') }

# Temporary Access Pass: Richtlinie aktiv?
$tap = $null
if ($a.TemporaryAccessPass) {
  $cfg = Get-MgPolicyAuthenticationMethodPolicyAuthenticationMethodConfiguration -AuthenticationMethodConfigurationId TemporaryAccessPass
  $tap = [ordered]@{ RichtlinieAktiv = ($cfg.State -eq 'enabled') }
  if (-not $tap.RichtlinieAktiv) { $hinweise.Add('Temporary Access Pass ist in der Richtlinie für Authentifizierungsmethoden aus. Der Schritt entfällt, die Richtlinie ändert Claude nicht.') }
}

$stand = [ordered]@{
  Zeit = (Get-Date).ToString('s'); Upn = $upn; BenutzerVorhanden = [bool]$vorhanden
  Manager = $manager.UserPrincipalName; Gruppen = @($gruppen); Lizenz = $lizenz; Tap = $tap
  Probleme = @($probleme); Hinweise = @($hinweise)
}
$stand | ConvertTo-Json -Depth 5 | Set-Content -Path (Join-Path $Ordner 'vorher.json') -Encoding UTF8
$stand | ConvertTo-Json -Depth 5
if ($probleme.Count) { Write-Warning "Der Auftrag hat $($probleme.Count) Problem(e). Nicht ausführen, erst klären." }
