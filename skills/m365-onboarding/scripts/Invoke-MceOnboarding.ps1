<#
  Legt einen Benutzer nach auftrag.json an: Konto, Manager, Gruppen, Lizenz, Temporary Access Pass.
  Läuft mit der App für Änderungen. Immer zuerst mit -WhatIf.
  Beispiel: pwsh -NoProfile -File Invoke-MceOnboarding.ps1 -Ordner ausgaben\aenderungen\<ordner> -WhatIf
  Rechte: User.ReadWrite.All, Group.ReadWrite.All, LicenseAssignment.ReadWrite.All, UserAuthenticationMethod.ReadWrite.All
  Das Startkennwort wird zufällig erzeugt und nirgends ausgegeben oder gespeichert.
  Den Temporary Access Pass legt das Skript in die Zwischenablage des Admins, nicht in die Ausgabe.
#>
param([Parameter(Mandatory)][string]$Ordner, [switch]$WhatIf)
$ErrorActionPreference = 'Stop'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..\..\..')
$rechte = 'User.ReadWrite.All','Group.ReadWrite.All','LicenseAssignment.ReadWrite.All','UserAuthenticationMethod.ReadWrite.All'
. (Join-Path $root '.claude\skills\m365-aendern\scripts\Use-MceSchreibsitzung.ps1') -Scopes $rechte
Import-Module Microsoft.Graph.Users, Microsoft.Graph.Users.Actions, Microsoft.Graph.Groups, Microsoft.Graph.Identity.SignIns

$a = Get-Content (Join-Path $Ordner 'auftrag.json') -Raw | ConvertFrom-Json
$v = Get-Content (Join-Path $Ordner 'vorher.json') -Raw | ConvertFrom-Json
if ($v.Probleme.Count) { throw "vorher.json enthält Probleme. Erst klären: $($v.Probleme -join ' | ')" }
if ($v.BenutzerVorhanden) { throw "$($v.Upn) gibt es schon." }

$schritte = [System.Collections.Generic.List[object]]::new()
function Schritt($name, $ok, $info) { $schritte.Add([ordered]@{ Schritt = $name; Ok = $ok; Info = $info }) }

# 1. Konto anlegen (Startkennwort zufällig, nicht ausgegeben)
$zeichen = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789!$%&*+-?'
$kennwort = -join (1..24 | ForEach-Object { $zeichen[[Security.Cryptography.RandomNumberGenerator]::GetInt32($zeichen.Length)] })
$neu = @{
  AccountEnabled = $true; DisplayName = $a.Anzeigename; GivenName = $a.Vorname; Surname = $a.Nachname
  MailNickname = $a.Benutzername; UserPrincipalName = $v.Upn
  Department = $a.Abteilung; JobTitle = $a.Position; UsageLocation = $a.Nutzungsort
  PasswordProfile = @{ Password = $kennwort; ForceChangePasswordNextSignIn = $true }
}
$u = New-MgUser -BodyParameter $neu -WhatIf:$WhatIf
$kennwort = $null
$userId = if ($WhatIf) { '<neue-id>' } else { $u.Id }
Schritt 'Konto anlegen' $true $v.Upn

# 2. Manager
if ($v.Manager) {
  $m = if ($WhatIf) { @{ Id = '<manager-id>' } } else { Get-MgUser -UserId $v.Manager }
  Set-MgUserManagerByRef -UserId $userId -BodyParameter @{ '@odata.id' = "https://graph.microsoft.com/v1.0/users/$($m.Id)" } -WhatIf:$WhatIf
  Schritt 'Manager setzen' $true $v.Manager
}

# 3. Gruppen
foreach ($g in @($v.Gruppen)) {
  New-MgGroupMember -GroupId $g.Id -DirectoryObjectId $userId -WhatIf:$WhatIf
  Schritt 'Gruppe' $true $g.Name
}

# 4. Lizenz
if ($v.Lizenz) {
  Set-MgUserLicense -UserId $userId -AddLicenses @(@{ SkuId = $v.Lizenz.SkuId }) -RemoveLicenses @() -WhatIf:$WhatIf | Out-Null
  Schritt 'Lizenz' $true $v.Lizenz.Name
}

# 5. Temporary Access Pass in die Zwischenablage
if ($a.TemporaryAccessPass -and $v.Tap.RichtlinieAktiv) {
  $minuten = if ($a.TapMinuten) { [int]$a.TapMinuten } else { 60 }
  if ($WhatIf) {
    Write-Host "WhatIf: Temporary Access Pass für $($v.Upn), $minuten Minuten, einmal nutzbar"
  } else {
    # Neue Konten kommen nicht sofort überall in Entra an. Bis dahin antwortet Graph mit 403 oder 404.
    $ok = $false
    for ($versuch = 1; $versuch -le 6 -and -not $ok; $versuch++) {
      Start-Sleep -Seconds (10 * $versuch)
      try {
        $tap = New-MgUserAuthenticationTemporaryAccessPassMethod -UserId $userId -BodyParameter @{ lifetimeInMinutes = $minuten; isUsableOnce = $true }
        Set-Clipboard -Value $tap.TemporaryAccessPass
        $tap = $null; $ok = $true
      } catch { $fehler = $_.Exception.Message }
    }
  }
  if ($WhatIf -or $ok) { Schritt 'Temporary Access Pass' $true "$minuten Minuten, liegt in der Zwischenablage des Admins" }
  else { Schritt 'Temporary Access Pass' $false "fehlgeschlagen nach 6 Versuchen: $fehler. Nachholen mit New-MceTap.ps1" }
}

$ergebnis = [ordered]@{ Zeit = (Get-Date).ToString('s'); WhatIf = [bool]$WhatIf; Upn = $v.Upn; Id = $userId; Schritte = $schritte }
if (-not $WhatIf) { $ergebnis | ConvertTo-Json -Depth 5 | Set-Content -Path (Join-Path $Ordner 'ergebnis.json') -Encoding UTF8 }
$ergebnis | ConvertTo-Json -Depth 5
