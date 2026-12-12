class_name TowerTypes
## Tower numbers. Owner (from the concept sheet): the Crow Roost (fast chip damage), the
## Harpoon Stump (one heavy shot, good on the boss) and the Witch Cauldron (lobs bog
## sludge at groups). Every number here is a prototype pick, to be tuned.

enum Kind { CROW_ROOST, HARPOON_STUMP, WITCH_CAULDRON }

const KIND_NAMES := {Kind.CROW_ROOST: "Crow Roost", Kind.HARPOON_STUMP: "Harpoon Stump",
		Kind.WITCH_CAULDRON: "Witch Cauldron"}
## Glow Dust to build one.
const COSTS := {Kind.CROW_ROOST: 3, Kind.HARPOON_STUMP: 5, Kind.WITCH_CAULDRON: 4}

## Stages: 1, 2, 3, then tier 4 down one of two forks (A = U, B = Shift+U).
enum Stage { T1, T2, T3, FORK_A, FORK_B }

## Towers that need to see lose range in fog and can't hit into Thick fog (design doc fog
## table). Crows fly over it and ignore it.
const FOG_RANGE := [1.0, 0.8, 0.5, 0.5]

## Glow Dust to reach each stage.
const UPGRADE_COST := {Stage.T2: 4, Stage.T3: 6, Stage.FORK_A: 9, Stage.FORK_B: 9}

## Per kind and stage. range (tiles), damage (per hit), every (seconds between shots),
## art (the sheet under art/towers/); and the extras each kind's shots use:
##   targets: crows sent at once      slow/slow_time: how much and how long a hit slows
##   pierce:  the harpoon hits all in its line      pin: seconds a hit holds them still
##   splash:  sludge radius (tiles)    poison/poison_time: damage a second, and for how long
## Art: the art thread's animated sheets (art/CREDITS.md "Animated towers").
const STATS := {
	Kind.CROW_ROOST: {   # 20 damage a second at one target (8 every 0.4 s)
		Stage.T1: {"range": 3.0, "damage": 8.0, "every": 0.4, "art": "crow_roost_base"},
		Stage.T2: {"range": 3.0, "damage": 10.0, "every": 0.4, "art": "crow_roost_base"},
		Stage.T3: {"range": 3.6, "damage": 10.0, "every": 0.4, "art": "crow_roost_base"},
		# Murder: two crows at once, at two drowned
		Stage.FORK_A: {"range": 3.6, "damage": 11.0, "every": 0.4, "targets": 2,
				"art": "crow_roost_murder"},
		# Raven: harder pecks, and a pecked drowned walks 20% slower for 1.5 s
		Stage.FORK_B: {"range": 3.6, "damage": 15.0, "every": 0.4, "slow": 0.2, "slow_time": 1.5,
				"art": "crow_roost_raven"},
	},
	Kind.HARPOON_STUMP: {   # one heavy shot at the toughest drowned in reach
		Stage.T1: {"range": 4.5, "damage": 100.0, "every": 2.5, "art": "harpoon_stump_base"},
		Stage.T2: {"range": 4.5, "damage": 130.0, "every": 2.5, "art": "harpoon_stump_base"},
		Stage.T3: {"range": 5.2, "damage": 130.0, "every": 2.5, "art": "harpoon_stump_base"},
		# Whaler: the harpoon goes through every drowned in its line
		Stage.FORK_A: {"range": 5.8, "damage": 160.0, "every": 2.5, "pierce": true,
				"art": "harpoon_stump_whaler"},
		# Chain: the harpoon holds its target still for 1.5 s
		Stage.FORK_B: {"range": 5.2, "damage": 170.0, "every": 2.5, "pin": 1.5,
				"art": "harpoon_stump_chain"},
	},
	Kind.WITCH_CAULDRON: {   # a glob of sludge onto the thickest group: hurts and slows them all
		Stage.T1: {"range": 3.5, "damage": 32.0, "every": 2.0, "splash": 1.2, "slow": 0.3, "slow_time": 3.0,
				"art": "witch_cauldron_base"},
		Stage.T2: {"range": 3.5, "damage": 40.0, "every": 2.0, "splash": 1.2, "slow": 0.3, "slow_time": 3.0,
				"art": "witch_cauldron_base"},
		Stage.T3: {"range": 4.0, "damage": 40.0, "every": 2.0, "splash": 1.2, "slow": 0.3, "slow_time": 3.0,
				"art": "witch_cauldron_base"},
		# Brimming: a bigger splash
		Stage.FORK_A: {"range": 4.0, "damage": 48.0, "every": 2.0, "splash": 1.8, "slow": 0.35,
				"slow_time": 3.0, "art": "witch_cauldron_brimming"},
		# Hex Brew: the sludge poisons, 12 damage a second for 4 s
		Stage.FORK_B: {"range": 4.0, "damage": 44.0, "every": 2.0, "splash": 1.2, "slow": 0.3,
				"slow_time": 3.0, "poison": 12.0, "poison_time": 4.0,
				"art": "witch_cauldron_hex"},
	},
}

