<#
  Verbindet sich mit Microsoft Graph, nur mit Leserechten.
  - Nutzt die eigene App-Registrierung aus ../config.json (nur delegierte Leserechte).
  - ContextScope CurrentUser: Die Anmeldung bleibt im Token-Cache des Benutzers.
    Spätere Skripte laufen in eigenen Prozessen und melden sich still über diesen Cache an.
  - Die erste Anmeldung muss in einem sichtbaren PowerShell-Fenster passieren,
    weil die Microsoft-Anmeldung ein Fenster braucht.
#>
$ErrorActionPreference = 'Stop'
$script:MceScopes = @(
  'User.Read.All'
  'Group.Read.All'
  'Directory.Read.All'
  'RoleManagement.Read.Directory'
  'Policy.Read.All'
  'AuditLog.Read.All'
  'Reports.Read.All'
  'Organization.Read.All'
  'UserAuthenticationMethod.Read.All'
)
$cfg = Get-Content (Join-Path $PSScriptRoot '..\config.json') -Raw | ConvertFrom-Json
Import-Module Microsoft.Graph.Authentication
try { Set-MgGraphOption -DisableLoginByWAM $true } catch { }
Connect-MgGraph -ClientId $cfg.ClientId -TenantId $cfg.TenantId -Scopes $script:MceScopes -ContextScope CurrentUser -NoWelcome
