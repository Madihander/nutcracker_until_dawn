extends Node
## Состояние забега и все числа баланса (autoload GameState). Оружие - resources/weapons/*.tres.

signal nuts_changed(value: int)
signal hearts_changed(current: int, max_value: int)
signal matches_changed(value: int)
signal inventory_changed          ## ствол, патроны, драже, мины, спички
signal player_died
signal toast(text: String)        ## короткая подсказка внизу экрана
signal tutorial_hint(text: String) ## панель обучения в HUD; "" - спрятать
signal score_changed(score: int, combo: int) ## очки и множитель серии (1 - серии нет)

# ---------------------------------------------------------------- мир
const TILE := 16

# ---------------------------------------------------------------- Щелкунчик
const PLAYER_SPEED := 120.0
const PLAYER_HEARTS := 5
const PLAYER_IFRAMES := 1.0
const ICE_ACCEL := 220.0           ## px/с² - инерция на льду
const PLAYER_HIT_KNOCKBACK := 220.0  ## px/с - толчок при получении урона (~1.5 клетки)
const PLAYER_HIT_STUN := 0.15        ## с без управления после удара
const PLAYER_KNOCK_DECAY := 1100.0   ## px/с² - затухание толчка на полу
const PLAYER_KNOCK_DECAY_ICE := 350.0  ## на льду толчок уносит дальше (~4 клетки)
const PLAYER_ICE_RAM_SPEED := 100.0  ## на льду врезался в мышь быстрее этого - ей 1 урон
const PLAYER_ICE_RAM_DAMAGE := 1
const DASH_TIME := 0.15             ## с - длительность рывка
const DASH_DISTANCE := 64.0         ## px - ~4 клетки
const DASH_COOLDOWN := 0.8          ## с между рывками
const DASH_ICE_TIME_MULT := 1.6     ## на льду рывок длиннее
const DASH_ICE_RAM_DAMAGE := 1      ## рывок по льду сквозь мышь бьёт её
const DASH_RAM_RADIUS := 12.0
const DASH_RAM_KNOCKBACK := 260.0
const SABRE_DAMAGE := 2
const SABRE_RATE := 3.0            ## ударов в секунду
const SABRE_RANGE := 26.0          ## px от ног Щелкунчика
const SABRE_ARC := 100.0           ## градусов, бьёт всех в дуге
const SABRE_KNOCKBACK := 160.0
const RELOAD_REACH := 1            ## в клетках: R берёт снег из соседних клеток
const MATCH_THROW_DISTANCE := 80.0
const MATCHES_START := 3
const MATCHES_PER_WAVE := 1        ## +1 спичка в начале каждого часа, кроме первого
## Спичка - не только «растопить»: на месте падения 4 с горит огонь. Он держит клетки
## талыми, а мыши, пробежавшие через пламя, загораются и разносят огонь по стае.
const FIRE_TIME := 4.0             ## с горит пятно огня от спички
const FIRE_TIME_PER_LEVEL := 2.0   ## «Жаркое пламя»: +2 с за уровень
const MATCH_RADIUS_PER_LEVEL := 1.0  ## «Жаркое пламя»: +1 клетка радиуса за уровень
const BURN_TIME := 3.0             ## с горит подожжённая мышь
const BURN_DAMAGE := 1             ## урон раз в BURN_TICK
const BURN_TICK := 1.0
const BURN_SPREAD_RADIUS := 14.0   ## горящая мышь поджигает соседей
const BURN_SPEED_MULT := 1.25      ## горящая мышь мечется быстрее
const KING_FIRE_DAMAGE := 2        ## короля огонь жжёт по 2 в секунду, пока он в пламени
const FIREPLACE_MATCHES := 1       ## у камина по E - бесплатная спичка раз в час
const FIREPLACE_DISTANCE := 44.0
## Пасхалка: «Карагандинский уголь» из магазина. C у камина - печь растапливает весь снег на карте.
const COAL_CARRY := 1              ## в кармане
const COAL_MELT_TIME := 1.5        ## с: за сколько тает весь снег

