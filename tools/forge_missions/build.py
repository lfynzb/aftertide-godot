"""Generate the standalone Godot mission design review page."""
import json
from pathlib import Path


def embedded_json(path):
    data = json.loads(path.read_text(encoding="utf8"))
    encoded = json.dumps(data, ensure_ascii=False, separators=(",", ":"))
    return encoded.replace("<", "\\u003c").replace(">", "\\u003e").replace("&", "\\u0026")


here = Path(__file__).resolve().parent
root = here.parents[1]
template = (here / "template.html").read_text(encoding="utf8")
template = template.replace("__FORGE_MISSION_DATA__", embedded_json(root / "docs" / "forge-missions-draft.json"))
template = template.replace("__FORGE_MIGRATION_052__", embedded_json(here / "migration-0.5.2.json"))
output = root / "docs" / "余潮信标-神铸站任务重制.html"
output.write_text(template, encoding="utf8")
