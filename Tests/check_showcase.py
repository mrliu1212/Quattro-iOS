"""Check GitHub image paths in the published guides, including on case-insensitive Macs."""
import re
import struct
from pathlib import Path

root = Path(__file__).resolve().parents[1]
count = 0
for page in [root / "README.md", *(root / "Docs").glob("*.md")]:
    sources = re.findall(r'<img\b[^>]*\bsrc="([^"]+)"|!\[[^\]]*\]\(([^)]+)\)', page.read_text(encoding="utf-8"))
    if page.name == "README.md" and not sources:
        raise SystemExit("Missing README screenshots")
    for html, markdown in sources:
        path = page.parent
        for part in Path(html or markdown).parts:
            if part not in {child.name for child in path.iterdir()}:
                raise SystemExit(f"{page.name}: missing image or incorrect capitalization: {html or markdown}")
            path = path / part
        if path.suffix.lower() == ".png":
            with path.open("rb") as file:
                header = file.read(24)
            if not header.startswith(b"\x89PNG\r\n\x1a\n") or len(header) < 24 or min(struct.unpack(">II", header[16:24])) == 0:
                raise SystemExit(f"Invalid PNG header: {path}")
        count += 1
print(f"PASS {count} local documentation images")
