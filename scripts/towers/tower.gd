class_name Tower
extends Node2D
## One tower on one tile: a Crow Roost, Harpoon Stump or Witch Cauldron (TowerTypes).
## Each shot flies for a moment and does its work when it lands:
##   Crow Roost:     a crow darts at the nearest drowned (crows fly over the fog).
##   Harpoon Stump:  a harpoon at the toughest drowned in reach (the Captain first).
##   Witch Cauldron: a glob of sludge onto the thickest group: hurts and slows all in it.
## Each keeps the fog off its own ground. Art (art/CREDITS.md): one picture per stage
## and shot/hit sprites (art/CREDITS.md "Animated towers"); code only moves, scales,
## turns, fades, flips and swaps frames (the owner's rule: no graphics drawn in code).

signal fired(tower: Tower, hits: int)

const FOOT_TO_CENTRE := 0.0       # the sheets' footing point sits on the tile centre
const IDLE_FPS := 8.0
const ATTACK_FPS := 14.0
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
var _flying: Array[Dictionary] = []   # shots on their way: {t, targets, at}
var _anim_t := 0.0
var _attacking := false
var _facing := 0                  # harpoon rows: 0 SE, 1 SW, 2 NW, 3 NE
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
	_sprite.texture = TowerTypes.art(kind, s)
	var sheet: Vector2i = TowerTypes.SHEET[kind]
	_sprite.hframes = sheet.x
	_sprite.vframes = sheet.y
	var k: float = TowerTypes.STAGE_SCALE[s]
	_sprite.scale = Vector2(k, k)
	_sprite.offset = -TowerTypes.FOOTING   # the footing centre on the tile centre
	_show_frame()
	fog.lights[_light]["radius"] = 1.0 * Mods.post_burn
	if _glow:
		_glow.position = Vector2(0, -24)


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


## Starts the attack: the shot leaves on the sheet's SHOT_FRAME, flies, then lands.
func _shoot(targets: Array[Enemy], at: Vector2) -> void:
	var d := isle.grid_to_local(at) - position
	if d.y >= 0.0:
		_facing = 0 if d.x >= 0.0 else 1
	else:
		_facing = 2 if d.x < 0.0 else 3
	_attacking = true
	_anim_t = 0.0
	var windup := TowerTypes.SHOT_FRAME / ATTACK_FPS
	var t: float = FLIGHT[kind]
	_flying.append({"t": windup + t, "targets": targets, "at": at})
	_show_shot(at, t, windup)


func _process(delta: float) -> void:
	_anim_t += delta
	if _attacking and _anim_t * ATTACK_FPS >= TowerTypes.ATTACK_FRAMES[kind]:
		_attacking = false
		_anim_t = 0.0
	_show_frame()


func _show_frame() -> void:
	if _sprite == null:
		return
	var harpoon := kind == TowerTypes.Kind.HARPOON_STUMP
	if _attacking:
		var f := mini(int(_anim_t * ATTACK_FPS), TowerTypes.ATTACK_FRAMES[kind] - 1)
		_sprite.frame_coords = Vector2i(f, 4 + _facing if harpoon else 1)
	else:
		var f := int(_anim_t * IDLE_FPS) % int(TowerTypes.IDLE_FRAMES[kind])
		_sprite.frame_coords = Vector2i(f, _facing if harpoon else 0)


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


# --- what you see: the art thread's shots and hits ------------------------------

const CROW := preload("res://art/fx/crow_flight.png")          # 4 frames, 48 px
const FEATHERS := preload("res://art/fx/feather_puff.png")     # 4 frames, 48 px
const BOLTS := {TowerTypes.Stage.FORK_A: preload("res://art/fx/harpoon_bolt_whaler.png"),
		TowerTypes.Stage.FORK_B: preload("res://art/fx/harpoon_bolt_chain.png")}
const BOLT := preload("res://art/fx/harpoon_bolt.png")         # points right
const IMPACT := preload("res://art/fx/harpoon_impact.png")     # 4 frames, 64 px
const GLOB := preload("res://art/fx/sludge_glob.png")          # 4 frames, 32 px
const SPLASH := preload("res://art/fx/sludge_splash.png")      # 6 frames, 128 x 64, flat
const SPLAT := preload("res://art/fx/sludge_splat.png")        # lingers while the slow lasts
const MUZZLE := {TowerTypes.Kind.CROW_ROOST: 52.0, TowerTypes.Kind.HARPOON_STUMP: 30.0,
		TowerTypes.Kind.WITCH_CAULDRON: 40.0}   # px above the footing the shot leaves from


func _fx(tex: Texture2D, frames: int, at: Vector2) -> Sprite2D:
	var fx := Sprite2D.new()
	fx.texture = tex
	fx.hframes = frames
	fx.position = at
	fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pulse_layer.add_child(fx)
	return fx


func _show_shot(at: Vector2, t: float, windup: float) -> void:
	if pulse_layer == null:
		return
	var from := position + Vector2(0, -MUZZLE[kind] * TowerTypes.STAGE_SCALE[stage] / 0.47)
	var to := isle.grid_to_local(at) + Vector2(0, -14)
	var fx: Sprite2D
	match kind:
		TowerTypes.Kind.CROW_ROOST:
			fx = _fx(CROW, 4, from)
			fx.flip_h = to.x < from.x
		TowerTypes.Kind.HARPOON_STUMP:
			fx = _fx(BOLTS.get(stage, BOLT), 1, from)
			fx.rotation = (to - from).angle()
		_:
			fx = _fx(GLOB, 4, from)
	fx.visible = false
	var tw := fx.create_tween()
	tw.tween_interval(windup)
	tw.tween_callback(fx.show)
	tw.tween_property(fx, "position:x", to.x, t)
	if kind == TowerTypes.Kind.WITCH_CAULDRON:   # a lob: up, then down
		tw.parallel().tween_property(fx, "position:y", minf(from.y, to.y) - 50.0, t * 0.5) \
				.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.parallel().tween_property(fx, "position:y", to.y, t * 0.5).set_delay(t * 0.5) \
				.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	else:
		tw.parallel().tween_property(fx, "position:y", to.y, t)
	if fx.hframes > 1:
		tw.parallel().tween_property(fx, "frame", fx.hframes - 1, t).from(0)
	tw.tween_callback(fx.queue_free)


func _show_hit(at: Vector2) -> void:
	if pulse_layer == null:
		return
	var p := isle.grid_to_local(at)
	var fx: Sprite2D
	var frames := 4
	match kind:
		TowerTypes.Kind.CROW_ROOST:
			fx = _fx(FEATHERS, 4, p + Vector2(0, -16))
		TowerTypes.Kind.HARPOON_STUMP:
			fx = _fx(IMPACT, 4, p + Vector2(0, -16))
		_:
			frames = 6
			var k: float = stats.splash / 1.2
			fx = _fx(SPLASH, 6, p)
			fx.scale = Vector2(k, k)
			var splat := _fx(SPLAT, 1, p)   # the sludge left on the ground while it slows
			splat.scale = Vector2(k, k)
			splat.z_index = -1
			var st := splat.create_tween()
			st.tween_property(splat, "modulate:a", 0.0, stats.slow_time).set_ease(Tween.EASE_IN)
			st.tween_callback(splat.queue_free)
	var tw := fx.create_tween()
	tw.tween_property(fx, "frame", frames - 1, frames / 14.0).from(0)
	tw.tween_callback(fx.queue_free)


## 0 for tier 1 up to 3 for the tier-4 forks.
static func level_of(s: int) -> int:
	return mini(s, 3)
