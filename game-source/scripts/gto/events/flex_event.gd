extends GtoEvent
const Art = preload("res://scripts/gto/exercise_art.gd")
const HoldPad = preload("res://scripts/gto/hold_pad.gd")
const REACH_RATE := 5.0 # Game centimetres per second.
const MAX_REACH := 20.0
const SAFE_REACH := 17.0
var state := "rest"
var reach := 0.0
var distance := 0.0
var settle_time := 0.0
var _pad

func _init() -> void:
	super._init()
	event_id = "flex"

func _build() -> void:
	_pad = HoldPad.new(I18n.t("flex.hold"), GtoUi.C_BLUE)
	_pad.subtitle = "Пробел / ↑ — удерживать"
	_pad.position = Vector2(60, PAD_TOP)
	_pad.size = Vector2(600, PAD_H)
	add_child(_pad)
	_pad.held_changed.connect(set_held)
	_pad.hold_cancelled.connect(_cancel_hold)
	_reset()

func _reset() -> void:
	state = "rest"
	reach = 0.0
	distance = 0.0
	settle_time = 0.0
	_pad.enabled = true
	_pad.cancel_hold()
	say(I18n.t("flex.hint"))

func set_held(held: bool) -> void:
	if held and state == "rest":
		state = "bending"
		reach = 0.0
	elif not held and state == "bending":
		if reach > SAFE_REACH:
			_foul()
		else:
			distance = snappedf(reach, 0.1)
			state = "settle"
			settle_time = 2.0
			_pad.enabled = false
			say(I18n.t("flex.fixed"))

func _cancel_hold() -> void:
	if state == "bending":
		state = "rest"
		reach = 0.0

func _foul() -> void:
	state = "done"
	_pad.enabled = false
	_pad.cancel_hold()
	call_out(I18n.t("flex.over"), 1.2, GtoUi.C_RED)
	AudioDirector.play_cue("gto.miss")
	finish({"value":null,"foul":true,"advice":"advice.flex.over"})

func _tick(delta: float) -> void:
	if state == "bending":
		reach = minf(MAX_REACH, reach + REACH_RATE * delta)
		if reach >= MAX_REACH: _foul()
	elif state == "settle":
		settle_time = maxf(0.0, settle_time - delta)
		if settle_time <= 0.0:
			state = "done"
			AudioDirector.play_cue("gto.perfect")
			call_out(GtoData.format_value("flex", distance), 1.1, GtoUi.C_YELLOW)
			finish({"value":distance,"foul":false,"advice":"advice.flex.good"})
	_pad.color = GtoUi.C_GREEN if reach >= 10.0 and reach <= SAFE_REACH else (GtoUi.C_RED if reach > SAFE_REACH else GtoUi.C_BLUE)
	_pad._sub.add_theme_color_override("font_color", GtoUi.C_NAVY if _pad.color == GtoUi.C_GREEN else Color.WHITE)
	_pad.set_caption(I18n.t("flex.release") if state == "bending" else I18n.t("flex.hold"))
	_info_label.text = GtoData.format_value("flex", reach) + ("   ·   " + GtoData.decimal(settle_time, 1) + " с" if state == "settle" else "")

func _draw() -> void:
	draw_yard(0.0)
	draw_rect(Rect2(0, 710, 720, 150), Color("d8b48e"))
	var index := clampi(int(reach / 5.0), 0, 3)
	Art.draw_pose(self, "flex", index, Vector2(310, 815), 590.0)
	var top := 285.0
	var gauge_height := 430.0
	draw_rect(Rect2(628, top, 36, gauge_height), Color(0,0,0,0.45))
	draw_rect(Rect2(628, top + gauge_height * 0.15, 36, gauge_height * 0.35), GtoUi.C_GREEN)
	draw_rect(Rect2(628, top, 36, gauge_height * 0.15), GtoUi.C_RED)
	var y := top + gauge_height * (1.0 - reach / MAX_REACH)
	draw_line(Vector2(612,y),Vector2(678,y),GtoUi.C_YELLOW,6)
	for value: int in [0, 6, 10, 14, 17, 20]:
		var gy := top + gauge_height * (1.0 - float(value)/MAX_REACH)
		draw_text_centered(str(value), Vector2(596,gy),20,GtoUi.C_WHITE)
	draw_popups()
	draw_scene_frame()
