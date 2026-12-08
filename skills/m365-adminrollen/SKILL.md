---
name: m365-adminrollen
description: Prüft Adminrollen in Microsoft Entra ID, nur lesend. Aktive und über PIM berechtigte Zuweisungen, MFA-Methoden der Admins, inaktive oder synchronisierte Adminkonten, Gäste mit Rollen und die Zahl der Global Administrators. Nutze den Skill für Fragen wie „Wer hat welche Adminrolle?“ oder einen Check der privilegierten Konten.
license: MIT
metadata:
  author: MakeCloudEasy (Andreas Andorfer)
  version: "1.0"
  serie: Microsoft 365 verwalten mit Claude, Teil 5
---

# Adminrollen prüfen

Dieser Skill ändert nichts. Rollen vergeben oder entziehen macht ein Mensch, am besten über Privileged Identity Management.

## Ablauf
1. Bericht erzeugen:
   `pwsh -NoProfile -File .claude/skills/m365-adminrollen/scripts/Get-MceAdminrollenBericht.ps1 -Ordner ausgaben\adminrollen-<yyyyMMdd-HHmm> -InaktivTage 30`
2. Zusammenfassen: Zuweisungen gesamt, aktiv und berechtigt, Global Administrators, Hinweise und Befunde.
3. Für jeden Befund die passende Empfehlung von Microsoft nennen, mit Link auf Microsoft Learn:
   - weniger als fünf Global Administrators, zwei Notfallkonten nur in der Cloud
   - phishing-resistente MFA für Admins
   - keine aus dem lokalen AD synchronisierten Adminkonten
   - dauerhafte Rollen in berechtigte Rollen über PIM umwandeln
4. Wenn der Benutzer eine Änderung will, beschreib den Weg im Entra Admin Center. Kein Skript.

## Hinweise
- Berechtigte Rollen (PIM) brauchen Microsoft Entra ID P2. Ohne P2 bleibt der Teil leer, das Skript meldet das.
- MFA-Daten gibt es nicht für gesperrte Konten.
- Rollen, die über Gruppen vergeben sind, erscheinen mit der Gruppe. Die Mitglieder prüfst du mit `m365-gruppen-pflegen` (nur lesen).

## Beispielprompts
- „Wer hat bei uns welche Adminrolle?“
- „Welche Admins haben keine phishing-resistente MFA?“
- „Wie viele Global Administrators haben wir, und ist das zu viel?“
