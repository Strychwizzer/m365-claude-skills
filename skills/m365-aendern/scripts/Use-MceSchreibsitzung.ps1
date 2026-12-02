<#
  Wird am Anfang jedes Änderungsskripts per Dot-Sourcing geladen.
  Meldet sich still über den Token-Cache mit der App für Änderungen an.
  Bricht ab, wenn keine Schreibsitzung offen ist oder ein benötigtes Recht fehlt.
#>
param([Parameter(Mandatory)][string[]]$Scopes)
$ErrorActionPreference = 'Stop'
$cfg = Get-Content (Join-Path $PSScriptRoot '..\..\m365-verbinden\config.json') -Raw | ConvertFrom-Json
Import-Module Microsoft.Graph.Authentication
try { Set-MgGraphOption -DisableLoginByWAM $true } catch { }
try {
  Connect-MgGraph -ClientId $cfg.WriteClientId -TenantId $cfg.TenantId -Scopes $Scopes -ContextScope CurrentUser -NoWelcome
} catch {
  throw "Keine Schreibsitzung offen. Bitte den Menschen, Connect-MceGraphAendern.ps1 -Scopes $($Scopes -join ',') in einem eigenen Fenster auszuführen. ($($_.Exception.Message))"
}
$ctx = Get-MgContext
if ($ctx.ClientId -ne $cfg.WriteClientId) { throw "Falsche App in der Sitzung: $($ctx.AppName)" }
$fehlt = $Scopes | Where-Object { $ctx.Scopes -notcontains $_ }
if ($fehlt) { throw "Der Schreibsitzung fehlen Rechte: $($fehlt -join ', ')" }
