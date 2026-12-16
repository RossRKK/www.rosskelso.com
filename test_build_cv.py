"""Tests for build-cv.py. Run with `nix flake check` (the `cv` check)."""

import importlib.util
import io
import unittest
from pathlib import Path

import pypdf

ROOT = Path(__file__).parent

spec = importlib.util.spec_from_file_location("build_cv", ROOT / "build-cv.py")
build_cv = importlib.util.module_from_spec(spec)
spec.loader.exec_module(build_cv)

PAGE = """\
+++
title = "CV"
date = "2026-12-16"
+++

<h2>Jo Bloggs<a class="fa fa-github" href="https://github.com/example"></a></h2>

<h3>Acme - Engineer (since 2026)</h3>
Building widgets.

Lead developer for [Widget Report](/files/widget-report.pdf) `python`
 * Shipped the widget pipeline.
 * Halved the widget backlog.

<!-- **Hidden project**
 * Never shipped. -->
"""


def render(page: str = PAGE) -> pypdf.PdfReader:
    pdf = build_cv.render_cv(
        page,
        author="Jo Bloggs",
        base_url="https://example.com",
        stylesheet=ROOT / "cv.css",
    )
    return pypdf.PdfReader(io.BytesIO(pdf))


def text_of(reader: pypdf.PdfReader) -> str:
    return "\n".join(page.extract_text() for page in reader.pages)


def link_targets(reader: pypdf.PdfReader) -> list[str]:
    return [
        annotation.get_object()["/A"]["/URI"]
        for page in reader.pages
        for annotation in page.get("/Annots", [])
        if annotation.get_object()["/Subtype"] == "/Link"
    ]


class RenderCvTest(unittest.TestCase):
    def test_body_text_is_typeset_without_the_front_matter(self):
        text = text_of(render())
        self.assertIn("Acme - Engineer (since 2026)", text)
        self.assertIn("Building widgets.", text)
        self.assertNotIn("date =", text)

    def test_a_list_straight_after_a_paragraph_is_a_list(self):
        # CommonMark, as Zola renders it; older markdown needs a blank line.
        # pypdf extracts the bullet glyphs after the item text, not before it.
        text = text_of(render())
        self.assertIn("\nShipped the widget pipeline.\n", text)
        self.assertEqual(text.count("•"), 2)

    def test_site_relative_links_point_at_the_live_site(self):
        self.assertIn("https://example.com/files/widget-report.pdf", link_targets(render()))

    def test_icon_links_are_left_out(self):
        self.assertNotIn("https://github.com/example", link_targets(render()))

    def test_commented_out_sections_are_left_out(self):
        self.assertNotIn("Hidden project", text_of(render()))

    def test_metadata_title_names_the_author_and_page(self):
        metadata = render().metadata
        self.assertEqual(metadata.title, "Jo Bloggs — CV")
        self.assertEqual(metadata.author, "Jo Bloggs")

    def test_a_page_without_front_matter_is_refused(self):
        with self.assertRaises(ValueError):
            render("<h2>Jo Bloggs</h2>\n")

    def test_a_page_whose_front_matter_is_never_closed_is_refused(self):
        with self.assertRaises(ValueError):
            render('+++\ntitle = "CV"\n<h2>Jo Bloggs</h2>\n')


if __name__ == "__main__":
    unittest.main()
