from argparse import ArgumentParser
from collections import defaultdict, deque
import hashlib
import base64
import html
import json
from pathlib import Path
import re
import shutil
import subprocess
from tempfile import TemporaryDirectory

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
DEFAULT_OUTPUT = ROOT / "docs" / "余潮信标-战区数据.html"

def read_exports(godot, pack):
    with TemporaryDirectory(prefix="aftertide-field-data-") as output:
        work = Path(output)
        engine = [godot, "--headless", "--audio-driver", "Dummy", "--path", str(ROOT)]
        if pack:
            engine.extend(["--main-pack", str(pack.resolve())])
        for name in ("loot", "red", "monsters"):
            process = subprocess.run(
                [*engine, "--log-file", str(work / f"{name}.log"), "--script",
                 str(HERE / f"export_{name}.gd"), "--", str(work)],
                capture_output=True, text=True, timeout=300,
            )
            diagnostics = process.stdout + process.stderr
            if process.returncode or "SCRIPT ERROR:" in diagnostics or "Parse Error:" in diagnostics:
                raise RuntimeError(f"{name} export failed\n{diagnostics}")
            if not (work / f"{name}.json").is_file():
                raise RuntimeError(f"{name} export produced no data\n{diagnostics}")
            print(f"{name} export complete", flush=True)
        return [json.loads((work / f"{name}.json").read_text()) for name in ("loot", "red", "monsters")]

def choose(row, keys):
    return {key: value for key, value in row.items() if key in keys}

def dump(value):
    return json.dumps(value, ensure_ascii=False, separators=(",", ":"), allow_nan=False)

def compact(value):
    if isinstance(value, float):
        return round(value, 4 if abs(value) >= 1 else 10)
    if isinstance(value, list):
        return [compact(item) for item in value]
    if isinstance(value, dict):
        return {key: compact(item) for key, item in value.items()}
    return value

def intern(value, contents, indexes):
    key = dump(value)
    if key not in indexes:
        indexes[key] = len(contents)
        contents.append(value)
    return indexes[key]

def compress(source):
    result = bytearray()
    literals = bytearray()
    positions = defaultdict(lambda: deque(maxlen=16))

    def flush():
        if literals:
            result.append(len(literals) - 1)
            result.extend(literals)
            literals.clear()

    cursor = 0
    while cursor < len(source):
        length = 0
        distance = 0
        if cursor + 4 <= len(source):
            signature = source[cursor:cursor + 4]
            maximum = min(131, len(source) - cursor)
            for candidate in reversed(positions[signature]):
                if cursor - candidate > 65535:
                    break
                match = 4
                while match < maximum and source[candidate + match] == source[cursor + match]:
                    match += 1
                if match > length:
                    length, distance = match, cursor - candidate
                if match == maximum:
                    break
        if length:
            flush()
            result.extend((124 + length, distance >> 8, distance & 255))
        else:
            length = 1
            literals.append(source[cursor])
            if len(literals) == 128:
                flush()
        for index in range(cursor, min(cursor + length, len(source) - 3)):
            positions[source[index:index + 4]].append(index)
        cursor += length
    flush()
    return bytes(result)

def decompress(packed):
    result = bytearray()
    cursor = 0
    while cursor < len(packed):
        token = packed[cursor]
        cursor += 1
        if token < 128:
            length = token + 1
            result.extend(packed[cursor:cursor + length])
            cursor += length
            continue
        distance = int.from_bytes(packed[cursor:cursor + 2], "big")
        cursor += 2
        for _ in range(token - 124):
            result.append(result[-distance])
    return bytes(result)

def encode_payload(rainbow, red, monsters):
    main_rates = {"rainbow_noncar", "rainbow_chip", "rainbow_ammo", "rainbow_attachment", "element_core",
                  "gold_collectible", "car_gold", "car_red", "rainbow_car", "gold_medicine", "red_medicine", "rainbow_medicine"}
    rainbow_rows = []
    for original in rainbow["rows"]:
        row = choose(original, {"map", "tier", "depth", "clear", "sources", "night", "special", "expected_core"})
        row["night"].pop("chest_boss_clear_red_treasure", None)
        for property_name in ("clear", "sources"):
            row[property_name] = choose(row[property_name], main_rates)
        rainbow_rows.append(row)

    red_rows = [
        {
            **choose(row, {"map_id", "tier_id", "depth", "protection"}),
            "all_red_non_car": choose(row["all_red_non_car"], {"clear_day"}),
            "limited_red": choose(row["limited_red"], {"safe", "signature", "boss", "final_boss", "clear"}),
            "common_red": choose(row["common_red"], {"safe", "signature", "ordinary", "boss", "final_boss", "clear"}),
            "attribute": choose(row["attribute"], {"safe", "signature", "boss", "clear", "material"}),
            "safe_core": choose(row["safe_core"], {"boss", "clear"}),
            "night_red": choose(row["night_red"], {"any_clear_named_sources"}),
        }
        for row in red["rows"]
    ]

    def key(row):
        return row.get("map", row.get("map_id")), row.get("tier", row.get("tier_id")), row["depth"]

    keys = {key(row) for row in rainbow_rows}
    if (not keys or keys != {key(row) for row in red_rows}
        or any(keys != {key(row) for row in monsters["rows"] if row["night"] == night} for night in (False, True))):
        raise ValueError("The drop and monster exports contain different map and difficulty selections")

    stats, bosses = [], []
    stats_ids, boss_ids = {}, {}
    forge_stats, forge_stats_ids = [], {}
    monster_rows = []

    def encode_stats(record):
        values = [compact(record[key]) for key in ("hp", "shield", "armor", "damage", "speed")]
        return intern(values, stats, stats_ids)

    for row in monsters["rows"]:
        encoded_groups = {
            name: [
                encode_stats(group),
                {kind: encode_stats(record) for kind, record in group["types"].items()} if name != "boss" else {}
            ]
            for name, group in row["groups"].items()
        }
        encoded_bosses = intern(compact(row["bosses"]), bosses, boss_ids)
        encoded_forge = intern(compact(row["forge_bosses"]), forge_stats, forge_stats_ids)
        monster_rows.append([*key(row), row["night"], encoded_groups, encoded_bosses, encoded_forge])

    return compact({
        "rainbow": {"rows": rainbow_rows}, "red": {"rows": red_rows},
        "forge": {key: value["forge"] for key, value in rainbow["maps"].items()},
        "titles": monsters["titles"], "depth": monsters["depth"], "monsters": monster_rows,
        "monsterStats": stats, "bosses": bosses, "forgeStats": forge_stats
    })

