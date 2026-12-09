# LoKiEnte Browser-first — verbindliche Zielspezifikation

[English](SSOT.md)

**Status:** Zielspezifikation; die Browserarchitektur ist noch nicht implementiert oder auf einem Zielrechner abgenommen.  
**Geltung:** Produktvision, Architektur, Migrationsetappen und Abnahmekriterien für die Umstellung von LoKiEnte auf einen lokalen Browserdienst.  
**Stand:** 9. Dezember 2026

Dieses Dokument ist die verbindliche Grundlage für die Browserumstellung. Es
beschreibt das gewünschte System, nicht den aktuellen Implementierungsstand.
Abweichungen, gelöste offene Punkte und bestandene Abnahmen werden in späteren
Änderungen dieses SSOT nachvollziehbar aktualisiert. Der vorhandene Desktopbetrieb
bleibt während der Migration verfügbar, bis die neue Oberfläche die festgelegten
Kriterien erfüllt.

## 1. Vision

LoKiEnte startet einen lokalen, vom angemeldeten Benutzer kontrollierten Server
und öffnet die Verwaltungsoberfläche im Browser. Provisionierung, Projektwahl,
Systemstatus, Einstellungen, Updates, Diagnose und Arbeitsabläufe werden über
diese Oberfläche bedient.

Die LoKiEnte-Verwaltung und die aktuelle Projektarbeit sind zwei Ansichten
desselben Studios:

- Die Verwaltung richtet die Installation ein, zeigt Betriebsbereitschaft und
  Berichte an und bietet kontrollierte Aktionen für Werkzeuge, Modelle und Updates.
- Jede Projektansicht öffnet eine eigene Code-OSS-Webworkbench mit Kilo Code.
  Sie nimmt den größten Teil der verfügbaren Fläche ein.
- Eine LoKiEnte-Navigationsleiste wechselt zwischen Verwaltung und Projekten.
  Mehrere Projektworkbenches können gleichzeitig geöffnet und unabhängig
  gewechselt werden.
- Der Browser ist die Arbeitsoberfläche; VS Code als separates Desktopprogramm
  ist kein Bestandteil des endgültigen Startablaufs.

Das Ziel ist keine lose Webseite vor einem Editor. LoKiEnte bleibt für
Provisionierung, Modellrouter, geprüfte Kilo-Konfiguration, Projektverwaltung,
Abnahme, Diagnose und Updates verantwortlich. Code-OSS stellt die editierbare
Entwicklungsworkbench bereit.

## 2. Bestätigte Produktentscheidungen

| Entscheidung | Verbindliche Richtung |
|---|---|
| Browserzugriff | Nur lokal auf dem provisionierten Rechner; Standardbindung an Loopback, kein LAN-Zugriff |
| Erster Start | Ein kleiner PowerShell-Bootstrap startet die lokale Verwaltungsoberfläche und öffnet den Browser |
| Projekte | Mehrere gleichzeitig geöffnete Projekte mit je eigener Workbench-Sitzung und eigener LoKiEnte-Ansicht |
| Erste Umsetzungsetappe | Browserdienst, Verwaltungsrahmen und Code-OSS/Kilo-Workbench pro Projekt |
| Übergang | Bisherigen Desktopstart parallel behalten, bis Browserbetrieb und Migration abgenommen sind |
| Betriebsarten | Local, HybridRemote und HybridClient werden gemeinsam in die Zielarchitektur überführt |

Die vorhandene Bedeutung der Betriebsarten bleibt dabei erhalten, solange keine
eigene, geprüfte Migrationsentscheidung sie ändert. Eine „Neugestaltung“ bedeutet
nicht, dass lokale Modellprüfungen, Hybridbindungen, Projektzustand oder
Sicherheitsregeln entfallen.

## 3. Produktvertrag

1. Provisionierung und Verwaltung laufen im Browser, die autorisierten
   Systemaktionen jedoch ausschließlich im lokalen Backend.
2. Der Browser erhält keine beliebige Shell, keine uneingeschränkte
   Dateisystem-API und keine Modell-/Router-Steuergeheimnisse.
3. Code-OSS ist ein lokaler VSCodium/Code-OSS-Webhost. Kilo Code muss in dessen
   Workbench für jedes Projekt nachweisbar laufen; ein erfolgreicher Download
   oder eine installierte Extension allein genügt nicht.
4. Projektdateien, registrierte Projektpfade, LoKiEnte-Aufgaben,
   Workspace-Konfigurationen, Prüfberichte, Routereinstellungen und
   Hybridbindungen bleiben bei Updates erhalten.
