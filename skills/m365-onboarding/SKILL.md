---
name: m365-onboarding
description: Legt neue Mitarbeitende in Microsoft 365 an, mit Konto, Manager, Gruppen, Lizenz und Temporary Access Pass für die erste Anmeldung. Nutze den Skill, wenn ein Benutzer neu angelegt oder ein Onboarding vorbereitet werden soll.
license: MIT
metadata:
  author: MakeCloudEasy (Andreas Andorfer)
  version: "1.1"
  serie: Microsoft 365 verwalten mit Claude, Teil 4
---

# Onboarding neuer Benutzer

Dieser Skill nutzt den Ablauf aus `m365-aendern`: Änderungsordner, Ist-Stand, Plan, Probelauf, Freigabe, Protokoll. Die Graph-Befehle stehen fertig in den Skripten dieses Skills. Schreib dafür keine eigenen Skripte.

## Ablauf
1. **Angaben sammeln.** Frag nach allem, was in `beispiele/auftrag.json` steht und im Auftrag fehlt: Vor- und Nachname, Benutzername, Abteilung, Position, Manager, Gruppen, Lizenz (SkuPartNumber, zum Beispiel `SPE_E3`), Temporary Access Pass ja oder nein. Erfinde keine Werte. Leere Domain heißt Standarddomain.
2. **Änderungsordner anlegen** mit `New-MceAenderung.ps1` aus `m365-aendern` und darin `auftrag.json` speichern.
3. **Ist-Stand prüfen:**
   `pwsh -NoProfile -File .claude/skills/m365-onboarding/scripts/Get-MceOnboardingIstStand.ps1 -Ordner <ordner>`
   Stehen in `Probleme` Einträge, stopp und kläre sie mit dem Benutzer. `Hinweise` übernimmst du in den Plan.
4. **Plan schreiben** in `plan.md`: Konto, UPN, Manager, Gruppen, Lizenz, Temporary Access Pass, benötigte Rechte. Rückweg: Konto sperren und Lizenz entziehen mit `m365-offboarding`. Löschen macht ein Mensch.
5. **Schreibsitzung prüfen.** Rechte: `User.ReadWrite.All, Group.ReadWrite.All, LicenseAssignment.ReadWrite.All, UserAuthenticationMethod.ReadWrite.All`.
6. **Probelauf:**
   `pwsh -NoProfile -File .claude/skills/m365-onboarding/scripts/Invoke-MceOnboarding.ps1 -Ordner <ordner> -WhatIf`
7. **Freigabe einholen** wie in `m365-aendern` beschrieben.
8. **Ausführen** ohne `-WhatIf`, dann den neuen Stand lesen:
   `pwsh -NoProfile -File .claude/skills/m365-verbinden/scripts/Get-MceBenutzerStand.ps1 -Benutzer <upn> -Datei <ordner>\nachher.json`
   Neu angelegte Konten brauchen manchmal einige Sekunden, bis sie lesbar sind. Warte dann kurz und lies erneut.
9. **Temporary Access Pass prüfen.** Steht der Schritt in `ergebnis.json` auf `Ok: false`, ist das Konto trotzdem fertig. Hol den Pass mit einem eigenen Probelauf und einer eigenen Freigabe nach:
   `pwsh -NoProfile -File .claude/skills/m365-onboarding/scripts/New-MceTap.ps1 -Ordner <ordner> -Benutzer <upn> -WhatIf`
   Starte `Invoke-MceOnboarding.ps1` nicht noch einmal, es bricht bei einem bestehenden Konto ab.
10. **Übergabe beschreiben.** Sag dem Benutzer, dass der Temporary Access Pass in seiner Zwischenablage liegt und wie lange er gilt. Das Startkennwort kennt niemand. Die erste Anmeldung läuft über den Temporary Access Pass, danach richtet die Person MFA ein.
11. **Protokollieren** in `plan.md`.

## Regeln
- Lege nur Konten an, die der Benutzer genannt hat. Keine Testkonten auf eigene Faust.
- Kennwort und Temporary Access Pass erscheinen nie in der Ausgabe, im Chat oder in Dateien. Lies die Zwischenablage nie aus.
- Ist die Richtlinie für den Temporary Access Pass aus, schaltest du sie nicht ein. Weise nur darauf hin.
- Weise keine Adminrollen zu. Das bleibt einem Menschen vorbehalten.

## Beispielprompts
- „Leg Lisa Berger an, Vertrieb, Managerin ist Frau Kaiser, Gruppen Vertrieb und Alle Mitarbeitenden, Lizenz Microsoft 365 E3, mit Temporary Access Pass.“
- „Bereite das Onboarding für drei neue Azubis vor, ich gebe dir die Daten als Tabelle.“
