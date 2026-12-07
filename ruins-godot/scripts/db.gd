# Everything the demo knows about the Bellmourn heroes, read from the bm repo's own files (assets/data):
#   roster.json   every body, its class, sex and which suit each of its six armour groups came from
#   kit.json      each hero's weapon (main), off hand, what rides on the back, fighting style; every item's props
#   bodies.json   (tools/split_heroes.py) each body's height, pelvis and motion scale, and its slot meshes
#   clips.json    the hero clips' metadata and the hands' grip (the clips themselves: assets/anims/hero_anims.res)
#   authored_meta.json  the demo's own attack clips (tools/anim): length, hit times (s), root motion (master units/frame)
#   names.json    first names for the bodies
extends Node

const SLOTS := ["helm", "shoulders", "chest", "arms", "legs", "boots"]
const SLOT_NAMES := {"helm": "Head", "shoulders": "Shoulders", "chest": "Chest", "arms": "Arms", "legs": "Legs", "boots": "Feet"}
const CLASS_ORDER := ["paladin", "lancer", "archer", "rogue", "ninja", "dragoon", "boomerang", "bard"]
const CLASS_INFO := {
	"paladin": {"name": "Paladin", "blurb": "Holy plate. A great maul in both hands, or a mace and a kite shield. Throws hammers, consecrates the ground, heals with light.", "color": Color(1.0, 0.85, 0.45)},
	"lancer": {"name": "Lancer", "blurb": "A tourney lance and a tower shield. Thrusts from behind the board, charges through lines, bashes and walls up.", "color": Color(0.55, 0.75, 1.0)},
	"archer": {"name": "Archer", "blurb": "Bow and coloured string. Shoots where you aim, looses volleys, calls a rain of arrows and kites away.", "color": Color(0.5, 1.0, 0.6)},
	"rogue": {"name": "Rogue", "blurb": "A dagger in each fist. Quick cuts and hooks, a flurry, vanishes from sight, steps behind and backstabs.", "color": Color(0.85, 0.45, 1.0)},
	"ninja": {"name": "Ninja", "blurb": "Twin knives and snap kicks. Throws stars, shadow-steps through foes, comes down in a leaping kick.", "color": Color(0.45, 0.55, 1.0)},
	"dragoon": {"name": "Dragoon", "blurb": "Spear and pike. Thrusts and sweeps, a barrage of stabs, and the Jump: up into the sky and down on their heads.", "color": Color(1.0, 0.45, 0.35)},
	"boomerang": {"name": "Boomerang Knight", "blurb": "Two boomerangs that come home. Throws, double throws, a whirling storm, and fists and boots up close.", "color": Color(1.0, 0.7, 0.3)},
	"bard": {"name": "Bard", "blurb": "A sword and a lute. Cuts well enough, and sings: a war song, a marching song and a mending song.", "color": Color(1.0, 0.55, 0.75)},
}

var roster := {}        # id -> {cls, sex, groups, palette, height}
var bodies := {}        # id -> {slots, height, pelvisBase, pelvisRest, motionScale}
var kit := {}           # id -> {main, off, back, string, style, lute?}
var props := {}         # item -> {kind, length, reach, butt, ...}
var strings := {}       # bowstring colour name -> [r, g, b]
var by_kind := {}       # item kind -> [item ids]
var grip := {}          # "l"/"r" -> {fingers, thumb, palm, knuckles, length}
var clip_meta := {}     # clip name -> {dur, loop, stride, hits?, root?, fps?}
var anim_lib: AnimationLibrary
var monsters := {}      # monster id -> roster entry (height, clips, ...)
var female_names: Array = []
var male_names: Array = []
var _scenes := {}