def initial_table(rainbow):
    columns = {
        "rainbow_noncar": "彩色藏品", "rainbow_chip": "彩色芯片", "rainbow_ammo": "彩色子弹",
        "rainbow_attachment": "彩色配件", "element_core": "元素核心", "rainbow_car": "彩车",
    }
    headers = "".join(f'<th scope="col" class="text-end">{title}</th>' for title in columns.values())
    rows = []
    for row in rainbow["rows"]:
        if row["tier"] != "no_return" or row["depth"] != 10:
            continue
        numbers = "".join(
            f'<td class="text-end tabular-nums">{row["clear"][name]:.2%}</td>' for name in columns
        )
        title = html.escape(rainbow["maps"][row["map"]]["name"])
        rows.append(f'<tr><th scope="row">{title}</th>{numbers}</tr>')
    return f"""
<p class="text-small text-muted">无人生还 10 档 · 白天清图概率 · 计入固定容器和首领</p>
<div class="table-responsive report-table-wrap">
  <table class="table table-sm" aria-label="彩色物资清图概率">
    <thead><tr><th scope="col">地图</th>{headers}</tr></thead>
    <tbody>{"".join(rows)}</tbody>
  </table>
</div>
""".strip()

def render_fragment(payload, rainbow, version):
    raw = dump(payload).encode()
    packed = compress(raw)
    if decompress(packed) != raw:
        raise ValueError("The report data could not be losslessly compressed")
    base64_data = base64.b64encode(packed).decode()
    encoded = " +\n        ".join(dump(base64_data[i:i + 1600]) for i in range(0, len(base64_data), 1600))
    template = (HERE / "template.html").read_text()
    content = (template.replace("__DATA__", encoded)
        .replace("__DATA_SIZE__", str(len(raw)))
        .replace("__INITIAL_TABLE__", initial_table(rainbow))
        .replace("__VERSION__", html.escape(version)))
    if content.count("<script>") != 1 or len(content.encode()) > 1_000_000:
        raise ValueError("The fragment must contain one script and remain within the inline size limit")
    return content, raw

def write_if_changed(path, content, fingerprint):
    marker = f"<!-- aftertide-field-data: {fingerprint} -->"
    if path.exists() and marker in path.read_text():
        print(f"Reused {path}")
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(marker+"\n"+content)
    print(f"Updated {path} ({path.stat().st_size:,} bytes)")

def main():
    parser = ArgumentParser(description="Regenerate the offline and inline field data reports.")
    engine = ROOT / ".tools" / "Godot.app" / "Contents" / "MacOS" / "Godot"
    parser.add_argument("--godot", default=shutil.which("godot") or str(engine))
    parser.add_argument("--pack", type=Path, help="Use an exported game data package as the source")
    parser.add_argument("--output", type=Path, default=DEFAULT_OUTPUT)
    parser.add_argument("--inline", type=Path, help="Optional target for the single inline fragment")
    options = parser.parse_args()
    rainbow, red, monsters = read_exports(options.godot, options.pack)
    version = monsters["version"]
    expected = re.search(r'config/version="([^"]+)"', (ROOT / "project.godot").read_text()).group(1)
    if version != expected or rainbow["version"] != expected:
        raise ValueError(f"Report export is for {version}, expected version {expected}")
    fragment, data = render_fragment(encode_payload(rainbow, red, monsters), rainbow, version)
    template = (HERE / "template.html").read_bytes()
    shell = (HERE / "offline.html").read_text()
    fingerprint = hashlib.sha256(template + data).hexdigest()
    offline_fingerprint = hashlib.sha256(template + data + shell.encode()).hexdigest()
    write_if_changed(options.output, shell.replace("__FRAGMENT__", fragment), offline_fingerprint)
    if options.inline:
        write_if_changed(options.inline, fragment, fingerprint)

if __name__ == "__main__":
    main()
