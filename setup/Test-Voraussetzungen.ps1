<#
  MakeCloudEasy - Microsoft 365 verwalten mit Claude
  Prueft nur, ob alles Noetige installiert ist. Installiert und aendert nichts.
  Ergebnis: ..\logs\voraussetzungen.txt
#>
$out = Join-Path $PSScriptRoot '..\logs\voraussetzungen.txt'
$r = [System.Collections.Generic.List[string]]::new()
$r.Add("Datum: $(Get-Date -Format 'yyyy-MM-dd HH:mm')")
$r.Add("Diese Shell: PowerShell $($PSVersionTable.PSVersion) ($($PSVersionTable.PSEdition))")
$pwsh = Get-Command pwsh -ErrorAction SilentlyContinue
$r.Add("PowerShell 7 (pwsh): " + $(if ($pwsh) { (& pwsh -NoProfile -Command '$PSVersionTable.PSVersion.ToString()') } else { 'NICHT gefunden' }))
foreach ($m in 'Microsoft.Graph.Authentication','Microsoft.Graph','Microsoft.Graph.Beta','ExchangeOnlineManagement','MicrosoftTeams','PnP.PowerShell','Microsoft.Entra','Microsoft.Entra.Beta') {
  $mods = Get-Module -ListAvailable -Name $m | Sort-Object Version -Descending
  $r.Add(("Modul {0}: {1}" -f $m, $(if ($mods) { ($mods | Select-Object -First 3 | ForEach-Object { "$($_.Version)" }) -join ', ' } else { 'nicht installiert' })))
}
foreach ($c in 'claude','git','node','winget') {
  $cmd = Get-Command $c -ErrorAction SilentlyContinue
  $v = if ($cmd) { try { (& $c --version 2>$null | Select-Object -First 1) } catch { 'vorhanden' } } else { 'NICHT gefunden' }
  $r.Add("$c : $v")
}
$r.Add("Claude-Ordner im Profil: " + (Test-Path "$env:USERPROFILE\.claude"))
$r | Set-Content -Path $out -Encoding UTF8
$r | ForEach-Object { Write-Host $_ }
Write-Host "`nGespeichert in $out" -ForegroundColor Green
