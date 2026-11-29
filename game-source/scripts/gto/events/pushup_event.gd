extends GtoEvent
const Art = preload("res://scripts/gto/exercise_art.gd")
const HoldPad = preload("res://scripts/gto/hold_pad.gd")
const DURATION := 20.0
const LOWER_SECONDS := 0.75
const MIN_HOLD := 0.60
const MAX_HOLD := 0.92
var state := "ready"
var timer := 1.0
var remaining := DURATION
var hold_time := 0.0
var progress := 0.0
var reps := 0
var energy := 100.0
var mistakes := 0
var _pad

func _init() -> void:
	super._init()
	event_id = "pushup"

func _build() -> void:
	_pad = HoldPad.new(I18n.t("pushup.hold"), GtoUi.C_BLUE)
	_pad.subtitle = "Пробел / ↑ — удерживать"
	_pad.position = Vector2(60, PAD_TOP)
	_pad.size = Vector2(600, PAD_H)
	add_child(_pad)
	_pad.held_changed.connect(set_held)
	_pad.hold_cancelled.connect(_cancel_hold)
	_reset()

func _reset() -> void:
	state = "ready"
	timer = 1.0
	remaining = DURATION
	hold_time = 0.0
	progress = 0.0
	reps = 0
	energy = 100.0
	mistakes = 0
	_pad.enabled = false
	_pad.cancel_hold()
	say(I18n.t("pushup.hint"))

static func valid_hold(seconds: float) -> bool:
	return seconds >= MIN_HOLD - 0.0001 and seconds <= MAX_HOLD + 0.0001

func set_held(held: bool) -> void:
	if state in ["ready", "done", "rise", "return"]: return
	if held and state == "rest":
		state = "lower"
		hold_time = 0.0
	elif not held and state == "lower":
		if valid_hold(hold_time):
			state = "rise"
			say(I18n.t("pushup.rise"))
		else:
			mistakes += 1
			energy = maxf(0.0, energy - 8.0)
			state = "return"
			say(I18n.t("pushup.deeper" if hold_time < MIN_HOLD else "pushup.late"))
			AudioDirector.play_cue("gto.miss")

func _cancel_hold() -> void:
	if state == "lower":
		state = "rest"
		progress = 0.0
		hold_time = 0.0

func _done() -> void:
	if state == "done": return
	state = "done"
	_pad.enabled = false
	_pad.cancel_hold()
	call_out("%d %s" % [reps, GtoData.reps_word(reps)], 1.1)
	finish({"value":float(reps),"foul":false,"advice":"advice.pushup.good" if mistakes < 3 else "advice.pushup.depth"})

func _tick(delta: float) -> void:
	if state == "ready":
		timer -= delta
		if timer <= 0.0: state = "rest"
	elif state != "done":
		var active_delta := minf(delta, remaining)
		remaining = maxf(0.0, remaining - delta)
		if state == "lower":
			hold_time += active_delta
			progress = minf(1.0, hold_time / LOWER_SECONDS)
			if hold_time > MAX_HOLD: energy = maxf(0.0, energy - active_delta * 12.0)
		elif state in ["rise", "return"]:
			progress = maxf(0.0, progress - active_delta / 0.45)
			if progress <= 0.0:
				if state == "rise":
					reps += 1
					energy = maxf(0.0, energy - 4.0)
					AudioDirector.play_cue("gto.step")
				state = "rest"
				say(I18n.t("pushup.hint"))
		else: energy = minf(100.0, energy + active_delta)
		if remaining <= 0.0 or energy <= 0.0: _done()
	_pad.enabled = state in ["rest", "lower"]
	_pad.color = GtoUi.C_GREEN if state == "lower" and valid_hold(hold_time) else GtoUi.C_BLUE
	_pad._sub.add_theme_color_override("font_color", GtoUi.C_NAVY if state == "lower" and valid_hold(hold_time) else Color.WHITE)
	_pad.set_caption(I18n.t("pushup.release") if state == "lower" and valid_hold(hold_time) else I18n.t("pushup.hold"))
	_info_label.text = I18n.t("jump.ready") if state == "ready" else "%d %s   ·   %s с" % [reps, GtoData.reps_word(reps), GtoData.decimal(remaining, 1)]

func _draw() -> void:
	draw_yard(0.0)
	draw_rect(Rect2(0, 620, 720, 240), Color("d8b48e"))
	var index := 0 if progress < 0.2 else (1 if progress < 0.75 else 2)
	if state in ["rise", "return"] and progress > 0.2 and progress < 0.75: index = 3
	Art.draw_pose(self, "pushup", index, Vector2(360, 800))
	var width := 540.0
	draw_rect(Rect2(90, 275, width, 22), Color(0,0,0,0.3))
	draw_rect(Rect2(90 + width * MIN_HOLD / 1.2, 275, width * (MAX_HOLD-MIN_HOLD) / 1.2, 22), GtoUi.C_GREEN)
	draw_circle(Vector2(90 + width * clampf(hold_time/1.2,0,1),286), 15, GtoUi.C_WHITE)
	draw_text_centered(I18n.t("pushup.green"), Vector2(360, 235), 27, GtoUi.C_WHITE)
	draw_text_centered(I18n.t("exercise.energy") + " %d%%" % energy, Vector2(360, 335), 24, GtoUi.C_YELLOW)
	draw_popups()
	draw_scene_frame()
