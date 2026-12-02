<#
  PreToolUse-Hook: Prüft PowerShell-Skripte, bevor Claude Code sie ausführt.
  Blockiert Skripte, die Objekte löschen (Remove-*) oder Inhalte leeren (Clear-*).
  Ausnahme: Befehle, die nur einen Verweis entfernen (Mitgliedschaft, Besitz).
  Benutzer, Gruppen und andere Objekte bleiben dabei erhalten.
  Die Regeln in settings.json sehen nur den Befehl "pwsh -File x.ps1", nicht den Inhalt des Skripts.
#>
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
$nurVerweis = @(
  'Remove-MgGroupMemberDirectoryObjectByRef'
  'Remove-MgGroupOwnerDirectoryObjectByRef'
)
$eingabe = [Console]::In.ReadToEnd() | ConvertFrom-Json
$befehl = [string]$eingabe.tool_input.command
$treffer = [regex]::Matches($befehl, '(?i)(?:-File\s+|&\s*|\.\s+)["'']?([^"''\s]+\.ps1)')
foreach ($t in $treffer) {
  $pfad = $t.Groups[1].Value
  if (-not [IO.Path]::IsPathRooted($pfad)) { $pfad = Join-Path $eingabe.cwd $pfad }
  if (-not (Test-Path $pfad)) { continue }
  $ast = [System.Management.Automation.Language.Parser]::ParseFile($pfad, [ref]$null, [ref]$null)
  $cmds = $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] }, $true) |
          ForEach-Object { $_.GetCommandName() } | Where-Object { $_ -match '^(Remove|Clear)-' -and $nurVerweis -notcontains $_ }
  if ($cmds) {
    [Console]::Error.WriteLine("Blockiert: Das Skript $pfad enthält $((@($cmds) | Select-Object -Unique) -join ', '). Löschen ist in diesem Projekt gesperrt und bleibt Aufgabe eines Menschen im Admin Center.")
    exit 2
  }
}
exit 0
