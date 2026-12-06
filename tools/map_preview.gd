extends Node
## Снимок карты в PNG (нужно окно): Godot --path . res://tools/map_preview.tscn -- --out=D:/map.png [--snow=N]

var _frame := 0
var _out := "user://map_preview.png"
var _level: Level
var _vp: SubViewport


func _ready() -> void:
	var path := "res://scenes/levels/living_room.tscn"
	var snow := 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--level="):
			path = arg.trim_prefix("--level=")
		elif arg.begins_with("--snow="):
			snow = int(arg.trim_prefix("--snow="))
	# карта рисуется в отдельный SubViewport размером со всю комнату
	_vp = SubViewport.new()
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	add_child(_vp)
	_level = (load(path) as PackedScene).instantiate() as Level
	_vp.add_child(_level)
	for cam in _level.find_children("*", "Camera2D", true, false):
		(cam as Camera2D).enabled = false
	for p in get_tree().get_nodes_in_group("player"):
		p.set_physics_process(false)
	_vp.size = _level.map_rect.size * GameState.TILE
	_vp.canvas_transform = Transform2D(0.0, -Vector2(_level.map_rect.position * GameState.TILE))
	if snow > 0:
		_level.snow.add_snow.call_deferred(snow)


func _process(_delta: float) -> void:
	_frame += 1
	if _frame == 10:
		_vp.get_texture().get_image().save_png(_out)
		print("map_preview: ", _out)
		get_tree().quit()
