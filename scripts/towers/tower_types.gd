class_name TowerTypes
## Tower numbers. First pass from the design doc ("First-pass numbers"); values marked
## "pick" are prototype choices, listed in docs/numbers.md.

enum Kind { LANTERN_POST, FOG_BELLOWS, SPIKE_BARRICADE }

const KIND_NAMES := {
	Kind.LANTERN_POST: "Lantern Post", Kind.FOG_BELLOWS: "Fog Bellows", Kind.SPIKE_BARRICADE: "Spike Barricade",
}
## Glow Dust to build each (picks).
const COSTS := {
	Kind.LANTERN_POST: 4,
	Kind.FOG_BELLOWS: 4,
	Kind.SPIKE_BARRICADE: 3,
}

## Fog Bellows (doc: +2 fog along 6 tiles of a lane).
## Squeezes every `every` s (pick); must stand within `near` tiles of a walking lane (pick).
const BELLOWS := {"fog": 2.0, "every": 12.0, "lane_len": 6, "near": 2.0}
## Spike Barricade (doc: 200 HP, blocks the beach lane).
const BARRICADE := {"hp": 200.0}

## Lantern Post stages: 1, 2, 3, then tier 4 down one of two paths.
enum Stage { T1, T2, T3, LENS, BURNER }

## Light towers lose range in fog and can't fire into Thick fog (design doc fog table).
const FOG_RANGE := [1.0, 0.8, 0.5, 0.5]

## Glow Dust to reach each stage (picks; the doc's 2 / 4 / 6 Scrap, now in Glow Dust).
const UPGRADE_COST := {Stage.T2: 4, Stage.T3: 6, Stage.LENS: 9, Stage.BURNER: 9}

## Per stage: range in tiles, damage per pulse, seconds between pulses, fog it burns
## around itself (tiles), height on screen in px (owner: Charlie-sized up to a bit
## taller, well under the cabin; Charlie is 40, the cabin about 140), art. Doc: range 3, 10 dmg/s, clears fog radius 1; each tier
## +30% damage or range. One pulse every 1.5 s of 15 damage = 10 dmg/s (pick).
const LANTERN := {
	Stage.T1: {"range": 3.0, "damage": 15.0, "every": 1.5, "burn": 1.0, "height": 44.0,
		"art": "res://art/towers/lantern_post_1.png"},
	Stage.T2: {"range": 3.0, "damage": 19.5, "every": 1.5, "burn": 1.0, "height": 50.0,
		"art": "res://art/towers/lantern_post_2.png"},
	Stage.T3: {"range": 3.9, "damage": 19.5, "every": 1.5, "burn": 1.0, "height": 56.0,
		"art": "res://art/towers/lantern_post_3.png"},
	# Lighthouse Lens: reaches far (pick: +30% range again)
	Stage.LENS: {"range": 5.1, "damage": 19.5, "every": 1.5, "burn": 1.0, "height": 62.0,
		"art": "res://art/towers/lantern_post_lens.png"},
	# Burner Lantern: hits hard and burns the fog back further (pick)
	Stage.BURNER: {"range": 3.9, "damage": 25.4, "every": 1.5, "burn": 2.0, "height": 54.0,
		"art": "res://art/towers/lantern_post_burner.png"},
}

## The stage an upgrade leads to. Tier 3 forks: `alt` picks the Burner instead of the Lens.
static func next_stage(stage: int, alt := false) -> int:
	match stage:
		Stage.T1:
			return Stage.T2
		Stage.T2:
			return Stage.T3
		Stage.T3:
			return Stage.BURNER if alt else Stage.LENS
	return -1


const STAGE_NAMES := {
	Stage.T1: "Lantern Post", Stage.T2: "Lantern Post II", Stage.T3: "Lantern Post III",
	Stage.LENS: "Lighthouse Lens", Stage.BURNER: "Burner Lantern",
}


## What it costs to build, after this Tide's relics.
static func cost(kind: int) -> int:
	var c: int = COSTS[kind]
	if kind == Kind.LANTERN_POST:
		c -= Mods.post_discount
	return maxi(1, c)


## What it costs to reach `stage`, after this Tide's Lore.
static func upgrade_cost(stage: int) -> int:
	return maxi(1, int(UPGRADE_COST[stage]) - Mods.upgrade_discount)
