extends Node
## Your cash and what you own. Saved on the headset.

signal changed

const AIM_LIMIT := 45.0

var path := "user://save.json"
var cash := 0
var owned: Array = ["pistol"]
## gun id -> { "optic": part id, "muzzle": part id }
var fitted := {}
var best_drill := 0
## How far each hand's aim is tilted, in degrees: up/down, left/right.
var aim := {"left": Vector2.ZERO, "right": Vector2.ZERO}
## Bends a near miss onto the target.
var aim_help := true
## Darkens the edges of your view while you move, which helps with feeling sick.
var comfort := true
var best_wave := 0
var _dirty := false

func _ready() -> void:
	load_save()

func load_save() -> void:
	if not FileAccess.file_exists(path):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		return
	cash = maxi(0, int(data.get("cash", 0)))
	best_drill = int(data.get("best_drill", 0))
	aim_help = bool(data.get("aim_help", true))
	comfort = bool(data.get("comfort", true))
	best_wave = int(data.get("best_wave", 0))
	var tilts = data.get("aim", {})
	for side in aim:
		var saved_tilt = tilts.get(side, [0, 0])
		aim[side] = Vector2(saved_tilt[0], saved_tilt[1]).clampf(-AIM_LIMIT, AIM_LIMIT)
	owned = ["pistol"]
	for id in data.get("owned", []):
		if (Catalog.GUNS.has(id) or Catalog.PARTS.has(id)) and not owned.has(id):
			owned.append(id)
	fitted = {}
	var used := []
	var saved = data.get("fitted", {})
	for gun in saved:
		if not Catalog.GUNS.has(gun):
			continue
		for slot in saved[gun]:
			var part = saved[gun][slot]
			if owns(part) and Catalog.PARTS.has(part) and Catalog.PARTS[part].slot == slot and not used.has(part):
				used.append(part)
				fitted.get_or_add(gun, {})[slot] = part
	changed.emit()

func save() -> void:
	_dirty = false
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify({"cash": cash, "owned": owned, "fitted": fitted, "best_drill": best_drill, "aim_help": aim_help,
			"comfort": comfort, "best_wave": best_wave,
			"aim": {"left": [aim.left.x, aim.left.y], "right": [aim.right.x, aim.right.y]}}))

func owns(id: String) -> bool:
	return owned.has(id)

func earn(amount: int) -> void:
	cash += amount
	_touch()

func buy(id: String) -> bool:
	var price: int = Catalog.info(id).price
	if owns(id) or cash < price:
		return false
	cash -= price
	owned.append(id)
	_touch()
	save()
	return true

func set_fitted(gun: String, slot: String, part: String) -> void:
	var parts: Dictionary = fitted.get_or_add(gun, {})
	if part == "":
		parts.erase(slot)
	else:
		parts[slot] = part
	_touch()

func drill_result(earned: int) -> bool:
	var is_best := earned > best_drill
	if is_best:
		best_drill = earned
	_touch()
	return is_best

func _touch() -> void:
	changed.emit()
	if not _dirty:
		_dirty = true
		get_tree().create_timer(2.0).timeout.connect(func(): if _dirty: save())

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT] and _dirty:
		save()
