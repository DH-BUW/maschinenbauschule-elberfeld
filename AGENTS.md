# Projektanweisungen für Agenten

Für Transkriptionen der Matrikelbücher und Arbeiten mit Transkribus zuerst `transkribus/TRANSCRIPTION.md` und `transkribus/README.md` lesen. Sie enthalten Quellenkontext, Transkriptionsregeln und den Ablauf für versionierte PAGE-XML-Änderungen.

Der Repo-Skill `.agents/skills/transkribus-transcribe/SKILL.md` bündelt die Einstiegspunkte. Agenten ohne Skill-Unterstützung verwenden die verlinkten Markdown-Dateien direkt.

Den installierten Transkribus-MCP soweit wie möglich verwenden, insbesondere für Sammlungen, Dokumente, Faksimiles und Transkriptionsmetadaten. Skripte ergänzen die lokale PAGE-XML-Bearbeitung und konkret fehlende MCP-Schreibfunktionen. REST-Lesezugriffe im Upload dienen dessen Versionskontrolle und Rückprüfung.

Faksimiles, Snapshots und Entwürfe unter `transkribus/work/` ablegen. Zugangsdaten und Sitzungsinformationen lokal außerhalb des Git-Bestands halten. Vor einem Upload Zielseite und aktuellen Auftrag abgleichen. Vor einem Commit alle neuen Dateien auf Secrets prüfen.
