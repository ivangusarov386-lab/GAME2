class_name GtoData
extends RefCounted
const EVENT_ORDER: Array[String] = ["sprint", "jump", "shuttle", "pullup", "pushup", "press", "flex", "throw"]
const MEDAL_NONE := 0
const MEDAL_BRONZE := 1
const MEDAL_SILVER := 2
const MEDAL_GOLD := 3
const PLACE_POINTS: Array[int] = [10, 7, 5, 3]
const ATTEMPTS := 2
const EVENTS := {
	"sprint": { "name_key": "event.sprint", "lower_better": true, "bronze": 7.6, "silver": 6.4, "gold": 5.6, "unit": "sec", "pose": "run1" },
	"jump": { "name_key": "event.jump", "lower_better": false, "bronze": 1.9, "silver": 2.4, "gold": 2.8, "unit": "m", "pose": "jump" },
	"pullup": { "name_key": "event.pullup", "lower_better": false, "bronze": 4.0, "silver": 8.0, "gold": 12.0, "unit": "reps", "pose": "pullup" },
	"throw": { "name_key": "event.throw", "lower_better": false, "bronze": 12.0, "silver": 18.0, "gold": 24.0, "unit": "m", "pose": "throw_release" },
	"shuttle": {"name_key": "event.shuttle", "lower_better": true, "bronze": 9.0, "silver": 7.7, "gold": 7.0, "unit": "sec", "pose": "run1"},
	"press": {"name_key": "event.press", "lower_better": false, "bronze": 6.0, "silver": 10.0, "gold": 14.0, "unit": "reps", "pose": "press"},
	"pushup": {"name_key": "event.pushup", "lower_better": false, "bronze": 5.0, "silver": 8.0, "gold": 12.0, "unit": "reps", "pose": "pushup"},
	"flex": {"name_key": "event.flex", "lower_better": false, "bronze": 6.0, "silver": 10.0, "gold": 14.0, "unit": "cm", "pose": "flex"},
}
const RIVALS: Array[Dictionary] = [
	{ "id": "masha", "name_key": "rival.masha", "strong": ["sprint"], "weak": ["throw"] },
	{ "id": "artem", "name_key": "rival.artem", "strong": ["throw"], "weak": ["pullup"] },
	{ "id": "liza", "name_key": "rival.liza", "strong": ["pullup", "jump"], "weak": ["sprint"] },
]
static func event_def(event_id: String) -> Dictionary:
	return EVENTS.get(event_id, { })
static func lower_better(event_id: String) -> bool:
	return bool(event_def(event_id).get("lower_better", false))
static func medal_for(event_id: String, value: Variant) -> int:
	if value == null:
		return MEDAL_NONE
	var def := event_def(event_id)
	var v := float(value)
	var lower := bool(def.lower_better)
	for pair: Array in[[MEDAL_GOLD, "gold"], [MEDAL_SILVER, "silver"], [MEDAL_BRONZE, "bronze"]]:
		var norm := float(def[pair[1]])
		if (lower and v <= norm + 0.0001) or (not lower and v >= norm - 0.0001):
			return pair[0]
	return MEDAL_NONE
static func medal_key(medal: int) -> String:
	return["none", "bronze", "silver", "gold"][clampi(medal, 0, 3)]
static func is_better(event_id: String, a: Variant, b: Variant) -> bool:
	if a == null:
		return false
	if b == null:
		return true
	return float(a) < float(b) if lower_better(event_id) else float(a) > float(b)
static func best_of(event_id: String, values: Array) -> Variant:
	var best: Variant = null
	for value: Variant in values:
		if is_better(event_id, value, best):
			best = value
	return best
static func decimal(value: float, digits: int) -> String:
	return(("%." + str(digits) + "f") % value).replace(".", ",")
static func reps_word(count: int) -> String:
	var n := absi(count) % 100
	var last := n % 10
	if n >= 11 and n <= 14:
		return "раз"
	if last >= 2 and last <= 4:
		return "раза"
	return "раз"
static func format_value(event_id: String, value: Variant) -> String:
	if value == null:
		return "—"
	match str(event_def(event_id).get("unit", "")):
		"sec":
			return decimal(float(value), 2) + " с"
		"m":
			return decimal(float(value), 2 if event_id == "jump" else 1) + " м"
		"cm":
			return decimal(float(value), 1) + " см"
		"reps":
			return "%d %s" % [int(value), reps_word(int(value))]
	return str(value)
static func norm_text(event_id: String, level: String) -> String:
	var def := event_def(event_id)
	var v := float(def[level])
	match str(def.unit):
		"sec":
			return decimal(v, 1) + " с"
		"m":
			return decimal(v, 2 if event_id == "jump" else 0) + " м"
		"cm":
			return decimal(v, 0) + " см"
		"reps":
			return "%d %s" % [int(v), reps_word(int(v))]
	return str(v)
static func rival_result(event_id: String, rival: Dictionary, rng: RandomNumberGenerator, skill: float = 1.0) -> float:
	var p := 0.5
	if event_id in rival.get("strong", []):
		p += 0.25
	if event_id in rival.get("weak", []):
		p -= 0.2
	p += rng.randf_range(-0.18, 0.18)
	p = clampf(p * clampf(skill, 0.3, 2.0) + (skill - 1.0) * 0.3, -0.5, 1.25)
	var def := event_def(event_id)
	var value := lerpf(float(def.bronze), float(def.gold), p)
	match event_id:
		"sprint", "shuttle":
			return snappedf(maxf(4.9, value), 0.01)
		"pullup", "press", "pushup":
			return float(clampi(roundi(value), 0, 20))
		"jump", "flex":
			return snappedf(maxf(0.8, value), 0.01)
	return snappedf(maxf(4.0, value), 0.1)
static func rank_event(event_id: String, entries: Array) -> Array:
	var rows: Array = entries.duplicate(true)
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if is_better(event_id, a.value, b.value):
			return true
		if is_better(event_id, b.value, a.value):
			return false
		return str(a.id) == "player" and str(b.id) != "player"
	)
	for index: int in rows.size():
		rows[index]["place"] = index + 1
		rows[index]["points"] = PLACE_POINTS[mini(index, PLACE_POINTS.size() - 1)]
	return rows
