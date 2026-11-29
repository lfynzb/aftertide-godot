extends RefCounted
## Illustrated skill glyphs and painted card fronts for the Tidewatch mode.

const GLYPHS := preload("res://assets/ui/aftertide/tidewatch/glyphs.webp")
const ILLUSTRATIONS := preload("res://assets/ui/aftertide/tidewatch/illustrations.webp")
const COLUMNS := 8
const GLYPH_SIZE := Vector2i(144, 144)
const ILLUSTRATION_SIZE := Vector2i(360, 270)
# Atlas order is shared by the first 32 cells. Mechanic previews continue in the illustration atlas.
const KEYS := [
	"corgi_bark", "corgi_dash", "corgi_biscuit", "corgi_orbit", "corgi_bell",
	"wisp_ember", "wisp_chain", "wisp_mist", "wisp_echo", "wisp_lantern",
	"drake_meteor", "drake_hearth", "drake_halo", "drake_scale", "drake_comet",
	"octopus_net", "octopus_buoys", "octopus_tentacle", "octopus_current", "octopus_bubble",
	"vitality", "boots", "power", "cadence", "reach", "regen", "guard", "magnet",
	"skill_power", "skill_haste", "compass", "lock", "claw_heavy", "claw_wide", "claw_double", "claw_purple",
]
const CLAW_MECHANICS := {4: "claw_heavy", 6: "claw_wide", 8: "claw_double"}

static var _glyphs: Dictionary[String, AtlasTexture] = {}
static var _illustrations: Dictionary[String, AtlasTexture] = {}

const POLAR_ART := preload("res://assets/ui/aftertide/tidewatch/polar-post.webp")
const POLAR_MARKS := preload("res://assets/ui/aftertide/tidewatch/polar-post-marks.svg")
const POLAR_KEYS := preload("res://scripts/salvage_polar_post.gd").KEYS
static var _polar_cells := {}

static func _polar_cell(key: String, illustration_cell: bool) -> AtlasTexture:
	var cache_key := key if illustration_cell else key + "_mark"
	if not _polar_cells.has(cache_key):
		var i := POLAR_KEYS.find(key)
		var cell := AtlasTexture.new()
		cell.atlas = POLAR_ART if illustration_cell else POLAR_MARKS
		var side := cell.atlas.get_width() / 5.0
		cell.region = Rect2((i % 5)*side,floori(i / 5.0)*side,side,side)
		cell.filter_clip = true
		_polar_cells[cache_key] = cell
	return _polar_cells[cache_key]

static func glyph(skill_id: String) -> Texture2D:
	if skill_id in POLAR_KEYS: return _polar_cell(skill_id,false)
	if KEYS.find(skill_id) >= 32:
		skill_id = "corgi_dash"
	return _atlas_cell(_glyphs, GLYPHS, GLYPH_SIZE, skill_id)

static func illustration(skill_id: String, quality: String = "white", rank: int = 1) -> Texture2D:
	if skill_id in POLAR_KEYS: return _polar_cell(skill_id,true)
	if skill_id == "corgi_dash":
		var regular_key := "claw_purple" if quality == "purple" else skill_id
		skill_id = CLAW_MECHANICS.get(rank, regular_key)
	return _atlas_cell(_illustrations, ILLUSTRATIONS, ILLUSTRATION_SIZE, skill_id)

static func _atlas_cell(cache: Dictionary[String, AtlasTexture], source: Texture2D, cell_size: Vector2i, key: String) -> AtlasTexture:
	var index := KEYS.find(key)
	if index < 0:
		key = "compass"
		index = KEYS.find(key)
	if cache.has(key):
		return cache[key]
	@warning_ignore("integer_division")
	var position := Vector2i(index % COLUMNS, index / COLUMNS) * cell_size
	var cell := AtlasTexture.new()
	cell.atlas = source
	cell.region = Rect2(Vector2(position), Vector2(cell_size))
	cell.filter_clip = true
	cache[key] = cell
	return cell
