---
name: m365-verbinden
description: Verbindet Claude Code nur lesend mit Microsoft Graph und prüft Konto, Rollen und Berechtigungen. Nutze den Skill zu Beginn jeder Sitzung, bevor du Daten aus einem Microsoft-365-Tenant abfragst, und wenn ein Graph-Befehl mit „Authentication needed“ oder „Insufficient privileges“ scheitert.
license: MIT
metadata:
  author: MakeCloudEasy (Andreas Andorfer)
  version: "1.1"
  serie: Microsoft 365 verwalten mit Claude, Teil 2
---

# Microsoft 365 lesend verbinden

## Wann du diesen Skill nutzt
- Am Anfang einer Sitzung, bevor du etwas aus dem Tenant abfragst.
- Wenn ein Graph-Befehl wegen fehlender Anmeldung oder fehlender Rechte scheitert.

## Ablauf
1. Prüfe, ob PowerShell 7 und das Modul `Microsoft.Graph.Authentication` vorhanden sind:
   `Get-Module -ListAvailable Microsoft.Graph.Authentication`
   Fehlt das Modul, brich ab und nenne den Installationsbefehl. Installiere nichts selbst.
2. Führe das Prüfskript aus dem Projektordner aus:
   `pwsh -NoProfile -File .claude/skills/m365-verbinden/scripts/Test-MceVerbindung.ps1`
3. Scheitert es mit „A window handle must be configured“ oder „Authentication needed“, gibt es noch keine Anmeldung im Token-Cache. Deine PowerShell-Prozesse haben kein Fenster, deshalb kann sich das Anmeldefenster nicht öffnen. Bitte den Benutzer, in einem eigenen PowerShell-7-Fenster im Projektordner diesen Befehl auszuführen und sich selbst anzumelden:
   `pwsh -NoProfile -File .claude/skills/m365-verbinden/scripts/Connect-MceGraph.ps1`
   Danach wiederholst du Schritt 2. Gib nie selbst Anmeldedaten ein. Schlag keine Gerätecode-Anmeldung vor.
4. Lies das Ergebnis und fasse es in einer kurzen Tabelle zusammen: Tenant, Konto, Rollen, Anmeldeart, Anzahl der Berechtigungen.
5. Bewerte das Ergebnis:
   - `FehlendeLeserechte` nicht leer: Nenne die fehlenden Rechte. Sie brauchen eine Administratorzustimmung.
   - `Schreibrechte` nicht leer: Weise deutlich darauf hin. Die Sitzung hat mehr Rechte als nötig. Prüfe, ob `ClientApp` die eigene App aus `config.json` ist. Bei der App „Microsoft Graph Command Line Tools“ kommen oft alte Zustimmungen mit Schreibrechten mit.
   - Rolle „Global Administrator“: Empfiehl für reine Prüfungen eine Rolle mit weniger Rechten, zum Beispiel „Global Reader“.

## Regeln
- Verbinde dich nur über die eigene App-Registrierung aus `config.json`. Sie hat ausschließlich delegierte Leserechte.
- Dieser Skill liest nur. Er ändert keine Einstellungen im Tenant.
- Jeder PowerShell-Aufruf ist ein eigener Prozess. Spätere Skripte laden deshalb immer zuerst `scripts/Connect-MceGraph.ps1`. Dank `-ContextScope CurrentUser` erscheint kein neues Anmeldefenster.
- Gib Tokens, Kennwörter oder Geheimnisse nie aus.

## Beispielprompts
- „Verbinde dich mit unserem Tenant und zeig mir, mit welchem Konto und welchen Rechten du arbeitest.“
- „Prüfe, ob die Sitzung Schreibrechte hat.“
