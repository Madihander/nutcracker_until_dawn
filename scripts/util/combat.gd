class_name Combat
## Урон и взрывы: враги - группа "enemies" с take_damage() и hit_radius.


static func enemies() -> Array[Node]:
	return Fx.tree().get_nodes_in_group("enemies")


static func radius_of(enemy: Node) -> float:
	var r = enemy.get("hit_radius")
	return float(r) if r != null else 6.0


## Взрыв: урон всем врагам в радиусе, отброс от центра.
## slipper = true - туфелька Мари: Мышиному королю сносит целую голову.
static func explode(pos: Vector2, radius: float, damage: int, knockback: float = 180.0,
		fx_path: String = "res://assets/fx/fx_snow_explosion.png", sound: String = "sfx_snow_explosion",
		slipper: bool = false) -> int:
	var hits := 0
	for e: Node2D in enemies():
		var d := e.global_position.distance_to(pos)
		if d > radius + radius_of(e):
			continue
		hits += 1
		if slipper and e.has_method("chop_head"):
			e.chop_head()
			continue
		var dir := pos.direction_to(e.global_position)
		e.take_damage(damage, dir * knockback, pos)
	Fx.strip(fx_path, pos, radius * 2.0, 20.0)
	Fx.shake(2.0 + radius / 24.0, 0.2)
	Sfx.play_at(sound, pos)
	return hits
