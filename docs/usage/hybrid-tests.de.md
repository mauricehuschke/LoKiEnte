# Testreihenfolge: Local, HybridRemote und HybridClient

[English](hybrid-tests.md) · [Einrichtung](hybrid-modes.de.md)

Diese Reihenfolge prüft zuerst den GPU-PC allein und erst danach das Zusammenspiel.
GPU-PC: `D:\LoKi` und `D:\LoKi-HybridRemote`. Entwicklungs-PC: `D:\LoKi-HybridClient`.
Die Pfade sind Beispiele; eine bestehende Local-Installation wird weiterverwendet.
Keine Modellverzeichnisse oder Benutzerdaten löschen. Kein Docker/Hyper-V nötig.
Alle Installer und SHA-256-Dateien müssen aus demselben Build `2026.11.30.5` stammen.

## Reihenfolge und Soll-Ergebnisse

| Nr. | Rechner / Aktion | Erwartetes Ergebnis |
| --- | --- | --- |
| 01 | Beide: alle drei Installer gegen ihre SHA-256-Dateien prüfen; verwaltete Fenster schließen. | Prüfsummen stimmen. LM Link auf dem GPU-PC ist vor Local/Host-Provisionierung offline oder online (nicht verbindend/trennend). |
| 02 | GPU-PC: Local mit Configure und vollständiger Abnahme provisionieren; danach über seine Desktopverknüpfung starten. | Jede Modellrolle besteht; echte Datei-Lese-/Tool-/Kilo-Antworten und sichtbare Abschlussbestätigung bestehen. Projektauswahl funktioniert. |
| 03 | GPU-PC: Local-Fenster schließen und Local ausdrücklich stoppen. | Eigener Router und eigene Modelle beendet; Dateien/Projekte bleiben erhalten. |
| 04 | GPU-PC: HybridRemote in getrenntem Verzeichnis mit Configure und vollständiger Abnahme provisionieren. | Dieselbe Toolkette und Modellabnahme bestehen; Local-Profil und Projekte bleiben erhalten. Abnahmefenster danach schließen. |
| 05 | GPU-PC: HybridRemote starten, LM-Link-Anmeldung/Kopplung bei Bedarf abschließen. Noch einmal HybridRemote starten. | `hybrid-host.json` entsteht mit Gerätekennung und verifizierten Rollen. Wiederholungsstart verwendet den aktiven Host weiter. |
| 06 | GPU-PC: während HybridRemote läuft Local starten. | Start wird vor Modell-/Editorstart verständlich abgelehnt; HybridRemote bleibt aktiv. |
| 07 | Client: Hostmanifest kopieren, Geräte koppeln, HybridClient mit Configure und vollständiger Abnahme installieren. | Kein lokales NVIDIA erforderlich; alle Coding-/Reviewrollen laufen auf genau dem gebundenen Host. Reale Kilo-Abnahme besteht. |
| 08 | Client: über Desktop starten; Rollen wechseln; Git-Projekt wählen/klonen/reparieren; eine kleine prüfbare Kilo-Aufgabe durchführen. GPU-PC: währenddessen erneut HybridRemote starten. | Projektdateien und Tools arbeiten auf dem Client; Codinginferenz bleibt remote. Host-Wiederholungsstart unterbricht keine Anfrage. |
| 09 | GPU-PC: bei aktivem Client Host-Stopp versuchen. | Fremde/aktive Clientinstanzen werden nicht entladen. Anschließend Clientfenster schließen, Client stoppen und danach Host stoppen. Erst dann Local starten. |
| 10 | GPU-PC: bei aktivem Local HybridRemote starten; danach die aktive Betriebsart stoppen und beide Verknüpfungen nahezu gleichzeitig starten. | In beiden Richtungen keine parallelen Betriebsarten; beim Startrennen genau eine aktive Reservierung. Keine laufende Instanz wird verdrängt. |
| 11 | Wieder HybridRemote und Client aktivieren. Nur im Testlauf Hostverbindung unterbrechen; neue Clientanfrage auslösen. Verbindung wiederherstellen und Client geordnet neu starten. | Begrenzter, verständlicher Verbindungsfehler; kein lokaler Coding-Fallback, kein unbegrenztes Warten. Nach Wiederherstellung wieder echte Inferenz. |
| 12 | Client stoppen. Mit Kopien des Manifests falsche Gerätekennung, fehlenden Modellpfad und unzulässige Kontext-/Ausgabelimits testen. Auch eine fremde geladene Instanz/mehrdeutige Modellkopie prüfen. | Falsche Bindung/Datei/Limits führen zum Abbruch; fremde Modelle und Originalmanifest bleiben unverändert. Danach Originalmanifest verwenden. |
| 13 | Client: nach Stopp erneut mit Keep und SkipAcceptanceTest provisionieren, anschließend mit Configure und vollständiger Abnahme. Host ebenfalls nach Client-/Host-Stopp erneut provisionieren. | Keep aktiviert keine Modelle/Link und erfindet keine neuen Prüfergebnisse. Configure aktiviert den Client-Link selbst. Eigene Einstellungen, Projekte und vorhandene Modellgewichte bleiben erhalten. |
| 14 | Client: OnDemand einrichten; einmal ohne Indexstart und einmal mit `-StartIndexing` starten. Danach Automatic einrichten und vollständig abnehmen. | Nur lokale CPU-Embeddings werden zusätzlich geladen; keine lokale Codinginferenz. Embedding-/LanceDB-Schreib-/Suchprüfung besteht; RAM-Reserve bleibt bestehen. |
| 15 | Nur mit Testprojekt und ohne aktive Aufgabe: einen konkret identifizierten verwalteten Prozess unerwartet beenden und erneut starten. Danach normal stoppen. | Beendete Prozessreservierungen verfallen; überlebende Router/Editoren und aktiviertes Hybrid-Link bleiben geschützt. Keine fremden Prozesse werden beendet. |