5. Jede Projektworkbench hat getrennte Sitzungs- und Workspace-Daten. Eine
   Sitzung darf nicht versehentlich das Profil oder Projekt einer anderen
   Installation übernehmen.
6. Local, HybridRemote und HybridClient behalten ihre Modell- und
   Gerätezuordnung. HybridClient erhält keinen lokalen Modell-Fallback.
7. Fehler, übersprungene und blockierte Prüfungen bleiben sichtbar und werden
   nicht als erfolgreicher Start oder PASS dargestellt.
8. Ein Update wird erst aktiv, wenn Artefakte, Konfiguration und
   Startbereitschaft geprüft wurden. Ein fehlgeschlagenes Update lässt die
   bisherige funktionsfähige Installation verfügbar.
9. Browser schließen beendet nicht still laufende Provisionierungs- oder
   Projektaufgaben. Geordnetes Beenden und Wiederanlauf haben explizite Zustände.
10. „Nur lokal“ ist eine Netzgrenze, kein vollständiger Schutz vor einer
    bösartigen Webseite oder einem lokalen Prozess. API-Prüfungen bleiben nötig.

## 4. Bedienoberfläche

### 4.1 Studio-Rahmen

Der Rahmen stellt stets die LoKiEnte-Verwaltung und die geöffneten Projekte dar.
Ein Anwender kann zwischen ihnen wechseln, ohne Projektfenster zu schließen.
Beim Wechsel zurück zu einer Projektansicht bleibt deren Workbench erhalten.

Die Verwaltungsansicht umfasst:

- Start-/Bereitschaftsübersicht mit verständlichem Zustand und letzter Prüfung.
- Projektkatalog mit Öffnen, Hinzufügen, Suchen, Klonen und Pfadreparatur.
- Provisionierung und erneute Einrichtung mit Fortschritt, Einzelschritten,
  Fehlerursache und sicherem Wiederholen.
- System- und Betriebsarteinstellungen einschließlich Local/Hybrid-Rolle,
  Modellpool, Indexierung und gespeicherter Update-Richtlinie.
- Werkzeug-/Modellinventar, Versionsnachweise, Speicherorte und Diagnoseberichte.
- Update, Reparatur, Rollback und kontrolliertes Beenden.

Änderungen an Hardware, Pfaden, Tokens, Betriebssystem oder Gerätekopplung
werden im lokalen Backend ausgeführt. Die Oberfläche zeigt exakt an, was die
Aktion ändert, welche Dateien sie verwaltet und welche Zustimmung erforderlich ist.

### 4.2 Projektansichten und parallele Workbenches

Jedes geöffnete Projekt erscheint als eigene LoKiEnte-Ansicht. Darin ist
Code-OSS/Kilo der primäre Arbeitsbereich. Die LoKiEnte-Leiste ermöglicht den
Wechsel zur Verwaltung oder zu einem anderen Projekt. Ein paralleler
Workbench-Prozess pro offenem Projekt ist die bevorzugte Umsetzung, sofern
Zielrechner- und Kilo-Tests Ressourcenverbrauch sowie Prozessisolierung bestätigen.

Projektsitzungen müssen unabhängig sein:

- eindeutige Sitzungs-ID, Loopback-Port und Code-OSS-Basispfad;
- projektspezifischer Workspace und persistente Benutzer-/Workbench-Daten;
- nur für diese Sitzung gültiges Verbindungstoken;
- keine Weitergabe von Token oder Cookies zwischen Workbenches;
- expliziter Status: startet, bereit, beendet oder fehlgeschlagen;
- Schließen eines Projekts beendet nur dessen verwaltete Workbench;
- Studio-Stopp beendet alle von dieser Studioinstanz gestarteten Workbenches,
  nicht beliebige VS-Code-Prozesse des Benutzers.

Nach Browser- oder Serverneustart bleiben Projektregistrierung und
Workbenchdaten erhalten. Eine frühere Oberfläche darf nach Wiederanlauf nicht
als noch laufend angezeigt werden, wenn ihr Prozess nicht mehr lebt.

### 4.3 Berechtigungen und Benutzeraktionen

Kilo behält die LoKiEnte-Verwaltung, Regeln, Modellkonfiguration und
Werkzeugrichtlinien. Der Wechsel zu Code-OSS darf die wirksame
Kilo-Konfiguration nicht lockern. Kilo-KI-Akzeptanz, Workflow-Tools,
Dateisuche, Routerverbindung und die tatsächliche Extension-Registrierung
werden für die neue Workbench erneut geprüft.

