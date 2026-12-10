#!/usr/bin/env python3
"""Preview or upload line-level PAGE-XML corrections to Transkribus."""

import argparse
import getpass
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
from urllib.error import HTTPError, URLError
from urllib.parse import urlencode, urlsplit
from urllib.request import HTTPRedirectHandler, Request, build_opener
from xml.dom import Node, minidom
from xml.parsers.expat import ExpatError


BASE = "https://transkribus.eu/TrpServer/rest"


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


def request(url, *, data=None, headers=None):
    try:
        with build_opener(NoRedirect()).open(
            Request(url, data=data, headers=headers or {}), timeout=30
        ) as response:
            return response.read(), response.headers
    except HTTPError as error:
        raise RuntimeError(f"HTTP {error.code} für {urlsplit(url).path}") from None
    except (URLError, TimeoutError):
        raise RuntimeError(f"Verbindungsfehler für {urlsplit(url).path}") from None


def keychain_value(account):
    if sys.platform != "darwin":
        return ""
    result = subprocess.run(
        ["/usr/bin/security", "find-generic-password", "-w", "-a", account,
         "-s", os.environ.get("TRANSKRIBUS_KEYRING_SERVICE", "transkribus-mcp")],
        capture_output=True, text=True, timeout=15, check=False,
    )
    return result.stdout.rstrip("\r\n") if result.returncode == 0 else ""


def auth_headers():
    token = os.environ.get("TRANSKRIBUS_ACCESS_TOKEN")
    if token:
        return {"Authorization": f"Bearer {token}"}

    session = os.environ.get("TRANSKRIBUS_SESSION_ID")
    if not session:
        user = os.environ.get("TRANSKRIBUS_USER") or keychain_value("user")
        password = os.environ.get("TRANSKRIBUS_PASSWORD") or keychain_value("password")
        if not user:
            if not sys.stdin.isatty():
                raise RuntimeError("Transkribus-E-Mail im Schlüsselbund fehlt.")
            user = input("Transkribus-E-Mail: ").strip()
        if not password:
            if not sys.stdin.isatty():
                raise RuntimeError("Transkribus-Passwort im Schlüsselbund fehlt.")
            password = getpass.getpass("Transkribus-Passwort: ")
        body, headers = request(
            f"{BASE}/auth/login",
            data=urlencode({"user": user, "pw": password}).encode(),
            headers={"Content-Type": "application/x-www-form-urlencoded",
                     "Accept": "application/json"},
        )
        for cookie in headers.get_all("Set-Cookie", []):
            name, _, value = cookie.split(";", 1)[0].partition("=")
            if name.strip() == "JSESSIONID":
                session = value
                break
        if not session:
            try:
                session = json.loads(body).get("sessionId")
            except (ValueError, AttributeError):
                session = None
        if not session:
            raise RuntimeError("Die Anmeldung hat keine Transkribus-Sitzung geliefert.")
    return {"Cookie": f"JSESSIONID={session}"}


def current_transcript(page_url, headers):
    metadata, _ = request(f"{page_url}/curr",
                          headers={**headers, "Accept": "application/json"})
    return json.loads(metadata)


def fetch_page_xml(metadata):
    url = metadata["url"]
    parts = urlsplit(url)
    if (parts.scheme, parts.netloc, parts.path) != (
        "https", "files.transkribus.eu", "/Get"
    ):
        raise ValueError("Unerwartete Adresse für das PAGE-XML.")
    body, _ = request(url)
    return body


def direct_elements(element, name):
    return [child for child in element.childNodes
            if child.nodeType == Node.ELEMENT_NODE
            and child.namespaceURI == element.namespaceURI
            and child.localName == name]


def text_lines(document):
    root = document.documentElement
    if root.localName != "PcGts" or "/PAGE/gts/pagecontent/" not in (root.namespaceURI or ""):
        raise ValueError("Die Quelldatei ist kein PAGE-XML.")
    lines = {}
    for line in root.getElementsByTagNameNS(root.namespaceURI, "TextLine"):
        identifier = line.getAttribute("id")
        if not identifier or identifier in lines:
            raise ValueError("Fehlende oder doppelte Textzeilen-ID im PAGE-XML.")
        lines[identifier] = line
    return lines


