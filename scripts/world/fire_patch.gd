class_name FirePatch
extends Node2D
## Огонь от спички: топит снег, поджигает мышей, жжёт короля.

const FIRE_STRIP := "res://assets/fx/fx_fire.png"
const CHECK_INTERVAL := 0.2

var radius := 24.0          ## px
var time_left := 4.0

var _check := 0.0
var _thaw := 0.0
var _sprite: Sprite2D
var _flames: CPUParticles2D
var _anim := 0.0


static func spawn(at: Vector2, radius_cells: float, time: float) -> FirePatch:
	var f := FirePatch.new()
	f.global_position = at
	f.radius = radius_cells * GameState.TILE
	f.time_left = time
	Fx.world().add_child(f)
	return f


func _ready() -> void:
	add_to_group("fires")
	z_index = 1
	if ResourceLoader.exists(FIRE_STRIP):
		_sprite = Sprite2D.new()
		_sprite.texture = load(FIRE_STRIP)
		_sprite.hframes = maxi(1, _sprite.texture.get_width() / _sprite.texture.get_height())
		_sprite.scale = Vector2.ONE * (radius * 2.0 / _sprite.texture.get_height())
		_sprite.modulate.a = 0.8
		add_child(_sprite)
	_flames = Fx.flames(radius * 0.8, int(clampf(radius, 12.0, 48.0)))
	add_child(_flames)
	_flames.emitting = true
	Sfx.play_at("sfx_fire_burst", global_position)


func _process(delta: float) -> void:
	time_left -= delta
	_anim += delta
	if _sprite:
		_sprite.frame = int(_anim * 10.0) % _sprite.hframes
	if time_left <= 0.6:
		modulate.a = clampf(time_left / 0.6, 0.0, 1.0)
		_flames.emitting = false
	if time_left <= 0.0:
		queue_free()
		return
	_check -= delta
	if _check > 0.0:
		return
	_check = CHECK_INTERVAL
	for e: Node2D in get_tree().get_nodes_in_group("enemies"):
		if e.global_position.distance_to(global_position) > radius + Combat.radius_of(e):
			continue
		if e is Mouse:
			(e as Mouse).ignite()
		elif e.has_method("burn"):
			e.burn(GameState.KING_FIRE_DAMAGE * CHECK_INTERVAL)
	_thaw -= CHECK_INTERVAL
	if _thaw <= 0.0:
		_thaw = 0.5
		_thaw_snow()


## Снег, нападавший в огонь, сразу тает.
func _thaw_snow() -> void:
	var level := get_tree().get_first_node_in_group("level") as Level
	if level == null:
		return
	var center := level.snow.world_to_cell(global_position)
	var r := ceili(radius / GameState.TILE)
	for dx in range(-r, r + 1):
		for dy in range(-r, r + 1):
			if Vector2(dx, dy).length() * GameState.TILE <= radius:
				level.snow.thaw(center + Vector2i(dx, dy))