Öffnen eines Projekts bedeutet nicht automatisch, dass dessen Inhalte ins Netz
übertragen werden dürfen. Vorhandene Web-/Workspace-Freigaben, E.T.-Prüfungen,
Kilo-Permissions und Genehmigungsgrenzen bleiben erhalten. Nur die
Oberflächenintegration ändert sich.

## 5. Zielarchitektur

### 5.1 Getrennte Laufzeitebenen

| Ebene | Verantwortung |
|---|---|
| Bootstrap | Startet die installierte Anwendung; bleibt möglichst klein, prüfbar und mit Windows PowerShell 5.1 startbar |
| LoKiEnte-Control-Plane | Lokale Browser-App und API für Status, Projekte, Einstellungen, Provisionierungsjobs, Diagnose und Workbench-Sitzungen |
| Projekt-Workbench | VSCodium/Code-OSS REH-Webserver und Kilo-Extension je Projekt, hinter einer kontrollierten lokalen Verbindung |
| Modell-/Werkzeuglaufzeit | Bestehende LoKiEnte-Router-, LM-Studio-, Indexierungs-, Kilo-CLI- und Werkzeugprozesse |
| Provisionierer | Bestehende PowerShell-Setupmodule, schrittweise durch kontrollierte Backendaktionen aufrufbar |

TypeScript/Node.js mit einer lokal gebauten Weboberfläche ist das bevorzugte
Control-Plane-Modell, weil Node bereits Teil der verwalteten Toolchain ist und
LoKiGans den lokalen HTTP-/Code-OSS-Betrieb nachweist. Es ist eine
Architekturentscheidung für die Umsetzung, keine Behauptung, dass ein solches
Paket schon in LoKiEnte existiert. Abhängigkeiten, Runtime-Version und
Produktionsbuild müssen exakt gepinnt und in der Installationskette
nachgewiesen werden. Die Modellebene bleibt in den vorhandenen LoKiEnte-Modulen;
sie wird nicht in eine neue UI kopiert.

### 5.2 Bootstrap ohne Zirkelschluss

Die erste Provisionierung kann nicht von einem noch nicht installierten
Webserver abhängen. Der freizugebende Einstieg muss daher:

1. die Installer-Prüfsumme prüfen und den bestehenden Windows-Bootstrap starten;
2. die minimal nötige Serverruntime und die gebaute Control Plane aus
   gepinnten, verifizierten Artefakten verfügbar machen;
3. den lokalen Server starten und seine Bereitschaft authentifiziert prüfen;
4. den Browser mit einer lokalen Installations-/Einrichtungsansicht öffnen;
5. Provisionierungsschritte als explizite Jobs an den Backendprozess übergeben.

Der Browser führt keine PowerShell-Skripte aus. Das Backend startet nur
festgelegte Installations-/Wartungsaktionen mit typisierten Eingaben,
protokollierter Job-ID und begrenzten Berechtigungen. Der vorhandene PS-Installer
bleibt während des Übergangs der abgesicherte Bootstrap- und Fallbackpfad.

### 5.3 Loopback, Sitzungen und iframe-Transport

Der Control Plane Server bindet standardmäßig ausschließlich an `127.0.0.1`
beziehungsweise Loopback. Er prüft Host- und Origin-Header, Sitzung,
CSRF-Schutz und erlaubte HTTP-Methoden. Cookies sind Host-only, HttpOnly und
SameSite-geschützt. Unbekannte Hosts, Cross-Origin-Schreibzugriffe und
veraltete/ungültige Sitzungen werden abgelehnt.

Die Workbench wird unter einer kontrollierten LoKiEnte-Route eingebettet.
Workbench-HTTP und WebSocket-Upgrade werden nur an die zugehörige
Code-OSS-Sitzung weitergeleitet. Weiterleitung prüft Basispfad, Sitzung und
Zielhost; generische Proxyziele sind ausgeschlossen. Sitzungstokens gehören
nicht in Referrer, Logs, gemeinsam genutzte URLs oder eine andere Projektansicht.
CSP, Frame-Vorgaben und Clipboard-Berechtigungen werden minimal gehalten.

Loopback allein ist keine ausreichende Browser-Sicherheitskontrolle:
DNS-Rebinding, fremde Webseiten und lokale Prozesse müssen in den Tests
berücksichtigt werden. Für diese Vision wird kein LAN-/Remotezugriff geöffnet.
Späterer Fernzugriff wäre eine gesonderte Produkt- und Sicherheitsentscheidung.

