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
	"glass_kit": {"name": "Glass Kit", "text": "Lantern Post upgrades cost 1 less Glow Dust."},
	"storm_lamp": {"name": "Storm Lamp", "text": "Lantern Posts reach 10% further and pulse 10% faster."},
	"salvage_hook": {"name": "Salvage Hook", "text": "Glow Dust dropped by the drowned is often doubled."},
	"tide_chart": {"name": "Tide Chart", "text": "Every dawn pays 3 more Glow Dust."},
	"keepers_oil": {"name": "Keeper's Oil", "text": "The cabin's light burns the fog back 50% harder."},
	"cheap_glass": {"name": "Cheap Glass", "text": "Lantern Posts cost 1 less Glow Dust."},
	"wide_wick": {"name": "Wide Wick", "text": "Lantern Posts burn the fog back 50% wider."},
	"mud_pump": {"name": "Mud Pump", "text": "The drowned walk 10% slower everywhere."},
	"spare_pane": {"name": "Spare Pane", "text": "Relight one dark cabin window now, and the fog rolls in 10% slower."},
}


static func apply(id: String) -> void:
	match id:
		"cracked_lens": Mods.post_reach += 0.2
		"tallow_wicks": Mods.post_speed += 0.2
		"brine_oil": Mods.post_damage += 0.25
		"glass_kit": Mods.upgrade_discount += 1
		"storm_lamp":
			Mods.post_reach += 0.1
			Mods.post_speed += 0.1
		"salvage_hook": Mods.kill_bonus += 0.5
		"tide_chart": Mods.dawn_dust += 3
		"keepers_oil": Mods.keeper_light += 0.5
		"cheap_glass": Mods.post_discount += 1
		"wide_wick": Mods.post_burn += 0.5
		"mud_pump": Mods.drowned_slow *= 0.9
		"spare_pane": Mods.fog_feed *= 0.9   # main relights the window


## Mods.relic_choices (3) different relics, none already owned this Tide (unless the list runs short).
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
	while out.size() < Mods.relic_choices and not pool.is_empty():
		out.append(pool.pop_at(rng.randi() % pool.size()))
	return out