Ein absichtlich ausgelöster Negativfall gilt als geprüft, wenn der erwartete
Abbruch ohne fremde Änderungen beobachtet wurde. Der abgebrochene Installerlauf
selbst bleibt `INCOMPLETE`/`FAIL`/`BLOCKED` und wird nicht zu einer bestandenen
Provisionierung umgedeutet. Bei unerwartetem Fehler zuerst Bericht sichern und
diesen Schritt reparieren, bevor spätere Positivschritte als bestanden gelten.

## Befehle für die positiven Erstinstallationen

Öffne PowerShell vor jedem Provisionierungsbefehl im gewünschten Installationsordner
der jeweiligen Rolle auf dem entsprechenden Rechner und lege den Installer dort ab.
Die Befehle wählen ausdrücklich das aktuelle Verzeichnis. Die Start-/Stoppbefehle
verwenden die oben genannten Beispielpfade; passe sie an deine Ordner an.
`-SilentMode` bestätigt den Installationsstart; Workspace Trust, LM-Link-Anmeldung
und die tatsächliche sichtbare Kilo-Abschlussantwort bleiben deine Entscheidungen
bzw. Beobachtungen. Eine fehlende Beobachtung ist keine bestandene Abnahme.

GPU-PC, Schritt 02:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Provision-LoKiEnte.ps1 -InstallRoot (Get-Location).Path -ModelAction Configure -ModelMode Dual -IncludeFastModel -AllowPartialGpuOffload -IndexingMode Off -UpdatePolicy lts -UseRecommendedModelsBasedOnGPU -SilentMode -WorkspaceTrust -RunAcceptanceTest
```

Schritt 03:

```powershell
pwsh -NoProfile -File D:\LoKi\app\Stop-LoKiEnte.ps1
```

GPU-PC, Schritt 04:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Provision-LoKiEnte-HybridRemote.ps1 -InstallRoot (Get-Location).Path -ModelAction Configure -ModelMode Dual -IncludeFastModel -AllowPartialGpuOffload -IndexingMode Off -UpdatePolicy lts -UseRecommendedModelsBasedOnGPU -SilentMode -WorkspaceTrust -RunAcceptanceTest
```

Schritt 05, nach Schließen des Abnahmefensters:

```powershell
pwsh -NoProfile -File D:\LoKi-HybridRemote\app\Start-LocalAI.ps1
```