def unicode_node(line, identifier):
    equivalents = direct_elements(line, "TextEquiv")
    if len(equivalents) != 1:
        raise ValueError(f"{identifier}: Die Zeile hat keine eindeutige Transkription.")
    nodes = direct_elements(equivalents[0], "Unicode")
    if len(nodes) != 1:
        raise ValueError(f"{identifier}: Das Unicode-Element fehlt oder ist mehrdeutig.")
    return nodes[0]


def line_text(node):
    return "".join(child.data for child in node.childNodes
                   if child.nodeType in (Node.TEXT_NODE, Node.CDATA_SECTION_NODE))


def insert_line(document, lines, addition):
    anchor_id = addition["before_line_id"]
    identifier = addition["line_id"]
    if anchor_id not in lines or identifier in lines:
        raise ValueError(f"{identifier}: Unbekannte Bezugslinie oder doppelte Zeilen-ID.")
    anchor = lines[anchor_id]
    cell = anchor.parentNode
    if (cell.localName != "TableCell" or direct_elements(cell, "TextLine") != [anchor]
            or anchor.getAttribute("custom") != "readingOrder {index:0;}"):
        raise ValueError(f"{anchor_id}: Die Tabellenzelle hat eine andere Zeilenstruktur.")
    if line_text(unicode_node(anchor, anchor_id)) != addition["anchor_text"]:
        raise ValueError(f"{anchor_id}: Der Text der Bezugslinie hat sich geändert.")

    line = document.createElementNS(anchor.namespaceURI, "TextLine")
    line.setAttribute("id", identifier)
    line.setAttribute("custom", "readingOrder {index:0;}")
    for tag in ("Coords", "Baseline"):
        geometry = document.createElementNS(anchor.namespaceURI, tag)
        geometry.setAttribute("points", addition[tag.lower()])
        line.appendChild(geometry)
    equivalent = document.createElementNS(anchor.namespaceURI, "TextEquiv")
    unicode = document.createElementNS(anchor.namespaceURI, "Unicode")
    unicode.appendChild(document.createTextNode(addition["text"]))
    equivalent.appendChild(unicode)
    line.appendChild(equivalent)
    cell.insertBefore(line, anchor)
    anchor.setAttribute("custom", "readingOrder {index:1;}")
    lines[identifier] = line


