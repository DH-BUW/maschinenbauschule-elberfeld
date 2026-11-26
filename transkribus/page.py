#!/usr/bin/env python3
"""Prepare MCP-sourced PAGE-XML locally and upload versioned changes."""

import argparse
import hashlib
import json
from pathlib import Path
import re
import sys
from urllib.parse import urlencode
from xml.dom import minidom

import correct_page as api


def digest(data):
    return hashlib.sha256(data).hexdigest()


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8"))


def parse_xml(data):
    if b"<!DOCTYPE" in data.upper() or b"<!ENTITY" in data.upper():
        raise ValueError("DTD und Entity-Deklarationen sind im PAGE-XML unzulässig.")
    document = minidom.parseString(data)
    api.text_lines(document)
    return document


def elements(document):
    namespace = document.documentElement.namespaceURI
    result = {}
    for node in document.getElementsByTagNameNS(namespace, "*"):
        identifier = node.getAttribute("id")
        if identifier:
            if identifier in result:
                raise ValueError(f"Doppelte XML-ID {identifier}.")
            result[identifier] = node
    return result


def page_element(document):
    pages = api.direct_elements(document.documentElement, "Page")
    if len(pages) != 1:
        raise ValueError("Genau ein Page-Element wird benötigt.")
    return pages[0]


def points(value, minimum, width, height):
    if not isinstance(value, str):
        raise ValueError("Koordinaten müssen eine PAGE-Punktfolge sein.")
    pairs = value.split()
    if len(pairs) < minimum:
        raise ValueError("Zu wenige Punkte für die Geometrie.")
    for pair in pairs:
        if not re.fullmatch(r"\d+,\d+", pair):
            raise ValueError(f"Ungültiger Punkt {pair!r}.")
        x, y = map(int, pair.split(","))
        if x > width or y > height:
            raise ValueError("Geometrie liegt außerhalb des Bildes.")


def validate(document):
    elements(document)
    page = page_element(document)
    width, height = int(page.getAttribute("imageWidth")), int(page.getAttribute("imageHeight"))
    if width <= 0 or height <= 0:
        raise ValueError("Ungültige Bildabmessungen.")
    for identifier, line in api.text_lines(document).items():
        if line.parentNode.localName not in ("TableCell", "TextRegion"):
            raise ValueError(f"{identifier}: Unerwarteter Zeilencontainer.")
        for tag, minimum in (("Coords", 3), ("Baseline", 2)):
            nodes = api.direct_elements(line, tag)
            if len(nodes) != 1:
                raise ValueError(f"{identifier}: Genau ein {tag}-Element wird benötigt.")
            points(nodes[0].getAttribute("points"), minimum, width, height)
        if api.direct_elements(line, "TextEquiv"):
            api.unicode_node(line, identifier)


def text(line):
    if not api.direct_elements(line, "TextEquiv"):
        return ""
    return api.line_text(api.unicode_node(line, line.getAttribute("id")))


def set_text(document, line, value):
    if not isinstance(value, str):
        raise ValueError("Zeilentext muss eine Zeichenfolge sein.")
    # Word-level recognition and alternate readings become stale after a text edit.
    for tag in ("TextEquiv", "Word"):
        for old in api.direct_elements(line, tag):
            line.removeChild(old)
    equivalent = document.createElementNS(line.namespaceURI, "TextEquiv")
    unicode = document.createElementNS(line.namespaceURI, "Unicode")
    unicode.appendChild(document.createTextNode(value))
    equivalent.appendChild(unicode)
    line.appendChild(equivalent)


def set_geometry(document, line, tag, value):
    nodes = api.direct_elements(line, tag)
    if len(nodes) > 1:
        raise ValueError(f"Mehrdeutige Geometrie für {line.getAttribute('id')}.")
    if nodes:
        node = nodes[0]
    else:
        node = document.createElementNS(line.namespaceURI, tag)
        # PAGE requires geometry before text content.
        successors = api.direct_elements(line, "Baseline") if tag == "Coords" else []
        successor = successors[0] if successors else next(
            (child for child in line.childNodes
             if child.nodeType == child.ELEMENT_NODE and child.localName in ("Word", "TextEquiv")),
            None,
        )
        line.insertBefore(node, successor)
    node.setAttribute("points", value)


def append_line(parent, line):
    anchors = api.direct_elements(parent, "TextEquiv") + api.direct_elements(parent, "CornerPts")
    parent.insertBefore(line, anchors[0] if anchors else None)


