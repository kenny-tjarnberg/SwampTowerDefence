class_name Tower
extends Node2D
## One tower on one tile: a Crow Roost, Harpoon Stump or Witch Cauldron (TowerTypes).
## Each shot flies for a moment and does its work when it lands:
##   Crow Roost:     a crow darts at the nearest drowned (crows fly over the fog).
##   Harpoon Stump:  a harpoon at the toughest drowned in reach (the Captain first).
##   Witch Cauldron: a glob of sludge onto the thickest group: hurts and slows all in it.
## Each keeps the fog off its own ground. Art (art/CREDITS.md): one picture per stage
## and shot/hit sprites; code only moves, scales, fades, flips and swaps frames (the
## owner's rule: no graphics drawn in code). Until the art thread's sprites land, map
## props stand in.

signal fired(tower: Tower, hits: int)

const FOOT_TO_CENTRE := 14.0      # art px from the picture's bottom to the tile centre
const LIGHT_RATE := 1.0           # fog levels per second it keeps off its ground
const FLIGHT := {TowerTypes.Kind.CROW_ROOST: 0.25, TowerTypes.Kind.HARPOON_STUMP: 0.15,
		TowerTypes.Kind.WITCH_CAULDRON: 0.55}

var kind := TowerTypes.Kind.CROW_ROOST
var stage := TowerTypes.Stage.T1
var cell := Vector2i.ZERO
var stats: Dictionary
var fog: FogGrid
var isle: IsleMap
var pulse_layer: Node2D           ## shots and hits fly here, above the fog
var cooldown := 0.0
var shots := 0                    # counted for tests and tuning
var _sprite: Sprite2D
var _light := -1
var _glow: LanternGlow
var _flying: Array[Dictionary] = []   # shots in the air: {t, targets, at}
var _enemies: Array[Enemy] = []


func setup(p_cell: Vector2i, p_isle: IsleMap, p_fog: FogGrid, p_pulse_layer: Node2D,
		p_kind := TowerTypes.Kind.CROW_ROOST) -> void:
	cell = p_cell
	isle = p_isle
	fog = p_fog
	pulse_layer = p_pulse_layer
	kind = p_kind
	position = isle.grid_to_local(centre())
	_sprite = Sprite2D.new()
	_sprite.centered = false
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS  # shrunk art stays clean
	add_child(_sprite)
	_light = fog.add_light(centre(), 1.0, LIGHT_RATE)
	if kind == TowerTypes.Kind.WITCH_CAULDRON:   # the fire under the pot
		_glow = LanternGlow.make(60.0, 0.7)
		add_child(_glow)
	set_stage(TowerTypes.Stage.T1)


func centre() -> Vector2:
	return Vector2(cell) + Vector2(0.5, 0.5)


func set_stage(s: int) -> void:
	stage = s as TowerTypes.Stage
	stats = TowerTypes.stats(kind, s)
	var tex := TowerTypes.art(kind, s)
	_sprite.texture = tex
	var size := Vector2(tex.get_size())
	var k: float = stats.height / size.y
	_sprite.scale = Vector2(k, k)
	# bottom middle of the art on the tile's front corner, i.e. FOOT_TO_CENTRE below the centre
	_sprite.offset = Vector2(-size.x / 2.0, -size.y + FOOT_TO_CENTRE / k)
	fog.lights[_light]["radius"] = 1.0 * Mods.post_burn
	if _glow:
		_glow.position = Vector2(0, FOOT_TO_CENTRE - stats.height * 0.3)


## Reach in tiles right now. Crows fly over the fog; the others see less in it.
func reach() -> float:
	var r: float = stats.range * Mods.post_reach
	if kind == TowerTypes.Kind.CROW_ROOST:
		return r
	return r * TowerTypes.FOG_RANGE[fog.level(cell)]


func can_hit(e: Enemy) -> bool:
	if e.done:
		return false
	if kind != TowerTypes.Kind.CROW_ROOST and fog.level(e.current_tile()) >= 3:
		return false
	return e.gpos.distance_to(centre()) <= reach()


func tick(delta: float, enemies: Array[Enemy]) -> void:
	_enemies = enemies
	_land(delta)
	cooldown = maxf(cooldown - delta, 0.0)
	if cooldown > 0.0:
		return
	var in_reach: Array[Enemy] = []
	for e in enemies:
		if can_hit(e):
			in_reach.append(e)
	if in_reach.is_empty():
		return
	cooldown = stats.every / Mods.post_speed
	shots += 1
	match kind:
		TowerTypes.Kind.CROW_ROOST:
			in_reach.sort_custom(func(a: Enemy, b: Enemy) -> bool:
				return a.gpos.distance_squared_to(centre()) < b.gpos.distance_squared_to(centre()))
			for i in mini(int(stats.get("targets", 1)), in_reach.size()):
				_shoot([in_reach[i]], in_reach[i].gpos)
		TowerTypes.Kind.HARPOON_STUMP:
			in_reach.sort_custom(func(a: Enemy, b: Enemy) -> bool: return a.hp > b.hp)
			var aim := in_reach[0]
			var hit: Array[Enemy] = [aim]
			if stats.get("pierce", false):   # everything on the line out to its full reach
				hit = _on_line(aim.gpos, enemies)
			_shoot(hit, aim.gpos)
		TowerTypes.Kind.WITCH_CAULDRON:
			var best := in_reach[0]
			var most := -1
			for e in in_reach:
				var n := 0
				for o in in_reach:
					if o.gpos.distance_to(e.gpos) <= stats.splash:
						n += 1
				if n > most:
					most = n
					best = e
			_shoot([], best.gpos)   # whoever is under it when it lands
	fired.emit(self, in_reach.size())


