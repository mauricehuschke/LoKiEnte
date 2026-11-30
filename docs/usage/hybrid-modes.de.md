# Lokale und hybride Betriebsarten

[English](hybrid-modes.md) · [Nutzungsreferenz](README.de.md)

Dieser Branch erzeugt drei eigenständige Installer aus demselben Quellpaket.
Die Hybridvarianten benötigen vor einer Veröffentlichung die Abnahme auf beiden Windows-PCs.
[Geordnete Zieltests](hybrid-tests.de.md) nach Übertragung der aktuellen Installer durchführen.

| Installer | Aufgabe | Standardverzeichnis |
| --- | --- | --- |
| `Provision-LoKiEnte.ps1` | Lokale Entwicklung und Inferenz | Aktuelles PowerShell-Arbeitsverzeichnis |
| `Provision-LoKiEnte-HybridRemote.ps1` | GPU-PC stellt Modelle über LM Link bereit | Aktuelles PowerShell-Arbeitsverzeichnis |
| `Provision-LoKiEnte-HybridClient.ps1` | Entwicklungs-PC nutzt die gebundene Remote-GPU | Aktuelles PowerShell-Arbeitsverzeichnis |

Öffne PowerShell vor jedem Befehl im gewünschten Installationsverzeichnis. Die
Beispiele verwenden ausdrücklich `-InstallRoot (Get-Location).Path`. Das gilt auch,
wenn der Installer woanders liegt; gib dann hinter `-File` seinen vollständigen Pfad
an. Verwende je Rolle einen eigenen Ordner. Die Start-/Stoppbefehle unten nehmen
beispielhaft `D:\LoKi-HybridRemote` und `D:\LoKi-HybridClient` an; passe sie an deine Ordner an.

Alle Rollen installieren dieselbe Toolkette aus Git, Node, curl, ripgrep, VS Code,
Kilo und LM Studio. Jede Installation besitzt eine eigene Identität, verwaltete
Profile, Projekte, Laufzeitdaten, Sicherungen, Berichte und Desktopverknüpfung.
Basisprogramme und das LM-Studio-Modellverzeichnis behalten ihre Standardpfade.
Bestehende Installationen bleiben Local. Ein Installationsverzeichnis kann nicht
auf eine andere Rolle umgestellt werden.

**Pro PC darf nur eine Installation gleichzeitig laufen.** Local und HybridRemote
können in getrennten Verzeichnissen auf dem GPU-PC liegen. HybridRemote und der
zugehörige Client laufen auf unterschiedlichen PCs. Provisionierung, Start, Abnahme
und Modellcontroller reservieren den PC vor Änderungen an Modellen oder Werkzeugen.
Prozessidentitäten enthalten die Erstellungszeit; eine wiederverwendete PID hält
keine alte Sperre aufrecht. Gleichzeitige Starts werden serialisiert. Nicht lesbare
Prozessdaten, unzugängliche oder beschädigte Koordinationsdaten verhindern den Start.
Es werden keine Prozesse beendet, um Platz zu schaffen. Aktiviertes LM Link
verhindert außerdem lokalen Modellstart und Configure.

## GPU-PC vorbereiten

LM Link bleibt während Provisionierung und lokaler Host-Abnahme deaktiviert:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Provision-LoKiEnte-HybridRemote.ps1 -InstallRoot (Get-Location).Path -ModelMode Dual -ModelAction Configure -IndexingMode Off -UseRecommendedModelsBasedOnGPU -SilentMode -RunAcceptanceTest
```

Ersteinrichtung von LM Studio und Konto-/Gerätekopplung für LM Link führst du selbst
durch. Die bestehenden Hardware-, exakten Datei-, Inferenz-, Tool-Call- und echten
Kilo-Abnahmen bleiben erhalten. Übersprungene oder blockierte Prüfungen gelten als
ungeprüft. Schließe anschließend das verwaltete Abnahmefenster. Starte **LoKiEnte
HybridRemote** oder:

```powershell
pwsh -NoProfile -File D:\LoKi-HybridRemote\app\Start-LocalAI.ps1
```

Der Host stoppt seinen eigenen unbeschäftigten Router und entlädt ausschließlich
eigene, verifizierte und unbeschäftigte Modellinstanzen. Anschließend aktiviert er
LM Link und exportiert `D:\LoKi-HybridRemote\hybrid-host.json` mit Gerätekennung und
verifizierten Modellrollen. Er öffnet keinen Editor und keine Projektauswahl.
Die Hostreservierung bleibt bis zum ausdrücklichen erfolgreichen Stopp bestehen,
auch wenn für eine Verbindung zunächst Anmeldung oder Zugangsreparatur nötig ist.
Ein erneuter Start des aktiven Hosts erhält verbundene Clients und ihre Modelle.

## Entwicklungs-PC vorbereiten

Installiere/initialisiere LM Studio auf diesem PC. Melde dich
an und kopple beide Geräte. Übertrage `hybrid-host.json` mit deinem üblichen
Dateitransfer auf den Client. Die Modellfreigabe über LM Link überträgt weder
LoKiEnte-Projektdateien noch dieses Manifest. Verwende die genaue Gerätekennung
aus dem Manifest:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Provision-LoKiEnte-HybridClient.ps1 -InstallRoot (Get-Location).Path -ModelAction Configure -RemoteDeviceIdentifier 'Geraetekennung-aus-dem-Hostmanifest' -RemoteManifestPath C:\Transfers\hybrid-host.json -IndexingMode Off -SilentMode -RunAcceptanceTest
```

