---
name: m365-offboarding
description: Offboarding in Microsoft 365 ohne Löschen. Sperrt die Anmeldung, widerruft Sitzungen, entzieht direkt zugewiesene Lizenzen und entfernt den Benutzer aus statischen Gruppen, mit gesichertem Stand und Rückweg. Nutze den Skill, wenn jemand das Unternehmen verlässt, gesperrt oder ein Konto stillgelegt werden soll.
license: MIT
metadata:
  author: MakeCloudEasy (Andreas Andorfer)
  version: "1.0"
  serie: Microsoft 365 verwalten mit Claude, Teil 4
---

# Offboarding ohne Löschen

Dieser Skill nutzt den Ablauf aus `m365-aendern`. Die Graph-Befehle stehen fertig in den Skripten dieses Skills.

## Ablauf
1. **Auftrag klären.** Welcher Benutzer (UPN), welche Schritte aus `beispiele/auftrag.json`? Standard ist: alle vier Schritte.
2. **Änderungsordner anlegen** und `auftrag.json` speichern.
3. **Ist-Stand sichern:**
   `pwsh -NoProfile -File .claude/skills/m365-offboarding/scripts/Get-MceOffboardingIstStand.ps1 -Ordner <ordner>`
   `vorher.json` ist zugleich die Grundlage für den Rückweg. Stehen in `Probleme` Einträge, stopp. Das betrifft vor allem Konten mit Adminrollen und das angemeldete Konto selbst.
4. **Plan schreiben.** Nimm die Hinweise auf, zum Beispiel Gruppen, die bleiben, und Lizenzen, die über Gruppen kommen. Das Postfach steht als offene Aufgabe für Exchange im Plan.
5. **Schreibsitzung prüfen.** Rechte: `User.ReadWrite.All, Group.ReadWrite.All, LicenseAssignment.ReadWrite.All`.
6. **Probelauf:**
   `pwsh -NoProfile -File .claude/skills/m365-offboarding/scripts/Invoke-MceOffboarding.ps1 -Ordner <ordner> -WhatIf`
7. **Freigabe einholen.** Weise darauf hin, dass die Person sofort aus allen Sitzungen fliegt.
8. **Ausführen**, dann mit `Get-MceBenutzerStand.ps1` den Stand als `nachher.json` lesen und mit dem Plan vergleichen.
9. **Protokollieren** in `plan.md`.

## Rückweg
Soll das Offboarding zurückgenommen werden, lege keinen neuen Ordner an. Nutze den bestehenden mit `-Rueckweg`, zuerst mit `-WhatIf`, dann nach Freigabe ohne. Der Rückweg entsperrt das Konto, stellt direkte Lizenzen und Gruppen aus `vorher.json` wieder her. Widerrufene Sitzungen kommen nicht zurück, die Person meldet sich neu an.

## Regeln
- Nie das angemeldete Konto, nie Konten mit Adminrollen. Das prüft das Skript, und du umgehst es nicht.
- Konto und Postfach werden nicht gelöscht. Löschen macht ein Mensch nach der Aufbewahrungsfrist im Admin Center.
- Das Skript entfernt nur Mitgliedschaften (Verweise). Der Hook lässt dafür genau zwei Befehle zu: `Remove-MgGroupMemberDirectoryObjectByRef` und `Remove-MgGroupOwnerDirectoryObjectByRef`.

## Beispielprompts
- „Max Huber verlässt uns heute. Mach das Offboarding.“
- „Sperr das Konto von Praktikant Tim Lenz, Lizenzen und Gruppen bleiben.“
- „Nimm das Offboarding von gestern für Max Huber zurück.“
