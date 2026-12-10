# Fachlicher Kontext und Transkriptionsregeln

## Quelle und Orientierung

Matrikelbücher der Maschinenbauschule Elberfeld-Barmen im Universitätsarchiv Wuppertal, frühes 20. Jahrhundert. Orts- und Straßennamen häufig im Raum des heutigen Wuppertal und seiner Umgebung. Deutsche Kurrentschrift und lateinische Schrift können innerhalb eines Eintrags wechseln.

Die Transkribus-Sammlung heißt „Schüler der Maschinenbauschule“, Collection-ID `217025`. Das bisher bearbeitete Dokument „Abt-1_Tiefbau_Band-2“ hat die Dokument-ID `1493359`. Eine angegebene Seite bezeichnet die Scanposition in Transkribus. Gedruckte oder handschriftliche Paginierung kann abweichen. Vor der Arbeit Bild und Eintragsnummern bestätigen.

Die Registertabelle enthält in den bisherigen Scans elf Spalten. Diese sind Nummer, Vor- und Zuname des Schülers, Konfession, Geburtstag und Jahr, Geburtsort mit Kreis, Name und Stand des Vaters, Wohnung des Vaters, Schulbildung, Dauer der praktischen Tätigkeit, Eintrittstag und Bemerkung. Spaltenzahl und Layout für jede neue Seite prüfen.

## Vom Projekt vorgegebene Regeln

- Buchstabentreue, formorientierte Transkription. Graphemvarianten werden auf den entsprechenden Buchstaben übertragen.
- Groß- und Kleinschreibung normalisieren.
- Offensichtliche Rechtschreibfehler stillschweigend korrigieren. Historische Schreibungen von Eigennamen erhalten.
- Abkürzungen erhalten.
- Zeilenumbrüche müssen inhaltlich nicht streng erhalten bleiben. Für PAGE-XML muss der Text dennoch an den tatsächlich zugehörigen Zonen und Baselines stehen.
- Endgültigen Textzustand erfassen. Streichungen, Ergänzungen und chronologische Textschichten werden nicht getrennt wiedergegeben.
- Unterführungszeichen und eindeutige Auslassungen stillschweigend ergänzen.

## Vorläufige Konventionen aus der bisherigen Bearbeitung

Das Projekt hat den Umgang mit leeren Formularteilen, Vereinheitlichung von Klassenbezeichnungen und hochgestellten Ziffern noch nicht abschließend festgelegt. Auf Seiten 30 und 31 wurden folgende Konventionen verwendet. Bei neuen Vorgaben diese aktualisieren und bestehende Daten bei Bedarf gezielt abgleichen.

- Unausgefüllte vorgedruckte Formularteile bleiben ohne Zeilentext. Bei einem ausgefüllten Vermerk wird die zugehörige gedruckte Formel mit transkribiert.
- Historische Abkürzungen und Klassenbezeichnungen erhalten. Keine pauschale Umwandlung zwischen arabischen und römischen Zahlen.
- Hochstellung von Ziffern wird im einfachen Zeilentext aufgelöst.
- Unsichere Lesungen erhalten `[?]` unmittelbar nach dem fraglichen Wort oder Datum. Diese Marker sind redaktionell und werden bei einer CER-Auswertung getrennt behandelt.
- Reine Kontrollhäkchen und Paraphen wurden bisher ausgelassen. Inhaltliche Vermerke und Stempel werden erfasst.
- Satzzeichen am Faksimile prüfen. Beim Review von Seite 31 fielen ausgelassene Schlusszeichen auf. Deren Weglassen bildet keine Projektregel.

## Visuelles Lesen und Layout

Für eine Neutranskription zuerst das Faksimile selbst lesen. Vorhandenes HTR erst beim anschließenden Vergleich hinzuziehen. Ausschnitte in Originalauflösung für Namen, Straßen, Zahlen und Stempel verwenden. Ortswissen unterstützt eine Lesung, ersetzt aber keinen sichtbaren Buchstabenbefund.

Bei Dittozeichen deren Bezug innerhalb der Spalte prüfen. Überarbeitete Zahlen auf den endgültigen Wert zurückführen. Gedrucktes „19“ und handschriftliche Jahresendung gehören im ausgefüllten Vermerk zusammen. Schriftvergleich innerhalb derselben Hand hilft bei ähnlichen Zahlenformen wie 1 und 7.

Vorhandene PAGE-Zonen und IDs soweit passend erhalten. Fehlerhafte Fragmentierungen, über Zeilen- oder Zellgrenzen geteilte Berufe und fehlende Baselines nach Bildbefund korrigieren. Entfernungen konkret auf die betroffenen Zeilen begrenzen. Die XML-Geometrie verwendet die volle Bildgröße. Eine verkleinerte Anzeige erfordert die entsprechende Umrechnung.

Der Text einer Zeile muss an ihrem tatsächlichen Schriftzug stehen. Nach Änderungen Lesereihenfolge pro Zelle kontrollieren. Bei Zweifeln am Inhalt Unsicherheit markieren und im Abschluss nennen. Kontodaten, Sitzungen und private Download-Links gehören nicht in die Projektdateien.

## Bisherige Orientierungspunkte

- Scan 18 erhielt gezielte Kopfzeilenkorrekturen. Bekannte Folgeversion `313801311`.
- Scan 30 umfasst die Einträge `1126–1135`. Bekannte Transkriptionsversion `313907981`.
- Scan 31 umfasst die Einträge `1136–1145`. Bekannte Transkriptionsversion `314240251`.

Diese Versionsnummern sind historische Orientierungspunkte. Vor jeder Bearbeitung die aktuelle Fassung abrufen. Bei Scan 31 betreffen verbleibende Unsicherheiten unter anderem Mangolds Stempeldatum, Schneiders Vaterberuf sowie die Familie Schüttler und ihre Straßenadresse in Ohligs. Übernahmen aus früheren Antworten sind gegen das Bild zu prüfen.

## Review und CER

Alle Einträge und die Kopfzeile visuell gegenlesen. Fehlerliste mit Eintragsnummer, Feld, gespeichertem Text, neuer Lesung und Sicherheit erstellen. Eine gemessene Character Error Rate benötigt eine unabhängig geprüfte Referenz. Sie ergibt sich aus der Summe der Ersetzungen, Löschungen und Einfügungen geteilt durch die Zeichenzahl der Referenz.

Normalisierung, Leerzeichen, Zeilenumbrüche, Interpunktion und Unsicherheitsmarker vor der Messung festlegen. Gedruckte Wiederholungsformeln können die Gesamt-CER deutlich absenken. Bei Bedarf Handschrift und Druck zusätzlich getrennt auswerten. Sichtprüfungen ohne Referenz ausdrücklich als Schätzung ausweisen. Die frühere Schätzung von ungefähr 0,5 Prozent für Scan 31 ist kein gemessener Qualitätsnachweis.
