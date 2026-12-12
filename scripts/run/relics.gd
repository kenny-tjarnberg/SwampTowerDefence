class_name Relics
extends RefCounted
## Each dawn, pick 1 of 3 random relics: forgotten things dug out of the wreckage
## (design doc). Relics last one Tide. The doc names two ideas (a lens that bends
## light, a pump that drains mud); the rest of this list and every number are
## prototype picks, kept small so a Tide's picks add up to a style.

const LIST := {
	"cracked_lens": {"name": "Cracked Lens", "text": "Lantern Posts reach 20% further."},
	"tallow_wicks": {"name": "Tallow Wicks", "text": "Lantern Posts pulse 20% faster."},
	"brine_oil": {"name": "Brine Oil", "text": "Lantern Post pulses hurt 25% more."},
	"bellows_valve": {"name": "Bellows Valve", "text": "Fog Bellows puff 40% more often."},
	"iron_stakes": {"name": "Iron Stakes", "text": "Spike Barricades are built 60% tougher."},
	"salvage_hook": {"name": "Salvage Hook", "text": "Put-down drowned drop supplies twice as often."},
	"tide_chart": {"name": "Tide Chart", "text": "Every dawn's wreckage holds 3 more Planks."},
	"keepers_oil": {"name": "Keeper's Oil", "text": "The cabin's light burns the fog back 50% harder."},
	"eel_boots": {"name": "Eel-skin Boots", "text": "Charlie walks 25% faster."},
	"wide_wick": {"name": "Wide Wick", "text": "Charlie's lantern clears fog 35% wider."},
	"mud_pump": {"name": "Mud Pump", "text": "The drowned walk 10% slower everywhere."},
	"gas_bladder": {"name": "Gas Bladder", "text": "The Bellows burn no Bog Gas for the next 2 nights."},
}


static func apply(id: String, night := 1) -> void:
	match id:
		"cracked_lens": Mods.post_reach += 0.2
		"tallow_wicks": Mods.post_speed += 0.2
		"brine_oil": Mods.post_damage += 0.25
		"bellows_valve": Mods.bellows_speed += 0.4
		"iron_stakes": Mods.barricade_hp += 0.6
		"salvage_hook": Mods.drop_chance += 1.0
		"tide_chart": Mods.washup_planks += 3
		"keepers_oil": Mods.keeper_light += 0.5
		"eel_boots": Mods.charlie_speed += 0.25
		"wide_wick": Mods.charlie_lantern += 0.35
		"mud_pump": Mods.drowned_slow *= 0.9
		"gas_bladder": Mods.free_gas_nights = maxi(Mods.free_gas_nights, night + 2)


## Three different relics, none already owned this Tide (unless the list runs short).
static func offer(rng: RandomNumberGenerator, owned: Array) -> Array[String]:
	var pool: Array[String] = []
	for id in LIST:
		if not owned.has(id):
			pool.append(id)
	if pool.size() < 3:
		for id in LIST:
			if not pool.has(id):
				pool.append(id)
	var out: Array[String] = []
	while out.size() < 3 and not pool.is_empty():
		out.append(pool.pop_at(rng.randi() % pool.size()))
	return out
