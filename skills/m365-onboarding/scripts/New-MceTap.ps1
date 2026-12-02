<#
  Erstellt einen Temporary Access Pass für einen bestehenden Benutzer und legt ihn in die Zwischenablage.
  Für den Fall, dass der Schritt im Onboarding gescheitert ist, oder für einen neuen Pass später.
  Versucht es bis zu sechsmal mit Pause, weil neue Konten in Entra erst überall ankommen müssen.
  Beispiel: pwsh -NoProfile -File New-MceTap.ps1 -Ordner ausgaben\aenderungen\<ordner> -Benutzer <upn> -WhatIf
  Recht: UserAuthenticationMethod.ReadWrite.All
#>
param([Parameter(Mandatory)][string]$Ordner, [Parameter(Mandatory)][string]$Benutzer, [int]$Minuten = 60, [switch]$WhatIf)
$ErrorActionPreference = 'Stop'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..\..\..')
. (Join-Path $root '.claude\skills\m365-aendern\scripts\Use-MceSchreibsitzung.ps1') -Scopes 'UserAuthenticationMethod.ReadWrite.All'
Import-Module Microsoft.Graph.Identity.SignIns
$ergebnis = [ordered]@{ Zeit = (Get-Date).ToString('s'); WhatIf = [bool]$WhatIf; Benutzer = $Benutzer; Minuten = $Minuten }
if ($WhatIf) {
  Write-Host "WhatIf: Temporary Access Pass für $Benutzer, $Minuten Minuten, einmal nutzbar"
} else {
  $versuch = 0
  while ($true) {
    $versuch++
    try {
      $tap = New-MgUserAuthenticationTemporaryAccessPassMethod -UserId $Benutzer -BodyParameter @{ lifetimeInMinutes = $Minuten; isUsableOnce = $true }
      Set-Clipboard -Value $tap.TemporaryAccessPass
      $ergebnis.GueltigBis = $tap.StartDateTime.ToUniversalTime().AddMinutes($Minuten).ToLocalTime().ToString('yyyy-MM-ddTHH:mm:sszzz'); $tap = $null
      $ergebnis.Versuche = $versuch; $ergebnis.Ok = $true; break
    } catch {
      if ($versuch -ge 6) { $ergebnis.Ok = $false; $ergebnis.Fehler = $_.Exception.Message; break }
      Start-Sleep -Seconds (10 * $versuch)
    }
  }
  $ergebnis | ConvertTo-Json | Set-Content -Path (Join-Path $Ordner 'ergebnis-tap.json') -Encoding UTF8
}
$ergebnis | ConvertTo-Json
