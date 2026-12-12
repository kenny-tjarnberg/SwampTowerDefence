class_name Mods
extends RefCounted
## What this Tide's Lore steps and relics change, as plain multipliers and flags that
## the towers, the Glow Dust and the night read. reset() at the start of every Tide,
## then Lore.apply_bought() and each relic picked at dawn add to it.
## (Static, so the code that reads them needs no wiring.)

static var post_reach := 1.0        ## Lantern Post reach
static var post_speed := 1.0        ## Lantern Post pulses per second
static var post_damage := 1.0
static var post_burn := 1.0         ## how far a Lantern Post burns the fog back
static var post_discount := 0       ## Glow Dust off every Lantern Post
static var upgrade_discount := 0    ## Glow Dust off every upgrade
static var bellows_speed := 1.0     ## Fog Bellows puffs per second
static var barricade_hp := 1.0
static var kill_bonus := 0.0        ## chance a put-down drowned pays 1 more Glow Dust
static var dawn_dust := 0           ## extra Glow Dust every dawn
static var start_dust := 0
static var keeper_light := 1.0      ## how hard the cabin's light burns the fog
static var fog_feed := 1.0          ## how fast the fog rolls in at night
static var spare_wicks := false     ## relight one dark window each dawn for 2 Glow Dust
static var drowned_slow := 1.0      ## the drowned's speed
static var shutters := 0            ## drowned the cabin turns away each night
static var relic_choices := 3       ## relics offered at each pick


static func reset() -> void:
	post_reach = 1.0
	post_speed = 1.0
	post_damage = 1.0
	post_burn = 1.0
	post_discount = 0
	upgrade_discount = 0
	bellows_speed = 1.0
	barricade_hp = 1.0
	kill_bonus = 0.0
	dawn_dust = 0
	start_dust = 0
	keeper_light = 1.0
	fog_feed = 1.0
	spare_wicks = false
	drowned_slow = 1.0
	shutters = 0
	relic_choices = 3
