# Microsoft 365 verwalten mit Claude – Projektregeln

Dieses Projekt verwaltet einen Microsoft-365-Tenant mit PowerShell 7 und Microsoft Graph PowerShell.

## Grundregeln
- Arbeite standardmäßig nur lesend. Verbinde dich mit den Leserechten aus dem Skill `m365-verbinden`.
- Ändere nie etwas im Tenant ohne ausdrückliche Freigabe im Chat. Zeige vorher, was sich ändert, und nutze `-WhatIf`, wo ein Cmdlet es anbietet.
- Lösche nie Objekte (Benutzer, Gruppen, Richtlinien, Postfächer). Löschen macht ein Mensch im Admin Center.
- Jeder PowerShell-Befehl läuft in einem eigenen Prozess. Führe Graph-Abfragen deshalb als Skript aus, das zuerst `scripts/Connect-MceGraph.ps1` aufruft.
- Speichere Ergebnisse als JSON oder CSV in `ausgaben/`, Berichte als Markdown oder HTML. Nutze im Dateinamen das Datum (yyyyMMdd-HHmm).
- Gib keine Kennwörter, Geheimnisse oder Tokens aus und schreibe sie in keine Datei.

## Sprache
- Antworte auf Deutsch, kurz und sachlich.
- Nenne bei jeder Empfehlung die Quelle (Microsoft Learn), wenn du eine nutzt.