func _ready() -> void:
	var r: Array = _json("res://assets/data/roster.json")
	for e in r:
		roster[e.id] = e
	bodies = _json("res://assets/heroes/bodies.json")
	var k: Dictionary = _json("res://assets/data/kit.json")
	kit = k.heroes
	props = k.props
	strings = k.strings
	for item in props:
		var kind: String = props[item].kind
		if not by_kind.has(kind):
			by_kind[kind] = []
		by_kind[kind].append(item)
	for kind in by_kind:
		by_kind[kind].sort()
	var cm: Dictionary = _json("res://assets/data/clips.json")
	grip = cm.grip
	for n in cm.clips:
		var c: Dictionary = cm.clips[n]
		clip_meta[n] = {"dur": c.dur, "loop": c.loop, "stride": c.get("stride")}
	var am: Dictionary = _json("res://assets/data/authored_meta.json")
	for n in am:
		var c: Dictionary = am[n]
		clip_meta[n] = {"dur": c.dur, "loop": c.loop, "stride": null, "hits": c.hits, "root": c.root, "on_l": c.get("on_l"), "draw_r": c.get("draw_r"), "fps": (float(c.frames) - 1.0) / maxf(0.001, float(c.dur))}
	anim_lib = load("res://assets/anims/hero_anims.res")
	monsters = _json("res://assets/data/monster_roster.json")
	var nm: Dictionary = _json("res://assets/data/names.json")
	female_names = nm.female
	male_names = nm.male


func _json(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func scene(path: String) -> PackedScene:
	# lighter builds keep no hero bodies around once nobody wears them (the select shows many in turn)
	if Main.lite and path.begins_with("res://assets/heroes/"):
		return load(path)
	if not _scenes.has(path):
		_scenes[path] = load(path)
	return _scenes[path]


func heroes_of(cls: String) -> Array:
	var out := []
	for id in roster:
		if roster[id].cls == cls:
			out.append(id)
	out.sort()
	return out


## Bodies whose slot pieces fit this one: same class and sex (the bm rule for a piece's shape to show).
func slot_donors(id: String) -> Array:
	var me: Dictionary = roster[id]
	var out := []
	for other in roster:
		if roster[other].cls == me.cls and roster[other].sex == me.sex:
			out.append(other)
	out.sort()
	return out


func display_name(id: String) -> String:
	var r: Dictionary = roster[id]
	var pool: Array = female_names if r.sex == "f" else male_names
	var h := 0
	for c in id.to_utf8_buffer():
		h = (h * 31 + c) % 1000003
	return "%s" % pool[h % pool.size()]


func item_title(item: String) -> String:
	if item == "":
		return "-"
	return item.replace("_", " ").capitalize()


func clip_dur(n: String) -> float:
	return float(clip_meta[n].dur) if clip_meta.has(n) else 1.0


## A clip's hit times as fractions of its length (the demo's own clips carry them; others: the fallback).
func clip_hits(n: String, fallback: Array = []) -> Array:
	var m: Dictionary = clip_meta.get(n, {})
	if not m.has("hits"):
		return fallback
	var out := []
	for h in m.hits:
		out.append(float(h) / maxf(0.001, float(m.dur)))
	return out


## How far a clip's body has come forward by time t (s), in master units: its root motion (0 if it has none).
func clip_root(n: String, t: float) -> float:
	var m: Dictionary = clip_meta.get(n, {})
	var r: Variant = m.get("root")
	if r == null:
		return 0.0
	var arr: Array = r
	var f: float = clampf(t * float(m.fps), 0.0, float(arr.size() - 1))
	var i := int(floor(f))
	var j := mini(i + 1, arr.size() - 1)
	return lerpf(float(arr[i]), float(arr[j]), f - float(i))


## How much a clip's left hand holds the right hand's item at time t (0..1; 0 for clips that don't say).
func clip_on_l(n: String, t: float) -> float:
	return _clip_curve(n, "on_l", t)


## How far a bow clip's right hand has the string drawn at time t (0..1; 0 for clips that don't say).
func clip_draw(n: String, t: float) -> float:
	return _clip_curve(n, "draw_r", t)


func _clip_curve(n: String, key: String, t: float) -> float:
	var m: Dictionary = clip_meta.get(n, {})
	var r: Variant = m.get(key)
	if r == null:
		return 0.0
	var arr: Array = r
	var f: float = clampf(t * float(m.fps), 0.0, float(arr.size() - 1))
	var i := int(floor(f))
	return lerpf(float(arr[i]), float(arr[mini(i + 1, arr.size() - 1)]), f - float(i))
