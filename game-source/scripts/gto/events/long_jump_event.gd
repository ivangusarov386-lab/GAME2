class_name LongJumpEvent
extends GtoEvent
const RunCycle = preload("res://scripts/gto/run_cycle.gd")
var _run_cycle := RunCycle.new()
const BOARD := 14.0
const PPM := 120.0
const BOY_SCREEN_X := 190.0
const TRACK_TOP := 690.0
const FOOT_Y := 825.0
const ACCEL := 2.4
const V_MAX := 5.6
const FLIGHT_TIME := 0.8
const PIT_START := 14.25
const PIT_END := 19.0
var state := "ready"
var timer := 0.0
var x := 0.0
var v := 0.0
var stride := 0.0
var window := 1.5
var press_gap := 0.0
var takeoff_x := 0.0
var land_x := 0.0
var flight_t := 0.0
var distance := 0.0
var _pad: GtoPad


func _init() -> void:
	super._init()
	event_id = "jump"


func _read_tuning() -> void:
	window = tuning("gameplay.jump.window", 1.5)


func _build() -> void:
	_pad = make_pad(I18n.t("jump.push"), Rect2(60, PAD_TOP, 600, PAD_H), GtoUi.C_ORANGE, "Пробел / ↑")
	_pad.activated.connect(on_action)
	_reset()


func _reset() -> void:
	state = "ready"
	timer = 1.2
	x = 0.0
	v = 0.0
	stride = 0.0
	flight_t = 0.0
	distance = 0.0
	_pad.enabled = true
	call_out(I18n.t("jump.ready"), 1.2)
	say(I18n.t("jump.hint"))
static func distance_for(gap: float, zone: float) -> float:
	var q := 1.0 - clampf(gap / maxf(zone, 0.1), 0.0, 1.0)
	return 1.4 + 1.7 * pow(q, 0.6)
static func zone_limits(zone: float) -> Array:
	var out: Array = []
	for d: float in[GtoData.EVENTS.jump.gold, GtoData.EVENTS.jump.silver, GtoData.EVENTS.jump.bronze]:
		var q := pow((d - 1.4) / 1.7, 1.0 / 0.6)
		out.append((1.0 - q) * zone)
	return out


func on_action() -> void:
	if state != "run":
		return
	press_gap = BOARD - x
	_pad.enabled = false
	if press_gap < 0.0:
		_foul()
		return
	distance = snappedf(distance_for(press_gap, window), 0.01)
	takeoff_x = x
	land_x = BOARD + distance
	state = "flight"
	flight_t = 0.0
	AudioDirector.play_cue("gto.jump")
	var limits := zone_limits(window)
	if press_gap <= float(limits[0]) * 0.5:
		popup(I18n.t("jump.perfect"), Vector2(BOY_SCREEN_X + 60, FOOT_Y - 400), GtoUi.C_YELLOW, 34)
	elif press_gap <= float(limits[1]):
		popup(I18n.t("jump.good"), Vector2(BOY_SCREEN_X + 60, FOOT_Y - 400), GtoUi.C_WHITE, 34)
	else:
		popup(I18n.t("jump.early"), Vector2(BOY_SCREEN_X + 60, FOOT_Y - 400), GtoUi.C_YELLOW, 34)


func _foul() -> void:
	state = "foul"
	_pad.enabled = false
	AudioDirector.play_cue("gto.miss")
	shake(12.0)
	call_out(I18n.t("jump.foul"), 1.4, GtoUi.C_RED)
	say(I18n.t("advice.jump.foul"))
	finish({ "value": null, "foul": true, "advice": "advice.jump.foul" }, 1.6)


func _tick(delta: float) -> void:
	match state:
		"ready":
			timer -= delta
			if timer <= 0.0:
				state = "run"
				AudioDirector.play_cue("gto.tick")
		"run":
			v = minf(V_MAX, v + ACCEL * delta)
			x += v * delta
			stride += v * delta / 1.2
			if x > BOARD + 0.12:
				_foul()
		"flight":
			flight_t += delta
			var k := clampf(flight_t / FLIGHT_TIME, 0.0, 1.0)
			x = lerpf(takeoff_x, land_x, k)
			if k >= 1.0:
				state = "landed"
				AudioDirector.play_cue("gto.land")
				shake(6.0)
				var medal := GtoData.medal_for("jump", distance)
				call_out(GtoData.format_value("jump", distance), 1.4, GtoUi.C_YELLOW if medal > 0 else GtoUi.C_WHITE)
				var advice := "advice.jump.good"
				if press_gap > zone_limits(window) [1]:
					advice = "advice.jump.early"
				finish({ "value": distance, "foul": false, "advice": advice, "gap": press_gap })
		"foul":
			v = maxf(0.0, v - 9.0 * delta)
			x += v * delta
			stride += v * delta / 1.2
	var shown := distance if state in["flight", "landed"] and flight_t >= FLIGHT_TIME else 0.0
	_info_label.text = "%s" % (GtoData.format_value("jump", shown) if shown > 0.0 else I18n.t("event.jump"))


