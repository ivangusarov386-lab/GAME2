extends GtoEvent
const RunCycle = preload("res://scripts/gto/run_cycle.gd")
const LEG_METRES := 10.0
const TURN_WINDOW := 0.65
const MAX_SPEED := 7.0
const ACCELERATION := 4.0
var state := "ready"
var timer := 1.0
var leg := 0
var progress := 0.0
var v := 0.0
var stride := 0.0
var elapsed := 0.0
var finish_time := 0.0
var turn_armed := false
var armed_gap := 0.0
var missed_turns := 0
var early_turns := 0
var _cooldown := 0.0
var _pad: GtoPad
var _run_cycle := RunCycle.new()

func _init() -> void:
	super._init()
	event_id = "shuttle"

func _build() -> void:
	_pad = make_pad(I18n.t("shuttle.turn"),Rect2(60,PAD_TOP,600,PAD_H),GtoUi.C_ORANGE,"Пробел / ↑")
	_pad.activated.connect(on_action)
	_reset()

func _reset() -> void:
	state = "ready"
	timer = 1.0
	leg = 0
	progress = 0.0
	v = 0.0
	stride = 0.0
	elapsed = 0.0
	finish_time = 0.0
	turn_armed = false
	armed_gap = 0.0
	missed_turns = 0
	early_turns = 0
	_cooldown = 0.0
	_pad.enabled = false
	_pad.set_caption(I18n.t("shuttle.turn"))
	say(I18n.t("shuttle.hint"))

func on_action() -> void:
	if state != "run" or leg >= 2 or turn_armed or _cooldown > 0.0: return
	var gap := LEG_METRES - progress
	if gap > TURN_WINDOW:
		early_turns += 1
		v *= 0.7
		_cooldown = 0.4
		say(I18n.t("shuttle.early"))
		AudioDirector.play_cue("gto.miss")
		return
	turn_armed = true
	armed_gap = absf(gap)
	if progress >= LEG_METRES:
		_begin_turn(true)
	else:
		say(I18n.t("shuttle.armed"))

func _begin_turn(correct: bool) -> void:
	state = "turn"
	progress = LEG_METRES
	v = 0.0
	timer = 0.23 + armed_gap * 0.25 if correct else 0.9
	if not correct:
		missed_turns += 1
		say(I18n.t("shuttle.missed"))
		AudioDirector.play_cue("gto.miss")
	else:
		AudioDirector.play_cue("gto.step")
		say(I18n.t("shuttle.good"))

func _done() -> void:
	state = "done"
	finish_time = snappedf(elapsed,0.01)
	_pad.enabled = false
	call_out(GtoData.format_value("shuttle",finish_time),1.2,GtoUi.C_YELLOW)
	AudioDirector.play_cue("gto.whistle")
	finish({"value":finish_time,"foul":false,"advice":"advice.shuttle.good" if missed_turns == 0 and early_turns == 0 else "advice.shuttle.turn"})

func _tick(delta: float) -> void:
	_cooldown = maxf(0.0,_cooldown-delta)
	if state == "ready":
		timer -= delta
		if timer <= 0.0:
			state = "run"
			AudioDirector.play_cue("gto.whistle")
	elif state in ["run","turn"]:
		elapsed += delta
		if state == "turn":
			timer -= delta
			if timer <= 0.0:
				leg += 1
				progress = 0.0
				v = 2.5
				turn_armed = false
				state = "run"
				say(I18n.t("shuttle.finish_hint") if leg == 2 else I18n.t("shuttle.hint"))
		else:
			var old_v := v
			v = minf(MAX_SPEED,v+ACCELERATION*delta)
			var travelled := (old_v+v)*0.5*delta
			progress += travelled
			stride += travelled/1.15
			if leg == 2 and progress >= LEG_METRES:
				elapsed -= (progress-LEG_METRES)/maxf(v,0.1)
				progress = LEG_METRES
				_done()
			elif leg < 2:
				if turn_armed and progress >= LEG_METRES: _begin_turn(true)
				elif progress > LEG_METRES+TURN_WINDOW: _begin_turn(false)
	_pad.enabled = state == "run" and leg < 2 and not turn_armed
	_pad.color = GtoUi.C_GREEN if LEG_METRES-progress <= TURN_WINDOW else GtoUi.C_ORANGE
	if leg == 2: _pad.set_caption(I18n.t("shuttle.finish"))
	_info_label.text = "%d / 3   ·   %s" % [mini(leg+1,3),GtoData.decimal(elapsed,2)+" с"]

func _draw() -> void:
	draw_yard(0.0)
	draw_track(650,SCENE_BOTTOM,0,50)
	for x: float in [110.0,610.0]:
		draw_rect(Rect2(x-4,650,8,210),GtoUi.C_WHITE)
		draw_flag(Vector2(x,650),GtoUi.C_ORANGE,"10 м" if x>300 else "0")
	var target_x := 610.0 if leg%2==0 else 110.0
	if leg < 2:
		draw_rect(Rect2(target_x-28,650,56,210),Color(GtoUi.C_GREEN,0.3))
	var fraction := clampf(progress/LEG_METRES,0,1)
	var x := lerpf(110,610,fraction if leg%2==0 else 1-fraction)
	draw_shadow(Vector2(x,820),125)
	if state in ["ready","turn","done"]:
		draw_sprite(GtoArt.BOY.celebrate if state=="done" else GtoArt.BOY.ready,Vector2(x,820),270,leg%2==1)
	else:
		_run_cycle.draw_on(self,Vector2(x,820),270,stride,0.0,leg%2==1)
	draw_text_centered(I18n.t("shuttle.distance"),Vector2(360,230),28,GtoUi.C_WHITE)
	draw_text_centered("→" if leg%2==0 else "←",Vector2(360,320),72,GtoUi.C_YELLOW)
	draw_popups()
	draw_scene_frame()