# ---------------------------------------------------------------- сервант
## Мыши грызут быстро: стая из 5 мышей у шкафа сносит его примерно за 7 с.
## Поэтому нужны «Обивка», починка и мины на подходах.
const CABINET_HP := 100.0
const CABINET_REPAIR_PER_SEC := 6.0
const CABINET_REPAIR_DISTANCE := 20.0
const CABINET_SHOP_REPAIR := 40.0
const CABINET_ARMOR_PER_LEVEL := 0.25   ## «Обивка шкафа»: −25% урона по шкафу за уровень
const MOUSE_BITE_CABINET_PER_SEC := 3.0
const BRUTE_BITE_MULT := 3.0            ## громила грызёт втрое быстрее
const KING_BITE_CABINET_PER_SEC := 12.0

# ---------------------------------------------------------------- враги
const MOUSE_HP := 2
const MOUSE_SPEED := 85.0  ## было 70, подняли вместе с появлением дэша
const MOUSE_AGGRO_RADIUS := 80.0
const MOUSE_BITE_RANGE := 14.0
const MOUSE_NUTS := Vector2i(1, 2)
const MOUSE_KNOCK_DECAY := 600.0
const MOUSE_KNOCK_DECAY_ICE := 120.0  ## на льду отброшенная мышь катится далеко
const MOUSE_ICE_ACCEL := 260.0
const ICE_WALL_HIT_SPEED := 90.0      ## влетела в стену быстрее - получает урон
const ICE_WALL_HIT_DAMAGE := 2
const RIFLEMAN_HP := 2
const RIFLEMAN_SPEED := 55.0
const RIFLEMAN_NUTS := Vector2i(2, 3)
const RIFLEMAN_KEEP := Vector2(150, 200)  ## держит дистанцию до цели
const RIFLEMAN_SIGHT := 320.0     ## дальше этого Щелкунчика не видит и идёт к шкафу
const RIFLEMAN_FIRE_INTERVAL := 2.0
const SEED_SPEED := 110.0         ## медленная - от неё можно увернуться
const SEED_DAMAGE := 1
const BRUTE_HP := 6
const BRUTE_SPEED := 58.0
const BRUTE_NUTS := Vector2i(3, 4)
const BRUTE_KNOCK_TAKEN := 0.35   ## громилу почти не отбрасывает
const SNOW_HIT_SLOW := 0.3         ## −30% скорости
const SNOW_HIT_SLOW_TIME := 1.0

# ---------------------------------------------------------------- Мышиный король
const KING_HEADS := 7
const KING_HEAD_HP := 15
const KING_SPEED := 52.0
const KING_TOUCH_DAMAGE := 1
## Король охотится на Щелкунчика. Убежал дальше KING_LEASH - король идёт грызть шкаф.
const KING_LEASH := 240.0
const KING_DASH_RANGE := Vector2(36.0, 140.0)  ## рывок, если Щелкунчик на таком расстоянии
const KING_DASH_WINDUP := 0.3       ## вспышка перед рывком
const KING_DASH_TIME := 0.25
const KING_DASH_DISTANCE := 80.0    ## у Щелкунчика 64 px за 0.15 с - король медленнее
const KING_DASH_COOLDOWN := 3.0
const KING_SUMMON_INTERVAL := 10.0
const KING_SUMMON_COUNT := 4
const KING_SUMMON_BRUTES := 2       ## «иногда» в средней и долгой ночи (шанс - в NIGHT_MODES)
const KING_CHARGE_FROM_HEADS := 4   ## таран появляется, когда голов осталось столько
const KING_CHARGE_INTERVAL := 6.0
const KING_CHARGE_WINDUP := 0.7     ## «замах» перед тараном - время увернуться
const KING_CHARGE_SPEED := 220.0
const KING_CHARGE_TIME := 1.1       ## на льду таран не кончается, пока не врежется
const KING_STUN_TIME := 2.0
const KING_STUN_DAMAGE_MULT := 2
const KING_RAGE_SPEED_MULT := 1.6   ## последняя голова
const KING_FAN_INTERVAL := 2.5
const KING_FAN_SEEDS := 7
const KING_FAN_ANGLE := 70.0

# ---------------------------------------------------------------- предметы
const NUT_MAGNET_RADIUS := 32.0
const NUT_MAGNET_SPEED := 220.0
const NUT_LIFETIME := 20.0
const SLIPPER_LIFETIME := 15.0
const SLIPPER_FUSE := 1.0
const SLIPPER_RADIUS := 96.0
const SLIPPER_DAMAGE := 10
const SLIPPER_SPAWN_DELAY := Vector2(8.0, 35.0)  ## с от начала волны
const MINE_RADIUS := 48.0
const MINE_DAMAGE := 4
const MINE_MAX := 6                ## на карте одновременно
const MINE_CARRY := 12             ## в кармане
const MINE_ARM_TIME := 0.6
const DRAGEE_PACK := 20
const BIG_MAGAZINE_MULT := 1.5
const SHOP_DISTANCE := 34.0