## 6. Know-how aus LoKiGans

Die folgenden Muster sind übertragbare technische Erkenntnisse aus
`D:\Sources\LoKiGans`, insbesondere aus `server/code-oss.ts`,
`server/main.ts`, `ui/CodeOss.tsx`, `server/tool-setup.ts`,
`provision/Artifacts.ps1` und `tests/code-oss-setup.test.ts`. LoKiEnte soll
diese Verträge eigenständig und passend zu seinen bestehenden Modulen
implementieren; die Projekt- und Spiellogik von LoKiGans wird nicht benötigt.

### 6.1 Code-OSS-Webhost

- LoKiGans prüft das VSCodium/Code-OSS-Paket anhand `product.json`,
  `server-main.js`, gebündeltem `node.exe`, Workbench-Dateien und erwarteten
  Built-in-Extensions.
- Der REH-Webhost wird direkt mit der gebündelten Node-Runtime gestartet,
  loopback-gebunden und mit eigenem Port, `server-base-path`,
  `connection-token-file`, `server-data-dir`, `extensions-dir` und
  Default-Workspace konfiguriert.
- Kilo muss als Extension in genau diesem Workbench-Profil geladen und
  funktional geprüft werden. Der LoKiGans-Nachweis für Godot Tools beweist
  nicht automatisch die Kompatibilität der Kilo-Extension.
- Die Code-OSS-Verbindung benötigt neben HTTP auch WebSocket-Weiterleitung,
  cookie-/Pfadisolation und korrekte Redirects. Ein statischer iframe allein
  ist keine funktionierende Integration.

### 6.2 Sitzungs- und Prozesslebenszyklus

- Sitzungen werden anhand des Projekts verwaltet; parallele Start-, Stopp- und
  Schließvorgänge brauchen eigene Locks und idempotente Zustandsübergänge.
- Eine Sitzung gilt erst nach einer authentifizierten HTTP-Antwort mit
  Workbench-Merkmal als bereit. Prozessstart allein reicht nicht.
- Fehlerdiagnostik wird begrenzt gespeichert und Tokens werden vor dem
  Protokollieren redigiert.
- Studio-Stopp beendet gezielt die zugehörigen Workbench-Prozessbäume und
  entfernt deren temporäre Verbindungsgeheimnisse. Fremde Prozesse bleiben
  unangetastet.
- Sitzungsschlüssel, Verbindungsdateien und Startup-Receipts müssen auch nach
  einem Absturz eindeutig einer Installation und Prozessidentität zugeordnet
  werden.

### 6.3 Provisionierung und Systemeinstellungen

- Artefakte haben festgelegte URL, Version, erwartete Größe und SHA-256;
  Beschädigtes wird nicht aktiviert. Downloads und Installationen erhalten
  getrennte Staging- und aktive Pfade.
- Die UI zeigt einen beobachtbaren Jobzustand mit Aktion, Schritt, Fortschritt,
  Ergebnis und Fehler und ermöglicht einen expliziten erneuten Versuch.
- Ein erfolgreiches Setup wird erst nach Paket-, Pfad-, Laufzeit- und
  Workbench-Prüfungen gespeichert.
- Systemeinstellungen verwenden deklarierte Felder und geprüfte
  Konfigurationsschreibvorgänge statt allgemeiner Datei- oder
  Shellzugriffs-APIs.
- Ein erfolgreicher Download, existierendes Verzeichnis oder gespeicherter
  Pfad gilt nicht als Runtime-Abnahme.

### 6.4 Was nicht blind übernommen wird

LoKiGans baut ein anderes Produkt mit eigenen Projekt- und Datenmodellen.
LoKiEnte behält seine bestehenden Kilo-Rollen, Anweisungen, Routerendpunkte,
Modellpool- und Indexierungsprüfungen, E.T.-Kontrollen,
Provisionierungsberichte, Hybridmanifestbindung und Installationskompatibilität.
Code-OSS darf diese Verträge nicht umgehen.

VSCodium, REH-Webhost, Node-Runtime, Kilo-VSIX und deren Lizenz-/Updatekanal
benötigen einen eigenen, datierten und gehashten LoKiEnte-Abhängigkeitsnachweis.
Die LoKiGans-Versionen oder Hashes werden nicht ungeprüft als LoKiEnte-Release
übernommen. Kein Code-OSS- oder Kilo-Update wird aus dem laufenden Studio
spontan nachgeladen.

## 7. Betriebsarten

Die vorhandenen Rollen und Datenflüsse bleiben maßgeblich:

