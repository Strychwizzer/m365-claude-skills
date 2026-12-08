<#
  Bericht über Adminrollen (nur lesen): aktive und berechtigte (PIM) Zuweisungen, MFA-Methoden der Admins,
  letzte Anmeldung, Synchronisierung aus dem lokalen AD, Gäste mit Rollen, Zahl der Global Administrators.
  Schreibt adminrollen.csv und adminrollen-bericht.json in den Ordner.
  Beispiel: pwsh -NoProfile -File Get-MceAdminrollenBericht.ps1 -Ordner ausgaben\adminrollen-20261208
#>
param([Parameter(Mandatory)][string]$Ordner, [int]$InaktivTage = 30)
$ErrorActionPreference = 'Stop'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..\..\..')
. (Join-Path $root '.claude\skills\m365-verbinden\scripts\Connect-MceGraph.ps1')
. (Join-Path $root '.claude\skills\m365-verbinden\scripts\MceGraphHilfe.ps1')
New-Item -ItemType Directory -Force -Path $Ordner | Out-Null

$rollen = @{}; (Get-MceAlle -Uri 'v1.0/roleManagement/directory/roleDefinitions?$select=id,displayName,isBuiltIn') | ForEach-Object { $rollen[$_.id] = $_.displayName }
$aktiv = @(Get-MceAlle -Uri 'v1.0/roleManagement/directory/roleAssignments?$expand=principal')
$berechtigt = @()
$pimHinweis = $null
try { $berechtigt = @(Get-MceAlle -Uri 'v1.0/roleManagement/directory/roleEligibilitySchedules?$expand=principal') }
catch { $pimHinweis = "Berechtigte Rollen (PIM) nicht lesbar: $($_.Exception.Message)" }

