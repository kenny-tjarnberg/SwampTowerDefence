class_name Lore
extends RefCounted
## The Keeper's Marks and the mini Lore tree, kept between runs in user://keeper.cfg
## (design doc milestone 6). Marks: 1 per night survived, +3 for winning the Tide.
## The doc's mini tree is six steps of 2 to 4 Marks; "Jebediah joins" and "+1 cabin
## window" wait for their own work, so two simple steps stand in for them for now
## (picks, marked below).

const SAVE := "user://keeper.cfg"
const TIDE_NIGHTS := 10
const MARKS_PER_NIGHT := 1
const MARKS_FOR_WIN := 3

const STEPS := [
	{"id": "spare_planks", "name": "Spare Planks", "cost": 2,
			"text": "Every Tide starts with 4 more Planks."},
	{"id": "free_gas", "name": "Dry Gas Store", "cost": 2,
			"text": "The first night's Bog Gas for the Bellows is free."},
	{"id": "long_post", "name": "Polished Glass", "cost": 3,
			"text": "Lantern Posts reach 1 tile further."},
	{"id": "spare_wicks", "name": "Spare Wicks", "cost": 3,
			"text": "Each dawn, relight one dark window for 2 Glow Dust."},
	# stand-ins (picks) for "Jebediah joins" and "+1 cabin window":
	{"id": "keeper_stride", "name": "Keeper's Stride", "cost": 2,
			"text": "Charlie walks 15% faster and his lantern reaches 20% wider."},
	{"id": "salt_wreck", "name": "Salted Wreckage", "cost": 4,
			"text": "Every dawn's wreckage holds 2 more Planks."},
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


func can_buy(id: String) -> bool:
	return not bought.has(id) and marks >= int(step(id).cost)


func buy(id: String) -> bool:
	if not can_buy(id):
		return false
	marks -= int(step(id).cost)
	bought.append(id)
	return true


## The Marks a Tide pays: nights survived (the night it was lost on doesn't count),
## plus the win bonus. Returns the lines for the end screen too.
static func pay(nights_survived: int, won: bool) -> Dictionary:
	var lines: Array[String] = ["Nights survived: %d  →  %d" % [nights_survived, nights_survived * MARKS_PER_NIGHT]]
	var total := nights_survived * MARKS_PER_NIGHT
	if won:
		lines.append("The Tide held: +%d" % MARKS_FOR_WIN)
		total += MARKS_FOR_WIN
	return {"marks": total, "lines": lines}


## Puts the bought steps into this Tide's Mods (after Mods.reset()).
func apply_bought() -> void:
	for id in bought:
		match id:
			"spare_planks": Mods.start_planks += 4
			"free_gas": Mods.free_gas_nights = maxi(Mods.free_gas_nights, 1)
			"long_post": Mods.post_reach += 1.0 / 3.0   # +1 tile on the 3-tile post
			"spare_wicks": Mods.spare_wicks = true
			"keeper_stride":
				Mods.charlie_speed += 0.15
				Mods.charlie_lantern += 0.2
			"salt_wreck": Mods.washup_planks += 2
