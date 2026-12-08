<#
  Prüft einen Offboarding-Auftrag mit der Lese-App und sichert den Stand des Benutzers als vorher.json.
  Mit vorher.json lässt sich das Offboarding später zurückdrehen.
  Beispiel: pwsh -NoProfile -File Get-MceOffboardingIstStand.ps1 -Ordner ausgaben\aenderungen\<ordner>
#>
param([Parameter(Mandatory)][string]$Ordner)
$ErrorActionPreference = 'Stop'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..\..\..')
. (Join-Path $root '.claude\skills\m365-verbinden\scripts\Connect-MceGraph.ps1')
Import-Module Microsoft.Graph.Users, Microsoft.Graph.Groups, Microsoft.Graph.Identity.DirectoryManagement

$a = Get-Content (Join-Path $Ordner 'auftrag.json') -Raw | ConvertFrom-Json
$probleme = [System.Collections.Generic.List[string]]::new()
$hinweise = [System.Collections.Generic.List[string]]::new()

$u = Get-MgUser -UserId $a.Benutzer -Property id,displayName,userPrincipalName,accountEnabled,assignedLicenses,licenseAssignmentStates,userType -ErrorAction SilentlyContinue
if (-not $u) { throw "Benutzer $($a.Benutzer) nicht gefunden." }

# Schutz 1: nie das eigene Konto
$ich = (Get-MgContext).Account
if ($u.UserPrincipalName -eq $ich) { $probleme.Add('Das ist das angemeldete Admin-Konto. Ein Offboarding würde euch aussperren.') }

# Schutz 2: keine Konten mit Adminrollen
$mitglied = Get-MgUserTransitiveMemberOf -UserId $u.Id -All
$rollen = @($mitglied | Where-Object { $_.AdditionalProperties.'@odata.type' -eq '#microsoft.graph.directoryRole' } | ForEach-Object { $_.AdditionalProperties.displayName })
if ($rollen) { $probleme.Add("Der Benutzer hat Adminrollen ($($rollen -join ', ')). Konten mit Adminrollen bearbeitet ein Mensch.") }
# Schutz 3: berechtigte Rollen aus Privileged Identity Management (seit Teil 5)
try {
  $pim = Invoke-MgGraphRequest -Method GET -OutputType PSObject -Uri "https://graph.microsoft.com/v1.0/roleManagement/directory/roleEligibilitySchedules?`$filter=principalId eq '$($u.Id)'"
  if (@($pim.value).Count) { $probleme.Add("Der Benutzer ist für $(@($pim.value).Count) Adminrolle(n) über PIM berechtigt. Solche Konten bearbeitet ein Mensch.") }
} catch { $hinweise.Add('Berechtigte Rollen (PIM) konnten nicht gelesen werden. Bitte im Entra Admin Center prüfen.') }

# Gruppen: nur direkte, statische Mitgliedschaften lassen sich entfernen
$direkt = Get-MgUserMemberOf -UserId $u.Id -All | Where-Object { $_.AdditionalProperties.'@odata.type' -eq '#microsoft.graph.group' }
$gruppen = foreach ($g in $direkt) {
  $p = $g.AdditionalProperties
  $art = if ($p.groupTypes -contains 'DynamicMembership') { 'dynamisch' }
         elseif ($p.mailEnabled -and -not ($p.groupTypes -contains 'Unified')) { 'Exchange' }
         elseif ($p.onPremisesSyncEnabled) { 'synchronisiert' } else { 'entfernbar' }
  if ($art -ne 'entfernbar') { $hinweise.Add("Gruppe '$($p.displayName)': $art, bleibt unverändert.") }
  [ordered]@{ Id = $g.Id; Name = $p.displayName; Art = $art }
}

# Lizenzen: nur direkt zugewiesene lassen sich entziehen, gruppenbasierte kommen über die Gruppe
$skus = @{}; Get-MgSubscribedSku -All | ForEach-Object { $skus[$_.SkuId] = $_.SkuPartNumber }
$lizenzen = foreach ($s in $u.LicenseAssignmentStates) {
  [ordered]@{ SkuId = $s.SkuId; Name = $skus[$s.SkuId]; Direkt = (-not $s.AssignedByGroup); UeberGruppe = $s.AssignedByGroup }
}
if ($lizenzen | Where-Object { -not $_.Direkt }) { $hinweise.Add('Mindestens eine Lizenz kommt über eine Gruppe. Sie fällt weg, sobald der Benutzer aus der Gruppe entfernt ist.') }
$hinweise.Add('Postfach (in freigegebenes Postfach umwandeln, Weiterleitung) gehört zu Exchange Online und kommt in Teil 9. Hier nur als Aufgabe im Plan.')

$stand = [ordered]@{
  Zeit = (Get-Date).ToString('s'); Id = $u.Id; Upn = $u.UserPrincipalName; Anzeigename = $u.DisplayName
  AnmeldungAktiv = $u.AccountEnabled; Adminrollen = $rollen; Gruppen = @($gruppen); Lizenzen = @($lizenzen)
  Probleme = @($probleme); Hinweise = @($hinweise)
}
$stand | ConvertTo-Json -Depth 5 | Set-Content -Path (Join-Path $Ordner 'vorher.json') -Encoding UTF8
$stand | ConvertTo-Json -Depth 5
if ($probleme.Count) { Write-Warning "Offboarding gestoppt: $($probleme -join ' | ')" }