Der Client übernimmt die bereits geprüfte Modellauswahl des Hosts. Er benötigt
keine lokale NVIDIA-GPU, lädt keine lokalen Codingmodelle herunter und berechnet
keine Empfehlungen aus lokalem RAM/VRAM. Übergib keine lokalen GPU-Empfehlungs- oder
Offloadschalter. Hybridrollen benötigen Dual. HybridClient unterstützt Off,
OnDemand und Automatic: Nur das geprüfte Embedding läuft lokal auf der CPU,
mit RAM-Prüfung des Clients und derselben Embedding-/LanceDB-Abnahme wie Local.
Configure und normaler Start aktivieren das bereits gekoppelte Link automatisch.
Fehlende Anmeldung/Freigabe und Verbindungsfristen erzeugen ausdrückliche Fehler.
Keep übernimmt gespeicherte Modell-/Indexkonfiguration ohne Modell-/Linkstart
oder Downloads; eine ausdrücklich angeforderte Live-Abnahme startet die Laufzeit separat.
`-AuditOnly` prüft die lokalen Werkzeuge des Clients und kennzeichnet lokale GPU-/
Modellprüfungen als nicht zutreffend. Remote-Gerät, -Modelle und -Inferenz bleiben ungeprüft.

API und Router bleiben auf dem Client unter Loopback erreichbar, standardmäßig
`127.0.0.1:1234/1235`. LM Link transportiert die Inferenz zum gebundenen Gerät.
Es wird kein öffentlicher Port geöffnet. Der Client prüft für jede Remoterolle
Chat, Tool Call und Tool-Ergebnis-Rücklauf selbst und nutzt anschließend dieselbe
echte VS-Code-/Kilo-Abnahme im verwalteten Profil wie Local. Beim normalen Start
bleiben Projektauswahl, Git-Clone/-Reparatur und der Desktopstarter ohne Konsole
erhalten. Dabei wird das bereits eingerichtete LM Link vor der Verbindung aktiviert.

**Kein lokaler Fallback.** Jede Anfrage prüft den gebundenen Peer und die genaue
Remotedatei/-variante. Danach werden Gerät, Kontext und Parallelität der geladenen
Instanz geprüft. Der Router kontrolliert die vom Controller gemeldete Gerätekennung
zusätzlich. Offlinegeräte, fehlende Dateien, geänderte Varianten sowie beschäftigte
oder fremde Instanzen führen zum Abbruch. Da `lms load --exact` bei identischen
Dateipfaden über mehrere Geräte den ersten Treffer lädt, wird diese Mehrdeutigkeit
vor dem Laden abgelehnt. Beseitige sie ausdrücklich; das bevorzugte Gerät allein
behebt sie für diesen CLI-Pfad nicht zuverlässig.

## Vor dem Moduswechsel stoppen

Schließe die verwalteten VS-Code-Fenster der aktiven Installation und beende ihre Modellarbeit:

```powershell
pwsh -NoProfile -File D:\LoKi-HybridClient\app\Stop-LoKiEnte.ps1
# Auf dem GPU-PC, nachdem die Clients gestoppt wurden:
pwsh -NoProfile -File D:\LoKi-HybridRemote\app\Stop-LoKiEnte.ps1
```

Beim Verlassen von Local verwendest du denselben Befehl mit dessen Installationspfad.
Stopp lehnt laufende verwaltete Editorfenster und fremde, beschäftigte oder ungeprüfte
Modellinstanzen ab. Router werden über den geschützten Shutdown beendet, eigene
Modelle gezielt entladen und bei Hybrid LM Link deaktiviert. Ein aktiver Client
muss vor seinem Host stoppen. Danach kannst du die andere Installation normal starten.
Das Schließen einer Konsole reicht bei laufendem Router oder aktiver Hostreservierung
nicht aus. Nach einem Absturz verfallen Reservierungen beendeter Prozesse; überlebende
Router/Editoren und eine aktive Hostreservierung sperren den Wechsel weiterhin.
Beschädigte Koordinationsdaten müssen geprüft werden, statt sie einfach zu löschen.
Auch HybridClient reserviert die Linkaktivierung vor dem Einschalten. Ein Absturz
während des Starts gibt den PC damit nicht unbemerkt für eine andere Betriebsart frei.
Verwende seinen Stoppbefehl.

`provisioning-report.json` enthält Betriebsart und Modell-/Gerätenachweise.
Berichte, `installation-mode.json`, `hybrid-host.json` und Laufzeitdaten bleiben
lokal und sollten vor Weitergabe geprüft werden. Docker oder Hyper-V werden nicht benötigt.

Herstellerreferenzen: [LM-Link-APIs](https://lmstudio.ai/docs/developer/core/lmlink),
[CLI-Linkstatus](https://lmstudio.ai/docs/cli/link/link-status),
[CLI-Ladeimplementierung](https://github.com/lmstudio-ai/lms/blob/7793014a3dc27ca2716c9ebc763b22e278c3bc1b/src/subcommands/load.ts).
