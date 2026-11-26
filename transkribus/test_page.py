"""Offline regression checks for text/layout edits and versioned uploads."""

import argparse
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import page


SOURCE = b'''<PcGts xmlns="http://schema.primaresearch.org/PAGE/gts/pagecontent/2013-07-15">
<Metadata/><Page imageFilename="scan.jpg" imageWidth="1000" imageHeight="1000">
<TableRegion id="table"><TableCell id="cell" row="0" col="0">
<Coords points="0,0 500,0 500,500 0,500"/>
<TextLine id="line" custom="readingOrder {index:0;} textStyle {bold:true;}">
<Coords points="10,10 200,10 200,50 10,50"/><Baseline points="10,40 200,40"/>
</TextLine><CornerPts>0 1 2 3</CornerPts></TableCell></TableRegion></Page></PcGts>'''


class PageTests(unittest.TestCase):
    def test_mcp_snapshot_is_offline_and_omits_account_metadata(self):
        with tempfile.TemporaryDirectory() as directory:
            work = Path(directory)
            (work / "mcp-source.xml").write_bytes(SOURCE)
            metadata = dict(tsId=4, pageNr=3, status="IN_PROGRESS", userName="synthetic-user",
                            sessionId="synthetic-session", url="https://example.invalid/private")
            (work / "mcp-metadata.json").write_text(json.dumps(metadata))
            args = argparse.Namespace(collection=1, document=2, page=3,
                                      source=work / "mcp-source.xml", metadata=work / "mcp-metadata.json",
                                      output_dir=work / "snapshot")
            with patch.object(page.api, "request") as request, \
                 patch.object(page.api, "auth_headers") as auth:
                page.snapshot(args)
                request.assert_not_called()
                auth.assert_not_called()
            record, source = page.snapshot_source(args.output_dir / "snapshot.json")
            self.assertEqual(source, SOURCE)
            self.assertEqual(record["parent_transcript_id"], 4)
            self.assertTrue({"userName", "sessionId", "url"}.isdisjoint(record))
            args.page = 9
            with self.assertRaisesRegex(ValueError, "Scanposition"):
                page.snapshot(args)

    def draft(self):
        return page.prepare(SOURCE, {"operations": [
            {"op": "set_text", "id": "line", "before": "", "text": "Original"},
        ]})

    def test_blank_line_receives_one_text_equivalent(self):
        doc = page.parse_xml(self.draft())
        line = page.api.text_lines(doc)["line"]
        self.assertEqual(page.text(line), "Original")
        self.assertEqual(len(page.api.direct_elements(line, "TextEquiv")), 1)
        self.assertIn("textStyle {bold:true;}", line.getAttribute("custom"))
        with self.assertRaises(ValueError):
            page.prepare(self.draft(), {"operations": [
                {"op": "set_text", "id": "line", "before": "", "text": "Unexpected"}]})

    def test_add_reorder_geometry_and_remove(self):
        manifest = {"operations": [
            {"op": "add_line", "id": "extra", "parent_id": "cell", "text": "First",
             "coords": "10,60 200,60 200,100 10,100", "baseline": "10,90 200,90"},
            {"op": "order_lines", "id": "cell", "line_ids": ["extra", "line"]},
            {"op": "set_geometry", "id": "line", "baseline": "12,40 202,40"},
        ]}
        edited = page.prepare(SOURCE, manifest)
        doc = page.parse_xml(edited)
        lines = page.api.direct_elements(page.elements(doc)["cell"], "TextLine")
        self.assertEqual([line.getAttribute("id") for line in lines], ["extra", "line"])
        self.assertEqual(lines[0].getAttribute("custom"), "readingOrder {index:0;}")
        self.assertEqual(page.api.direct_elements(lines[1], "Baseline")[0].getAttribute("points"), "12,40 202,40")
        final = page.prepare(edited, {"operations": [{"op": "remove_line", "id": "extra"}]})
        self.assertEqual(set(page.api.text_lines(page.parse_xml(final))), {"line"})
        for operation in [
            {"op": "set_geometry", "id": "line", "baseline": "0,0 1001,0"},
            {"op": "order_lines", "id": "cell", "line_ids": []},
            {"op": "add_line", "id": "cell", "parent_id": "cell", "text": "bad",
             "coords": "0,0 1,0 1,1", "baseline": "0,0 1,0"},
        ]:
            with self.assertRaises(ValueError):
                page.prepare(SOURCE, {"operations": [operation]})

    def test_upload_conflict_preview_success_and_unknown_outcome(self):
        with tempfile.TemporaryDirectory() as directory:
            work = Path(directory)
            (work / "source.xml").write_bytes(SOURCE)
            (work / "draft.xml").write_bytes(self.draft())
            snapshot = dict(collection_id=1, document_id=2, page=3, parent_transcript_id=4,
                            source_file="source.xml", source_sha256=page.digest(SOURCE))
            (work / "snapshot.json").write_text(json.dumps(snapshot))
            args = argparse.Namespace(snapshot=work / "snapshot.json", xml=work / "draft.xml",
                                      apply=False, note="Offline test")
            with patch.object(page.api, "auth_headers") as auth:
                page.upload(args)
                auth.assert_not_called()
            args.apply = True
            with patch.object(page.api, "auth_headers", return_value={}), \
                 patch.object(page.api, "current_transcript", return_value={"tsId": 5}), \
                 patch.object(page.api, "request") as post:
                with self.assertRaises(ValueError):
                    page.upload(args)
                post.assert_not_called()
            with patch.object(page.api, "auth_headers", return_value={}), \
                 patch.object(page.api, "current_transcript", side_effect=[
                     {"tsId": 4, "status": "IN_PROGRESS"}, {"tsId": 5, "parentTsId": 4}]), \
                 patch.object(page.api, "fetch_page_xml", side_effect=[SOURCE, self.draft()]), \
                 patch.object(page.api, "request") as post:
                page.upload(args)
                self.assertEqual(post.call_count, 1)
                self.assertIn("overwrite=false", post.call_args.args[0])
            with patch.object(page.api, "auth_headers", return_value={}), \
                 patch.object(page.api, "current_transcript", return_value={"tsId": 4, "status": "IN_PROGRESS"}), \
                 patch.object(page.api, "fetch_page_xml", return_value=SOURCE), \
                 patch.object(page.api, "request", side_effect=RuntimeError("Timeout")) as post:
                with self.assertRaisesRegex(RuntimeError, "Historie prüfen"):
                    page.upload(args)
                self.assertEqual(post.call_count, 1)

    def test_entity_declarations_rejected(self):
        with self.assertRaises(ValueError):
            page.parse_xml(b'<!DOCTYPE PcGts [<!ENTITY x "text">]>' + SOURCE)


if __name__ == "__main__":
    unittest.main()
