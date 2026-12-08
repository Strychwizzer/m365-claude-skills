# Microsoft 365 verwalten mit Claude

Skills, Skripte und Projektvorlagen zur Blogserie [„Microsoft 365 verwalten mit Claude“](https://makecloudeasy.de/serien/) auf MakeCloudEasy.

Claude Code führt PowerShell auf eurem Rechner aus, mit eurer Anmeldung und mit Regeln, die ihr selbst festlegt. Lesen läuft über eine App mit reinen Leserechten. Änderungen laufen über eine zweite App, nur nach Probelauf und ausdrücklicher Freigabe.

![Architektur](docs/bilder/m365claude-t1-architektur-v2.webp)

## Inhalt

| Ordner | Inhalt | Teil |
|---|---|---|
| `setup/` | Voraussetzungen prüfen, Graph PowerShell und Claude Code installieren | 2 |
| `vorlage/` | `CLAUDE.md` mit Projektregeln und `.claude/settings.json` mit Berechtigungen und Hook | 2, 3 |
| `downloads/` | ZIP-Dateien aus den Blogartikeln | 2 |
| `skills/m365-verbinden/` | Nur lesend mit Microsoft Graph verbinden und Konto, Rollen und Rechte prüfen | 2 |
| `skills/m365-aendern/` | Änderungen mit Ist-Stand, Plan, -WhatIf, Freigabe, Protokoll und Rückweg | 3 |
| `vorlage/.claude/hooks/` | Hook, der Skripte mit `Remove-*` oder `Clear-*` vor dem Ausführen blockiert (Ausnahme: Mitgliedschaft oder Besitz entfernen) | 3, 4 |
| `skills/m365-onboarding/` | Benutzer anlegen mit Manager, Gruppen, Lizenz und Temporary Access Pass | 4 |
| `skills/m365-offboarding/` | Konto sperren, Sitzungen widerrufen, Lizenzen und Gruppen entziehen, mit Rückweg, ohne Löschen | 4 |
| `skills/m365-gruppen-pflegen/` | Mitglieder und Besitzer pflegen, dynamische Gruppen anlegen | 4 |
| `skills/m365-gaeste/` | Gästebericht mit inaktiven Gästen und offenen Einladungen, Gäste einladen und sperren | 5 |
| `skills/m365-adminrollen/` | Bericht über Adminrollen mit PIM, phishing-resistenter MFA und letzter Anmeldung, nur lesen | 5 |
| `skills/m365-lizenzbericht/` | Lizenzbericht mit Befunden je Konto, auf Wunsch mit eigenen Preisen, nur lesen | 6 |
| `skills/m365-lizenzen-zuweisen/` | Lizenzen über Gruppen zuweisen und entfernen, doppelte direkte Zuweisungen entfernen | 6 |

Weitere Skills folgen mit den nächsten Teilen der Serie.

## Serienplan

| Teil | Thema |
|---|---|
| 1 | Grundlagen, Werkzeuge und Grenzen |
| 2 | Claude Code einrichten, nur lesend |
| 3 | Änderungen mit Freigabe, Protokoll und Sperre gegen Löschen |
| 4 | Benutzer-Lebenszyklus: Onboarding, Offboarding, Gruppen |
| 5 | Gäste und Adminrollen |
| 6 | Lizenzen |
| 7 | Conditional Access und MFA |
| 8 | Anmeldungen und Sicherheit |
| 9 | Exchange Online |
| 10 | Teams und SharePoint |
| 11 | Intune |
| 12 | Betrieb: Tenant-Check, Audit, MCP, Skills im Team verteilen |

## Schnellstart

1. Repository herunterladen oder klonen.
2. Inhalt von `vorlage/` in einen leeren Projektordner kopieren, `skills/m365-verbinden` nach `.claude/skills/m365-verbinden`.
3. Eigene App-Registrierung in Entra anlegen: öffentlicher Client mit `http://localhost`, nur delegierte Leserechte für Microsoft Graph, „Zuweisung erforderlich“ aktiv. Anleitung in Teil 2 der Serie.
4. Tenant-ID und die Client-IDs beider Apps in `.claude/skills/m365-verbinden/config.json` eintragen.
5. In einem eigenen PowerShell-7-Fenster einmal anmelden:
   ```powershell
   pwsh -NoProfile -File .claude/skills/m365-verbinden/scripts/Connect-MceGraph.ps1
   ```
6. Im Projektordner `claude` starten und fragen: „Verbinde dich mit unserem Tenant und zeig mir, mit welchem Konto und welchen Rechten du arbeitest.“

## Sicherheit

- Die Skills fragen nur delegierte Leserechte an. Was die App in Entra nicht darf, kann auch Claude nicht.
- `settings.json` sperrt `Remove-*` und `Clear-*`, Befehle wie `Set-*` oder `New-*` laufen nur nach Rückfrage.
- Tragt keine Geheimnisse in Dateien dieses Repositorys ein. Tenant-ID und Client-ID sind keine Geheimnisse, gehören aber in eure eigene Kopie, nicht in einen öffentlichen Fork.
- Probiert alles zuerst in einem Test-Tenant aus. Nutzung auf eigene Verantwortung.

## Lizenz

MIT, siehe [LICENSE](LICENSE).
