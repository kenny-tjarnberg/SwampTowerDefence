class_name Stock
extends RefCounted
## What the Keeper has to build with. Doc: start 12 Planks, 4 Glow Dust, 3 Bog Gas;
## each dawn pays 6 Planks, 2 Glow Dust, 2 Bog Gas and 1-4 Scrap.

const START := {"planks": 12, "glow_dust": 4, "bog_gas": 3, "scrap": 0}
const DAWN_PAY := {"planks": 6, "glow_dust": 2, "bog_gas": 2}
const DAWN_SCRAP := Vector2i(1, 4)

var have := {}


func _init() -> void:
	reset()


func reset() -> void:
	have = START.duplicate()


func can_pay(cost: Dictionary) -> bool:
	for k in cost:
		if have.get(k, 0) < cost[k]:
			return false
	return true


## Takes the cost if there is enough; returns whether it did.
func pay(cost: Dictionary) -> bool:
	if not can_pay(cost):
		return false
	for k in cost:
		have[k] -= cost[k]
	return true


## The dawn's pay after a night survived; returns the Scrap found.
func dawn(rng: RandomNumberGenerator) -> int:
	for k in DAWN_PAY:
		have[k] += DAWN_PAY[k]
	var scrap := rng.randi_range(DAWN_SCRAP.x, DAWN_SCRAP.y)
	have.scrap += scrap
	return scrap


func line() -> String:
	return "Planks %d   Glow Dust %d   Bog Gas %d   Scrap %d" % [
			have.planks, have.glow_dust, have.bog_gas, have.scrap]
