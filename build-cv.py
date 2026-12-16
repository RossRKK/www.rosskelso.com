#!/usr/bin/env python3
"""Typeset content/cv.md as static/files/cv.pdf, so the download always matches the CV page."""

import html
import sys
import tomllib
from pathlib import Path

import marko
import weasyprint

from front_matter import front_matter_values, split_front_matter

ROOT = Path(__file__).parent
SOURCE = ROOT / "content" / "cv.md"
STYLESHEET = ROOT / "cv.css"
OUTPUT = ROOT / "static" / "files" / "cv.pdf"
CONFIG = ROOT / "config.toml"


def main() -> None:
    site_config = tomllib.loads(CONFIG.read_text(encoding="utf-8"))
    try:
        pdf = render_cv(
            SOURCE.read_text(encoding="utf-8"),
            # The site is titled with its owner's name.
            author=site_config["title"],
            base_url=site_config["base_url"],
            stylesheet=STYLESHEET,
        )
    except ValueError as error:
        sys.exit(f"{SOURCE.relative_to(ROOT)}: {error}")
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    OUTPUT.write_bytes(pdf)
    print(f"{SOURCE.relative_to(ROOT)} -> {OUTPUT.relative_to(ROOT)}")


def render_cv(text: str, *, author: str, base_url: str, stylesheet: Path) -> bytes:
    front_matter, body = split_front_matter(text)
    title = f"{author} — {front_matter_values(front_matter)['title']}"
    # CommonMark, so lists straight after a paragraph and raw HTML headings render as on the page.
    markdown = marko.Markdown(extensions=["gfm"])
    document = weasyprint.HTML(
        string=html_document(title, author, markdown(body)),
        # Site-relative links resolve against the live site, so they still work in a downloaded PDF.
        base_url=base_url,
    )
    return document.write_pdf(stylesheets=[weasyprint.CSS(filename=stylesheet)])


def html_document(title: str, author: str, body: str) -> str:
    # WeasyPrint copies <title> and the author meta into the PDF's metadata.
    return (
        '<!doctype html><html lang="en"><head><meta charset="utf-8">'
        f"<title>{html.escape(title)}</title>"
        f'<meta name="author" content="{html.escape(author)}">'
        f"</head><body>{body}</body></html>"
    )


if __name__ == "__main__":
    main()
