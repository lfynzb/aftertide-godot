"""Assemble the offline issuer from the engine export (one positional directory)."""
import base64
import io
import json
import re
import sys
from pathlib import Path

from PIL import Image

root = Path(__file__).resolve().parents[2]
directory = Path(sys.argv[1])
items = json.loads((directory / "items.json").read_text())
if len({row["serial"] for row in items}) != len(items):
    raise ValueError("Duplicate catalogue serial")
pages = []
for index in range(max(row["icon"] for row in items) // 144 + 1):
    image = Image.open(directory / f"page-{index}.png").convert("RGBA")
    buffer = io.BytesIO()
    image.save(buffer, "WEBP", quality=84, method=6)
    pages.append("data:image/webp;base64," + base64.b64encode(buffer.getvalue()).decode())
code = (root / "scripts/formal_item_codes.gd").read_text()
template = Path(__file__).with_name("atlas_template.html").read_text()
project = (root / "project.godot").read_text()
version = re.search(r'^config/version="([0-9.]+)"', project, re.MULTILINE)[1]
if version.count(".") == 2 and version.endswith(".0"):
    version = version[:-2]
public_key = re.search(r"-----BEGIN PUBLIC KEY-----\s*([A-Za-z0-9+/=\s]+?)\s*-----END PUBLIC KEY-----", code)[1]
aes = re.search(r'const CIPHER_KEY := "([0-9a-f]{64})"', code)[1]
html = (template.replace("__ITEMS__", json.dumps(items, ensure_ascii=False, separators=(",", ":")).replace("<", "\\u003c"))
        .replace("__PAGES__", json.dumps(pages)).replace("__AES__", aes)
        .replace("__PUBLIC__", "".join(public_key.split())).replace("__VERSION__", version))
output = root / "发行工具" / f"余潮信标-{version}-全物品图鉴与兑换码签发.html"
output.write_text(html)
print(output, len(items), "serials,", len(pages), "illustrated sheets")
