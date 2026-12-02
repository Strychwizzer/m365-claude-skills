<#
  Prüft die Graph-Verbindung und schreibt eine Zusammenfassung nach ausgaben/.
  Ändert nichts im Tenant.
#>
param([string]$Ausgabe = (Join-Path (Get-Location) 'ausgaben'))
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Connect-MceGraph.ps1')
Import-Module Microsoft.Graph.Identity.DirectoryManagement

$ctx  = Get-MgContext
$org  = Get-MgOrganization | Select-Object -First 1
$me   = Invoke-MgGraphRequest -Method GET -Uri 'v1.0/me?$select=displayName,userPrincipalName,id'
$roles = Invoke-MgGraphRequest -Method GET -Uri "v1.0/roleManagement/directory/roleAssignments?`$filter=principalId eq '$($me.id)'&`$expand=roleDefinition(`$select=displayName)"
$fehlend = $script:MceScopes | Where-Object { $ctx.Scopes -notcontains $_ }
$schreib = $ctx.Scopes | Where-Object { $_ -match 'ReadWrite|\.Write' }

$ergebnis = [ordered]@{
  Zeitpunkt          = (Get-Date -Format 's')
  Tenant             = $org.DisplayName
  TenantId           = $ctx.TenantId
  Konto              = $me.userPrincipalName
  Rollen             = @($roles.value | ForEach-Object { $_.roleDefinition.displayName })
  Anmeldeart         = "$($ctx.AuthType) / $($ctx.ContextScope)"
  ClientApp          = $ctx.AppName
  Berechtigungen     = @($ctx.Scopes | Sort-Object)
  FehlendeLeserechte = @($fehlend)
  Schreibrechte      = @($schreib)
}
New-Item -ItemType Directory -Force -Path $Ausgabe | Out-Null
$datei = Join-Path $Ausgabe ("verbindung-{0}.json" -f (Get-Date -Format 'yyyyMMdd-HHmm'))
$ergebnis | ConvertTo-Json -Depth 4 | Set-Content -Path $datei -Encoding UTF8
$ergebnis | ConvertTo-Json -Depth 4
Write-Output "Gespeichert: $datei"