| Rolle | Browser-/Workbench-Verhalten | Modellverhalten |
|---|---|---|
| Local | Lokaler LoKiEnte-Control-Plane-Server; Projekte und parallele Workbenches laufen auf demselben PC | Geprüfte lokale Modelle und Router gemäß aktuellem Pool |
| HybridRemote | Lokale Verwaltungsoberfläche am Host für Status, Provisionierung, Diagnose und kontrolliertes Stoppen; Standardrolle bleibt Modellhost und öffnet nicht ungefragt Projektworkbenches | Verifizierte Modellrollen über LM Link bereitstellen; Hostmanifest bleibt gebunden und lokal geschützt |
| HybridClient | Control Plane, Projekte und Workbenches auf dem Entwicklungs-PC | Ausschließlich gebundene Hostmodelle über LM Link; kein lokaler Modell-Fallback; lokale Indexierung nach bestehender Richtlinie |

Die LoKiEnte-Verwaltungsoberfläche ist bei allen Rollen standardmäßig nur am
jeweiligen Rechner erreichbar. HybridRemote veröffentlicht über den bisherigen
LM-Link-Weg nur die vorgesehenen Modelldienste; die Weboberfläche wird nicht
dadurch im Netzwerk freigegeben.

Start-/Stoppreihenfolge, Rechnerreservierungen, Moduswechsel, Gerätekennung,
Hostmanifest, Tokenverhalten und Konfliktprüfung bleiben erhalten. Ein Client
darf seinen Host nicht ersetzen oder neu binden, nur weil der Host nicht
erreichbar ist. Abweichungen benötigen eine getestete Schema-/Migrationsänderung.

## 8. Einstellungen, Projekte und Datenmigration

### 8.1 Installationseinstellungen

Die Browseroberfläche verwaltet nur bekannte und typisierte Einstellungen:
Installationspfad, Betriebsart, Modell-/Indexprofil, Update-Richtlinie,
Projektregistrierungen, Toolpfade und optionale lokale Anbieterangaben.
Zugangsdaten bleiben lokal in den bestehenden vorgesehenen Umgebungsvariablen
oder einer geeigneten lokalen Zugangsdatenverwaltung. Secrets gehören weder in
URL noch Browser-Local-Storage, Projektdateien, Diagnostik oder Checkpoints.

Änderungen an Modellen, Tokenumgebungsvariablen, Indizierung und Betriebsmodus
werden mit derselben Validierung wie beim bisherigen Provisionierer ausgeführt.
Nur UI-Eingaben abzulegen, ohne die wirksame Kilo-/Router-Konfiguration zu
prüfen, ist kein erfolgreicher Speichervorgang.

### 8.2 Projekte

Bestehende Registrierungen und Workspace-Identitäten bleiben erhalten.
Projektaktionen decken Browse/Öffnen, Git-Projektsuche, Clone in ein neues
Zielverzeichnis und Repair nach Pfadverschiebung ab. Clone überschreibt keine
bestehenden Dateien; URLs dürfen keine eingebetteten Zugangsdaten enthalten.
Repair sichert Index und Workspace vor der Änderung.

Projekte werden nicht still in ein neues Layout verschoben. Ein Migrationsschritt
ordnet Altpfade ihren neuen Sitzungen zu, prüft Repository-/Workspace-Identität
und dokumentiert das Ergebnis. LoKiEnte-Projektregeln und
`.kilocode`-Konfigurationen bleiben an ihrem bisherigen Projektort.

### 8.3 Workbench-Profile

Der bisherige VS-Code-Benutzerordner und dessen persönliche Daten werden nicht
verändert. Neue Code-OSS-Benutzer- und Erweiterungsdaten liegen in
LoKiEnte-eigenen Installationspfaden. Eine Migration kopiert nur ausdrücklich
freigegebene, nicht geheime Einstellungen und Erweiterungsdaten, legt vorher
eine Sicherung an und kann abgelehnt oder wiederholt werden. Native
VS-Code-Datenbanken, Synczustände und globale Sicherheitszustände werden nicht
direkt bearbeitet.

Kilo- und Workflowkonfigurationen bleiben konsistent zwischen CLI, Browser-
Workbench und Acceptance. Bis alle bisherigen Abnahmen auf die neue
Workbench umgestellt sind, bleiben notwendige Kilo-CLI-Checks bestehen.

## 9. Provisionierungs- und Updateablauf im Browser

1. Browseroberfläche liest nur den lokal bestätigten Setupstatus.
2. Nutzer wählt Betriebsart und Modell-/Indexoptionen; unpassende Kombinationen
   werden vor dem Start abgelehnt.