# ---------------------------------------------------------------- волны
const SPAWN_INTERVAL := 4.0
const SPAWN_GROUP := Vector2i(3, 5)
const BREAK_DURATION := 40.0
const SNOW_TICK := 6.0             ## раз в столько секунд выпадает снег
const SNOW_BREAK_SHARE := 0.5      ## в перерыве снег идёт вполовину слабее, но идёт
const START_SNOW := 30             ## клеток снега к началу ночи (окно разбито)

## Таблицы ночи. hour - час на часах, snow - клеток снега за тик (раз в SNOW_TICK с).
## brutes - мыши-громилы. Король всегда последний час.
## Сложность задаёт длина ночи: 4 часа - лёгкая, 6 - средняя, 10 - долгая.
## «Короткая ночь» - 4 часа: 3 волны и король в 03:00.
const WAVES_SHORT: Array[Dictionary] = [
	{"hour": 0, "mice": 16, "riflemen": 0, "brutes": 0, "max_alive": 8, "snow": 8},
	{"hour": 1, "mice": 22, "riflemen": 3, "brutes": 0, "max_alive": 10, "snow": 10},
	{"hour": 2, "mice": 28, "riflemen": 6, "brutes": 2, "max_alive": 12, "snow": 12},
	{"hour": 3, "boss": true, "snow": 14},
]
## «Ночь» - 6 часов, средняя сложность: 5 волн и король в 05:00.
const WAVES_NORMAL: Array[Dictionary] = [
	{"hour": 0, "mice": 20, "riflemen": 0, "brutes": 0, "max_alive": 10, "snow": 10},
	{"hour": 1, "mice": 26, "riflemen": 4, "brutes": 1, "max_alive": 12, "snow": 12},
	{"hour": 2, "mice": 32, "riflemen": 7, "brutes": 3, "max_alive": 14, "snow": 14},
	{"hour": 3, "mice": 38, "riflemen": 10, "brutes": 5, "max_alive": 16, "snow": 16},
	{"hour": 4, "mice": 46, "riflemen": 14, "brutes": 8, "max_alive": 18, "snow": 18},
	{"hour": 5, "boss": true, "snow": 20},
]
## «Долгая ночь» - 10 часов: 9 волн и король в 09:00.
const WAVES_LONG: Array[Dictionary] = [
	{"hour": 0, "mice": 20, "riflemen": 0, "brutes": 0, "max_alive": 10, "snow": 10},
	{"hour": 1, "mice": 24, "riflemen": 3, "brutes": 0, "max_alive": 11, "snow": 11},
	{"hour": 2, "mice": 28, "riflemen": 5, "brutes": 2, "max_alive": 12, "snow": 12},
	{"hour": 3, "mice": 32, "riflemen": 7, "brutes": 3, "max_alive": 14, "snow": 14},
	{"hour": 4, "mice": 36, "riflemen": 9, "brutes": 4, "max_alive": 15, "snow": 15},
	{"hour": 5, "mice": 40, "riflemen": 11, "brutes": 6, "max_alive": 16, "snow": 16},
	{"hour": 6, "mice": 46, "riflemen": 13, "brutes": 7, "max_alive": 18, "snow": 18},
	{"hour": 7, "mice": 52, "riflemen": 15, "brutes": 9, "max_alive": 20, "snow": 19},
	{"hour": 8, "mice": 60, "riflemen": 18, "brutes": 11, "max_alive": 22, "snow": 20},
	{"hour": 9, "boss": true, "snow": 22},
]
## king_hunters - сколько мышей из каждого призыва короля охотятся на Щелкунчика
## (остальные бегут грызть шкаф); king_brute_chance - шанс, что к призыву добавятся громилы.
const NIGHT_MODES := {
	"short": {"name": "Короткая ночь", "waves": WAVES_SHORT, "king_hunters": 0, "king_brute_chance": 0.0},
	"normal": {"name": "Ночь", "waves": WAVES_NORMAL, "king_hunters": 2, "king_brute_chance": 0.35},
	"long": {"name": "Долгая ночь", "waves": WAVES_LONG, "king_hunters": 2, "king_brute_chance": 0.35},
}

