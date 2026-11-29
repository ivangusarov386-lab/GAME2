class_name SprintEvent
extends GtoEvent
const RunCycle = preload("res://scripts/gto/run_cycle.gd")
var _run_cycle := RunCycle.new()
const DISTANCE := 30.0
const PPM := 72.0
const BOY_SCREEN_X := 210.0
const TRACK_TOP := 680.0
const FOOT_Y := 820.0
const V_CAP := 9.0
const DRAG := 0.9
var state := "ready"
var timer := 0.0
var set_duration := 1.4
var x := 0.0
var v := 0.0
var t_run := 0.0
var finish_time := 0.0
var last_side := -1
var stumbles := 0
var false_starts := 0
var taps := 0
var stride := 0.0
var stumble_t := 0.0
var boost := 1.0
var _left: GtoPad
var _right: GtoPad
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	super._init()
	event_id = "sprint"
	_rng.randomize()


func _read_tuning() -> void:
	boost = tuning("gameplay.sprint.tap_boost", 1.0)


func _build() -> void:
	_left = make_pad(I18n.t("sprint.left"), Rect2(28, PAD_TOP, 320, PAD_H), GtoUi.C_BLUE, "← / A")
	_right = make_pad(I18n.t("sprint.right"), Rect2(372, PAD_TOP, 320, PAD_H), GtoUi.C_RED, "→ / D")
	_left.activated.connect(on_side.bind(0))
	_right.activated.connect(on_side.bind(1))
	_reset()


func _reset() -> void:
	state = "ready"
	timer = 1.1
	x = 0.0
	v = 0.0
	t_run = 0.0
	last_side = -1
	stumbles = 0
	false_starts = 0
	finish_time = 0.0
	taps = 0
	stride = 0.0
	stumble_t = 0.0
	_left.enabled = true
	_right.enabled = true
	set_duration = _rng.randf_range(1.0, 2.0)
	call_out(I18n.t("sprint.ready"), 1.1)
	say(I18n.t("sprint.hint"))
	_update_pads()
static func apply_tap(velocity: float, same_foot: bool, tap_boost: float) -> float:
	if same_foot:
		return velocity * 0.55
	return minf(V_CAP, velocity + tap_boost)


func on_side(side: int) -> void:
	match state:
		"set":
			false_starts += 1
			AudioDirector.play_cue("gto.miss")
			shake(12.0)
			state = "ready"
			timer = 1.5
			set_duration = _rng.randf_range(1.0, 2.0)
			call_out(I18n.t("sprint.false_start"), 1.5, GtoUi.C_YELLOW)
			say(I18n.t("advice.sprint.false_start"))
		"run":
			taps += 1
			var same := side == last_side
			v = apply_tap(v, same, boost)
			if same:
				stumbles += 1
				stumble_t = 0.45
				AudioDirector.play_cue("gto.stumble")
				popup(I18n.t("sprint.stumble"), Vector2(BOY_SCREEN_X, FOOT_Y - 380), GtoUi.C_YELLOW, 36)
				shake(8.0)
				say(I18n.t("advice.sprint.stumble"))
			else:
				AudioDirector.play_cue("gto.step", 0.9 + 0.2 * side)
			last_side = side
			_update_pads()


func _update_pads() -> void:
	var expect := 1 - last_side if last_side >= 0 else -1
	_left.modulate = Color(1, 1, 1, 1.0 if expect != 1 else 0.62)
	_right.modulate = Color(1, 1, 1, 1.0 if expect != 0 else 0.62)


func _tick(delta: float) -> void:
	match state:
		"ready":
			timer -= delta
			if timer <= 0.0:
				state = "set"
				timer = set_duration
				call_out(I18n.t("sprint.set"), set_duration + 0.2)
				AudioDirector.play_cue("gto.tick")
		"set":
			timer -= delta
			if timer <= 0.0:
				state = "run"
				call_out(I18n.t("sprint.go"), 0.7, GtoUi.C_YELLOW)
				AudioDirector.play_cue("gto.whistle")
		"run", "done":
			if state == "run":
				t_run += delta
			v = maxf(0.0, v - DRAG * v * delta - (2.5 * delta if state == "done" else 0.0))
			var prev := x
			x += v * delta
			stride += v * delta / 1.15
			stumble_t = maxf(0.0, stumble_t - delta)
			if state == "run" and x >= DISTANCE:
				var over := (x - DISTANCE) / maxf(v, 0.01)
				finish_time = maxf(0.5, t_run - over)
				state = "done"
				call_out(I18n.t("sprint.finish"), 1.2, GtoUi.C_YELLOW)
				AudioDirector.play_cue("gto.whistle")
				_left.enabled = false
				_right.enabled = false
				finish(_build_result())
			elif state == "run" and t_run > 30.0:
				finish_time = 30.0
				state = "done"
				finish(_build_result())
			if prev < 0.0:
				pass
	_info_label.text = "%s   ·   %d м" % [GtoData.decimal(finish_time if state == "done" else t_run, 2) + " с", int(minf(x, DISTANCE))]


func _build_result() -> Dictionary:
	var value := snappedf(finish_time, 0.01)
	var medal := GtoData.medal_for("sprint", value)
	var advice := "advice.sprint.great"
	if false_starts > 0:
		advice = "advice.sprint.false_start"
	elif stumbles >= 2:
		advice = "advice.sprint.stumble"
	elif medal < GtoData.MEDAL_GOLD:
		advice = "advice.sprint.slow"
	return { "value": value, "foul": false, "advice": advice, "stumbles": stumbles, "false_starts": false_starts }