3. Backend prüft Installationsreservierung, vorhandene Profile, Manifestbindung,
   freie Ressourcen und konkurrierende Prozesse.
4. Ein Job führt nur erlaubte PowerShell-Setupaktionen aus; Status und
   redigierte Diagnostik werden lokal fortgeschrieben.
5. Jeder Download wird auf Größe, SHA-256 und bei Bedarf Signatur geprüft.
   Installationen erfolgen in Stagingpfaden.
6. Kilo CLI, effektive Konfiguration, Workbench-Erweiterungen, Router,
   Modellexistenz und vorgesehene Modellprüfungen werden getrennt verifiziert.
7. Erst nach bestandener Prüfkette werden aktive Pfade/Version und
   Installationsbericht aktualisiert.
8. Bei Fehler bleibt der vorherige aktive Stand verfügbar; der Job nennt den
   fehlgeschlagenen Schritt und den sicheren nächsten Versuch.

Die bestehende 48-Stunden-Mindestfrist für Werkzeugupdates, Update-Richtlinien,
Release-Prüfsummen und Berichte bleiben gültig. „Update“ darf nicht unbesehen
die LoKiEnte-Webapp, Code-OSS, Kilo-Extension, Modelle und Nutzereinstellungen
als eine unteilbare Aktion ersetzen. Komponentenstatus und Rückrollpunkte sind
einzeln sichtbar.

## 10. Umsetzungsphasen und Abnahmekriterien

Jede Phase ist ein nutzbarer, überprüfbarer Schritt. Noch nicht migrierte
Funktionen bleiben im vorhandenen Desktopbetrieb verfügbar und werden nicht als
Browserunterstützung beworben.

### Phase 0 — Bestandsaufnahme und Schnittstellen

- Provisionierung, Start/Stopp, Kilo, Modellrouter, Hybrid, Projektverwaltung,
  Workspace-Dateien, Berichte, Sicherheit und Updates inventarisieren.
- Daten-/Prozessverantwortung und übernommene Pfade festlegen.
- Code-OSS-Webhost und Kilo-Kompatibilität mit einem isolierten
  Minimalprojekt prüfen; Version, Extension-Host, Modellrouter und
  WebSocket-Anforderungen dokumentieren.
- Festlegen, welche bisherige Abnahme zuerst in den Browserbetrieb überführt wird.

**Abnahme:** Risiko-/Abhängigkeitsliste, Konfigurationsverträge und Testmatrix
sind versioniert. Die Kilo-Workbench kann auf dem vorgesehenen REH-Webhost
installiert und wirklich aktiviert werden; andernfalls bleibt die Phase
blockiert und es wird kein erfolgreicher Browserstart behauptet.

### Phase 1 — Lokaler Control Plane und Verwaltungsrahmen

- Gepinnter Node-Webserver, lokales UI-Bundle, Start-/Stoppstatus und
  Bereitschaftsprüfung.
- Browserstart über PowerShell-Bootstrap; Loopback- und Sitzungsschutz.
- Verwaltungsansicht mit Zustand, Diagnose und vorhandener Installation;
  keine beliebige Shell oder generische Dateisystemoperation.

**Abnahme:** frischer Serverstart, Browserzugriff, ungültige Origin-/CSRF-
Anfragen, Neustart und sauberer Stopp sind automatisiert geprüft. Fremde
Netzgeräte können die UI nicht erreichen.

### Phase 2 — Eine Code-OSS/Kilo-Workbench

- Geprüftes Code-OSS-REH-Webpaket, Kilo-Extension und getrennte Profile.
- Sessionmanager, Authentifizierung, Bereitschaftsprobe, iframe-Seite,
  HTTP-/WebSocket-Proxy und gezielter Prozessstopp.
- Kilo-Einstellungen, Router, Workflows und Extension-Startnachweis auf die
  neue Workbench übertragen.

**Abnahme:** echtes verwaltetes Projekt öffnet sich im Browser; Kilo antwortet
über den LoKiEnte-Router; nicht authentifizierte Workbenchzugriffe, falsche
Projekte, Prozessabbruch und Studio-Stopp werden korrekt behandelt.

### Phase 3 — Mehrere Projekt-Tabs

- Eigene Sitzung, Benutzer-/Workspace-Daten, Token und Zustand pro Projekt.
- Tabs für Verwaltung und offene Projekte; unabhängig öffnen, wechseln und schließen.
- Verbindungs-/Prozessverluste sind sichtbar; gespeicherte Projektzustände bleiben
  nach Serverneustart rekonstruierbar.

