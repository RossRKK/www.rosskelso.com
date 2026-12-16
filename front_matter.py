"""The `+++`-fenced TOML front matter at the top of a Zola page."""

import tomllib

OPEN = "+++\n"
CLOSE = "\n+++\n"


def split_front_matter(text: str) -> tuple[str, str]:
    """Return the front matter block, fences included, and the body after it."""
    if not text.startswith(OPEN):
        raise ValueError("expected TOML front matter (+++) at the top of the file")
    end = text.find(CLOSE, len(OPEN) - 1)
    if end == -1:
        raise ValueError("front matter is never closed with +++")
    return text[: end + len(CLOSE)], text[end + len(CLOSE) :]


def front_matter_values(block: str) -> dict:
    """Parse a block from split_front_matter."""
    return tomllib.loads(block[len(OPEN) : -len(CLOSE)])