def patch(source, edits, additions):
    document = minidom.parseString(source)
    lines = text_lines(document)
    seen = set()
    if not edits and not additions:
        raise ValueError("Die Korrekturliste ist leer.")
    for edit in edits:
        identifier, before, after = (edit[key] for key in ("line_id", "before", "after"))
        if identifier in seen or identifier not in lines:
            raise ValueError(f"{identifier}: Unbekannte oder doppelte Zeilen-ID.")
        if not isinstance(before, str) or not isinstance(after, str) or before == after:
            raise ValueError(f"{identifier}: Ungültiger Textersatz.")
        seen.add(identifier)
        node = unicode_node(lines[identifier], identifier)
        if line_text(node) != before:
            raise ValueError(f"{identifier}: Ausgangstext weicht von der Korrekturliste ab.")
        if any(child.nodeType not in (Node.TEXT_NODE, Node.CDATA_SECTION_NODE)
               for child in node.childNodes):
            raise ValueError(f"{identifier}: Unerwartete Struktur im Unicode-Element.")
        for child in list(node.childNodes):
            node.removeChild(child)
        node.appendChild(document.createTextNode(after))
    for addition in additions:
        insert_line(document, lines, addition)
    return document.toxml(encoding="UTF-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("manifest", type=Path, help="JSON mit Zielseite und Textersetzungen")
    parser.add_argument("--source", type=Path, help="Lokales Original für eine Offline-Vorschau")
    parser.add_argument("--output", type=Path, help="Korrigiertes PAGE-XML lokal speichern")
    parser.add_argument("--apply", action="store_true", help="Eine neue Seitenversion speichern")
    args = parser.parse_args()
    if args.source and args.apply:
        parser.error("--source ist nur für die Offline-Vorschau vorgesehen")

    manifest = json.loads(args.manifest.read_text(encoding="utf-8"))
    collection, doc, page, parent = (
        manifest[key] for key in ("collection_id", "document_id", "page", "parent_transcript_id")
    )
    if any(type(n) is not int or n < 1 for n in (collection, doc, page, parent)):
        raise ValueError("Sammlung, Dokument, Seite und Ausgangsversion benötigen positive IDs.")
    page_url = f"{BASE}/collections/{collection}/{doc}/{page}"

    if args.source:
        source = args.source.read_bytes()
    else:
        headers = auth_headers()
        current = current_transcript(page_url, headers)
        if int(current["tsId"]) != parent:
            raise ValueError(f"Seite {page} hat inzwischen eine andere Version.")
        source = fetch_page_xml(current)

    if hashlib.sha256(source).hexdigest() != manifest["source_sha256"]:
        raise ValueError("Das PAGE-XML entspricht nicht der geprüften Quelldatei.")
    edits = manifest["edits"]
    additions = manifest.get("insert_lines", [])
    corrected = patch(source, edits, additions)
    expected = {edit["line_id"]: edit["after"] for edit in edits}
    expected.update({addition["line_id"]: addition["text"] for addition in additions})
    print(f"Sammlung {collection}, Dokument {doc}, Seite {page}, Ausgangsversion {parent}")
    for edit in edits:
        print(f"  {edit['line_id']}: {edit['before']!r} → {edit['after']!r}")
    for addition in additions:
        print(f"  {addition['line_id']}: {addition['text']!r} vor {addition['before_line_id']}")
    if args.output:
        with args.output.open("xb") as output:
            output.write(corrected)
        print(f"Lokale Vorschau: {args.output}")
    if not args.apply:
        print(f"Vorschau mit {len(expected)} Änderungen. Keine Version hochgeladen.")
        return

    latest = current_transcript(page_url, headers)
    if int(latest["tsId"]) != parent:
        raise ValueError(f"Seite {page} wurde während der Vorbereitung geändert.")
    query = urlencode({"parent": parent, "overwrite": "false", "status": latest["status"],
                       "note": manifest.get("note", "Zeilenkorrektur nach Faksimile")})
    try:
        request(f"{page_url}/text?{query}", data=corrected,
                headers={**headers, "Content-Type": "application/xml; charset=UTF-8",
                         "Accept": "*/*"})
        saved = current_transcript(page_url, headers)
        if int(saved["tsId"]) == parent or int(saved["parentTsId"]) != parent:
            raise RuntimeError("Die aktuelle Fassung ist keine neue Version der erwarteten Vorlage.")
        actual = text_lines(minidom.parseString(fetch_page_xml(saved)))
        for identifier, expected_text in expected.items():
            if line_text(unicode_node(actual[identifier], identifier)) != expected_text:
                raise RuntimeError(f"Die gespeicherte Zeile {identifier} weicht ab.")
        for addition in additions:
            line = actual[addition["line_id"]]
            anchor = actual[addition["before_line_id"]]
            if line.parentNode != anchor.parentNode:
                raise RuntimeError("Die neue Zeile liegt ausserhalb der vorgesehenen Zelle.")
            for tag in ("Coords", "Baseline"):
                if direct_elements(line, tag)[0].getAttribute("points") != addition[tag.lower()]:
                    raise RuntimeError(f"Die Geometrie der neuen Zeile weicht ab ({tag}).")
    except (RuntimeError, ValueError, KeyError, ExpatError) as error:
        raise RuntimeError(
            f"Upload oder anschliessende Prüfung fehlgeschlagen: {error}. "
            "Vor einem erneuten Upload die Versionshistorie prüfen."
        ) from None
    print(f"Neue Version {saved['tsId']} gespeichert und alle {len(expected)} Korrekturen verifiziert.")


if __name__ == "__main__":
    try:
        main()
    except (RuntimeError, ValueError, KeyError, OSError, ExpatError,
            subprocess.TimeoutExpired) as error:
        sys.exit(f"Fehler: {error}")
