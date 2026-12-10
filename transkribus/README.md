# Transkribus-Automatisierung

Die Skripte verwenden Python 3.9 oder neuer und dessen Standardbibliothek. Ausführen vom Repo-Stamm. Die Transkription entsteht durch visuelles Lesen des Faksimiles mit einem bildfähigen Agenten. Sammlungen, Dokumente, Faksimiles und Transkriptionsmetadaten werden über den installierten Transkribus-MCP abgerufen. Die Skripte bearbeiten PAGE-XML lokal und ergänzen den Upload, soweit der MCP das erforderliche XML nicht senden kann.

Die fachlichen Regeln stehen in [TRANSCRIPTION.md](TRANSCRIPTION.md). Der gemeinsame Repo-Skill liegt unter `.agents/skills/transkribus-transcribe/SKILL.md`. OpenCode unterstützt diesen Ablageort ebenfalls, siehe [Skills-Dokumentation](https://opencode.ai/docs/skills/). Agenten ohne Skill-Unterstützung können diese Markdown-Dateien unmittelbar lesen.

## MCP-Verfügbarkeit

Der Arbeitsablauf setzt einen in der aktuellen Agentensitzung verfügbaren Transkribus-MCP voraus. Der Agent prüft das Werkzeugverzeichnis einschließlich möglicher Discovery-Funktionen und anschließend die Erreichbarkeit über einen lesenden Aufruf. Ist der MCP nicht auffindbar, meldet er `Fehler: Transkribus-MCP ist in dieser Agentensitzung nicht auffindbar. Bitte den Server verbinden oder aktivieren.` und beendet den Ablauf. Auch ein installierter Server kann in einer konkreten Agentensitzung fehlen. In diesem Fall erfolgt kein automatischer Ersatz durch direkten REST-Zugriff.

## Anmeldung für den ergänzenden Upload

`correct_page.py` stellt die wiederverwendeten API- und XML-Funktionen bereit. Die Anmeldung unterstützt `TRANSKRIBUS_SESSION_ID` oder `TRANSKRIBUS_USER` und `TRANSKRIBUS_PASSWORD` als Umgebungsvariablen. Unter macOS werden fehlende Zugangsdaten aus dem Schlüsselbund gelesen, standardmäßig aus dem Dienst `transkribus-mcp`, mit den Accounts `user` für die E-Mail und `password` für das Passwort. Der Dienstname kann über `TRANSKRIBUS_KEYRING_SERVICE` geändert werden. Interaktiv fragt das Skript fehlende Werte ab und verdeckt dabei das Passwort.

Zugangsdaten nur lokal über den Schlüsselbund, eine bestehende Sitzung oder die Prozessumgebung bereitstellen. Beim Anlegen der Schlüsselbund-Einträge mit `security add-generic-password` dient `-a user` als Bezeichnung des Eintrags. Sein verdeckt eingegebener Wert ist die Transkribus-E-Mail. Im Eintrag `-a password` wird das Transkribus-Passwort gespeichert. Keine Zugangsdaten als Kommandozeilenargumente, im Manifest oder im Repo hinterlegen.

Das geerbte Hilfsmodul unterstützt zusätzlich `TRANSKRIBUS_ACCESS_TOKEN`. Dieser Weg wurde in diesem Projekt bisher nicht praktisch geprüft. Erprobter Weg ist die Anmeldung mit E-Mail und Passwort an der Legacy API.

## Über den MCP abrufen und lokal vorbereiten

Für Sammlungen und Dokumente die entsprechenden MCP-Werkzeuge verwenden. Die aktuelle Seitenfassung mit `transkribus_page_get_curr_transcript` und das Faksimile mit `transkribus_page_get_image` abrufen. Für das Faksimile `size="full"` verwenden. Werkzeugpräfixe unterscheiden sich je nach Agent. Die Seitennummer ist eine Scanposition und wird anhand des Bildes bestätigt.

Der MCP liefert beim aktuellen Transkript gegebenenfalls Metadaten mit einer PAGE-XML-Downloadadresse. Wenn das Werkzeug selbst keine XML-Datei bereitstellt, die von ihm gelieferte Adresse direkt herunterladen und lokal als `mcp-source.xml` speichern. Diese Ergänzung überträgt die konkrete vom MCP referenzierte Datei. Die Transkribus-Metadaten werden weiterhin über den MCP abgefragt. Downloadadressen und rohe Antworten mit Kontoinformationen nur im ignorierten Arbeitsordner halten.

Aus der MCP-Antwort `tsId`, `pageNr` und `status` als lokale `mcp-metadata.json` übernehmen. Quelldatei und Metadaten müssen derselben Version entsprechen. Vor dem Schreiben prüft das Upload-Skript dies erneut gegen die Serverfassung.

```sh
python3 transkribus/page.py snapshot --collection 217025 --document 1493359 --page 32 --source transkribus/work/mcp-source.xml --metadata transkribus/work/mcp-metadata.json --output-dir transkribus/work/band2-p32
```

`snapshot` arbeitet vollständig lokal. Es erzeugt einen neuen Ordner mit `source.xml` und `snapshot.json`. Der Snapshot enthält Ziel-IDs, Ausgangsversion, Status und SHA-256. Bild-URLs, Kontoinformationen und Sitzungscookies werden ausgespart.

## Entwurf erzeugen

Ein Operationsmanifest bearbeitet Text und Layout anhand ihrer XML-IDs. Beispiel mit fiktiven IDs, die an den Snapshot angepasst werden müssen.

```json
{
  "operations": [
    {"op": "set_text", "id": "line_1", "before": "", "text": "Beispieltext"},
    {"op": "set_geometry", "id": "line_1", "coords": "10,10 200,10 200,50 10,50", "baseline": "10,40 200,40"},
    {"op": "add_line", "id": "line_new", "parent_id": "cell_1", "text": "Weitere Zeile", "coords": "10,60 200,60 200,100 10,100", "baseline": "10,90 200,90"},
    {"op": "order_lines", "id": "cell_1", "line_ids": ["line_1", "line_new"]}
  ]
}
```

- `set_text` prüft `before` gegen den vorhandenen Text. Eine Zeile ohne `TextEquiv` gilt als leer. Bei einer Änderung werden überholte Wortsegmente und Textalternativen dieser Zeile entfernt.
- `set_geometry` ersetzt die angegebenen Geometrien. Koordinaten werden in Originalpixeln angegeben. Vertikale Baselines bleiben möglich.
- `add_line` ergänzt eine Textzeile mit Text, Polygon und Baseline in einer vorhandenen `TableCell` oder `TextRegion`.
- `remove_line` mit `id` entfernt eine konkret geprüfte Zeile samt Inhalt. Vorher am Faksimile prüfen, ob es sich um ein Layoutartefakt handelt.
- `order_lines` gibt alle unmittelbar enthaltenen Zeilen genau einmal in der gewünschten Lesereihenfolge an. Nach Ergänzungen die Reihenfolge explizit festlegen. `readingOrder` wird in betroffenen Containern neu nummeriert, andere Custom-Tags bleiben erhalten.

Die Operationen laufen in Listenreihenfolge. Aggregierter `TextEquiv`-Text der betroffenen Container wird entfernt, damit überholter Sammeltext nicht zusätzlich zum neuen Zeilentext bestehen bleibt. Das Skript ändert vorhandene Tabellenzellen-Polygone dabei nicht. Manuell erstellte PAGE-XML-Entwürfe können ebenfalls hochgeladen werden.

```sh
python3 transkribus/page.py prepare transkribus/work/band2-p32/snapshot.json transkribus/work/band2-p32/edits.json --output transkribus/work/band2-p32/draft.xml
```

Vor dem Upload Entwurf und Faksimile vergleichen. Insbesondere Textzuordnung, fehlende Zeilen, Tabellenzellen und Baselines visuell kontrollieren. XML-Prüfungen erfassen Strukturfehler und Bildgrenzen. Sie ersetzen keine Lesekontrolle und keine vollständige PAGE-XSD-Validierung.

## Neue Version speichern

```sh
python3 transkribus/page.py upload transkribus/work/band2-p32/snapshot.json transkribus/work/band2-p32/draft.xml --note 'Transkription nach Faksimile'
python3 transkribus/page.py upload transkribus/work/band2-p32/snapshot.json transkribus/work/band2-p32/draft.xml --note 'Transkription nach Faksimile' --apply
```

Für den Upload zuerst die aktuell angebotenen MCP-Werkzeuge prüfen. Falls der MCP PAGE-XML vollständig unterstützt, auch dafür den MCP verwenden. Für die nachfolgend dokumentierte Lücke dient der Skript-Upload.

### Prüfung des installierten MCP am 26. November 2026

Geprüft wurden die aktuell angebotenen Werkzeuge und die lokal installierte Implementierung von `@lazyants/transkribus-mcp-server@4.2.0`. Ein lesender Aufruf von `transkribus_page_get_curr_transcript` war erfolgreich. Die Prüfung der Schreibfunktionen erfolgte anhand von Schemas und Implementierung.

| Werkzeug | Implementierung und Eignung |
| --- | --- |
| `transkribus_page_post_transcript` | Sendet an den passenden Seitenendpunkt `/text`. Der Parameter `body` ist ein JSON-Objekt. Der Handler reicht ihn an `transkribusRequest` weiter, dessen Client standardmäßig `Content-Type: application/json` setzt. Ein XML-String, Dateipfad oder frei wählbarer Content-Type wird vom Werkzeug nicht angeboten. |
| `transkribus_page_assign_plaintext` | Nimmt Text und optional `useExistingLayout` entgegen. Die Schnittstelle bietet keine Übergabe der von uns bearbeiteten PAGE-XML-Struktur mit konkreten Zeilen-IDs, Zellzuordnung und Geometrie. |
| `transkribus_doc_update_transcript` | Nimmt Seitenparameter, Status und `fileName` entgegen. Der zugehörige Legacy-WADL-Methodenname lautet `syncDocumentWithXslxFromFtp`. Diese Schnittstelle bietet keinen PAGE-XML-Dateiinhalt als Parameter. |
| `transkribus_upload_page` | Im installierten Paket enthalten, im aktuell verbundenen Collections-Profil nicht angeboten. Überträgt Bild und optional PAGE-XML an einen Upload-Vorgang über `/uploads/{uploadId}`. Die Schnittstelle adressiert einen Dokumentimport über eine Upload-ID. |

Die relevanten Paketdateien sind `dist/tools/collections-pages.js`, `dist/tools/collections-documents.js`, `dist/tools/uploads.js` und `dist/services/transkribus.js`. Der generische HTTP-Helfer könnte mit einem expliziten Header XML senden. Das oben genannte Seiten-POST-Werkzeug stellt diese Möglichkeit nach außen nicht bereit. Eine Konfigurationsoption zur Umstellung dieses Handlers ist in der geprüften Implementierung nicht enthalten.

Nachgewiesen ist die fehlende Übergabe von rohem XML im MCP-Seiten-POST. Ob der Server stattdessen eine strukturierte JSON-Darstellung des PAGE-Dokuments oder ein Feld mit eingebettetem XML akzeptiert, folgt daraus nicht. Dafür wurde bisher weder ein dokumentiertes JSON-Schema noch ein erfolgreicher Speichertest ermittelt. Die offiziellen [Java-](https://github.com/Transkribus/TranskribusClient/blob/master/src/main/java/eu/transkribus/client/connection/TrpServerConn.java) und [Python-Clients](https://github.com/Transkribus/TranskribusPyClient/blob/master/src/TranskribusPyClient/client.py) verwenden XML für die Transkriptionsaktualisierung. Das belegt den XML-Weg, schließt alternative Serverformate aber nicht abschließend aus.

Eine Diagnose mit einem JSON-Objekt mit `xml`-Feld auf einer nicht existierenden Scanposition lieferte lediglich HTTP 500. Wegen des absichtlich ungültigen Seitenziels und des minimalen Testinhalts lässt sich daraus keine Aussage über einen gültigen JSON-PAGE-Upload ableiten. Die aktuelle Version der vorhandenen Seite 31 wurde danach erneut lesend geprüft und war unverändert.

Vor einer Entscheidung für den ergänzenden Skript-Upload auch die serverseitig unterstützten Body-Formate prüfen. Ein produktiver Schreibtest benötigt einen konkreten Auftrag und einen geprüften Entwurf. Die Prüfung bezieht sich auf die installierte Version und die aktuelle Werkzeugauswahl. Bei geänderter Version erneut prüfen.


Der erste Aufruf prüft lokal. `--apply` aktiviert den Upload. Die REST-Lesezugriffe im Upload sind auf die Versionsprüfung und Rückprüfung des Schreibvorgangs begrenzt. Vor dem Schreiben werden aktuelle Serverversion und Quellhash mit dem Snapshot verglichen. Der POST verwendet `parent`, `overwrite=false` und den bisherigen Status. Danach werden Folgeversion und kompletter PAGE-Seiteninhalt einschließlich Zeilentexten, Geometrie und Zuordnung zurückgelesen und verglichen.

Bei Verbindungsabbrüchen nach einem POST kann bereits eine Version gespeichert worden sein. Das Skript wiederholt den POST nicht automatisch. Aktuelle Version und Historie abrufen, bevor ein neuer Upload versucht wird. Versionsprüfung und POST bilden keine atomare Transaktion. Bei paralleler Bearbeitung die Seitenarbeit abstimmen und eine zwischenzeitliche Folgeversion abgleichen.

Das Hochladen setzt einen Auftrag für die jeweilige Seite oder einen explizit freigegebenen Batch voraus. Eine frühere Freigabe für Seite 31 ist keine dauerhafte Freigabe für alle Seiten. Der Workflow setzt keinen automatischen Statuswechsel auf `DONE` voraus.

## Bestehende Korrekturmanifeste

`correct_page.py` wurde aus dem bisherigen Skriptordner übernommen. Sein bisheriger Aufruf mit einem JSON-Manifest aus `collection_id`, `document_id`, `page`, `parent_transcript_id`, `source_sha256`, `edits` und optional `insert_lines` bleibt verfügbar. Für neue vollständige Transkriptionen `page.py` verwenden.

## Lokale Prüfung

```sh
python3 -m unittest discover -s transkribus -p 'test_*.py'
```

Die Tests arbeiten offline mit synthetischem PAGE-XML. Die neue generische CLI wurde zusätzlich mit den vorhandenen lokalen Daten von Seite 31 verglichen. Der lokale Snapshot-Import wird auf netzwerkfreie Ausführung geprüft. Ein Live-Upload ist zur Einrichtung dieses Workflows nicht erforderlich.

Arbeitsdateien gehören nach `transkribus/work/`. Der Ordner sowie lokale Umgebungsdateien und Python-Caches sind ausgeschlossen. Git-Ignore-Regeln allein erkennen keine Secrets. Vor einem Commit den Diff auf echte Zugangsdaten, private Pfade, Cookies und signierte Download-URLs prüfen.

Technische Grundlage sind die [Transkribus Legacy API](https://help.transkribus.org/transkribus-legacy-api) und die [WADL](https://transkribus.eu/TrpServer/rest/application.wadl). Das vorhandene externe MCP bleibt separat konfiguriert.
