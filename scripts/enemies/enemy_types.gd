class_name EnemyTypes
extends RefCounted
## Stats for each kind of drowned. Numbers from the design doc's first-pass table.

enum Kind { BLOATED_SAILOR, BONE_CRAB, BLOATED_CAPTAIN }

const STATS := {
	Kind.BLOATED_SAILOR: {
		"name": "Bloated Sailor",
		"hp": 60.0,
		"speed": 0.85,         # tiles per second (owner: "the enemies are to slow"; was 0.6)
		"route": LanePaths.Route.WALK,
		"radius": 15.0,        # placeholder body size, px
		"bash": 12.0,          # damage per second to a barricade in its way (pick)
		"color": Color("7d8a6e"),
	},
	Kind.BONE_CRAB: {
		"name": "Bone Crab",
		"hp": 25.0,
		"speed": 1.3,          # 1.6 felt too fast, 1.0 too slow (owner, both times)
		"route": LanePaths.Route.WALK,
		"radius": 9.0,
		"bash": 6.0,
		"color": Color("d9d2bb"),
	},
	## The boss of nights 5 and 10 (owner: "just make the boss a really big version of
	## the first enemy for now"): the Bloated Sailor's own art at twice the size,
	## slow and very hard to put down. Numbers are picks.
	Kind.BLOATED_CAPTAIN: {
		"name": "The Bloated Captain",
		"hp": 700.0,
		"speed": 0.45,
		"route": LanePaths.Route.WALK,
		"radius": 30.0,
		"bash": 50.0,
		"color": Color("6f7c60"),
	},
}

## How fog slows the drowned, by fog level (doc: 0%, 10%, 25%, 40%).
const FOG_SLOW: Array[float] = [0.0, 0.10, 0.25, 0.40]
## Chance per second of taking a wrong turn in Fog (level 2), from the doc.
const FOG_WRONG_TURN_PER_S := 0.15
## In Thick fog (level 3) they wander: chance a step goes a random way (prototype pick).
const THICK_WANDER_CHANCE := 0.5
## Mud slows walkers (doc pillar; amount is a prototype pick).
const MUD_SLOW := 0.25


static func stats(kind: int) -> Dictionary:
	return STATS[kind]