$zuweisungen = @(
  foreach ($z in $aktiv) { [pscustomobject]@{ Art = 'aktiv'; Rolle = $rollen[$z.roleDefinitionId]; Bereich = $z.directoryScopeId; P = $z.principal } }
  foreach ($z in $berechtigt) { [pscustomobject]@{ Art = 'berechtigt (PIM)'; Rolle = $rollen[$z.roleDefinitionId]; Bereich = $z.directoryScopeId; P = $z.principal } }
)
$userIds = $zuweisungen | Where-Object { $_.P.'@odata.type' -eq '#microsoft.graph.user' } | ForEach-Object { $_.P.id } | Select-Object -Unique
$info = @{}
foreach ($id in $userIds) {
  $u = Invoke-MgGraphRequest -Method GET -OutputType PSObject -Uri "https://graph.microsoft.com/v1.0/users/$id`?`$select=id,displayName,userPrincipalName,userType,accountEnabled,onPremisesSyncEnabled,signInActivity"
  $reg = $null
  try { $reg = Invoke-MgGraphRequest -Method GET -OutputType PSObject -Uri "https://graph.microsoft.com/v1.0/reports/authenticationMethods/userRegistrationDetails/$id" } catch { }
  $info[$id] = [pscustomobject]@{ U = $u; Reg = $reg }
}
$phishfest = 'fido2','passKeyDeviceBound','passKeyDeviceBoundAuthenticator','passKeyDeviceBoundWindowsHello','windowsHelloForBusiness','x509Certificate'
$zeilen = foreach ($z in $zuweisungen) {
  $typ = ($z.P.'@odata.type' -replace '#microsoft.graph.','')
  $befund = @(); $name = $z.P.displayName; $upn = $z.P.userPrincipalName; $mfa = $null; $methoden = $null; $tage = $null
  if ($typ -eq 'user') {
    $i = $info[$z.P.id]; $upn = $i.U.userPrincipalName
    $tage = Get-MceTageSeit ($i.U.signInActivity.lastSuccessfulSignInDateTime)
    if ($i.U.userType -eq 'Guest') { $befund += 'Gast mit Adminrolle' }
    if (-not $i.U.accountEnabled) { $befund += 'Konto gesperrt' }
    if ($i.U.onPremisesSyncEnabled) { $befund += 'aus lokalem AD synchronisiert' }
    if ($null -eq $tage) { $befund += 'nie angemeldet' } elseif ($tage -ge $InaktivTage) { $befund += "seit $tage Tagen keine Anmeldung" }
    if ($i.Reg) {
      $mfa = [bool]$i.Reg.isMfaRegistered; $methoden = ($i.Reg.methodsRegistered -join ', ')
      if (-not $mfa) { $befund += 'keine MFA registriert' }
      elseif (-not ($i.Reg.methodsRegistered | Where-Object { $phishfest -contains $_ })) { $befund += 'keine phishing-resistente Methode' }
    }
  } elseif ($typ -eq 'group') { $befund += 'Rolle über Gruppe, Mitglieder separat prüfen' }
  [pscustomobject]@{ Rolle = $z.Rolle; Art = $z.Art; Typ = $typ; Name = $name; Upn = $upn; Bereich = $z.Bereich
                     MfaRegistriert = $mfa; Methoden = $methoden; TageSeitAnmeldung = $tage; Befund = ($befund -join '; ') }
}
$zeilen | Sort-Object Rolle, Art, Name | Export-Csv (Join-Path $Ordner 'adminrollen.csv') -NoTypeInformation -Encoding UTF8 -Delimiter ';'
$ga = @($zeilen | Where-Object { $_.Rolle -eq 'Global Administrator' })
$gaAktiv = @($ga | Where-Object Art -eq 'aktiv')
$hinweise = @()
if ($gaAktiv.Count -ge 5) { $hinweise += "$($gaAktiv.Count) aktive Global Administrators. Microsoft empfiehlt weniger als fünf." }
if ($gaAktiv.Count -lt 2) { $hinweise += 'Weniger als zwei aktive Global Administrators. Microsoft empfiehlt zwei Notfallkonten (nur Cloud) mit dauerhafter Rolle Global Administrator.' }
$priv = @($zeilen | Where-Object { $_.Art -eq 'aktiv' -and $_.Rolle -in 'Global Administrator','Privileged Role Administrator','Privileged Authentication Administrator','Security Administrator','Conditional Access Administrator','Exchange Administrator','SharePoint Administrator','User Administrator','Application Administrator','Cloud Application Administrator' })
if ($priv.Count -ge 10) { $hinweise += "$($priv.Count) aktive Zuweisungen privilegierter Rollen. Microsoft empfiehlt weniger als zehn." }
if ($pimHinweis) { $hinweise += $pimHinweis }
$bericht = [ordered]@{
  Zeit = (Get-Date).ToString('s'); Zuweisungen = @($zeilen).Count
  Aktiv = @($zeilen | Where-Object Art -eq 'aktiv').Count; BerechtigtPim = @($zeilen | Where-Object Art -ne 'aktiv').Count
  Personen = @($userIds).Count; GlobalAdminsAktiv = $gaAktiv.Count; GlobalAdminsBerechtigt = @($ga | Where-Object Art -ne 'aktiv').Count
  ProRolle = @($zeilen | Group-Object Rolle | Sort-Object Count -Descending | ForEach-Object { [ordered]@{ Rolle = $_.Name; Anzahl = $_.Count } })
  Hinweise = $hinweise
  Befunde = @($zeilen | Where-Object Befund | Select-Object Rolle, Art, Name, Upn, Befund)
}
$bericht | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $Ordner 'adminrollen-bericht.json') -Encoding UTF8
[pscustomobject]$bericht | Select-Object Zeit, Zuweisungen, Aktiv, BerechtigtPim, Personen, GlobalAdminsAktiv, GlobalAdminsBerechtigt, Hinweise | ConvertTo-Json
"Befunde:"
$bericht.Befunde | Format-Table Rolle, Art, Name, Befund -AutoSize | Out-String -Width 220
