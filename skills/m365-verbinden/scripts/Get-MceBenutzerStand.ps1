<#
  Liest den Stand eines Benutzers mit der Lese-App und speichert ihn als JSON.
  Beispiel: pwsh -NoProfile -File Get-MceBenutzerStand.ps1 -Benutzer mce-test@contoso.de -Datei ausgaben\...\nachher.json
  Gibt keine Kennwörter oder Anmeldeinformationen aus.
#>
param(
  [Parameter(Mandatory)][string]$Benutzer,
  [Parameter(Mandatory)][string]$Datei
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Connect-MceGraph.ps1')
Import-Module Microsoft.Graph.Users, Microsoft.Graph.Identity.DirectoryManagement

$felder = 'id,displayName,userPrincipalName,accountEnabled,department,jobTitle,usageLocation,createdDateTime,assignedLicenses,signInSessionsValidFromDateTime'
$u = Get-MgUser -UserId $Benutzer -Property $felder -ErrorAction SilentlyContinue
if (-not $u) {
  [ordered]@{ Benutzer = $Benutzer; Vorhanden = $false; Zeit = (Get-Date).ToString('s') } |
    ConvertTo-Json | Set-Content -Path $Datei -Encoding UTF8
  "Benutzer $Benutzer nicht gefunden."; return
}
$skus = @{}; Get-MgSubscribedSku -All | ForEach-Object { $skus[$_.SkuId] = $_.SkuPartNumber }
$manager = Get-MgUserManager -UserId $u.Id -ErrorAction SilentlyContinue
$mitglied = Get-MgUserTransitiveMemberOf -UserId $u.Id -All
$gruppen = $mitglied | Where-Object { $_.AdditionalProperties.'@odata.type' -eq '#microsoft.graph.group' } | ForEach-Object {
  [ordered]@{ Id = $_.Id; Name = $_.AdditionalProperties.displayName
              Dynamisch = [bool]($_.AdditionalProperties.groupTypes -contains 'DynamicMembership') }
}
$rollen = $mitglied | Where-Object { $_.AdditionalProperties.'@odata.type' -eq '#microsoft.graph.directoryRole' } |
  ForEach-Object { $_.AdditionalProperties.displayName }

$stand = [ordered]@{
  Zeit            = (Get-Date).ToString('s')
  Vorhanden       = $true
  Id              = $u.Id
  Anzeigename     = $u.DisplayName
  Upn             = $u.UserPrincipalName
  AnmeldungAktiv  = $u.AccountEnabled
  Abteilung       = $u.Department
  Position        = $u.JobTitle
  Nutzungsort     = $u.UsageLocation
  Angelegt        = $u.CreatedDateTime
  SitzungenGueltigAb = $u.SignInSessionsValidFromDateTime
  Manager         = $manager.AdditionalProperties.userPrincipalName
  Lizenzen        = @($u.AssignedLicenses | ForEach-Object { [ordered]@{ SkuId = $_.SkuId; Name = $skus[$_.SkuId] } })
  Gruppen         = @($gruppen)
  Adminrollen     = @($rollen)
}
$stand | ConvertTo-Json -Depth 5 | Set-Content -Path $Datei -Encoding UTF8
$stand | ConvertTo-Json -Depth 5
