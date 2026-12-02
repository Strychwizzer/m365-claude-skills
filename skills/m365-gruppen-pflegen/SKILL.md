---
name: m365-gruppen-pflegen
description: Pflegt Gruppen in Microsoft Entra ID. Fügt Mitglieder und Besitzer hinzu oder entfernt sie und legt dynamische Sicherheitsgruppen mit Regel an, mit Ist-Stand, Probelauf, Freigabe und Rückweg. Nutze den Skill für Änderungen an Gruppenmitgliedschaften, Gruppenbesitzern oder für neue dynamische Gruppen.
license: MIT
metadata:
  author: MakeCloudEasy (Andreas Andorfer)
  version: "1.0"
  serie: Microsoft 365 verwalten mit Claude, Teil 4
---

# Gruppen pflegen

Dieser Skill nutzt den Ablauf aus `m365-aendern`. Es gibt zwei Arten von Auftrag, Vorlagen liegen in `beispiele/`:
- `auftrag-mitglieder.json`: Mitglieder oder Besitzer einer bestehenden Gruppe ändern
- `auftrag-dynamisch.json`: neue dynamische Sicherheitsgruppe mit Regel anlegen

## Ablauf
1. **Auftrag klären** und als `auftrag.json` im Änderungsordner speichern. Bei dynamischen Gruppen schreibst du die Regel und erklärst sie in einem Satz.
2. **Ist-Stand prüfen:**
   `pwsh -NoProfile -File .claude/skills/m365-gruppen-pflegen/scripts/Get-MceGruppenIstStand.ps1 -Ordner <ordner>`
   Bei Einträgen in `Probleme` stoppst du.
3. **Plan schreiben.** Zeig, wer heute Mitglied ist und was sich ändert.
4. **Schreibsitzung prüfen.** Recht: `Group.ReadWrite.All`.
5. **Probelauf:**
   `pwsh -NoProfile -File .claude/skills/m365-gruppen-pflegen/scripts/Invoke-MceGruppenAenderung.ps1 -Ordner <ordner> -WhatIf`
6. **Freigabe einholen**, ausführen und den neuen Stand mit der Lese-App prüfen. Bei dynamischen Gruppen prüfst du nach einigen Minuten, ob die erwarteten Mitglieder da sind.
7. **Protokollieren.**

## Rückweg
Mitglieder- und Besitzeränderungen dreht `-Rueckweg` um. Eine neu angelegte Gruppe entfernt kein Skript. Das macht ein Mensch im Admin Center.

## Regeln
- Keine Gruppen, die Adminrollen tragen können, keine synchronisierten Gruppen, keine Verteilerlisten.
- Keine Gruppe ohne Besitzer zurücklassen.
- Mitglieder dynamischer Gruppen nicht von Hand ändern. Ändere die Regel nur auf ausdrücklichen Auftrag.

## Beispielprompts
- „Nimm Lisa Berger in die Gruppe Vertrieb auf und mach Frau Kaiser zur Besitzerin.“
- „Leg eine dynamische Gruppe für alle Benutzer der Abteilung Einkauf an.“
- „Wer ist in der Gruppe Projekt Nord, und wer davon ist deaktiviert?“