## Drowned within half a tile of the line from the stump through `aim`, out to its reach.
func _on_line(aim: Vector2, enemies: Array[Enemy]) -> Array[Enemy]:
	var dir := (aim - centre()).normalized()
	var out: Array[Enemy] = []
	for e in enemies:
		if e.done:
			continue
		var v := e.gpos - centre()
		var along := v.dot(dir)
		if along >= 0.0 and along <= reach() and absf(v.cross(dir)) <= 0.5:
			out.append(e)
	return out


func _shoot(targets: Array[Enemy], at: Vector2) -> void:
	var t: float = FLIGHT[kind]
	_flying.append({"t": t, "targets": targets, "at": at})
	_show_shot(at, t)


## Shots whose flight is over do their work.
func _land(delta: float) -> void:
	for s in _flying.duplicate():
		s.t -= delta
		if s.t > 0.0:
			continue
		_flying.erase(s)
		var hit: Array[Enemy] = s.targets
		if kind == TowerTypes.Kind.WITCH_CAULDRON:
			hit = []
			for e in _enemies:
				if not e.done and e.gpos.distance_to(s.at) <= stats.splash:
					hit.append(e)
		for e in hit:
			if not is_instance_valid(e) or e.done:
				continue
			e.hit(stats.damage * Mods.post_damage)
			if stats.has("slow"):
				e.slow_for(stats.slow, stats.slow_time)
			if stats.has("pin"):
				e.pin_for(stats.pin)
			if stats.has("poison"):
				e.poison_for(stats.poison * Mods.post_damage, stats.poison_time)
		_show_hit(s.at)


# --- what you see: stand-in sprites until the art thread's land -----------------

const CROW := preload("res://art/life/heron_fly.png")
const GLOB := preload("res://art/life/bubble_big.png")
const SPLASH := [preload("res://art/life/splash_0.png"), preload("res://art/life/splash_1.png"),
		preload("res://art/life/splash_2.png")]


func _show_shot(at: Vector2, t: float) -> void:
	if pulse_layer == null or kind == TowerTypes.Kind.HARPOON_STUMP:
		return   # the harpoon is too quick to see until its own art is in
	var fx := Sprite2D.new()
	fx.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var from := position + Vector2(0, FOOT_TO_CENTRE - stats.height * 0.8)
	var to := isle.grid_to_local(at) + Vector2(0, -14)
	fx.position = from
	if kind == TowerTypes.Kind.CROW_ROOST:
		fx.texture = CROW
		fx.hframes = 3
		fx.scale = Vector2.ONE * 0.22
		fx.flip_h = to.x < from.x
	else:
		fx.texture = GLOB
		fx.scale = Vector2.ONE * 0.5
		fx.modulate = Color(0.55, 0.75, 0.35)
	pulse_layer.add_child(fx)
	var tw := fx.create_tween()
	tw.tween_property(fx, "position:x", to.x, t)
	if kind == TowerTypes.Kind.WITCH_CAULDRON:   # a lob: up, then down
		tw.parallel().tween_property(fx, "position:y", minf(from.y, to.y) - 50.0, t * 0.5) \
				.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.parallel().tween_property(fx, "position:y", to.y, t * 0.5).set_delay(t * 0.5) \
				.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	else:
		tw.parallel().tween_property(fx, "position:y", to.y, t)
		tw.parallel().tween_property(fx, "frame", 2, t).from(0)
	tw.tween_callback(fx.queue_free)


func _show_hit(at: Vector2) -> void:
	if pulse_layer == null:
		return
	var fx := Sprite2D.new()
	fx.texture = SPLASH[0]
	fx.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	fx.position = isle.grid_to_local(at) + Vector2(0, -6)
	var big: float = 1.0 + float(stats.get("splash", 0.0))
	fx.scale = Vector2.ONE * (0.6 if kind == TowerTypes.Kind.CROW_ROOST else big)
	if kind == TowerTypes.Kind.WITCH_CAULDRON:
		fx.modulate = Color(0.5, 0.7, 0.3)
	pulse_layer.add_child(fx)
	var tw := fx.create_tween()
	for i in range(1, SPLASH.size()):
		tw.tween_callback(func() -> void: fx.texture = SPLASH[i]).set_delay(0.08)
	tw.tween_property(fx, "modulate:a", 0.0, 0.15)
	tw.tween_callback(fx.queue_free)


## 0 for tier 1 up to 3 for the tier-4 forks.
static func level_of(s: int) -> int:
	return mini(s, 3)
