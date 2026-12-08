<#
  Prüft einen Lizenz-Auftrag mit der Lese-App und schreibt vorher.json.
  Zwei Arten (siehe ..\beispiele): Lizenz an einer Gruppe hinzufügen oder entfernen (gruppenbasiert),
  oder direkte Lizenzen bei einzelnen Benutzern entfernen.
  Beispiel: pwsh -NoProfile -File Get-MceLizenzIstStand.ps1 -Ordner ausgaben\aenderungen\<ordner>
#>
param([Parameter(Mandatory)][string]$Ordner)
$ErrorActionPreference = 'Stop'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..\..\..')
. (Join-Path $root '.claude\skills\m365-verbinden\scripts\Connect-MceGraph.ps1')
. (Join-Path $root '.claude\skills\m365-verbinden\scripts\MceGraphHilfe.ps1')
$a = Get-Content (Join-Path $Ordner 'auftrag.json') -Raw | ConvertFrom-Json
$probleme = [System.Collections.Generic.List[string]]::new(); $hinweise = [System.Collections.Generic.List[string]]::new()
$skus = @(Get-MceAlle -Uri 'v1.0/subscribedSkus')
function Sku($name) { $s = $skus | Where-Object skuPartNumber -eq $name; if (-not $s) { $probleme.Add("Lizenz $name gibt es im Tenant nicht.") }; $s }

if ($a.Gruppe) {
  $g = @(Get-MceAlle -Uri "v1.0/groups?`$filter=displayName eq '$($a.Gruppe.Replace("'","''"))'&`$select=id,displayName,securityEnabled,mailEnabled,groupTypes,assignedLicenses,isAssignableToRole")
  if ($g.Count -ne 1) { throw "Gruppe '$($a.Gruppe)' gibt es $($g.Count)-mal." }
  $g = $g[0]
  if (-not $g.securityEnabled) { $probleme.Add('Gruppenbasierte Lizenzen gehen nur mit Sicherheitsgruppen oder Microsoft-365-Gruppen mit securityEnabled.') }
  $mitglieder = @(Get-MceAlle -Uri "v1.0/groups/$($g.id)/transitiveMembers/microsoft.graph.user?`$select=id,displayName,accountEnabled,usageLocation,assignedLicenses&`$count=true" -Eventual)
  $ohneOrt = @($mitglieder | Where-Object { -not $_.usageLocation })
  if ($ohneOrt) { $hinweise.Add("$($ohneOrt.Count) Mitglied(er) ohne Nutzungsort. Für sie schlägt die Zuweisung fehl: $(($ohneOrt.displayName) -join ', ')") }
  $gesperrt = @($mitglieder | Where-Object { -not $_.accountEnabled })
  if ($gesperrt) { $hinweise.Add("$($gesperrt.Count) gesperrte(s) Konto(en) in der Gruppe bekommen ebenfalls eine Lizenz: $(($gesperrt.displayName) -join ', ')") }
  $plus = $null; $minus = $null
  if ($a.LizenzHinzufuegen) {
    $plus = Sku $a.LizenzHinzufuegen
    if ($plus) {
      $schon = @($mitglieder | Where-Object { $_.assignedLicenses.skuId -contains $plus.skuId }).Count
      $bedarf = @($mitglieder).Count - $schon; $frei = $plus.prepaidUnits.enabled - $plus.consumedUnits
      if ($bedarf -gt $frei) { $probleme.Add("Es werden $bedarf Lizenzen gebraucht, frei sind $frei.") }
      $hinweise.Add("Mitglieder: $(@($mitglieder).Count), davon haben $schon die Lizenz schon. Zusätzlicher Verbrauch: bis zu $bedarf, frei: $frei.")
    }
  }
  if ($a.LizenzEntfernen) { $minus = Sku $a.LizenzEntfernen; if ($minus -and ($g.assignedLicenses.skuId -notcontains $minus.skuId)) { $probleme.Add("Die Gruppe hat $($a.LizenzEntfernen) nicht.") } }
  $deaktiviert = @(foreach ($d in @($a.DeaktivierteDienste)) { $sp = $plus.servicePlans | Where-Object servicePlanName -eq $d; if (-not $sp) { $probleme.Add("Dienst $d gibt es in $($a.LizenzHinzufuegen) nicht.") } else { $sp.servicePlanId } })
  $stand = [ordered]@{ Art = 'Gruppe'; Gruppe = $g.displayName; GruppeId = $g.id
    GruppeLizenzenVorher = @($g.assignedLicenses | ForEach-Object { [ordered]@{ SkuId = $_.skuId; Name = ($skus | Where-Object skuId -eq $_.skuId).skuPartNumber; DisabledPlans = $_.disabledPlans } })
    Hinzufuegen = if ($plus) { [ordered]@{ SkuId = $plus.skuId; Name = $plus.skuPartNumber; DisabledPlans = $deaktiviert } } else { $null }
    Entfernen = if ($minus) { [ordered]@{ SkuId = $minus.skuId; Name = $minus.skuPartNumber } } else { $null }
    Mitglieder = @($mitglieder).Count }
} else {
  $liste = foreach ($e in @($a.DirektEntfernen)) {
    $u = $null; try { $u = Invoke-MgGraphRequest -Method GET -OutputType PSObject -Uri "https://graph.microsoft.com/v1.0/users/$($e.Benutzer)?`$select=id,displayName,accountEnabled,licenseAssignmentStates" } catch { }
    if (-not $u) { $probleme.Add("Benutzer $($e.Benutzer) nicht gefunden."); continue }
    $s = Sku $e.Lizenz; if (-not $s) { continue }
    $st = @($u.licenseAssignmentStates | Where-Object { $_.skuId -eq $s.skuId })
    if (-not ($st | Where-Object { -not $_.assignedByGroup })) { $probleme.Add("$($u.displayName) hat $($e.Lizenz) nicht direkt zugewiesen (über Gruppe oder gar nicht)."); continue }
    if ($u.accountEnabled -and -not ($st | Where-Object assignedByGroup)) { $hinweise.Add("$($u.displayName) ist aktiv und verliert $($e.Lizenz) komplett.") }
    [ordered]@{ Id = $u.id; Name = $u.displayName; SkuId = $s.skuId; Lizenz = $s.skuPartNumber; DisabledPlans = @(($st | Where-Object { -not $_.assignedByGroup })[0].disabledPlans) }
  }
  $stand = [ordered]@{ Art = 'DirektEntfernen'; Grund = $a.Grund; Eintraege = @($liste) }
}
$stand.Zeit = (Get-Date).ToString('s'); $stand.Probleme = @($probleme); $stand.Hinweise = @($hinweise)
$stand | ConvertTo-Json -Depth 6 | Set-Content (Join-Path $Ordner 'vorher.json') -Encoding UTF8
$stand | ConvertTo-Json -Depth 6
if ($probleme.Count) { Write-Warning "Auftrag gestoppt: $($probleme -join ' | ')" }