**Abnahme:** mindestens zwei Projekte gleichzeitig öffnen, zwischen ihnen
wechseln, getrennte Kilo-/Workspace-Daten nachweisen und jeweils nur die
ausgewählte Sitzung beenden.

### Phase 4 — Browserbasierte Projektverwaltung

- Registrierte Projekte öffnen, Ordner wählen, Git-Repositories suchen, sicher
  klonen und verschobene Pfade reparieren.
- Bestehende Workspace-, `.kilocode`- und Projektidentitäten migrieren.
- Fehler- und Duplikatfälle sichtbar behandeln, ohne vorhandene Projektdateien
  zu überschreiben.

**Abnahme:** bestehende Registerdaten bleiben erhalten; Suche ist begrenzt;
Clone und Repair haben gezielte Regressionstests und Backupnachweise.

### Phase 5 — Provisionierung im Browser

- Installationsmodus, Modell-/Indexoptionen, Update-Policy und Bestätigungen
  als typisierte Formulare.
- Laufende Jobs, Einzelschritte, Transferfortschritt, Abnahme, Fehler und
  Wiederholen anzeigen.
- Bestehende PowerShell-Routinen kontrolliert orchestrieren, statt ihre
  Modell-/Hardwarevalidierung nachzubauen.

**Abnahme:** Neuinstallation und Reprovisionierung einer vorhandenen
Installation; unterbrochener Download, falscher Hash, belegter Prozess,
ungültige Optionen, Fehlerfortsetzung und erfolgreicher Kilo-/Modelltest.

### Phase 6 — Systemeinstellungen, Diagnose und Updates

- Pfade, Profile, Betriebsart, Laufzeiten, Berichte und Updatezustand im
  Browser verwalten.
- Repair/Rollback und Berichtexport mit Warnung zu lokalen Pfaden/Metadaten.
- Versions-/Komponentenstatus und Zustand jeder aktiven Workbench konsistent
  anzeigen.

**Abnahme:** Einstellungen überstehen App-Neustart und Reprovisionierung;
Rollback erhält Projekte, Einstellungen und Daten; keine Geheimnisse in
Diagnostik oder Browserstorage.

### Phase 7 — HybridRemote und HybridClient

- Host bleibt Modellanbieter mit gebundenem Manifest und bewachtem LM-Link.
- Client verwaltet Browser-Workbench lokal und routet ausschließlich an den
  gebundenen Host.
- Reihenfolge, PC-Reservierung, Manifesttransport, Verbindungsfehler,
  Ausschluss des lokalen Fallbacks und Stopp werden über UI und Backend
  abgebildet.

**Abnahme:** echte Zweirechner-Tests für Hoststart, Manifest, Clientstart,
Modellanfragen, Verbindungsverlust, Hostwechsel, Stoppreihenfolge und
Reprovisionierung. Fehlende Zielrechnernachweise sind BLOCKED/UNVERIFIED,
nicht PASS.

### Phase 8 — Desktopablösung und Release

- Neue Browserinstallation und Upgrades auf Zielrechnern akzeptieren.
- Desktop-Launcher nur nach abgeschlossener Parallelphase optional
  deprecaten; keine Benutzerprofile automatisch löschen.
- Installer und Prüfsummen neu erzeugen, Nutzlast prüfen, Dokumentation und
  Releasehinweise aktualisieren.

**Abnahme:** wiederholbare Neuinstallation, Update, Reparatur, Rollback,
Workbenchbetrieb, Local-/Hybridzielabnahme sowie belegter Erhalt von
Registrierungen, Projekten und persönlichen Einstellungen. Erst dann darf die
Browseroberfläche als Standard und VS Code als ersetzt beschrieben werden.

## 11. Teststrategie

| Ebene | Erforderliche Nachweise |
|---|---|
| Unit | Konfigurationsschema, Projektidentitäten, Session-Locks, Tokenredaktion, Portwahl, Pfad-/Originprüfung, Jobzustände |
| Integrationsprüfung | HTTP-API, CSRF/Origin, WebSocket-Proxy, Kilo-Profil, PowerShell-Job, Update-Staging und Prozessabschluss |
| Browser | Projekt-Tabs, Einstellungen, Status/Fehlerzustände, Neuverbindung, Fokus/Clipboard und iframe-Größe |
| Regression | Bestehende Router-, Hybrid-, Kilo-, E.T.-, Provisionierungs-, Startup- und Projektmigrationstests |
| Ziel-PC | echte Windows x64 Code-OSS/Kilo-Laufzeit, Modellchat, parallele Projekte, Ressourcen, Neustart/Update und Zielabnahmen |
| Release | Installer-Bytes, eingebettete Quellen, Prüfsummen, lokale Statusprüfung und bewahrte Upgrade-Daten |

