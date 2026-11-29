#!/usr/bin/env python3
"""Build a standalone offline report from values exported by the game itself."""
from pathlib import Path
import base64
import hashlib
import json

ROOT = Path(__file__).resolve().parent.parent
sources = {
    'framework': ROOT / 'docs/4.2数值导出原始.json',
    'armor': ROOT / 'docs/4.2装甲与售价数值.json',
}
data = {key: json.loads(path.read_text()) for key, path in sources.items()}
data['sources'] = {str(path.relative_to(ROOT)): hashlib.sha256(path.read_bytes()).hexdigest() for path in sources.values()}
template = (ROOT / 'docs/templates/balance42.html').read_text()
encoded = json.dumps(data, ensure_ascii=False, separators=(',', ':')).replace('<', '\\u003c')
art = base64.b64encode((ROOT / 'assets/ui/menu_keyart_20.png').read_bytes()).decode()
html = template.replace('__DATA__', encoded).replace('__ART__', 'data:image/png;base64,' + art)
target = ROOT / 'docs/归途雾岸4.2-数值框架与后续更新.html'
target.write_text(html)
print(f'{target} ({target.stat().st_size:,} bytes; fully offline)')