def prepare(source, manifest):
    document = parse_xml(source)
    nodes = elements(document)
    lines = api.text_lines(document)
    affected = set()
    operations = manifest.get("operations", [])
    if not operations:
        raise ValueError("Die Operationsliste ist leer.")
    for operation in operations:
        action, identifier = operation["op"], operation["id"]
        if action == "add_line":
            if not isinstance(identifier, str) or not re.fullmatch(r"[A-Za-z_][A-Za-z0-9_.-]*", identifier):
                raise ValueError("Ungültige neue Zeilen-ID.")
            if identifier in nodes:
                raise ValueError(f"Die XML-ID {identifier} ist bereits vergeben.")
            parent = nodes[operation["parent_id"]]
            if parent.localName not in ("TableCell", "TextRegion"):
                raise ValueError("Neue Zeilen benötigen TableCell oder TextRegion als Container.")
            line = document.createElementNS(parent.namespaceURI, "TextLine")
            line.setAttribute("id", identifier)
            set_geometry(document, line, "Coords", operation["coords"])
            set_geometry(document, line, "Baseline", operation["baseline"])
            set_text(document, line, operation["text"])
            append_line(parent, line)
            nodes[identifier] = lines[identifier] = line
            affected.add(parent)
        elif action in ("set_text", "set_geometry", "remove_line"):
            line = lines[identifier]
            affected.add(line.parentNode)
            if action == "set_text":
                if text(line) != operation["before"]:
                    raise ValueError(f"{identifier}: Erwarteter Ausgangstext weicht ab.")
                set_text(document, line, operation["text"])
            elif action == "set_geometry":
                for key, tag in (("coords", "Coords"), ("baseline", "Baseline")):
                    if key in operation:
                        set_geometry(document, line, tag, operation[key])
            else:
                line.parentNode.removeChild(line)
                del lines[identifier]
                del nodes[identifier]
        elif action == "order_lines":
            parent = nodes[identifier]
            children = api.direct_elements(parent, "TextLine")
            desired = operation["line_ids"]
            if len(desired) != len(set(desired)) or set(desired) != {n.getAttribute("id") for n in children}:
                raise ValueError(f"{identifier}: Zeilenreihenfolge muss alle Zeilen genau einmal enthalten.")
            for child_id in desired:
                parent.removeChild(lines[child_id])
                append_line(parent, lines[child_id])
            affected.add(parent)
        else:
            raise ValueError(f"Unbekannte Operation {action!r}.")
    for parent in affected:
        for index, line in enumerate(api.direct_elements(parent, "TextLine")):
            custom = re.sub(r"readingOrder\s*\{[^}]*\}", "", line.getAttribute("custom")).strip()
            line.setAttribute("custom", f"readingOrder {{index:{index};}}" + (f" {custom}" if custom else ""))
        # Remove inherited aggregate text that would disagree with the edited lines.
        for aggregate in api.direct_elements(parent, "TextEquiv"):
            parent.removeChild(aggregate)
    validate(document)
    return document.toxml(encoding="UTF-8")


def page_signature(document):
    """Compare PAGE content without XML formatting or namespace prefix differences."""
    def signature(node):
        if node.nodeType == node.ELEMENT_NODE:
            attrs = tuple(sorted((attribute.namespaceURI or "", attribute.localName, attribute.value)
                                 for attribute in node.attributes.values()
                                 if attribute.namespaceURI != "http://www.w3.org/2000/xmlns/"))
            children = tuple(signature(child) for child in node.childNodes
                             if child.nodeType == child.ELEMENT_NODE
                             or (child.nodeType in (child.TEXT_NODE, child.CDATA_SECTION_NODE)
                                 and (child.data.strip() or node.localName == "Unicode")))
            return node.namespaceURI, node.localName, attrs, children
        return node.data
    return signature(page_element(document))


def page_url(snapshot):
    ids = [snapshot[key] for key in ("collection_id", "document_id", "page")]
    if any(type(value) is not int or value <= 0 for value in ids):
        raise ValueError("Sammlung, Dokument und Seite müssen positive Ganzzahlen sein.")
    if type(snapshot["parent_transcript_id"]) is not int or snapshot["parent_transcript_id"] <= 0:
        raise ValueError("Ungültige Ausgangsversion.")
    return f"{api.BASE}/collections/{ids[0]}/{ids[1]}/{ids[2]}"


def snapshot_source(path):
    snapshot = read_json(path)
    page_url(snapshot)
    source_name = snapshot["source_file"]
    if Path(source_name).name != source_name:
        raise ValueError("source_file muss ein Dateiname im Snapshot-Verzeichnis sein.")
    source = (path.parent / source_name).read_bytes()
    if digest(source) != snapshot["source_sha256"]:
        raise ValueError("Die lokale Quelldatei weicht vom Snapshot ab.")
    return snapshot, source


