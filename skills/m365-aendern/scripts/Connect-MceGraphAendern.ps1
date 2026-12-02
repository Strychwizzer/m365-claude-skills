<#
  Öffnet eine Schreibsitzung mit der App für Änderungen.
  Diesen Befehl führt ein Mensch in einem eigenen PowerShell-7-Fenster aus, nie Claude.
  Beispiel:  pwsh -NoProfile -File Connect-MceGraphAendern.ps1 -Scopes Group.ReadWrite.All
#>
param([Parameter(Mandatory)][string[]]$Scopes)
$ErrorActionPreference = 'Stop'
$cfg = Get-Content (Join-Path $PSScriptRoot '..\..\m365-verbinden\config.json') -Raw | ConvertFrom-Json
Import-Module Microsoft.Graph.Authentication
try { Set-MgGraphOption -DisableLoginByWAM $true } catch { }
Connect-MgGraph -ClientId $cfg.WriteClientId -TenantId $cfg.TenantId -Scopes $Scopes -ContextScope CurrentUser -NoWelcome
$ctx = Get-MgContext
Write-Host "Schreibsitzung offen: $($ctx.AppName) mit $($ctx.Scopes -join ', ')" -ForegroundColor Yellow
Write-Host "Zum Beenden: Disconnect-MgGraph (danach Leseanmeldung neu öffnen)." -ForegroundColor Yellow
