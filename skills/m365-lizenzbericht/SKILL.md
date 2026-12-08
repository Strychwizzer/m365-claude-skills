---
name: m365-lizenzbericht
description: Lizenzbericht für Microsoft 365, nur lesend. Gekaufte, verbrauchte und freie Lizenzen je Produkt, Lizenzen bei gesperrten, inaktiven und Gastkonten, Fehler bei gruppenbasierter Zuweisung und doppelte Zuweisungen. Nutze den Skill für Fragen zu Lizenzbestand, ungenutzten Lizenzen und Einsparpotenzial.
license: MIT
metadata:
  author: MakeCloudEasy (Andreas Andorfer)
  version: "1.0"
  serie: Microsoft 365 verwalten mit Claude, Teil 6
---

# Lizenzbericht

## Ablauf
1. Bericht erzeugen:
   `pwsh -NoProfile -File .claude/skills/m365-lizenzbericht/scripts/Get-MceLizenzbericht.ps1 -Ordner ausgaben\lizenzen-<yyyyMMdd-HHmm> -InaktivTage 60`
2. Zusammenfassen: Produkte mit freien Lizenzen, Befunde je Art, die größten Posten.
3. Preise: Das Skript kennt keine Preise. Erfinde keine. Wenn der Benutzer Einsparungen in Euro will, bitte ihn um seine Preise pro Lizenz und Monat und leg sie als `preise.json` in den Ordner (Vorlage: `{ "SPE_E5": 0 }`), dann den Bericht erneut starten.
4. Für Änderungen (Lizenzen entziehen, Gruppen lizenzieren) den Skill `m365-lizenzen-zuweisen` nutzen.

## Hinweise
- „Inaktiv“ heißt: keine erfolgreiche Anmeldung seit `-InaktivTage`. Konten für Dienste oder Postfächer ohne Anmeldung tauchen hier auch auf. Nicht automatisch als überflüssig werten.
- Lizenzen gesperrter Konten werden weiter verbraucht.

## Beispielprompts
- „Wie viele Lizenzen haben wir frei?“
- „Welche gesperrten Konten haben noch eine Lizenz?“
- „Wo könnten wir Lizenzen einsparen? Unsere Preise: E5 57 Euro, E3 36 Euro.“
