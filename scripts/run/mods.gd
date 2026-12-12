class_name Mods
extends RefCounted
## What this Tide's Lore steps and relics change, as plain multipliers and flags that
## the towers, Charlie, the supplies and the night read. reset() at the start of every
## Tide, then Lore.apply_bought() and each relic picked at dawn add to it.
## (Static, so the code that reads them needs no wiring.)

static var post_reach := 1.0        ## Lantern Post reach
static var post_speed := 1.0        ## Lantern Post pulses per second
static var post_damage := 1.0
static var bellows_speed := 1.0     ## Fog Bellows puffs per second
static var barricade_hp := 1.0
static var drop_chance := 1.0       ## chance a put-down drowned drops something
static var washup_planks := 0       ## extra Planks in every dawn's wreckage
static var keeper_light := 1.0      ## how hard the cabin's light burns the fog
static var charlie_speed := 1.0
static var charlie_lantern := 1.0   ## the reach of Charlie's lantern in the fog
static var start_planks := 0
static var free_gas_nights := 0     ## the first N nights' Bog Gas costs nothing
static var spare_wicks := false     ## relight one dark window each dawn for 2 Glow Dust
static var drowned_slow := 1.0      ## the drowned's speed


static func reset() -> void:
	post_reach = 1.0
	post_speed = 1.0
	post_damage = 1.0
	bellows_speed = 1.0
	barricade_hp = 1.0
	drop_chance = 1.0
	washup_planks = 0
	keeper_light = 1.0
	charlie_speed = 1.0
	charlie_lantern = 1.0
	start_planks = 0
	free_gas_nights = 0
	spare_wicks = false
	drowned_slow = 1.0