# ---------------------------------------------------------------- снег
## Индексы совпадают с SnowGrid.Cell: FLOOR, SNOW1, SNOW2, DRIFT, WATER, ICE
const SNOW_SPEED_MULT: Array[float] = [1.0, 0.8, 0.55, 0.0, 0.9, 1.3]
const SNOW_PATH_WEIGHT: Array[float] = [1.0, 1.3, 1.9, 1.0, 1.1, 1.0]
const WATER_FREEZE_TIME := 20.0
const MATCH_MELT_RADIUS := 1.5     ## в клетках
const SNOW_SOURCE_RADIUS := 7      ## в клетках вокруг окна
const SNOW_SOURCE_SHARE := 0.5     ## доля снега, падающая у источника
const SNOW_CLUSTER_SHARE := 0.35   ## доля снега, ложащаяся рядом с уже лежащим (растут заносы)
const SPAWN_CLEAR_RADIUS := 4      ## в клетках: у входов мышей снег не ложится, чтобы стая не застревала

# ---------------------------------------------------------------- магазин
## Стволы (цены и числа - в resources/weapons/<id>.tres).
const WEAPON_IDS: Array[String] = ["snow_pistol", "snow_smg", "snow_cannon", "snow_launcher", "dragee_cannon"]
## Остальные товары. price - по уровням (последний повторяется), max -1 - без лимита.
const SHOP := {
	"sharp_sabre": {"name": "Острая сабля", "desc": "+1 урон сабли.", "price": [30, 60], "max": 2},
	"sturdy_wood": {"name": "Крепкое дерево", "desc": "+1 сердце к максимуму.", "price": [40, 55, 70], "max": 3},
	"heart": {"name": "Сердечко", "desc": "Вылечить 1 сердце.", "price": [8], "max": -1},
	"fast_feet": {"name": "Быстрые ноги", "desc": "+10% скорости.", "price": [25], "max": 2},
	"big_magazine": {"name": "Большой магазин", "desc": "+50% патронов в любом стволе.", "price": [35], "max": 1},
	"wood_varnish": {"name": "Лак для дерева", "desc": "Восстановить все сердца.", "price": [20], "max": -1},
	"cabinet_repair": {"name": "Починка шкафа", "desc": "+40 HP шкафу.", "price": [20], "max": -1},
	"cabinet_armor": {"name": "Обивка шкафа", "desc": "Мыши грызут шкаф на 25% медленнее.", "price": [35, 60], "max": 2},
	"matches": {"name": "Спички ×3", "desc": "F: спичка. Снег тает в воду, 4 с горит огонь. Мыши в огне загораются и поджигают соседей.", "price": [10], "max": -1},
	"matchbox": {"name": "Коробок ×8", "desc": "Восемь спичек со скидкой.", "price": [22], "max": -1},
	"hot_flame": {"name": "Жаркое пламя", "desc": "Спичка: +1 клетка радиуса и +2 с огня.", "price": [25, 45], "max": 2},
	"dragees": {"name": "Драже ×20", "desc": "Патроны для драже-пушки.", "price": [10], "max": -1},
	"snow_mine": {"name": "Снежная мина", "desc": "G: поставить. Взрыв 48 px, 4 урона, оставляет снег. На карте до 6.", "price": [12], "max": -1},
	"mine_pack": {"name": "Мины ×4", "desc": "Четыре снежные мины со скидкой.", "price": [40], "max": -1},
	"karaganda_coal": {"name": "Карагандинский уголь", "desc": "Брось в камин (C рядом с камином): печь раскочегарится и растопит весь снег на карте. В кармане помещается один.", "price": [50], "max": -1},
}
const SHOP_ORDER: Array[String] = ["heart", "wood_varnish", "sturdy_wood", "sharp_sabre", "fast_feet", "big_magazine",
	"cabinet_repair", "cabinet_armor", "matches", "matchbox", "hot_flame", "snow_mine", "mine_pack", "dragees", "karaganda_coal"]

