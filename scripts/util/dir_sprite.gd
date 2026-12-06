class_name DirSprite
extends AnimatedSprite2D
## Персонаж в 8 направлениях: ленты <prefix><анимация>_<dir>.png.
## Нет «w» - зеркалится «e»; нет анимации - играется idle.

const DIRS: Array[String] = ["e", "se", "s", "sw", "w", "nw", "n", "ne"]
const MIRROR := {"e": "w", "w": "e", "ne": "nw", "nw": "ne", "se": "sw", "sw": "se", "n": "n", "s": "s"}

var dir := "s"
var base_anim := "idle"

var _flip := {}       ## "walk_w" -> true, если кадры взяты зеркально
var _available := {}  ## "walk" -> true
var _fallback := {}


## anims: {"walk": [fps, зациклить], ...}; fallback: {"bite": "walk", ...}
func setup(prefix: String, anims: Dictionary, fallback: Dictionary = {}) -> void:
	_fallback = fallback
	var frames := SpriteFrames.new()
	if frames.has_animation(&"default"):
		frames.remove_animation(&"default")
	for anim_name: String in anims:
		var spec: Array = anims[anim_name]
		var any := false
		for d in DIRS:
			var tex: Texture2D = null
			var flipped := false
			var own := "%s%s_%s.png" % [prefix, anim_name, d]
			var mirrored := "%s%s_%s.png" % [prefix, anim_name, MIRROR[d]]
			var single := "%s%s.png" % [prefix, anim_name]
			if ResourceLoader.exists(own):
				tex = load(own)
			elif ResourceLoader.exists(mirrored):
				tex = load(mirrored)
				flipped = true
			elif ResourceLoader.exists(single):
				tex = load(single)
			if tex == null:
				continue
			any = true
			var full := "%s_%s" % [anim_name, d]
			frames.add_animation(full)
			frames.set_animation_speed(full, float(spec[0]))
			frames.set_animation_loop(full, bool(spec[1]))
			var size := tex.get_height()
			for i in maxi(1, tex.get_width() / size):
				var atlas := AtlasTexture.new()
				atlas.atlas = tex
				atlas.region = Rect2(i * size, 0, size, size)
				frames.add_frame(full, atlas)
			_flip[full] = flipped
		if any:
			_available[anim_name] = true
	if not _available.has("idle"):
		push_warning("DirSprite: нет idle у %s" % prefix)
	sprite_frames = frames
	play_dir("idle")


func has_anim(anim_name: String) -> bool:
	return _available.has(anim_name)


## Направление из вектора: 0° - вправо (e), 90° - вниз (s).
static func dir_from(v: Vector2) -> String:
	return DIRS[wrapi(roundi(v.angle() / (PI / 4.0)), 0, 8)]


## Сыграть анимацию, повернувшись к facing (если не ноль). При смене только
## направления кадр не сбрасывается, чтобы ходьба не «спотыкалась».
func play_dir(anim_name: String, facing: Vector2 = Vector2.ZERO) -> void:
	if facing != Vector2.ZERO:
		dir = dir_from(facing)
	var resolved := anim_name
	if not _available.has(resolved):
		resolved = _fallback.get(anim_name, "idle")
		if not _available.has(resolved):
			resolved = "idle" if _available.has("idle") else ""
	if resolved == "":
		return
	base_anim = anim_name
	var full := "%s_%s" % [resolved, dir]
	flip_h = _flip.get(full, false)
	if animation == full and is_playing():
		return
	if animation.begins_with(resolved + "_") and sprite_frames.has_animation(full):
		var f := frame
		var p := frame_progress
		play(full)
		set_frame_and_progress(mini(f, sprite_frames.get_frame_count(full) - 1), p)
	else:
		play(full)


## Длительность анимации в секундах (для блокировок «пока играет удар»).
func anim_length(anim_name: String) -> float:
	var full := "%s_%s" % [anim_name, dir]
	if not sprite_frames.has_animation(full):
		return 0.0
	return sprite_frames.get_frame_count(full) / maxf(sprite_frames.get_animation_speed(full), 0.01)


func current_texture() -> Texture2D:
	return sprite_frames.get_frame_texture(animation, frame)


## Запасная смерть, пока нет кадров death: вспышка, сплющивание и исчезновение.
func fake_death(time: float = 0.35) -> void:
	stop()
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "modulate", Color(2.5, 2.5, 2.5, 0.0), time)
	tween.tween_property(self, "scale", Vector2(1.3, 0.2), time)
	await tween.finished
