<#
  Hilfsfunktionen für Leseskripte. Per Dot-Sourcing laden, nachdem Connect-MceGraph.ps1 gelaufen ist.
  Get-MceAlle holt alle Seiten einer Graph-Abfrage (nur GET) und gibt die Einträge einzeln aus.
  Für Zählungen immer @(...) verwenden.
#>
function Get-MceAlle {
  param([Parameter(Mandatory)][string]$Uri, [switch]$Eventual)
  $headers = @{}; if ($Eventual) { $headers.ConsistencyLevel = 'eventual' }
  $ergebnis = [System.Collections.Generic.List[object]]::new()
  $naechste = if ($Uri -match '^https://') { $Uri } else { "https://graph.microsoft.com/$Uri" }
  while ($naechste) {
    $antwort = Invoke-MgGraphRequest -Method GET -Uri $naechste -Headers $headers -OutputType PSObject
    if ($antwort.PSObject.Properties.Name -contains 'value') { $antwort.value | ForEach-Object { $ergebnis.Add($_) } }
    else { $ergebnis.Add($antwort) }
    $naechste = $antwort.'@odata.nextLink'
  }
  # Einzeln ausgeben, damit Pipeline, @() und .Count wie erwartet funktionieren
  $ergebnis
}
function Get-MceTageSeit { param($Datum) if ($Datum) { [int]((Get-Date) - [datetime]$Datum).TotalDays } else { $null } }
