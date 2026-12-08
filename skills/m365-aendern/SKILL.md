---
name: m365-aendern
description: Führt Änderungen in einem Microsoft-365-Tenant kontrolliert durch, mit Ist-Stand, Plan, -WhatIf, ausdrücklicher Freigabe, Protokoll und Rückweg. Nutze den Skill immer, wenn etwas im Tenant angelegt, geändert, zugewiesen oder entzogen werden soll, zum Beispiel Benutzer, Gruppen, Lizenzen, Richtlinien oder Postfächer.
license: MIT
metadata:
  author: MakeCloudEasy (Andreas Andorfer)
  version: "1.1"
  serie: Microsoft 365 verwalten mit Claude, Teil 3
---

# Änderungen im Tenant kontrolliert durchführen

## Grundsatz
Lesen geht über die App nur mit Leserechten (Skill `m365-verbinden`). Ändern geht nur über die zweite App für Änderungen, und nur, wenn ein Mensch die Schreibsitzung geöffnet hat. Jede Änderung bekommt einen eigenen Ordner unter `ausgaben/aenderungen/`.

## Ablauf
1. **Auftrag klären.** Fasse in einem Satz zusammen, was sich ändern soll und an welchen Objekten. Frag nach, wenn Objekte nicht eindeutig sind. Ändere nie Objekte, die der Benutzer nicht genannt hat.
2. **Änderungsordner anlegen.**
   `pwsh -NoProfile -File .claude/skills/m365-aendern/scripts/New-MceAenderung.ps1 -Titel "<kurzer Titel>"`
3. **Ist-Stand lesen.** Lies die betroffenen Objekte mit der Lese-App und speichere sie als `vorher.json` im Änderungsordner. Gibt es ein Objekt noch nicht, halte das fest.
4. **Plan schreiben.** Fülle `plan.md`: was, warum, betroffene Objekte, benötigte Schreibrechte, Rückweg.
5. **Skripte schreiben.** Lege im Änderungsordner zwei Skripte an:
   - `aenderung.ps1` mit Parameter `[switch]$WhatIf`. Es lädt zuerst
     `. "$PSScriptRoot\..\..\..\.claude\skills\m365-aendern\scripts\Use-MceSchreibsitzung.ps1" -Scopes <Rechte>`
     und übergibt `-WhatIf:$WhatIf` an jedes ändernde Cmdlet. Es schreibt IDs neu angelegter Objekte nach `ergebnis.json`.
   - `zurueck.ps1`, das die Änderung rückgängig macht, ohne etwas zu löschen. Wo das nur durch Löschen ginge, schreib stattdessen in `plan.md`, was ein Mensch im Admin Center löschen muss.
   Verwende in keinem Skript `Remove-*` oder `Clear-*`. Ein Hook blockiert solche Skripte. Ausnahme sind die zwei Befehle, die nur eine Mitgliedschaft oder einen Besitz entfernen (siehe `m365-offboarding`).
6. **Schreibsitzung prüfen.** Fehlt sie, bitte den Benutzer, in einem eigenen PowerShell-7-Fenster im Projektordner auszuführen:
   `pwsh -NoProfile -File .claude/skills/m365-aendern/scripts/Connect-MceGraphAendern.ps1 -Scopes <Rechte>`
   Öffne sie nie selbst und gib nie Anmeldedaten ein.
7. **Probelauf.** Führe `aenderung.ps1 -WhatIf` aus und trage das Ergebnis in `plan.md` ein.
8. **Freigabe einholen.** Zeig dem Benutzer Plan und Probelauf in einer kurzen Tabelle und frag ausdrücklich: „Soll ich die Änderung jetzt ausführen?“ Führe sie nur nach einer klaren Zustimmung im Chat aus. Die Zustimmung zu einem früheren Schritt zählt nicht.
9. **Ausführen und prüfen.** Führe `aenderung.ps1` ohne `-WhatIf` aus. Lies den neuen Stand mit der Lese-App, speichere ihn als `nachher.json` und vergleiche ihn mit dem Plan.
10. **Protokollieren.** Setze in `plan.md` den Status auf „ausgeführt“, trage Ergebnis, Uhrzeit und Abweichungen ein. Empfiehl dem Benutzer, die Schreibsitzung mit `Disconnect-MgGraph` zu schließen, wenn keine weitere Änderung ansteht.

## Fertige Skills für häufige Aufgaben
Für diese Aufgaben gibt es eigene Skills mit fertigen Skripten. Nutze sie statt eigener Skripte in Schritt 5:
- Benutzer anlegen: `m365-onboarding`
- Benutzer sperren und stilllegen: `m365-offboarding`
- Gruppenmitglieder, Besitzer, dynamische Gruppen: `m365-gruppen-pflegen`
- Gäste sperren und einladen: `m365-gaeste`
- Lizenzen an Gruppen oder Benutzern ändern: `m365-lizenzen-zuweisen`

## Regeln
- Keine Änderung ohne Ordner, Plan, Probelauf und Freigabe.
- Pro Änderung nur die Schreibrechte, die sie braucht.
- Nichts löschen. Löschen macht ein Mensch im Admin Center.
- Kennwörter, Tokens und Geheimnisse nie ausgeben und nie in Dateien schreiben.
- Bei Fehlern sofort stoppen, den Stand lesen und den Benutzer informieren. Nicht auf eigene Faust weiterprobieren.

## Beispielprompts
- „Leg eine Sicherheitsgruppe MCE-Claude-Test an, ohne Mitglieder.“
- „Ändere die Beschreibung der Gruppe MCE-Claude-Test auf ‚Testgruppe für die Blogserie‘.“
- „Zeig mir alle Änderungen, die du heute gemacht hast.“
