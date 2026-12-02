#Requires -Version 7.0
<#
  MakeCloudEasy - Microsoft 365 verwalten mit Claude
  Installiert fuer den aktuellen Benutzer (keine Adminrechte noetig):
   - Microsoft Graph PowerShell (nur die Module, die die Serie braucht)
   - Claude Code (nativer Installer von Anthropic)
  Protokoll: ..\logs\install-<Datum>.txt
#>
$log = Join-Path $PSScriptRoot ("..\logs\install-{0}.txt" -f (Get-Date -Format 'yyyyMMdd-HHmm'))
Start-Transcript -Path $log | Out-Null

$graphModule = @(
  'Microsoft.Graph.Authentication'
  'Microsoft.Graph.Users'
  'Microsoft.Graph.Users.Actions'
  'Microsoft.Graph.Groups'
  'Microsoft.Graph.Identity.DirectoryManagement'
  'Microsoft.Graph.Identity.SignIns'
  'Microsoft.Graph.Reports'
)
Write-Host "1/2 Microsoft Graph PowerShell installieren bzw. aktualisieren ..." -ForegroundColor Cyan
foreach ($m in $graphModule) {
  Write-Host "  - $m"
  Install-Module -Name $m -Scope CurrentUser -Repository PSGallery -Force -AllowClobber -ErrorAction Stop
}
Get-Module -ListAvailable Microsoft.Graph.* |
  Group-Object Name | ForEach-Object { $_.Group | Sort-Object Version -Descending | Select-Object -First 1 } |
  Format-Table Name, Version -AutoSize

Write-Host "2/2 Claude Code installieren ..." -ForegroundColor Cyan
if (Get-Command claude -ErrorAction SilentlyContinue) {
  Write-Host "  Claude Code ist schon installiert: $(claude --version)"
} else {
  Invoke-RestMethod https://claude.ai/install.ps1 | Invoke-Expression
}

Stop-Transcript | Out-Null
Write-Host "`nFertig. Bitte ein NEUES PowerShell-7-Fenster oeffnen und 'claude --version' eingeben." -ForegroundColor Green
Write-Host "Protokoll: $log"
