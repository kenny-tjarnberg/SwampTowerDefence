class_name Stock
extends RefCounted
## What the Keeper builds with: Glow Dust, the one currency (owner: "easy and to the
## point"). Every drowned put down pays some, every dawn pays more. Numbers are picks.

const START := 12
const DAWN_PAY := 3
## Glow Dust for putting each kind of drowned down, and the chance a small one drops any
## (a pick: at 1 a kill the towers snowballed and a Tide could not be lost).
const KILL_PAY := {
	EnemyTypes.Kind.BLOATED_SAILOR: 1, EnemyTypes.Kind.BONE_CRAB: 1, EnemyTypes.Kind.BLOATED_CAPTAIN: 6,
}
const DROP_CHANCE := 0.1

var dust := START


func _init() -> void:
	reset()


func reset() -> void:
	dust = START + Mods.start_dust


func can_pay(cost: int) -> bool:
	return dust >= cost


## Takes the cost if there is enough; returns whether it did.
func pay(cost: int) -> bool:
	if not can_pay(cost):
		return false
	dust -= cost
	return true


## The pay for one drowned put down (the Salvage Hook can add one).
func kill(kind: int, rng: RandomNumberGenerator) -> int:
	var got: int = KILL_PAY.get(kind, 1)
	if kind != EnemyTypes.Kind.BLOATED_CAPTAIN and rng.randf() >= DROP_CHANCE:
		got = 0
	if got > 0 and Mods.kill_bonus > 0.0 and rng.randf() < Mods.kill_bonus:
		got += 1
	dust += got
	return got


## The pay at dawn after a night survived.
func dawn() -> int:
	var got := DAWN_PAY + Mods.dawn_dust
	dust += got
	return got