Mockups oder synthetische Workbenchantworten beweisen weder echte Kilo-Aktivierung
noch Modellrouting. Unit- und Browsertests ersetzen keine echten Windows- und
Zweirechnerabnahmen.

## 12. Migration, Kompatibilität und Rückfall

- Der alte Desktop-Launcher bleibt während der Phasen als klar markierter
  Fallback vorhanden.
- Provisionierungsberichte, `installation-mode.json`, `hybrid-host.json`,
  `toolchain.json`, Modellpool, Routerstatus und Projektregistrierungen werden
  nicht umbenannt oder gelöscht, bevor eine Migration sie gelesen und geprüft hat.
- Neue Datenformate haben Schema-/Versionsangabe, atomare Speicherung,
  Backup und expliziten Rückweg.
- Code-OSS-Nutzerdaten werden getrennt vom vorhandenen VS-Code-Profil gespeichert.
- Rollback schaltet auf eine geprüfte vorige Appversion zurück; es entfernt
  weder Benutzerprojekte noch eigenständig installierte Programme.
- Fehlgeschlagene Migrationen lassen den alten Startpfad verfügbar und melden
  exakt, welche Daten unangetastet blieben.

## 13. Offene Nachweise und Sperrpunkte

Folgende Punkte bleiben bis zu tatsächlichen Tests offen und dürfen nicht als
gelöst dokumentiert werden:

1. Kilo-Extension-Aktivierung und vollständige Kilo-Workflowfähigkeit auf dem
   konkret gepinnten VSCodium/Code-OSS REH-Webhost.
2. Unterstützte Kilo-Extension-Quelle, Updatekanal, Lizenz-/Vertriebsbedingungen,
   Abhängigkeiten und feste Prüfsummen.
3. Echter WebSocket-/Redirect-/Cookie-Transport der installierten
   Code-OSS-Version innerhalb der geplanten LoKiEnte-Route.
4. Korrektes Beenden des vollständigen, eindeutig zugeordneten
   Workbench-Prozessbaums unter Windows ohne Beenden fremder Prozesse.
5. Speicher- und Ressourcenverhalten bei mehreren offenen Code-OSS/Kilo-Projekten.
6. Design der ersten PowerShell-Bootstrapoberfläche ohne ungesicherte
   Zwischeninstallation oder widersprüchliche gleichzeitige Provisionierung.
7. Zweirechner-Akzeptanz für den endgültigen Browser- und Hybridablauf.

Ein nicht bestandener oder nicht ausgeführter Nachweis blockiert die betroffene
Freigabe. Ein alternativer Editor oder eine veränderte Kilo-Funktion ist eine
Produktentscheidung, kein stiller technischer Ersatz.

## 14. Referenzwissen und bestehende LoKiEnte-Verträge

LoKiGans-Referenzcheckout (lokal): `D:\Sources\LoKiGans`. Besonders relevant
sind `server/code-oss.ts` für Paket-/Sitzungsprüfungen, `server/main.ts` für
API-Routen/iframe und Shutdown, `ui/CodeOss.tsx` für den Workbenchzustand,
`server/tool-setup.ts` für Fortschrittsjobs und `tests/code-oss-setup.test.ts`
für echte Paketintegrität und Browserintegration. Diese Spezifikation übernimmt
die gewonnenen Muster und fordert eigene LoKiEnte-Tests; LoKiGans selbst wird
keine Laufzeitabhängigkeit von LoKiEnte.

LoKiEnte bleibt den vorhandenen Regelwerken unterstellt:

- [Sicherheits- und Datenschutzregeln](../../SECURITY.de.md)
- [Hybridbetriebsanleitung](../usage/hybrid-modes.de.md)
- [Technische Provisionierungsanleitung](../../Quellpaket/README.de.md)
- [Validierungsnachweise und Grenzen](../../Quellpaket/VALIDATION.de.md)
- [Entwicklungs- und Releaseablauf](../development/README.de.md)

Wenn dieses SSOT und vorhandene Implementierung voneinander abweichen, ist der
Ist-Zustand ehrlich als solcher zu dokumentieren. Eine Spezifikation ersetzt
weder Migration noch Test, Zielabnahme oder Sicherheitsprüfung.
