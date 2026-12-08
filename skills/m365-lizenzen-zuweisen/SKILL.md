---
name: m365-lizenzen-zuweisen
description: Ändert Lizenzzuweisungen in Microsoft 365. Lizenzen an Gruppen hinzufügen oder entfernen (gruppenbasiert, auch mit deaktivierten Diensten) und direkte Lizenzen bei einzelnen Benutzern entfernen, mit Ist-Stand, Probelauf, Freigabe und Rückweg. Nutze den Skill, wenn Lizenzen zugewiesen, umgestellt oder entzogen werden sollen.
license: MIT
metadata:
  author: MakeCloudEasy (Andreas Andorfer)
  version: "1.0"
  serie: Microsoft 365 verwalten mit Claude, Teil 6
---

# Lizenzen zuweisen

Dieser Skill nutzt den Ablauf aus `m365-aendern`. Vorlagen in `beispiele/`:
- `auftrag-gruppe.json`: Lizenz an einer Gruppe hinzufügen oder entfernen
- `auftrag-direkt-entfernen.json`: direkte Lizenzen bei Benutzern entfernen, zum Beispiel aus dem Lizenzbericht

## Ablauf
1. Änderungsordner anlegen, `auftrag.json` speichern. Produktnamen als SkuPartNumber, wie im Lizenzbericht.
2. Ist-Stand: `pwsh -NoProfile -File .claude/skills/m365-lizenzen-zuweisen/scripts/Get-MceLizenzIstStand.ps1 -Ordner <ordner>`
   Das Skript prüft freie Lizenzen, Mitglieder ohne Nutzungsort und gesperrte Mitglieder.
3. Plan schreiben, mit dem zusätzlichen Verbrauch an Lizenzen.
4. Schreibsitzung prüfen. Recht: `LicenseAssignment.ReadWrite.All`.
5. Probelauf: `pwsh -NoProfile -File .claude/skills/m365-lizenzen-zuweisen/scripts/Invoke-MceLizenzAenderung.ps1 -Ordner <ordner> -WhatIf`
6. Freigabe einholen, ausführen. Gruppenbasierte Lizenzen verteilt Entra im Hintergrund. Nach einigen Minuten mit `m365-lizenzbericht` prüfen, ob Fehler aufgetreten sind.
7. Protokollieren. Rückweg: dasselbe Skript mit `-Rueckweg`.

## Regeln
- Nie eine Lizenz entfernen, die ein aktiver Benutzer nur direkt hat, ohne das im Plan deutlich zu sagen.
- Keine Gruppen, die Adminrollen tragen.
- Keine Preise erfinden.

## Beispielprompts
- „Gib der Gruppe Vertrieb Microsoft 365 E3, aber ohne Viva Engage.“
- „Entferne die direkten Lizenzen bei allen gesperrten Konten aus dem letzten Lizenzbericht.“