def snapshot(args):
    """Import local PAGE-XML and metadata obtained through the MCP."""
    metadata = read_json(args.metadata)
    if int(metadata["pageNr"]) != args.page:
        raise ValueError("MCP-Metadaten gehören zu einer anderen Scanposition.")
    source = args.source.read_bytes()
    parse_xml(source)
    record = dict(collection_id=args.collection, document_id=args.document, page=args.page,
                  parent_transcript_id=int(metadata["tsId"]), source_sha256=digest(source),
                  source_file="source.xml", status=metadata["status"])
    page_url(record)
    args.output_dir.mkdir(parents=True, exist_ok=False)
    (args.output_dir / "source.xml").write_bytes(source)
    (args.output_dir / "snapshot.json").write_text(json.dumps(record, indent=2) + "\n", encoding="utf-8")
    print(f"Seite {args.page}, Version {record['parent_transcript_id']}, lokaler Snapshot gespeichert.")


def upload(args):
    snapshot, source = snapshot_source(args.snapshot)
    payload = args.xml.read_bytes()
    prepared = parse_xml(payload)
    original = parse_xml(source)
    validate(prepared)
    page = page_element(prepared)
    for name in ("imageFilename", "imageWidth", "imageHeight"):
        if page.getAttribute(name) != page_element(original).getAttribute(name):
            raise ValueError("Der Entwurf gehört zu einem anderen Seitenbild.")
    expected = page_signature(prepared)
    if expected == page_signature(original):
        raise ValueError("Der Entwurf enthält keine Seitenänderung.")
    if not args.apply:
        print("Entwurf lokal geprüft. Mit --apply wird eine neue Version gespeichert.")
        return
    url = page_url(snapshot)
    headers = api.auth_headers()
    latest = api.current_transcript(url, headers)
    parent = snapshot["parent_transcript_id"]
    if int(latest["tsId"]) != parent or digest(api.fetch_page_xml(latest)) != snapshot["source_sha256"]:
        raise ValueError("Die Serverfassung hat sich geändert. Neuen Snapshot abrufen und Änderungen abgleichen.")
    query = urlencode(dict(parent=parent, overwrite="false", status=latest["status"], note=args.note))
    try:
        api.request(f"{url}/text?{query}", data=payload,
                    headers={**headers, "Content-Type": "application/xml; charset=UTF-8", "Accept": "*/*"})
        saved = api.current_transcript(url, headers)
        if int(saved["tsId"]) == parent or int(saved["parentTsId"]) != parent:
            raise RuntimeError("Unerwartete Folgeversion.")
        actual = parse_xml(api.fetch_page_xml(saved))
        if page_signature(actual) != expected:
            raise RuntimeError(f"Version {saved['tsId']} weicht vom Entwurf ab.")
    except (RuntimeError, ValueError, KeyError, OSError, api.ExpatError) as error:
        raise RuntimeError(f"Upload oder Prüfung fehlgeschlagen ({error}). Vor einem erneuten Versuch aktuelle Version und Historie prüfen.") from None
    print(f"Version {saved['tsId']} gespeichert. Seiteninhalt, Texte und Geometrie verifiziert.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    local = commands.add_parser("snapshot", help="MCP-Ergebnisse lokal importieren")
    for name in ("collection", "document", "page"):
        local.add_argument(f"--{name}", type=int, required=True)
    local.add_argument("--source", type=Path, required=True)
    local.add_argument("--metadata", type=Path, required=True)
    local.add_argument("--output-dir", type=Path, required=True)
    edit = commands.add_parser("prepare")
    edit.add_argument("snapshot", type=Path)
    edit.add_argument("manifest", type=Path)
    edit.add_argument("--output", type=Path, required=True)
    send = commands.add_parser("upload")
    send.add_argument("snapshot", type=Path)
    send.add_argument("xml", type=Path)
    send.add_argument("--note", required=True)
    send.add_argument("--apply", action="store_true")
    args = parser.parse_args()
    if args.command == "snapshot":
        snapshot(args)
    elif args.command == "prepare":
        _, source = snapshot_source(args.snapshot)
        payload = prepare(source, read_json(args.manifest))
        with args.output.open("xb") as output:
            output.write(payload)
        print("Entwurf gespeichert. Texte und Geometrie geprüft.")
    else:
        upload(args)


if __name__ == "__main__":
    try:
        main()
    except (RuntimeError, ValueError, KeyError, OSError, api.ExpatError, api.subprocess.TimeoutExpired) as error:
        sys.exit(f"Fehler: {error}")