# ---------------------------------------------------------------- очки и рекорды
## Убийство даёт очки × множитель серии: серия растёт, пока убийства идут не реже
## COMBO_WINDOW с; каждые COMBO_STEP убийств множитель +1 (до COMBO_MAX). Удар по Щелкунчику
## серию обрывает. За каждый отбитый час - SCORE_HOUR и по SCORE_CABINET_PER_HP за HP шкафа.
## Рассвет: SCORE_DAWN, сердца, бонус «без поражений». «Повторить час» откатывает и очки.
const SCORE_KILL := {"mouse": 10, "rifleman": 15, "brute": 30, "king": 500}
const SCORE_KING_HEAD := 100
const SCORE_HOUR := 100
const SCORE_CABINET_PER_HP := 2
const SCORE_DAWN := 1000
const SCORE_HEART := 50
const SCORE_NO_RETRY := 500
const COMBO_WINDOW := 2.5
const COMBO_STEP := 3
const COMBO_MAX := 4
## Таблица рекордов - только на этом устройстве (в браузере тоже сохраняется), своя на каждую длину ночи.
const RECORDS_PATH := "user://records.cfg"
const RECORDS_KEEP := 10
const PLAYER_NAME_MAX := 12

# ---------------------------------------------------------------- отладка
## Смоук-тест и разработчики: пропустить диалоги / начать сразу с часа N (-1 - как обычно).
var skip_dialogue := false
var start_wave := -1
## Выбор на титульнике: "short" - 4 часа, "normal" - 6 часов, "long" - 10 часов.
var night_mode := "normal"

# ---------------------------------------------------------------- состояние забега
var nuts := 0
var max_hearts := PLAYER_HEARTS
var hearts := PLAYER_HEARTS
var matches := 0
var wave_index := 0
var upgrades := {}
var gun_id := ""        ## "" - только сабля
var gun_ammo := 0
var dragees := 0
var mines := 0
var coal := 0             ## карагандинский уголь в кармане
var stats := {}            ## kills, nuts, time, score - откатываются вместе с чекпоинтом
var combo := 0             ## убийств в текущей серии
var retries := 0           ## сколько раз нажали «Повторить час» (чекпоинт это не откатывает)
var player_name := ""      ## имя для таблицы рекордов, хранится в settings.cfg
var _combo_time := 0.0
var _record_id := -1       ## запись этой ночи в таблице (-1 - ещё не записана)
var records_path := RECORDS_PATH  ## смоук-тест пишет в свой файл, чтобы не трогать настоящие рекорды
var prologue_seen := false
var tutorial_seen := {}    ## шаги обучения, уже показанные за этот запуск игры (Tutorial)
var fireplace_hour := -1   ## в каком часу уже взяли спичку из камина
var _checkpoint := {}
var _weapons := {}


func reset_run() -> void:
	nuts = 0
	matches = MATCHES_START
	wave_index = 0
	upgrades = {}
	for id: String in SHOP:
		upgrades[id] = 0
	max_hearts = PLAYER_HEARTS
	hearts = max_hearts
	gun_id = ""
	gun_ammo = 0
	dragees = 0
	mines = 0
	coal = 0
	stats = {"kills": 0, "nuts": 0, "time": 0.0, "score": 0}
	combo = 0
	_combo_time = 0.0
	retries = 0
	_record_id = -1
	fireplace_hour = -1
	_checkpoint = {}
	_emit_all()


func say(text: String) -> void:
	toast.emit(tr(text))


# ---------------------------------------------------------------- язык
## Языки игры (ТЗ: казахский, русский, английский). Тексты - resources/i18n/strings.csv
## (собирается tools/i18n_strings.py), ключ - русский текст. Выбор языка сохраняется.
const LOCALES: Array[String] = ["ru", "kk", "en"]
const SETTINGS_PATH := "user://settings.cfg"


func _ready() -> void:
	TranslationServer.set_locale(_saved_locale())
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	player_name = str(cfg.get_value("game", "name", ""))


func set_locale(locale: String) -> void:
	TranslationServer.set_locale(locale)
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("game", "locale", locale)
	cfg.save(SETTINGS_PATH)


func _saved_locale() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		var saved := str(cfg.get_value("game", "locale", ""))
		if saved in LOCALES:
			return saved
	var system := OS.get_locale_language()
	return system if system in LOCALES else "ru"


# ---------------------------------------------------------------- орехи, сердца
func add_nuts(amount: int) -> void:
	nuts += amount
	if amount > 0:
		stats.nuts = int(stats.get("nuts", 0)) + amount
	nuts_changed.emit(nuts)


