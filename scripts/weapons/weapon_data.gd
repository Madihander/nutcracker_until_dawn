class_name WeaponData
extends Resource
## Данные ствола (.tres в resources/weapons/). Сабля - в player.gd.

@export var id := ""
@export var display_name := ""
@export_multiline var description := ""
@export var price := 15
@export var damage := 1
@export var fire_rate := 3.0          ## выстрелов в секунду (держать ЛКМ)
@export var magazine := 8
@export var pellets := 1              ## дробин за выстрел
@export var spread_deg := 0.0         ## разброс, градусов (весь конус)
@export var projectile_speed := 280.0
@export var projectile_range := 220.0 ## px до исчезновения (или взрыва)
@export var aoe_radius := 0.0         ## > 0 - взрывается
@export var knockback := 70.0
@export_enum("snow", "dragee") var ammo_type := "snow"
@export var slows := true             ## попадание снегом замедляет мышь
@export var sprite: Texture2D         ## ствол в руке, смотрит вправо
@export var projectile_texture: Texture2D
@export var hit_fx := "res://assets/fx/fx_snow_hit.png"
@export var sound := "sfx_gun_pistol"
@export var shake := 1.0
