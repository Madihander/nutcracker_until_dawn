class_name Projectile
extends Area2D
## Снаряд игрока или врага: летит прямо, гаснет о стену, сугроб или цель.

var velocity := Vector2.ZERO
var damage := 1
var range_left := 200.0
var aoe_radius := 0.0
var knockback := 60.0
var slows := false
var hostile := false
var hit_fx := "res://assets/fx/fx_snow_hit.png"
var hit_sound := "sfx_snowball_hit"
## Снаряд летит «по полу» (коллизия у ног, как у персонажей ¾), а картинка - на высоте руки.
var height := 10.0

var _done := false

## Семечка врага: красное свечение и след, чтобы её было видно на паркете.
const DANGER_COLOR := Color(0.88, 0.28, 0.24)

## Снаряд Щелкунчика из данных ствола.
func setup_player(w: WeaponData, dir: Vector2) -> void:
	velocity = dir * w.projectile_speed
	damage = w.damage
	range_left = w.projectile_range * randf_range(0.9, 1.0)
	aoe_radius = w.aoe_radius
	knockback = w.knockback
	slows = w.slows
	hit_fx = w.hit_fx
	hit_sound = "sfx_snowball_hit" if w.ammo_type == "snow" else "sfx_sabre_hit"
	_set_texture(w.projectile_texture)
	collision_layer = 8
	collision_mask = 1 | 4 | 64


## Семечка врага.
func setup_enemy(dir: Vector2, speed: float, dmg: int) -> void:
	velocity = dir * speed
	damage = dmg
	range_left = 420.0
	hostile = true
	hit_fx = "res://assets/fx/fx_sabre_spark.png"
	hit_sound = "sfx_seed_hit"
	_set_texture(load("res://assets/sprites/projectiles/seed.png"))
	collision_layer = 16
	collision_mask = 1 | 2 | 64


func _ready() -> void:
	add_to_group("projectiles")
	body_entered.connect(_on_body_entered)
	var sprite := $Sprite2D as Sprite2D
	sprite.position = Vector2(0, -height)
	sprite.rotation = velocity.angle()
	if hostile:
		_add_danger_fx(sprite)


func _add_danger_fx(sprite: Sprite2D) -> void:
	var glow_tex := GradientTexture2D.new()
	glow_tex.width = 24
	glow_tex.height = 24
	glow_tex.fill = GradientTexture2D.FILL_RADIAL
	glow_tex.fill_from = Vector2(0.5, 0.5)
	glow_tex.fill_to = Vector2(1.0, 0.5)
	var g := Gradient.new()
	g.set_color(0, Color(DANGER_COLOR, 0.85))
	g.set_color(1, Color(DANGER_COLOR, 0.0))
	glow_tex.gradient = g
	var glow := Sprite2D.new()
	glow.texture = glow_tex
	glow.position = sprite.position
	glow.show_behind_parent = true
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = add
	add_child(glow)
	move_child(glow, 0)
	var pulse := glow.create_tween().set_loops()
	pulse.tween_property(glow, "scale", Vector2.ONE * 1.25, 0.15)
	pulse.tween_property(glow, "scale", Vector2.ONE * 0.85, 0.15)
	var trail := CPUParticles2D.new()
	trail.position = sprite.position
	trail.local_coords = false
	trail.amount = 12
	trail.lifetime = 0.25
	trail.gravity = Vector2.ZERO
	trail.initial_velocity_min = 0.0
	trail.initial_velocity_max = 0.0
	trail.scale_amount_min = 2.0
	trail.scale_amount_max = 2.5
	var fade := Gradient.new()
	fade.set_color(0, Color(DANGER_COLOR, 0.9))
	fade.set_color(1, Color(DANGER_COLOR, 0.0))
	trail.color_ramp = fade
	add_child(trail)
	move_child(trail, 0)


func _physics_process(delta: float) -> void:
	var step := velocity * delta
	position += step
	range_left -= step.length()
	if range_left <= 0.0:
		_impact(null)


func _on_body_entered(body: Node2D) -> void:
	if _done:
		return
	if hostile:
		if body is Player:
			if (body as Player).is_dashing():
				return  # дэш проходит сквозь семечки
			(body as Player).hurt(damage, global_position - velocity.normalized() * 6.0)
		elif body is Cabinet:
			(body as Cabinet).damage(damage)
	elif aoe_radius <= 0.0 and body.has_method("take_damage"):
		body.take_damage(damage, velocity.normalized() * knockback, global_position)
		if slows and body.has_method("apply_slow"):
			body.apply_slow()
	elif aoe_radius <= 0.0:
		Sfx.play_at("sfx_snowball_wall", global_position, 0.1, 0.05)
	_impact(body)


func _impact(_body: Node2D) -> void:
	if _done:
		return
	_done = true
	if aoe_radius > 0.0:
		Combat.explode(global_position, aoe_radius, damage, knockback)
		# снег от взрыва замедляет всех в радиусе
		for e: Node2D in Combat.enemies():
			if e.has_method("apply_slow") and e.global_position.distance_to(global_position) < aoe_radius:
				e.apply_slow()
	else:
		Fx.strip(hit_fx, global_position + Vector2(0, -height), 0.0, 24.0)
		Sfx.play_at(hit_sound, global_position, 0.1, 0.03)
	queue_free()


func _set_texture(tex: Texture2D) -> void:
	var sprite := $Sprite2D as Sprite2D  # вызывается до add_child, @onready ещё не готов
	sprite.texture = tex
	if tex and tex.get_width() > tex.get_height():
		sprite.hframes = tex.get_width() / tex.get_height()
		sprite.frame = randi() % sprite.hframes