func spend_nuts(cost: int) -> bool:
	if nuts < cost:
		return false
	nuts -= cost
	nuts_changed.emit(nuts)
	return true


## kind - ключ SCORE_KILL; at - где показать «+очки» (INF - не показывать).
func add_kill(kind: String = "mouse", at: Vector2 = Vector2.INF) -> void:
	stats.kills = int(stats.get("kills", 0)) + 1
	combo += 1
	_combo_time = COMBO_WINDOW
	add_score(int(SCORE_KILL.get(kind, SCORE_KILL.mouse)) * combo_mult(), at)


func damage_player(amount: int) -> void:
	if hearts <= 0:
		return
	hearts = maxi(hearts - amount, 0)
	hearts_changed.emit(hearts, max_hearts)
	break_combo()
	if hearts == 0:
		player_died.emit()


func heal_full() -> void:
	hearts = max_hearts
	hearts_changed.emit(hearts, max_hearts)


func sabre_damage() -> int:
	return SABRE_DAMAGE + int(upgrades.get("sharp_sabre", 0))


func player_speed() -> float:
	return PLAYER_SPEED * (1.0 + 0.1 * int(upgrades.get("fast_feet", 0)))


func night() -> Dictionary:
	return NIGHT_MODES.get(night_mode, NIGHT_MODES.normal)


func waves() -> Array[Dictionary]:
	return night().waves


func wave_count() -> int:
	return waves().size()


func boss_wave_index() -> int:
	return waves().size() - 1


func current_wave() -> Dictionary:
	var w := waves()
	return w[clampi(wave_index, 0, w.size() - 1)]


func heal(amount: int) -> void:
	hearts = mini(hearts + amount, max_hearts)
	hearts_changed.emit(hearts, max_hearts)


## Во сколько раз урон по шкафу меньше обычного (улучшение «Обивка»).
func cabinet_damage_mult() -> float:
	return maxf(0.2, 1.0 - CABINET_ARMOR_PER_LEVEL * int(upgrades.get("cabinet_armor", 0)))


func match_radius() -> float:
	return MATCH_MELT_RADIUS + MATCH_RADIUS_PER_LEVEL * int(upgrades.get("hot_flame", 0))


func fire_time() -> float:
	return FIRE_TIME + FIRE_TIME_PER_LEVEL * int(upgrades.get("hot_flame", 0))


# ---------------------------------------------------------------- оружие и расходники
func weapon(id: String) -> WeaponData:
	if id == "":
		return null
	if not _weapons.has(id):
		var path := "res://resources/weapons/%s.tres" % id
		_weapons[id] = load(path) if ResourceLoader.exists(path) else null
	return _weapons[id]


func gun() -> WeaponData:
	return weapon(gun_id)


func magazine_size(w: WeaponData = null) -> int:
	if w == null:
		w = gun()
	if w == null:
		return 0
	var mult := BIG_MAGAZINE_MULT if int(upgrades.get("big_magazine", 0)) > 0 else 1.0
	return int(round(w.magazine * mult))


func use_ammo() -> bool:
	if gun_ammo <= 0:
		return false
	gun_ammo -= 1
	inventory_changed.emit()
	return true


## Снежный ствол: полный магазин (снег уже снят с сугроба).
func refill_snow() -> bool:
	var w := gun()
	if w == null or w.ammo_type != "snow" or gun_ammo >= magazine_size():
		return false
	gun_ammo = magazine_size()
	inventory_changed.emit()
	return true


## Драже-пушка: добрать магазин из запаса драже.
func refill_dragee() -> bool:
	var w := gun()
	if w == null or w.ammo_type != "dragee":
		return false
	var need := mini(magazine_size() - gun_ammo, dragees)
	if need <= 0:
		return false
	dragees -= need
	gun_ammo += need
	inventory_changed.emit()
	return true


func add_matches(amount: int) -> void:
	matches = maxi(matches + amount, 0)
	matches_changed.emit(matches)
	inventory_changed.emit()


func add_mines(amount: int) -> void:
	mines = maxi(mines + amount, 0)
	inventory_changed.emit()