const STAGE_NAMES := {
	Kind.CROW_ROOST: {Stage.T1: "Crow Roost", Stage.T2: "Crow Roost II", Stage.T3: "Crow Roost III",
			Stage.FORK_A: "Murder of Crows", Stage.FORK_B: "Raven Roost"},
	Kind.HARPOON_STUMP: {Stage.T1: "Harpoon Stump", Stage.T2: "Harpoon Stump II", Stage.T3: "Harpoon Stump III",
			Stage.FORK_A: "Whaler's Stump", Stage.FORK_B: "Chain Harpoon"},
	Kind.WITCH_CAULDRON: {Stage.T1: "Witch Cauldron", Stage.T2: "Witch Cauldron II",
			Stage.T3: "Witch Cauldron III", Stage.FORK_A: "Brimming Cauldron", Stage.FORK_B: "Hex Brew"},
}


static func stats(kind: int, stage: int) -> Dictionary:
	return STATS[kind][stage]


## The sheet for a stage. Frames are 192 px with the footing centre at (96, 184).
static func art(kind: int, stage: int) -> Texture2D:
	return load("res://art/towers/%s.png" % STATS[kind][stage].art)


const FRAME := 192
const FOOTING := Vector2(96, 184)
## Columns and rows: crows and cauldron have an idle row and an attack row of 6; the
## harpoon has 8 columns, idle rows 0-3 and attack rows 4-7 (facing SE, SW, NW, NE).
const SHEET := {Kind.CROW_ROOST: Vector2i(6, 2), Kind.HARPOON_STUMP: Vector2i(8, 8),
		Kind.WITCH_CAULDRON: Vector2i(6, 2)}
const IDLE_FRAMES := {Kind.CROW_ROOST: 6, Kind.HARPOON_STUMP: 4, Kind.WITCH_CAULDRON: 6}
const ATTACK_FRAMES := {Kind.CROW_ROOST: 6, Kind.HARPOON_STUMP: 8, Kind.WITCH_CAULDRON: 6}
const SHOT_FRAME := 3      ## the attack frame the shot leaves on
## On-screen scale per stage (the art thread: about 0.47); a little bigger each tier.
const STAGE_SCALE := {Stage.T1: 0.44, Stage.T2: 0.46, Stage.T3: 0.48, Stage.FORK_A: 0.5, Stage.FORK_B: 0.5}


static func stage_name(kind: int, stage: int) -> String:
	return STAGE_NAMES[kind][stage]


## The stage an upgrade leads to. Tier 3 forks: `alt` takes fork B.
static func next_stage(stage: int, alt := false) -> int:
	match stage:
		Stage.T1:
			return Stage.T2
		Stage.T2:
			return Stage.T3
		Stage.T3:
			return Stage.FORK_B if alt else Stage.FORK_A
	return -1


## What it costs to build, after this Tide's relics.
static func cost(kind: int) -> int:
	return maxi(1, int(COSTS[kind]) - Mods.post_discount)


## What it costs to reach `stage`, after this Tide's Lore.
static func upgrade_cost(stage: int) -> int:
	return maxi(1, int(UPGRADE_COST[stage]) - Mods.upgrade_discount)