Lass den Host laufen. Übertrage `D:\LoKi-HybridRemote\hybrid-host.json` neben
`Provision-LoKiEnte-HybridClient.ps1` auf den Client. Client, Schritt 07:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Provision-LoKiEnte-HybridClient.ps1 -InstallRoot (Get-Location).Path -ModelAction Configure -IndexingMode Off -UpdatePolicy lts -SilentMode -WorkspaceTrust -RunAcceptanceTest
```

Prüfe Client Configure auch mit externem `-RemoteManifestPath 'C:\Transfers\hybrid-host.json'`
ohne ausdrückliche Gerätekennung: ausdrücklicher Pfad vor danebenliegender Datei,
diese vor altem gespeichertem Pfad, gespeicherter Pfad ohne danebenliegende Datei.
Ungültige gewählte Dateien oder abweichende gespeicherte Gerätekennung müssen vor
Modelländerungen stoppen.

Normaler Stopp und Wechsel, Schritt 09:

```powershell
# Zuerst auf dem Client, nach Schließen seiner verwalteten Fenster:
pwsh -NoProfile -File D:\LoKi-HybridClient\app\Stop-LoKiEnte.ps1
# Erst danach auf dem GPU-PC:
pwsh -NoProfile -File D:\LoKi-HybridRemote\app\Stop-LoKiEnte.ps1
pwsh -NoProfile -File D:\LoKi\app\Start-LocalAI.ps1
```

Schritt 13 auf dem gestoppten Client, zunächst ohne neue Laufzeitabnahme:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Provision-LoKiEnte-HybridClient.ps1 -InstallRoot (Get-Location).Path -ModelAction Keep -IndexingMode Off -UpdatePolicy lts -SilentMode -SkipAcceptanceTest
```

Danach Schritt 07 wiederholen. Für Schritt 14 denselben Configure-Befehl mit
`-IndexingMode OnDemand`, später `-IndexingMode Automatic` verwenden. Für den
OnDemand-Start mit Indexierung:

```powershell
pwsh -NoProfile -File D:\LoKi-HybridClient\app\Start-LocalAI.ps1 -StartIndexing
```

Die einmalige Kilo-Projektfreigabe für Indexierung erteilen und den Abschluss der
Indexierung abwarten. Automatic ersetzt diese Zustimmung nicht.

Vor jeder erneuten Provisionierung die verwalteten Fenster schließen. LM Link darf
beim Wechsel zu Local aktiviert bleiben; Instanzen anderer Peers werden ignoriert.
Eine Instanz mit Gerätekennung, die nicht zu einem gelisteten Peer gehört, oder eine
fremde lokale Instanz wird nicht stillschweigend beendet.

## Nachweise je Schritt

| Datei / Anzeige | Nachweis |
| --- | --- |
| `provisioning-report.json` je Installationswurzel | Neuer Lauf mit Buildversion, Betriebsart, Parametern, Umgebung, Fehlern und Modellprüfungen. Bei Erstinstallation/Configure aktuelle Zeit prüfen. |
| `diagnostics/toolchain/latest.json` und `latest.junit.xml` | Tatsächliche vollständige Abnahme. Nur `PASS` einschließlich erforderlicher sichtbarer Kilo-Antwort zählt. Frühere Berichte nicht für einen neuen Lauf verwenden. |
| `runtime/link-logs`, `runtime/model-pool.json`, `runtime/router-events.jsonl` | Gebundene Gerätekennung, eigene Instanzen, exakte Dateien/Varianten und beobachtete Remoteanfragen. |
| GPU-PC: LM-Studio-Modell-/GPU-Anzeige während Clientanfragen | Inferenz läuft auf dem vorgesehenen GPU-PC. Eine Hardwareinventur allein beweist keine GPU-Ausführung. |
| `runtime/embedding-status.json` und Abnahmefälle für Embedding/LanceDB | Lokales CPU-Embedding und echte Index-Schreib-/Suchfunktion bei aktivierter Indexierung. |
| `workspaces.json`, eigene Einstellungen und Testprojekt | Getrennte Profile und Erhalt eigener Daten nach Wiederinstallation/Moduswechsel. |

Berichte vor erneuter Provisionierung unter einem eigenen Testlaufnamen lokal
kopieren, da `latest` weitergeschrieben wird. Sie können lokale Pfade/Projektdaten
enthalten. Alle offenen, blockierten oder fehlgeschlagenen Fälle bleiben im
Abnahmeprotokoll sichtbar. Erst nach erfolgreichen Zieltests folgt ein PR/Release.
