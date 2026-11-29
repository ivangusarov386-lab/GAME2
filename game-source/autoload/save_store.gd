extends Node
const SAVE_PATH := "user://gto_cup_save.json"
const TEMP_PATH := "user://gto_cup_save.tmp"
const SAVE_VERSION := 1
const TUTORIAL_VERSION := 1
const EVENT_IDS = GtoData.EVENT_ORDER
const MAX_POINTS = 80
var _data: Dictionary = { }
func _ready() -> void:
	_load()
func _default_data() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"locale": "",
		"tutorial_version": 0,
		"tournaments": 0,
		"best_place": 0,
		"best_points": 0,
		"best_results": { },
		"best_medals": { },
	}
func _load() -> void:
	_data = _default_data()
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if not parsed is Dictionary:
		return
	var candidate: Dictionary = parsed
	if int(candidate.get("version", 0)) != SAVE_VERSION:
		return
	_data.locale = "ru" if str(candidate.get("locale", "")) == "ru" else ""
	_data.tutorial_version = clampi(int(candidate.get("tutorial_version", 0)), 0, TUTORIAL_VERSION)
	_data.tournaments = clampi(int(candidate.get("tournaments", 0)), 0, 999999)
	_data.best_place = clampi(int(candidate.get("best_place", 0)), 0, 4)
	_data.best_points = clampi(int(candidate.get("best_points", 0)), 0, MAX_POINTS)
	var results: Variant = candidate.get("best_results", { })
	var medals: Variant = candidate.get("best_medals", { })
	for id: String in EVENT_IDS:
		if results is Dictionary and (results as Dictionary).has(id):
			var value: Variant = results[id]
			if (value is float or value is int) and is_finite(float(value)) and float(value) >= 0.0 and float(value) < 1000.0:
				_data.best_results[id] = float(value)
		if medals is Dictionary and (medals as Dictionary).has(id):
			_data.best_medals[id] = clampi(int(medals[id]), 0, 3)
func save() -> bool:
	var file := FileAccess.open(TEMP_PATH, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(_data, "  "))
	file.close()
	var temporary := ProjectSettings.globalize_path(TEMP_PATH)
	var destination := ProjectSettings.globalize_path(SAVE_PATH)
	if FileAccess.file_exists(SAVE_PATH):
		if DirAccess.remove_absolute(destination) != OK:
			return false
	return DirAccess.rename_absolute(temporary, destination) == OK
func get_locale() -> String:
	return str(_data.get("locale", ""))
func set_locale(locale: String) -> void:
	if locale != "ru":
		return
	_data.locale = locale
	save()
func is_tutorial_completed(version: int = TUTORIAL_VERSION) -> bool:
	return int(_data.get("tutorial_version", 0)) >= version
func set_tutorial_completed(completed: bool, version: int = TUTORIAL_VERSION) -> void:
	_data.tutorial_version = clampi(version, 0, TUTORIAL_VERSION) if completed else 0
	save()
func get_best_place() -> int:
	return int(_data.get("best_place", 0))
func get_best_points() -> int:
	return int(_data.get("best_points", 0))
func get_tournaments() -> int:
	return int(_data.get("tournaments", 0))
func get_best_medal(event_id: String) -> int:
	return int((_data.best_medals as Dictionary).get(event_id, 0))
func get_best_result(event_id: String) -> Variant:
	return(_data.best_results as Dictionary).get(event_id, null)
func medal_counts() -> Dictionary:
	var counts := { "gold": 0, "silver": 0, "bronze": 0 }
	for id: String in EVENT_IDS:
		match get_best_medal(id):
			3: counts.gold += 1
			2: counts.silver += 1
			1: counts.bronze += 1
	return counts
func record_tournament(place: int, points: int, results: Dictionary) -> bool:
	_data.tournaments = get_tournaments() + 1
	var best_place := get_best_place()
	var improved := best_place == 0 or place < best_place or (place == best_place and points > get_best_points())
	if improved:
		_data.best_place = clampi(place, 1, 4)
		_data.best_points = clampi(points, 0, MAX_POINTS)
	for id: String in results:
		if id not in EVENT_IDS:
			continue
		var row: Dictionary = results[id]
		var value: Variant = row.get("value", null)
		if value != null:
			var previous: Variant = get_best_result(id)
			var lower := bool(row.get("lower_better", false))
			if previous == null or (lower and float(value) < float(previous)) or (not lower and float(value) > float(previous)):
				_data.best_results[id] = float(value)
		_data.best_medals[id] = maxi(get_best_medal(id), clampi(int(row.get("medal", 0)), 0, 3))
	save()
	return improved