func _draw() -> void:
	var cam := x * PPM - BOY_SCREEN_X
	var so := shake_offset()
	draw_set_transform(so, 0.0, Vector2.ONE)
	draw_yard(cam)
	draw_track(TRACK_TOP, SCENE_BOTTOM, cam, PPM)
	var bx := BOARD * PPM - cam
	var limits := zone_limits(window)
	var colors := [Color(GtoUi.C_GOLD, 0.55), Color(GtoUi.C_SILVER, 0.5), Color(GtoUi.C_BRONZE, 0.45)]
	var prev := 0.0
	for i: int in 3:
		var gap := float(limits[i])
		draw_rect(Rect2(bx - gap * PPM, TRACK_TOP + 10, (gap - prev) * PPM, SCENE_BOTTOM - TRACK_TOP - 10), colors[i])
		prev = gap
	draw_rect(Rect2(bx - float(limits[0]) * PPM, TRACK_TOP + 10, float(limits[0]) * PPM, SCENE_BOTTOM - TRACK_TOP - 10), colors[0])
	var px0 := PIT_START * PPM - cam
	var px1 := PIT_END * PPM - cam
	draw_rect(Rect2(px0, TRACK_TOP - 6, px1 - px0, SCENE_BOTTOM - TRACK_TOP + 6), Color("f3d9a4"))
	draw_rect(Rect2(px0, TRACK_TOP - 6, px1 - px0, 10), Color("d6b97a"))
	draw_rect(Rect2(bx - 10, TRACK_TOP, 20, SCENE_BOTTOM - TRACK_TOP), Color.WHITE)
	draw_rect(Rect2(bx + 10, TRACK_TOP, 8, SCENE_BOTTOM - TRACK_TOP), Color("1f2937"))
	for pair: Array in[["bronze", GtoUi.C_BRONZE], ["silver", GtoUi.C_SILVER], ["gold", GtoUi.C_GOLD]]:
		var d := float(GtoData.EVENTS.jump[pair[0]])
		var fx := (BOARD + d) * PPM - cam
		draw_flag(Vector2(fx, TRACK_TOP + 4), pair[1], GtoData.decimal(d, 1))
	if state == "landed" or (state == "flight" and flight_t >= FLIGHT_TIME):
		var lx := land_x * PPM - cam
		draw_circle(Vector2(lx, FOOT_Y - 10), 16, Color(0.55, 0.42, 0.2, 0.6))
	var foot := Vector2(BOY_SCREEN_X, FOOT_Y)
	var tex: Texture2D = GtoArt.BOY.ready
	var height := 300.0
	if state == "flight":
		var k := clampf(flight_t / FLIGHT_TIME, 0.0, 1.0)
		tex = GtoArt.BOY.jump
		height = 250.0
		foot.y -= 4.0 * 150.0 * k * (1.0 - k)
	elif state == "landed":
		tex = GtoArt.BOY.celebrate if GtoData.medal_for("jump", distance) > 0 else GtoArt.BOY.think
	elif state == "foul":
		tex = GtoArt.BOY.think
	draw_shadow(Vector2(BOY_SCREEN_X, FOOT_Y), 140)
	if state == "run" or (state == "foul" and v > 0.5):
		_run_cycle.draw_on(self, foot, height, stride)
	else:
		draw_sprite(tex, foot, height)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_distance_meter()
	draw_popups()
	draw_scene_frame()


func _draw_distance_meter() -> void:
	if state != "run" and state != "ready":
		return
	var y := SCENE_TOP + 92.0
	var x0 := 60.0
	var x1 := 660.0
	draw_rect(Rect2(x0, y - 6, x1 - x0, 12), Color(1, 1, 1, 0.55))
	var limits := zone_limits(window)
	var zx := lerpf(x0, x1, (BOARD - float(limits[0])) / BOARD)
	draw_rect(Rect2(zx, y - 10, x1 - zx, 20), Color(GtoUi.C_GOLD, 0.9))
	draw_rect(Rect2(x1 - 3, y - 18, 6, 36), Color.WHITE)
	var px := lerpf(x0, x1, clampf(x / BOARD, 0.0, 1.0))
	draw_circle(Vector2(px, y), 27, GtoUi.C_ORANGE)
	draw_texture_rect(GtoArt.BOY_FACE, Rect2(px - 23, y - 23, 46, 46), false)
