class_name Fx
## Эффекты: тряска, стоп-кадр, вспышки, частицы, всплывающий текст.


static func tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## Куда добавлять эффекты в мире (поверх персонажей).
static func world() -> Node:
	var level := tree().get_first_node_in_group("level") as Level
	if level:
		return level.fx_layer
	return tree().current_scene


static func shake(strength: float = 3.0, time: float = 0.15) -> void:
	var cam := tree().root.get_viewport().get_camera_2d()
	if cam and cam.has_method("shake"):
		cam.shake(strength, time)


## Стоп-кадр при убийстве: игра почти замирает на time секунд реального времени.
static func hitstop(time: float = 0.05) -> void:
	if Engine.time_scale < 1.0:
		return
	Engine.time_scale = 0.05
	await tree().create_timer(time, true, false, true).timeout
	Engine.time_scale = 1.0


## Проиграть ленту эффекта один раз (кадры квадратные) и удалить.
## size - во сколько пикселей растянуть по ширине (0 - как в файле).
static func strip(path: String, pos: Vector2, size: float = 0.0, fps: float = 18.0, rot: float = 0.0) -> AnimatedSprite2D:
	if not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path)
	var h := tex.get_height()
	var frames := SpriteFrames.new()
	frames.set_animation_loop(&"default", false)
	frames.set_animation_speed(&"default", fps)
	for i in maxi(1, tex.get_width() / h):
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(i * h, 0, h, h)
		frames.add_frame(&"default", atlas)
	var spr := AnimatedSprite2D.new()
	spr.sprite_frames = frames
	spr.global_position = pos
	spr.rotation = rot
	if size > 0.0:
		spr.scale = Vector2.ONE * (size / h)
	world().add_child(spr)
	spr.play()
	spr.animation_finished.connect(spr.queue_free)
	return spr


## Разлёт частиц: опилки и конфетти вместо крови.
static func burst(pos: Vector2, colors: Array[Color], amount: int = 10, speed: float = 70.0) -> void:
	var p := CPUParticles2D.new()
	p.global_position = pos
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = amount
	p.lifetime = 0.45
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.damping_min = speed
	p.damping_max = speed * 1.5
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.0
	var offsets := PackedFloat32Array()
	var cols := PackedColorArray()
	for i in colors.size():
		offsets.append(float(i) / maxf(colors.size() - 1, 1))
		cols.append(colors[i])
	if colors.size() == 1:
		offsets.append(1.0)
		cols.append(colors[0])
	var ramp := Gradient.new()
	ramp.offsets = offsets
	ramp.colors = cols
	p.color_initial_ramp = ramp
	world().add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)


## Всплывающая надпись над точкой (урон, «+30» и т.п.).
static func float_text(pos: Vector2, text: String, color: Color = Color(1, 0.82, 0.25)) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 8)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.043, 0.055, 0.102))
	label.add_theme_constant_override("outline_size", 3)
	label.position = pos + Vector2(-12, -28)
	label.z_index = 50
	world().add_child(label)
	var tween := label.create_tween().set_parallel()
	tween.tween_property(label, "position:y", label.position.y - 14.0, 0.6)
	tween.tween_property(label, "modulate:a", 0.0, 0.6).set_delay(0.2)
	tween.chain().tween_callback(label.queue_free)


## Язычки огня (горящая мышь, пятно огня от спички). radius - разброс по ширине.
static func flames(radius: float, amount: int = 16) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = amount
	p.lifetime = 0.5
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radius
	p.direction = Vector2.UP
	p.spread = 20.0
	p.gravity = Vector2(0, -30)
	p.initial_velocity_min = 8.0
	p.initial_velocity_max = 22.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.5
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	ramp.colors = PackedColorArray([Color("fff3b0"), Color("f28b30"), Color(0.85, 0.2, 0.15, 0.0)])
	p.color_ramp = ramp
	p.z_index = 2
	return p
