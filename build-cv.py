#!/usr/bin/env python3
"""Render content/cv.md into the downloadable static/files/cv.pdf.

The CV page and its PDF come from the same markdown, so the download can no
longer fall behind the page. The markdown is parsed with marko, which follows
CommonMark as Zola's pulldown-cmark does — the CV leans on that, with lists
that start straight after a paragraph and raw HTML headings — and typeset by
WeasyPrint with cv.css, a print stylesheet rather than the site's theme.

Relative links (/files/...) resolve against the site's base_url, so they still
work once the PDF has been downloaded. The PDF is gitignored; run via
prepare-site in site.nix.
"""

import html
import sys
import tomllib
from pathlib import Path

import marko
import weasyprint

ROOT = Path(__file__).parent
SOURCE = ROOT / "content" / "cv.md"
STYLESHEET = ROOT / "cv.css"
OUTPUT = ROOT / "static" / "files" / "cv.pdf"
CONFIG = ROOT / "config.toml"


def main() -> None:
    site = tomllib.loads(CONFIG.read_text(encoding="utf-8"))
    try:
        pdf = render_cv(
            SOURCE.read_text(encoding="utf-8"),
            author=site["title"],
            base_url=site["base_url"],
            stylesheet=STYLESHEET,
        )
    except ValueError as error:
        sys.exit(f"{SOURCE.relative_to(ROOT)}: {error}")
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    OUTPUT.write_bytes(pdf)
    print(f"{SOURCE.relative_to(ROOT)} -> {OUTPUT.relative_to(ROOT)}")


def render_cv(text: str, *, author: str, base_url: str, stylesheet: Path) -> bytes:
    """Typeset a Zola page's markdown as a PDF, titled from its front matter."""
    front_matter, body = split_front_matter(text)
    title = f"{author} — {front_matter['title']}"
    document = weasyprint.HTML(
        string=html_document(title, author, marko.Markdown(extensions=["gfm"])(body)),
        # A trailing slash, so "files/x" and "/files/x" both land under the site.
        base_url=base_url.rstrip("/") + "/",
    )
    return document.write_pdf(stylesheets=[weasyprint.CSS(filename=stylesheet)])


def split_front_matter(text: str) -> tuple[dict, str]:
    """Split a `+++ ... +++` TOML front matter block off the top of a page."""
    if not text.startswith("+++\n"):
        raise ValueError("expected TOML front matter (+++) at the top of the file")
    end = text.find("\n+++\n", 3)
    if end == -1:
        raise ValueError("front matter is never closed with +++")
    return tomllib.loads(text[4:end]), text[end + 5 :]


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
