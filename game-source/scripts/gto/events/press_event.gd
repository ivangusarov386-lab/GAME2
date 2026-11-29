extends GtoEvent
const Art = preload("res://scripts/gto/exercise_art.gd")
const DURATION := 20.0
const UP_SECONDS := 0.45
const DOWN_SECONDS := 0.42
var state := "ready"
var timer := 1.0
var remaining := DURATION
var progress := 0.0
var reps := 0
var energy := 100.0
var mistakes := 0
var _warning_cooldown := 0.0
var _up: GtoPad
var _down: GtoPad

func _init() -> void:
	super._init()
	event_id = "press"

func _build() -> void:
	_up = make_pad(I18n.t("press.up"), Rect2(28, PAD_TOP, 320, PAD_H), GtoUi.C_BLUE, "← / A")
	_down = make_pad(I18n.t("press.down"), Rect2(372, PAD_TOP, 320, PAD_H), GtoUi.C_ORANGE, "→ / D")
	_up.activated.connect(on_side.bind(0))
	_down.activated.connect(on_side.bind(1))
	_reset()

func _reset() -> void:
	state = "ready"
	timer = 1.0
	remaining = DURATION
	progress = 0.0
	reps = 0
	energy = 100.0
	mistakes = 0
	_warning_cooldown = 0.0
	_up.enabled = false
	_down.enabled = false
	say(I18n.t("press.hint"))

func on_action() -> void:
	if state == "rest": on_side(0)
	elif state == "top": on_side(1)

func on_side(side: int) -> void:
	if remaining <= 0.0 or state in ["ready", "done", "up", "down"]:
		return
	if side == 0 and state == "rest":
		state = "up"
	elif side == 1 and state == "top":
		state = "down"
	elif _warning_cooldown <= 0.0:
		mistakes += 1
		energy = maxf(0.0, energy - 10.0)
		_warning_cooldown = 0.5
		say(I18n.t("press.return" if state == "top" else "press.lift"))
		AudioDirector.play_cue("gto.miss")

func _done() -> void:
	if state == "done": return
	state = "done"
	_up.enabled = false
	_down.enabled = false
	call_out("%d %s" % [reps, GtoData.reps_word(reps)], 1.1)
	finish({"value": float(reps), "foul": false, "advice": "advice.press.good" if mistakes < 3 else "advice.press.rhythm"})

func _tick(delta: float) -> void:
	_warning_cooldown = maxf(0.0, _warning_cooldown - delta)
	if state == "ready":
		timer -= delta
		if timer <= 0.0: state = "rest"
	elif state != "done":
		var active_delta := minf(delta, remaining)
		remaining = maxf(0.0, remaining - delta)
		if state == "up":
			progress = minf(1.0, progress + active_delta / UP_SECONDS)
			if progress >= 1.0:
				state = "top"
				say(I18n.t("press.return"))
		elif state == "down":
			progress = maxf(0.0, progress - active_delta / DOWN_SECONDS)
			if progress <= 0.0:
				reps += 1
				energy = maxf(0.0, energy - 3.0)
				state = "rest"
				AudioDirector.play_cue("gto.step")
				say(I18n.t("press.lift"))
		else:
			energy = minf(100.0, energy + active_delta)
		if remaining <= 0.0 or energy <= 0.0: _done()
	_up.enabled = state in ["rest", "top"]
	_down.enabled = state in ["rest", "top"]
	_up.modulate.a = 1.0 if state == "rest" else 0.55
	_down.modulate.a = 1.0 if state == "top" else 0.55
	_info_label.text = I18n.t("jump.ready") if state == "ready" else "%d %s   ·   %s с" % [reps, GtoData.reps_word(reps), GtoData.decimal(remaining, 1)]

func _draw() -> void:
	draw_yard(0.0)
	draw_rect(Rect2(0, 620, 720, 240), Color("d8b48e"))
	var index := 0
	if state == "up": index = 0 if progress < 0.25 else (1 if progress < 0.82 else 2)
	elif state == "top": index = 2
	elif state == "down": index = 2 if progress > 0.8 else (3 if progress > 0.18 else 0)
	Art.draw_pose(self, "press", index, Vector2(360, 800))
	draw_text_centered(I18n.t("press.complete_rep"), Vector2(360, 235), 28, GtoUi.C_WHITE)
	draw_rect(Rect2(90, 275, 540, 18), Color(0,0,0,0.3))
	draw_rect(Rect2(90, 275, 540 * progress, 18), GtoUi.C_ORANGE)
	draw_text_centered(I18n.t("exercise.energy") + " %d%%" % energy, Vector2(360, 325), 24, GtoUi.C_YELLOW)
	draw_popups()
	draw_scene_frame()
