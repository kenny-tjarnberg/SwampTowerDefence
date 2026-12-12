class_name Lore
extends RefCounted
## The Keeper's Marks and the Lore tree, kept between runs in user://keeper.cfg.
## Owner: "you get charged, you might kill a few, you gain a currency, then you loose,
## then you get to upgrade ... to gain power for the next round". So every drowned put
## down pays a Mark at once, a lost Tide still pays, and the tree is three branches
## of four steps, each needing the one above it. Early Tides are meant to be lost.
## Every number is a pick. Ids of older saves' steps are kept.

const SAVE := "user://keeper.cfg"
const TIDE_NIGHTS := 10
const MARKS_PER_NIGHT := 3
const MARKS_FOR_WIN := 15
## Marks for putting each kind down (paid the moment it falls).
const KILL_MARKS := {EnemyTypes.Kind.BLOATED_SAILOR: 1, EnemyTypes.Kind.BONE_CRAB: 1, EnemyTypes.Kind.BLOATED_CAPTAIN: 8}

const BRANCHES := ["Light", "Hearth", "Bog"]
const STEPS := [
	{"id": "long_post", "branch": 0, "name": "Polished Glass", "cost": 8,
			"text": "Lantern Posts reach 1 tile further."},
	{"id": "keeper_stride", "branch": 0, "name": "Glassblower", "cost": 18,
			"text": "Lantern Post upgrades cost 1 less Glow Dust."},
	{"id": "tallow_store", "branch": 0, "name": "Tallow Store", "cost": 32,
			"text": "Lantern Posts pulse 15% faster."},
	{"id": "keeper_flame", "branch": 0, "name": "Keeper's Flame", "cost": 50,
			"text": "Lantern Post pulses hurt 25% more."},
	{"id": "spare_planks", "branch": 1, "name": "Glow Jar", "cost": 8,
			"text": "Every Tide starts with 4 more Glow Dust."},
	{"id": "salt_wreck", "branch": 1, "name": "Early Light", "cost": 18,
			"text": "Every dawn pays 2 more Glow Dust."},
	{"id": "spare_wicks", "branch": 1, "name": "Spare Wicks", "cost": 32,
			"text": "Each dawn, relight one dark window for 2 Glow Dust."},
	{"id": "shutters", "branch": 1, "name": "Thick Shutters", "cost": 50,
			"text": "Each night the cabin turns the first drowned away."},
	{"id": "free_gas", "branch": 2, "name": "Still Air", "cost": 8,
			"text": "The fog rolls in 20% slower at night."},
	{"id": "iron_stakes", "branch": 2, "name": "Bright Hearth", "cost": 18,
			"text": "The cabin's light burns the fog back 50% harder."},
	{"id": "deep_mud", "branch": 2, "name": "Deep Mud", "cost": 32,
			"text": "The drowned walk 8% slower."},
	{"id": "second_sight", "branch": 2, "name": "Second Sight", "cost": 50,
			"text": "Every relic pick offers 4 instead of 3."},
]

var marks := 0
var bought: Array = []
var tides := 0
var best_night := 0


func load_save() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE) != OK:
		return
	marks = cfg.get_value("keeper", "marks", 0)
	bought = cfg.get_value("keeper", "bought", [])
	tides = cfg.get_value("keeper", "tides", 0)
	best_night = cfg.get_value("keeper", "best_night", 0)


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("keeper", "marks", marks)
	cfg.set_value("keeper", "bought", bought)
	cfg.set_value("keeper", "tides", tides)
	cfg.set_value("keeper", "best_night", best_night)
	cfg.save(SAVE)


static func step(id: String) -> Dictionary:
	for s in STEPS:
		if s.id == id:
			return s
	return {}


## The step above `id` in its branch, or "" for a branch's first step.
static func needs(id: String) -> String:
	var s := step(id)
	var prev := ""
	for t in STEPS:
		if t.id == id:
			return prev
		if t.branch == s.branch:
			prev = t.id
	return ""


func unlocked(id: String) -> bool:
	return needs(id) == "" or bought.has(needs(id))


func can_buy(id: String) -> bool:
	return not bought.has(id) and unlocked(id) and marks >= int(step(id).cost)


func buy(id: String) -> bool:
	if not can_buy(id):
		return false
	marks -= int(step(id).cost)
	bought.append(id)
	return true


## The Marks a Tide pays: the drowned put down (already counted as they fell), nights survived (the night it was lost on doesn't count),
## plus the win bonus. Returns the lines for the end screen too.
static func pay(nights_survived: int, won: bool, kill_marks := 0) -> Dictionary:
	var lines: Array[String] = ["Drowned put down  →  %d" % kill_marks,
			"Nights survived: %d  →  %d" % [nights_survived, nights_survived * MARKS_PER_NIGHT]]
	var total := kill_marks + nights_survived * MARKS_PER_NIGHT
	if won:
		lines.append("The Tide held: +%d" % MARKS_FOR_WIN)
		total += MARKS_FOR_WIN
	return {"marks": total, "lines": lines}


## Puts the bought steps into this Tide's Mods (after Mods.reset()).
func apply_bought() -> void:
	for id in bought:
		match id:
			"spare_planks": Mods.start_dust += 4
			"free_gas": Mods.fog_feed *= 0.8
			"long_post": Mods.post_reach += 1.0 / 3.0   # +1 tile on the 3-tile post
			"spare_wicks": Mods.spare_wicks = true
			"keeper_stride": Mods.upgrade_discount += 1
			"tallow_store": Mods.post_speed += 0.15
			"keeper_flame": Mods.post_damage += 0.25
			"shutters": Mods.shutters += 1
			"iron_stakes": Mods.keeper_light += 0.5
			"deep_mud": Mods.drowned_slow *= 0.92
			"second_sight": Mods.relic_choices = 4
			"salt_wreck": Mods.dawn_dust += 2
