---
name: m365-gaeste
description: Prüft und pflegt Gastkonten in Microsoft Entra ID. Bericht über inaktive Gäste und offene Einladungen, Gäste sperren und wieder entsperren, neue Gäste einladen. Nutze den Skill für alle Fragen und Änderungen rund um externe Benutzer und B2B-Gäste.
license: MIT
metadata:
  author: MakeCloudEasy (Andreas Andorfer)
  version: "1.0"
  serie: Microsoft 365 verwalten mit Claude, Teil 5
---

# Gäste prüfen und pflegen

## Bericht (nur lesen)
`pwsh -NoProfile -File .claude/skills/m365-gaeste/scripts/Get-MceGaesteBericht.ps1 -Ordner ausgaben\gaeste-<yyyyMMdd-HHmm> -InaktivTage 90 -OffenTage 30`

Fasse das Ergebnis kurz zusammen: Anzahl Gäste, aktiv, gesperrt, offene Einladungen, Kandidaten mit Befund, häufigste Domains. Die vollständige Liste steht in `gaeste.csv`. Empfiehl nichts, was der Bericht nicht hergibt.

## Änderungen (Ablauf aus `m365-aendern`)
Zwei Arten von Auftrag, Vorlagen in `beispiele/`:
- `auftrag-sperren.json`: Gäste sperren, zum Beispiel die Kandidaten aus dem Bericht. Sperren widerruft auch die Sitzungen.
- `auftrag-einladen.json`: einen Gast einladen und in statische Gruppen aufnehmen.

1. Änderungsordner anlegen, `auftrag.json` speichern.
2. Ist-Stand: `pwsh -NoProfile -File .claude/skills/m365-gaeste/scripts/Get-MceGaesteIstStand.ps1 -Ordner <ordner>`. Bei Einträgen in `Probleme` stoppen.
3. Plan schreiben. Bei mehr als zehn Gästen die Liste im Plan zeigen und nachfragen, ob alle gemeint sind.
4. Schreibsitzung prüfen. Rechte: Sperren `User.ReadWrite.All`, Einladen `User.Invite.All` und `Group.ReadWrite.All`.
5. Probelauf: `pwsh -NoProfile -File .claude/skills/m365-gaeste/scripts/Invoke-MceGaesteAenderung.ps1 -Ordner <ordner> -WhatIf`
6. Freigabe einholen, ausführen, Stand mit der Lese-App prüfen, protokollieren.

Rückweg für Sperren: dasselbe Skript mit `-Rueckweg`.

## Regeln
- Gäste werden gesperrt, nicht gelöscht. Löschen macht ein Mensch nach eurer Frist.
- Keine Gäste mit Adminrollen. Das prüft das Skript.
- Einladungsmails nur, wenn der Auftrag es ausdrücklich sagt.

## Beispielprompts
- „Welche Gäste haben sich seit 90 Tagen nicht angemeldet?“
- „Sperr die inaktiven Gäste von contoso-partner.de.“
- „Lad max.muster@partner.example als Gast ein, ohne Mail, und nimm ihn in die Gruppe Projekt Nord auf.“