func _draw() -> void:
	var cam := x * PPM - BOY_SCREEN_X
	var so := shake_offset()
	draw_set_transform(so, 0.0, Vector2.ONE)
	draw_yard(cam)
	draw_track(TRACK_TOP, SCENE_BOTTOM, cam, PPM)
	for m: int in range(0, int(DISTANCE) + 6, 5):
		var sx := m * PPM - cam
		if sx < -60 or sx > 780:
			continue
		if m == 0 or m == int(DISTANCE):
			_draw_line_mark(sx, m == int(DISTANCE))
		elif m < int(DISTANCE):
			draw_rect(Rect2(sx - 2, TRACK_TOP, 4, SCENE_BOTTOM - TRACK_TOP), Color(1, 1, 1, 0.35))
			draw_text_centered("%d м" % m, Vector2(sx, TRACK_TOP - 26), 26, GtoUi.C_WHITE)
	var tex: Texture2D = GtoArt.BOY.ready
	var rot := 0.0
	if state == "done" and v < 2.5:
		tex = GtoArt.BOY.celebrate
	if stumble_t > 0.0:
		rot = 0.22 * sin(stumble_t * 20.0)
	draw_shadow(Vector2(BOY_SCREEN_X, FOOT_Y), 150)
	if v > 0.4 and not (state == "done" and v < 2.5):
		_run_cycle.draw_on(self, Vector2(BOY_SCREEN_X, FOOT_Y), 330.0, stride, rot)
	else:
		draw_sprite(tex, Vector2(BOY_SCREEN_X, FOOT_Y), 330.0, false, Color.WHITE, rot)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_race_bar()
	_draw_speed()
	draw_popups()
	draw_scene_frame()


func _draw_line_mark(sx: float, is_finish: bool) -> void:
	if is_finish:
		var sq := 14.0
		var rows := int((SCENE_BOTTOM - TRACK_TOP) / sq)
		for r: int in rows:
			for c: int in 2:
				var col := Color.WHITE if (r + c) % 2 == 0 else Color("111827")
				draw_rect(Rect2(sx - sq + c * sq, TRACK_TOP + r * sq, sq, sq), col)
		draw_line(Vector2(sx - 40, TRACK_TOP - 150), Vector2(sx - 40, TRACK_TOP), Color("e5e7eb"), 6)
		draw_line(Vector2(sx + 40, TRACK_TOP - 150), Vector2(sx + 40, TRACK_TOP), Color("e5e7eb"), 6)
		draw_rect(Rect2(sx - 70, TRACK_TOP - 190, 140, 50), GtoUi.C_BLUE)
		draw_text_centered("ФИНИШ", Vector2(sx, TRACK_TOP - 165), 26, GtoUi.C_WHITE, GtoUi.C_NAVY, 0)
	else:
		draw_rect(Rect2(sx - 4, TRACK_TOP, 8, SCENE_BOTTOM - TRACK_TOP), Color.WHITE)
		draw_text_centered("СТАРТ", Vector2(sx, TRACK_TOP - 26), 26, GtoUi.C_WHITE)


func _draw_race_bar() -> void:
	var y := SCENE_TOP + 92.0
	var x0 := 60.0
	var x1 := 660.0
	draw_rect(Rect2(x0, y - 6, x1 - x0, 12), Color(1, 1, 1, 0.55))
	draw_rect(Rect2(x1 - 3, y - 18, 6, 36), Color("111827"))
	var t := finish_time if state == "done" else t_run
	var racers: Array = []
	for id: String in rival_values:
		var rt := float(rival_values[id])
		var frac := 0.0
		if state == "run" or state == "done":
			var eff := maxf(0.0, t - 0.5 * (1.0 - exp(- t * 2.0)))
			frac = clampf(eff / maxf(0.1, rt - 0.5), 0.0, 1.0)
		racers.append([id, frac])
	racers.append(["player", clampf(x / DISTANCE, 0.0, 1.0)])
	for r: Array in racers:
		var px := lerpf(x0, x1, r[1])
		var face: Texture2D = GtoArt.FACES[r[0]]
		var s := 46.0 if r[0] == "player" else 38.0
		var ring := GtoUi.C_ORANGE if r[0] == "player" else Color.WHITE
		draw_circle(Vector2(px, y), s * 0.5 + 4, ring)
		draw_texture_rect(face, Rect2(px - s * 0.5, y - s * 0.5, s, s), false)


func _draw_speed() -> void:
	var c := Vector2(640, SCENE_BOTTOM - 210)
	var k := clampf(v / V_CAP, 0.0, 1.0)
	draw_arc(c, 46, PI * 0.75, PI * 2.25, 32, Color(0, 0, 0, 0.35), 14)
	if k > 0.01:
		var col := GtoUi.C_GREEN.lerp(GtoUi.C_YELLOW, k)
		draw_arc(c, 46, PI * 0.75, PI * 0.75 + PI * 1.5 * k, 32, col, 14)
	draw_text_centered(GtoData.decimal(v, 1), c + Vector2(0, -6), 26, GtoUi.C_WHITE)
	draw_text_centered("м/с", c + Vector2(0, 22), 18, GtoUi.C_WHITE, GtoUi.C_NAVY, 5)