# ---------------------------------------------------------------- магазин
## Строки для окна магазина: id, name, desc, price, icon, ok (можно купить), why.
func shop_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id in WEAPON_IDS:
		var w := weapon(id)
		if w == null:
			continue
		var entry := {"id": id, "name": tr(w.display_name), "desc": tr(w.description), "price": w.price,
			"icon": "res://assets/ui/icons/icon_%s.png" % id}
		entry.why = tr("В руках") if gun_id == id else ""
		out.append(entry)
	for id in SHOP_ORDER:
		var item: Dictionary = SHOP[id]
		var level := int(upgrades.get(id, 0))
		var prices: Array = item.price
		var entry := {"id": id, "name": tr(item.name), "desc": tr(item.desc),
			"price": int(prices[mini(level, prices.size() - 1)]), "icon": "res://assets/ui/icons/icon_%s.png" % id, "why": ""}
		if int(item.max) >= 0 and level >= int(item.max):
			entry.why = tr("Максимум")
		elif (id == "wood_varnish" or id == "heart") and hearts >= max_hearts:
			entry.why = tr("Сердца полны")
		elif id == "cabinet_repair" and _cabinet() and _cabinet().hp >= CABINET_HP:
			entry.why = tr("Шкаф цел")
		elif id == "dragees" and gun_id != "dragee_cannon":
			entry.why = tr("Нужна драже-пушка")
		elif (id == "snow_mine" or id == "mine_pack") and mines + (4 if id == "mine_pack" else 1) > MINE_CARRY:
			entry.why = tr("В кармане до %d") % MINE_CARRY
		elif id == "karaganda_coal" and coal >= COAL_CARRY:
			entry.why = tr("Уже в кармане")
		out.append(entry)
	for e in out:
		if e.why == "" and nuts < int(e.price):
			e.why = tr("Мало орешков")
		e.ok = e.why == ""
	return out


## Купить товар. Возвращает "" при успехе или причину отказа.
func buy(id: String) -> String:
	var entry: Dictionary = {}
	for e in shop_entries():
		if e.id == id:
			entry = e
	if entry.is_empty():
		return tr("Нет такого товара")
	if not entry.ok:
		return entry.why
	spend_nuts(int(entry.price))
	if id in WEAPON_IDS:
		gun_id = id
		gun_ammo = magazine_size()
		if weapon(id).ammo_type == "dragee" and dragees == 0:
			dragees = DRAGEE_PACK  # первая пачка в подарок, иначе ствол бесполезен
		inventory_changed.emit()
		return ""
	upgrades[id] = int(upgrades.get(id, 0)) + 1
	match id:
		"sturdy_wood":
			max_hearts += 1
			hearts += 1
			hearts_changed.emit(hearts, max_hearts)
		"big_magazine":
			gun_ammo = magazine_size()
			inventory_changed.emit()
		"wood_varnish":
			heal_full()
		"heart":
			heal(1)
		"cabinet_repair":
			_cabinet().repair(CABINET_SHOP_REPAIR)
		"matches":
			add_matches(3)
		"matchbox":
			add_matches(8)
		"dragees":
			dragees += DRAGEE_PACK
			inventory_changed.emit()
		"snow_mine":
			add_mines(1)
		"mine_pack":
			add_mines(4)
		"karaganda_coal":
			coal += 1
			inventory_changed.emit()
	return ""


func _cabinet() -> Cabinet:
	return Fx.tree().get_first_node_in_group("cabinet") as Cabinet


# ---------------------------------------------------------------- очки
func score() -> int:
	return int(stats.get("score", 0))


func combo_mult() -> int:
	return mini(1 + maxi(combo - 1, 0) / COMBO_STEP, COMBO_MAX)


func add_score(points: int, at: Vector2 = Vector2.INF) -> void:
	if points <= 0:
		return
	stats.score = score() + points
	score_changed.emit(score(), combo_mult())
	if at != Vector2.INF:
		var mult := combo_mult()
		Fx.float_text(at, "+%d" % points if mult <= 1 else "+%d ×%d" % [points, mult])


func break_combo() -> void:
	if combo == 0:
		return
	combo = 0
	_combo_time = 0.0
	score_changed.emit(score(), 1)


func _process(delta: float) -> void:
	if _combo_time > 0.0:
		_combo_time -= delta
		if _combo_time <= 0.0:
			break_combo()


## Бонус за отбитый час. Возвращает, сколько начислено.
func score_hour(cabinet_hp: float) -> int:
	var points := SCORE_HOUR + int(cabinet_hp) * SCORE_CABINET_PER_HP
	add_score(points)
	return points


