extends Node
## Звук и музыка (autoload Sfx). Sfx.play("sfx_имя") - файл из assets/audio/sfx/ (вариации _01, _02…),
## нет файла - тишина. Sfx.music("music_battle") - музыка с плавным переходом.

const SFX_DIR := "res://assets/audio/sfx"
const MUSIC_DIR := "res://assets/audio/music"
const EXTENSIONS := ["wav", "ogg", "mp3"]
## Нет своего трека - играем этот (пока у короля нет отдельной темы, звучит боевая).
const MUSIC_FALLBACK := {"music_boss": "music_battle", "music_menu": "music_shop", "music_dawn": "music_shop"}  ## пока нет своих треков
const VOICES := 16
const MUSIC_FADE := 0.8
const MUSIC_DB := -8.0

var _sounds := {}        ## имя -> Array[String] путей
var _cache := {}         ## путь -> AudioStream
var _last := {}          ## имя -> мс последнего проигрывания
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _loops := {}         ## имя -> AudioStreamPlayer
var _music: AudioStreamPlayer
var _music_name := ""
var _variant := RegEx.create_from_string("_\\d+$")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var real := {}
	var placeholder := {}
	_scan(SFX_DIR, real, placeholder)
	for key: String in placeholder:
		if not real.has(key):
			real[key] = placeholder[key]
	_sounds = real
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	_music.volume_db = MUSIC_DB
	add_child(_music)


func has_sound(sound: String) -> bool:
	return _sounds.has(sound)


## pitch_var - случайный разброс высоты (±5% по умолчанию, чтобы не звучало как пулемёт).
## min_interval - не чаще, чем раз в столько секунд (шкаф, лёд и т.п.).
func play(sound: String, pitch_var: float = 0.05, volume_db: float = 0.0, min_interval: float = 0.0, pitch: float = 1.0) -> void:
	if not _sounds.has(sound):
		return
	var now := Time.get_ticks_msec()
	if min_interval > 0.0 and now - int(_last.get(sound, -100000)) < int(min_interval * 1000.0):
		return
	_last[sound] = now
	var player := _players[_next]
	_next = (_next + 1) % _players.size()
	player.stream = _stream(_sounds[sound].pick_random())
	player.volume_db = volume_db
	player.pitch_scale = pitch * (1.0 + randf_range(-pitch_var, pitch_var))
	player.play()


## Звук в мире: тише, если далеко от камеры, и не играет совсем за пределами ~1.5 экрана.
func play_at(sound: String, world_pos: Vector2, pitch_var: float = 0.05, min_interval: float = 0.0) -> void:
	var cam := get_viewport().get_camera_2d()
	var dist := 0.0
	if cam:
		dist = cam.get_screen_center_position().distance_to(world_pos)
	if dist > 520.0:
		return
	play(sound, pitch_var, -clampf((dist - 200.0) / 30.0, 0.0, 12.0), min_interval)


## Зацикленный звук: починка, грызут шкаф, скольжение. active=false - остановить.
func loop(sound: String, active: bool, volume_db: float = -4.0) -> void:
	var player: AudioStreamPlayer = _loops.get(sound)
	if not active:
		if player and player.playing:
			player.stop()
		return
	if not _sounds.has(sound):
		return
	if player == null:
		player = AudioStreamPlayer.new()
		add_child(player)
		player.finished.connect(player.play)
		_loops[sound] = player
	if not player.playing:
		player.stream = _stream(_sounds[sound].pick_random())
		player.volume_db = volume_db
		player.play()


func stop_loops() -> void:
	for sound: String in _loops:
		loop(sound, false)


## Бой часов: count ударов с паузой.
func chime(count: int, interval: float = 0.32) -> void:
	for i in count:
		play("sfx_clock_chime", 0.0, -2.0)
		await get_tree().create_timer(interval, true, false, true).timeout


func music(track: String) -> void:
	if track == _music_name:
		return
	_music_name = track
	var path := _music_path(track)
	if path == "" and MUSIC_FALLBACK.has(track):
		path = _music_path(MUSIC_FALLBACK[track])
	if path != "" and _music.stream and _music.stream.resource_path == path and _music.playing:
		return  # тот же файл уже играет (бой → король) - не перезапускаем
	var tween := create_tween()
	if _music.playing:
		tween.tween_property(_music, "volume_db", -40.0, MUSIC_FADE)
	tween.tween_callback(func() -> void:
		_music.stop()
		if path == "":
			return
		var stream: AudioStream = load(path)
		if stream is AudioStreamOggVorbis:
			(stream as AudioStreamOggVorbis).loop = true
		elif stream is AudioStreamMP3:
			(stream as AudioStreamMP3).loop = true
		elif stream is AudioStreamWAV:
			(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
			(stream as AudioStreamWAV).loop_end = int((stream as AudioStreamWAV).get_length() * (stream as AudioStreamWAV).mix_rate)
		_music.stream = stream
		_music.volume_db = -40.0
		_music.play())
	if path != "":
		tween.tween_property(_music, "volume_db", MUSIC_DB, MUSIC_FADE)


func _stream(path: String) -> AudioStream:
	if not _cache.has(path):
		_cache[path] = load(path)
	return _cache[path]


func _scan(dir: String, real: Dictionary, placeholder: Dictionary) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for entry in ResourceLoader.list_directory(dir):
		if entry.ends_with("/"):
			_scan(dir + "/" + entry.trim_suffix("/"), real, placeholder)
			continue
		if not entry.get_extension().to_lower() in EXTENSIONS:
			continue
		var key := _variant.sub(entry.get_basename(), "")
		var target := placeholder if dir.contains("/placeholder") else real
		if not target.has(key):
			target[key] = []
		target[key].append(dir + "/" + entry)


func _music_path(track: String) -> String:
	for ext in EXTENSIONS:
		var p := "%s/%s.%s" % [MUSIC_DIR, track, ext]
		if ResourceLoader.exists(p):
			return p
	return ""