## Бонусы рассвета: [[название, очки], …] - для экрана «Рассвет». Начисляет их.
func score_dawn(cabinet_hp: float) -> Array:
	var lines: Array = [["За последний час", score_hour(cabinet_hp)], ["Рассвет", SCORE_DAWN],
		["Сердца", hearts * SCORE_HEART]]
	if retries == 0:
		lines.append(["Без поражений", SCORE_NO_RETRY])
	for i in range(1, lines.size()):
		add_score(int(lines[i][1]))
	return lines


# ---------------------------------------------------------------- рекорды
## Записи ночи mode, лучшие сверху: {id, name, score, kills, hour, won, date}.
func records(mode: String) -> Array:
	var cfg := ConfigFile.new()
	cfg.load(records_path)
	var list: Variant = cfg.get_value(mode, "list", [])
	return list if list is Array else []


## Записать текущую ночь (один раз за забег). Возвращает место (0 - первое) или -1, если не попала.
func submit_record(won: bool) -> int:
	if _record_id < 0 and score() <= 0:
		return -1  # ночь без единого очка в таблицу не пишем
	var list := records(night_mode)
	if _record_id < 0:
		_record_id = int(Time.get_unix_time_from_system() * 1000.0) % 1000000000
		list.append({"id": _record_id, "name": shown_name(), "score": score(), "kills": int(stats.get("kills", 0)),
			"hour": int(current_wave().hour), "won": won, "date": Time.get_date_string_from_system()})
		list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.score) > int(b.score))
		list.resize(mini(list.size(), RECORDS_KEEP))
		_save_records(list)
	for i in list.size():
		if int(list[i].id) == _record_id:
			return i
	return -1


## Новое имя для записи этой ночи (и по умолчанию для следующих).
func rename_record(new_name: String) -> void:
	player_name = new_name.strip_edges().left(PLAYER_NAME_MAX)
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("game", "name", player_name)
	cfg.save(SETTINGS_PATH)
	var list := records(night_mode)
	for r: Dictionary in list:
		if int(r.id) == _record_id:
			r.name = shown_name()
	_save_records(list)


func shown_name() -> String:
	return player_name if player_name != "" else tr("Щелкунчик")


func _save_records(list: Array) -> void:
	var cfg := ConfigFile.new()
	cfg.load(records_path)
	cfg.set_value(night_mode, "list", list)
	cfg.save(records_path)


# ---------------------------------------------------------------- чекпоинт
## Запоминаем всё на начало часа. extra - то, что хранят другие (HP серванта, снег).
func save_checkpoint(extra: Dictionary) -> void:
	_checkpoint = {
		"nuts": nuts,
		"matches": matches,
		"max_hearts": max_hearts,
		"upgrades": upgrades.duplicate(),
		"wave_index": wave_index,
		"gun_id": gun_id,
		"gun_ammo": gun_ammo,
		"dragees": dragees,
		"mines": mines,
		"coal": coal,
		"stats": stats.duplicate(),
		"fireplace_hour": fireplace_hour,
		"extra": extra.duplicate(true),
	}


## Возвращает extra из чекпоинта, восстанавливает свои поля. Сердца - полные.
func load_checkpoint() -> Dictionary:
	if _checkpoint.is_empty():
		return {}
	nuts = _checkpoint.nuts
	matches = _checkpoint.matches
	max_hearts = _checkpoint.max_hearts
	upgrades = (_checkpoint.upgrades as Dictionary).duplicate()
	wave_index = _checkpoint.wave_index
	gun_id = _checkpoint.gun_id
	gun_ammo = _checkpoint.gun_ammo
	dragees = _checkpoint.dragees
	mines = _checkpoint.mines
	coal = int(_checkpoint.get("coal", 0))
	stats = (_checkpoint.stats as Dictionary).duplicate()
	combo = 0
	_combo_time = 0.0
	fireplace_hour = int(_checkpoint.get("fireplace_hour", -1))
	hearts = max_hearts
	_emit_all()
	return (_checkpoint.extra as Dictionary).duplicate(true)


func _emit_all() -> void:
	nuts_changed.emit(nuts)
	hearts_changed.emit(hearts, max_hearts)
	matches_changed.emit(matches)
	inventory_changed.emit()
	score_changed.emit(score(), combo_mult())
