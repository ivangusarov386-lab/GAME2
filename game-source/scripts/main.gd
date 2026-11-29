extends Control
const ExerciseArt = preload("res://scripts/gto/exercise_art.gd")
const EVENT_SCRIPTS := {
	"sprint": preload("res://scripts/gto/events/sprint_event.gd"),
	"jump": preload("res://scripts/gto/events/long_jump_event.gd"),
	"pullup": preload("res://scripts/gto/events/pullup_event.gd"),
	"throw": preload("res://scripts/gto/events/throw_event.gd"),
	"press": preload("res://scripts/gto/events/press_event.gd"),
	"pushup": preload("res://scripts/gto/events/pushup_event.gd"),
	"shuttle": preload("res://scripts/gto/events/shuttle_event.gd"),
	"flex": preload("res://scripts/gto/events/flex_event.gd"),
}
const INTRO_LINES: Array = [
	["boy", "intro.1", "think"],
	["tiger", "intro.2", "cheer"],
	["tiger", "intro.3", "explain"],
	["tiger", "intro.4", "advice"],
	["boy", "intro.5", "ready"],
]
const W := 720.0
const H := 1280.0
var _tournament: GtoTournament
var _practice_mode := false
var _practice_event_id := ""
var _practice_best: Dictionary = {}
var _practice_attempts: Dictionary = {}
var _state := "title"
var _screen_root: Control
var _overlay_root: Control
var _pause_root: Control
var _event: GtoEvent
var _event_id := ""
var _hint_label: Label
var _intro_index := 0
var _intro_boy: TextureRect
var _intro_tiger: TextureRect
var _intro_name: Label
var _intro_text: Label
var _title_screen: Control
var _quit_confirm := false
func _init() -> void:
	theme = GtoUi.theme()
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_register_input()
	GtoSfx.register_all()
	var backdrop := ColorRect.new()
	backdrop.color = GtoUi.C_NAVY
	add_child(GtoUi.full(backdrop))
	_screen_root = _layer("Screens", Node.PROCESS_MODE_PAUSABLE)
	_overlay_root = _layer("Overlays", Node.PROCESS_MODE_PAUSABLE)
	_pause_root = _layer("Pause", Node.PROCESS_MODE_ALWAYS)
	show_title()
func _layer(layer_name: String, mode: Node.ProcessMode) -> Control:
	var c := Control.new()
	c.name = layer_name
	c.process_mode = mode
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(GtoUi.full(c))
	return c
func _register_input() -> void:
	_add_keys("gto_left", [KEY_LEFT, KEY_A])
	_add_keys("gto_right", [KEY_RIGHT, KEY_D])
	_add_keys("gto_action", [KEY_SPACE, KEY_UP, KEY_W])
	_add_keys("pause", [KEY_ESCAPE, KEY_P])
func _add_keys(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for key: int in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		if not InputMap.action_has_event(action, ev):
			InputMap.action_add_event(action, ev)
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.echo:
		return
	if event.is_action_pressed("pause"):
		AudioDirector.unlock_audio()
		if get_tree().paused:
			_resume()
		elif _state in["event", "hub", "explain", "summary"]:
			_toggle_pause()
		get_viewport().set_input_as_handled()
	elif _state == "intro" and event.is_action_pressed("gto_action"):
		_intro_next()
		get_viewport().set_input_as_handled()
func _clear() -> void:
	for layer: Control in[_screen_root, _overlay_root]:
		for child: Node in layer.get_children():
			child.queue_free()
			layer.remove_child(child)
	_event = null
	_title_screen = null
func _new_screen() -> Control:
	_clear()
	var s := Control.new()
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen_root.add_child(GtoUi.full(s))
	_fade_in(s)
	return s
func _fade_in(c: CanvasItem) -> void:
	if GtoUi.reduced_motion():
		return
	c.modulate.a = 0.0
	create_tween().tween_property(c, "modulate:a", 1.0, 0.22)
func _pop_in(c: Control) -> void:
	if GtoUi.reduced_motion():
		return
	c.pivot_offset = c.size * 0.5
	c.scale = Vector2(0.85, 0.85)
	c.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(c, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "modulate:a", 1.0, 0.18)
func _place(parent: Control, c: Control, pos: Vector2, size_v: Vector2) -> Control:
	parent.add_child(c)
	c.position = pos
	c.size = size_v
	return c
func _yard_bg(parent: Control, dim: float = 0.5) -> void:
	var bg := GtoUi.tex(GtoArt.BG_YARD, Vector2(W, H), TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	_place(parent, bg, Vector2.ZERO, Vector2(W, H))
	var shade := ColorRect.new()
	shade.color = Color(GtoUi.C_NAVY, dim)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(parent, shade, Vector2.ZERO, Vector2(W, H))
func _gradient(parent: Control, rect: Rect2, top: Color, bottom: Color) -> void:
	var g := Gradient.new()
	g.set_color(0, top)
	g.set_color(1, bottom)
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 64
	var t := GtoUi.tex(gt, rect.size, TextureRect.STRETCH_SCALE)
	_place(parent, t, rect.position, rect.size)
func _event_name(id: String) -> String:
	return I18n.t(str(GtoData.event_def(id).name_key))
func _participant_name(id: String) -> String:
	return I18n.t("hub.you") if id == "player" else I18n.t("rival." + id)
func _face(id: String, size_px: float) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(size_px, size_px)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ring := Panel.new()
	ring.add_theme_stylebox_override("panel", GtoUi.box(GtoUi.C_ORANGE if id == "player" else GtoUi.C_SKY, int(size_px * 0.5)))
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(GtoUi.full(ring))
	var t := GtoUi.tex(GtoArt.FACES.get(id, GtoArt.BOY_FACE), Vector2(size_px - 8, size_px - 8))
	t.position = Vector2(4, 2)
	holder.add_child(t)
	return holder
func _medal_icon(medal: int, size_v: Vector2) -> Control:
	if medal <= 0:
		var empty := Panel.new()
		empty.custom_minimum_size = Vector2(size_v.x, size_v.x)
		empty.add_theme_stylebox_override("panel", GtoUi.box(Color(0, 0, 0, 0), int(size_v.x * 0.5), 4, Color("cbd5e1")))
		empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var wrapper := CenterContainer.new()
		wrapper.custom_minimum_size = size_v
		wrapper.add_child(empty)
		wrapper.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return wrapper
	return GtoUi.tex(GtoArt.MEDALS[medal], size_v)
func show_title() -> void:
	_close_pause()
	if _practice_mode:
		TuningStore.end_run()
		_practice_best.clear()
		_practice_attempts.clear()
	_practice_mode = false
	_practice_event_id = ""
	_state = "title"
	var s := _new_screen()
	_title_screen = s
	_place(s, GtoUi.tex(GtoArt.TITLE_ART, Vector2(W, H), TextureRect.STRETCH_KEEP_ASPECT_COVERED), Vector2.ZERO, Vector2(W, H))
	_gradient(s, Rect2(0, 0, W, 330), Color(GtoUi.C_NAVY, 0.55), Color(GtoUi.C_NAVY, 0.0))
	_gradient(s, Rect2(0, 860, W, 420), Color(GtoUi.C_NAVY, 0.0), Color(GtoUi.C_NAVY, 0.92))
	var title := GtoUi.outlined(GtoUi.label(I18n.t("game.title"), 104, GtoUi.C_WHITE, 900), GtoUi.C_BLUE.darkened(0.35), 22)
	_place(s, title, Vector2(0, 54), Vector2(W, 140))
	var pill := PanelContainer.new()
	var sb := GtoUi.box(GtoUi.C_ORANGE, 30, 0, Color.WHITE, 6)
	sb.content_margin_left = 30
	sb.content_margin_right = 30
	sb.content_margin_top = 6
	sb.content_margin_bottom = 8
	pill.add_theme_stylebox_override("panel", sb)
	pill.add_child(GtoUi.label(I18n.t("game.subtitle"), 34, GtoUi.C_WHITE, 900))
	var pill_wrap := CenterContainer.new()
	pill_wrap.add_child(pill)
	_place(s, pill_wrap, Vector2(0, 196), Vector2(W, 64))
	var box := GtoUi.vbox(14)
	_place(s, box, Vector2(80, 880), Vector2(560, 380))
	var start := GtoUi.button(I18n.t("title.start"), "primary", 38, 96)
	start.name = "StartButton"
	start.pressed.connect(_on_start_pressed)
	box.add_child(start)
	var practice := GtoUi.button(I18n.t("practice.title"), "blue", 34, 88)
	practice.name = "PracticeButton"
	practice.pressed.connect(_on_practice_pressed)
	box.add_child(practice)
	var howto := GtoUi.button(I18n.t("title.howto"), "ghost", 30, 76)
	howto.pressed.connect(_show_howto)
	box.add_child(howto)
	var info := GtoUi.label("", 20, Color(1, 1, 1, 0.92), 700)
	if SaveStore.get_best_place() > 0:
		var counts := SaveStore.medal_counts()
		info.text = I18n.t("title.best", { "place": SaveStore.get_best_place(), "points": SaveStore.get_best_points() }) + "\n" + I18n.t("title.medals", counts)
	else:
		info.text = I18n.t("title.best_none")
	GtoUi.wrap(info)
	info.custom_minimum_size = Vector2(560, 0)
	box.add_child(info)
func _on_start_pressed() -> void:
	AudioDirector.unlock_audio()
	if SaveStore.is_tutorial_completed():
		_start_tournament()
	else:
		show_intro()
func _on_practice_pressed() -> void:
	AudioDirector.unlock_audio()
	_tournament = null
	_practice_mode = true
	_practice_best.clear()
	_practice_attempts.clear()
	TuningStore.begin_run(true)
	show_practice_menu()
func show_practice_menu() -> void:
	_close_pause()
	_practice_event_id = ""
	_state = "practice"
	var s := _new_screen()
	_yard_bg(s, 0.7)
	var title := GtoUi.outlined(GtoUi.label(I18n.t("practice.title"), 58, GtoUi.C_WHITE, 900), GtoUi.C_NAVY, 12)
	_place(s, title, Vector2(0, 28), Vector2(W, 80))
	var intro := GtoUi.wrap(GtoUi.label(I18n.t("practice.choose_hint"), 26, GtoUi.C_WHITE, 700))
	intro.custom_minimum_size = Vector2(620, 74)
	_place(s, intro, Vector2(50, 112), Vector2(620, 74))
	var list := GtoUi.vbox(10)
	_place(s, list, Vector2(40, 206), Vector2(640, 838))
	for id: String in GtoData.EVENT_ORDER:
		var best: Variant = _practice_best.get(id)
		var sub := I18n.t("practice.best_short", { "value": GtoData.format_value(id, best) }) if best != null else I18n.t("practice.goal", { "value": GtoData.norm_text(id, "gold") })
		var button := GtoUi.button(_event_name(id) + "\n" + sub, "ghost", 28, 96)
		button.name = "PracticeEvent_" + id
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.icon = _pose_for_event(id)
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", 72)
		button.add_theme_constant_override("h_separation", 18)
		button.pressed.connect(_begin_practice.bind(id))
		list.add_child(button)
	var note := GtoUi.label(I18n.t("practice.no_score"), 22, GtoUi.C_YELLOW, 800)
	_place(s, note, Vector2(40, 1070), Vector2(640, 44))
	var menu := GtoUi.button(I18n.t("common.menu"), "blue", 32, 100)
	menu.name = "PracticeMenuButton"
	menu.pressed.connect(show_title)
	_place(s, menu, Vector2(60, 1140), Vector2(600, 100))
func _begin_practice(id: String) -> void:
	if not _practice_mode or not EVENT_SCRIPTS.has(id):
		return
	_practice_event_id = id
	show_explain(id)
func _show_howto() -> void:
	var o := _overlay("howto")
	var card := GtoUi.panel(Color(1,1,1,0.98),36,24)
	_place(o,card,Vector2(36,90),Vector2(648,0))
	var v := GtoUi.vbox(18)
	card.add_child(v)
	v.add_child(GtoUi.label(I18n.t("howto.title"),46,GtoUi.C_NAVY,900))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(592,740)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var list := GtoUi.vbox(18)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for id: String in GtoData.EVENT_ORDER:
		var row := GtoUi.hbox(12)
		row.add_child(GtoUi.tex(_pose_for_event(id),Vector2(82,102)))
		var text := GtoUi.wrap(GtoUi.label(I18n.t("howto."+id),24,GtoUi.C_INK,700,HORIZONTAL_ALIGNMENT_LEFT))
		text.custom_minimum_size = Vector2(460,0)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		list.add_child(row)
	_ignore_pointer_input(list)
	var general := GtoUi.wrap(GtoUi.label(I18n.t("howto.general"),22,GtoUi.C_MUTED,700))
	general.custom_minimum_size = Vector2(580,0)
	v.add_child(general)
	var ok := GtoUi.button(I18n.t("common.ok"),"blue",32,88)
	ok.pressed.connect(_close_overlay)
	v.add_child(ok)
	_pop_in.call_deferred(card)

func _ignore_pointer_input(node: Node) -> void:
	# Read-only row content must not intercept a drag from its ScrollContainer.
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child: Node in node.get_children():
		_ignore_pointer_input(child)

func _pose_for_event(id: String) -> Texture2D:
	if id in ["press","pushup","flex"]:
		return ExerciseArt.frame(id,2 if id=="press" else 0)
	return GtoArt.BOY[str(GtoData.event_def(id).pose)]

func _overlay(overlay_name: String) -> Control:
	_close_overlay()
	var o := Control.new()
	o.name = overlay_name
	o.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay_root.add_child(GtoUi.full(o))
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.05, 0.15, 0.62)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	o.add_child(GtoUi.full(dim))
	_fade_in(dim)
	return o
func _close_overlay() -> void:
	for child: Node in _overlay_root.get_children():
		child.queue_free()
		_overlay_root.remove_child(child)
func show_intro() -> void:
	_state = "intro"
	_intro_index = 0
	var s := _new_screen()
	s.mouse_filter = Control.MOUSE_FILTER_STOP
	s.gui_input.connect(_on_intro_input)
	_yard_bg(s, 0.25)
	_gradient(s, Rect2(0, 700, W, 580), Color(GtoUi.C_NAVY, 0.0), Color(GtoUi.C_NAVY, 0.85))
	_intro_boy = GtoUi.tex(GtoArt.BOY.think, Vector2(330, 560), TextureRect.STRETCH_KEEP_ASPECT)
	_place(s, _intro_boy, Vector2(10, 330), Vector2(330, 560))
	_intro_tiger = GtoUi.tex(GtoArt.TIGER.explain, Vector2(400, 640), TextureRect.STRETCH_KEEP_ASPECT)
	_place(s, _intro_tiger, Vector2(310, 250), Vector2(400, 640))
	var card := GtoUi.panel(Color(1, 1, 1, 0.97), 36, 28)
	_place(s, card, Vector2(28, 880), Vector2(664, 360))
	var v := GtoUi.vbox(14)
	card.add_child(v)
	_intro_name = GtoUi.label("", 26, GtoUi.C_ORANGE, 900, HORIZONTAL_ALIGNMENT_LEFT)
	v.add_child(_intro_name)
	_intro_text = GtoUi.wrap(GtoUi.label("", 30, GtoUi.C_INK, 700, HORIZONTAL_ALIGNMENT_LEFT))
	_intro_text.custom_minimum_size = Vector2(600, 170)
	_intro_text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	v.add_child(_intro_text)
	var next := GtoUi.button(I18n.t("common.next"), "primary", 32, 84)
	next.name = "NextButton"
	next.pressed.connect(_intro_next)
	v.add_child(next)
	var skip := GtoUi.button(I18n.t("common.skip"), "ghost", 24, 64)
	skip.pressed.connect(_finish_intro)
	_place(s, skip, Vector2(480, 30), Vector2(210, 64))
	_intro_show()
func _on_intro_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		AudioDirector.unlock_audio()
		_intro_next()
func _intro_show() -> void:
	var line: Array = INTRO_LINES[_intro_index]
	var boy_speaks: bool = line[0] == "boy"
	if boy_speaks:
		_intro_boy.texture = GtoArt.BOY[line[2]]
	else:
		_intro_tiger.texture = GtoArt.TIGER[line[2]]
	_intro_name.text = I18n.t("speaker.boy" if boy_speaks else "speaker.tiger")
	_intro_name.add_theme_color_override("font_color", GtoUi.C_BLUE if boy_speaks else GtoUi.C_ORANGE)
	_intro_text.text = I18n.t(line[1])
	var lit := Color.WHITE
	var dim := Color(0.62, 0.66, 0.78, 1.0)
	_intro_boy.modulate = lit if boy_speaks else dim
	_intro_tiger.modulate = dim if boy_speaks else lit
	var target: TextureRect = _intro_boy if boy_speaks else _intro_tiger
	if not GtoUi.reduced_motion():
		target.pivot_offset = Vector2(target.size.x * 0.5, target.size.y)
		target.scale = Vector2(0.96, 0.96)
		create_tween().tween_property(target, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_intro_text.visible_ratio = 0.0
		create_tween().tween_property(_intro_text, "visible_ratio", 1.0, 0.5)
func _intro_next() -> void:
	if _state != "intro":
		return
	if _intro_text.visible_ratio < 1.0:
		_intro_text.visible_ratio = 1.0
		return
	AudioDirector.play_cue("ui.confirm")
	_intro_index += 1
	if _intro_index >= INTRO_LINES.size():
		_finish_intro()
	else:
		_intro_show()
func _finish_intro() -> void:
	SaveStore.set_tutorial_completed(true)
	_start_tournament()
func _start_tournament(seed_value: int = -1) -> void:
	_practice_mode = false
	_practice_event_id = ""
	TuningStore.begin_run()
	_tournament = GtoTournament.new(seed_value, float(TuningStore.get_active_value("gameplay.rivals.skill", 1.0)))
	show_hub()
func show_hub() -> void:
	_close_pause()
	_state = "hub"
	var s := _new_screen()
	_yard_bg(s, 0.62)
	var head := GtoUi.outlined(GtoUi.label(I18n.t("game.title"), 54, GtoUi.C_WHITE, 900), GtoUi.C_NAVY, 12)
	_place(s, head, Vector2(0, 26), Vector2(W, 70))
	var progress_text := I18n.t("hub.progress", { "n": mini(_tournament.event_index + 1, GtoData.EVENT_ORDER.size()), "total": GtoData.EVENT_ORDER.size() }) if not _tournament.is_finished() else I18n.t("final.title")
	var prog := GtoUi.label(progress_text, 28, GtoUi.C_YELLOW, 900)
	_place(s, prog, Vector2(0, 96), Vector2(W, 40))
	var menu := GtoUi.button(I18n.t("hud.pause"), "ghost", 28, 64)
	menu.focus_mode = Control.FOCUS_NONE
	menu.pressed.connect(_toggle_pause)
	_place(s, menu, Vector2(24, 30), Vector2(72, 64))
	var ev_card := GtoUi.panel(Color(1, 1, 1, 0.96), 32, 18)
	_place(s, ev_card, Vector2(28, 150), Vector2(664, 0))
	var ev_scroll := ScrollContainer.new()
	ev_scroll.custom_minimum_size = Vector2(628,442)
	ev_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ev_card.add_child(ev_scroll)
	var ev_box := GtoUi.vbox(8)
	ev_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ev_scroll.add_child(ev_box)
	for i: int in GtoData.EVENT_ORDER.size():
		ev_box.add_child(_hub_event_row(i))
	_ignore_pointer_input(ev_box)
	if not _tournament.is_finished():
		ev_scroll.call_deferred("ensure_control_visible", ev_box.get_child(_tournament.event_index))
	var st_card := GtoUi.panel(Color(1, 1, 1, 0.96), 32, 18)
	_place(s, st_card, Vector2(28, 640), Vector2(664, 0))
	var st_box := GtoUi.vbox(6)
	st_card.add_child(st_box)
	st_box.add_child(GtoUi.label(I18n.t("hub.title"), 30, GtoUi.C_NAVY, 900))
	for row: Dictionary in _tournament.standings():
		st_box.add_child(_standing_row(row))
	var go_text := I18n.t("hub.finish") if _tournament.is_finished() else I18n.t("hub.start_event", { "event": _event_name(_tournament.current_event()) })
	var go := GtoUi.button(go_text, "primary", 36, 108)
	go.name = "GoButton"
	go.pressed.connect(_on_hub_go)
	_place(s, go, Vector2(60, 1130), Vector2(600, 108))
func _hub_event_row(index: int) -> Control:
	var id: String = GtoData.EVENT_ORDER[index]
	var row := PanelContainer.new()
	var current := index == _tournament.event_index
	var sb := GtoUi.box(Color("fff7ed") if current else Color("f1f5f9"), 22, 3 if current else 0, GtoUi.C_ORANGE)
	sb.content_margin_left = 12
	sb.content_margin_right = 16
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	row.add_theme_stylebox_override("panel", sb)
	var h := GtoUi.hbox(14)
	row.add_child(h)
	h.add_child(GtoUi.tex(_pose_for_event(id), Vector2(78, 96)))
	var name_box := GtoUi.vbox(0)
	name_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_box.alignment = BoxContainer.ALIGNMENT_CENTER
	name_box.add_child(GtoUi.label(_event_name(id), 30, GtoUi.C_INK, 900, HORIZONTAL_ALIGNMENT_LEFT))
	var sub := ""
	if index < _tournament.event_index:
		sub = GtoData.format_value(id, _tournament.best_value(id))
	else:
		sub = "★ " + GtoData.norm_text(id, "gold")
	name_box.add_child(GtoUi.label(sub, 22, GtoUi.C_MUTED, 800, HORIZONTAL_ALIGNMENT_LEFT))
	h.add_child(name_box)
	if index < _tournament.event_index:
		h.add_child(_medal_icon(_tournament.player_medal(id), Vector2(56, 90)))
	elif current:
		var chip := PanelContainer.new()
		var csb := GtoUi.box(GtoUi.C_ORANGE, 18)
		csb.content_margin_left = 14
		csb.content_margin_right = 14
		csb.content_margin_top = 4
		csb.content_margin_bottom = 6
		chip.add_theme_stylebox_override("panel", csb)
		chip.add_child(GtoUi.label(I18n.t("hub.next_badge"), 22, GtoUi.C_WHITE, 900))
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(chip)
	else:
		var l := GtoUi.label(I18n.t("hub.locked"), 22, Color("94a3b8"), 800)
		h.add_child(l)
	return row
func _standing_row(row: Dictionary) -> Control:
	var is_player: bool = row.id == "player"
	var p := PanelContainer.new()
	var sb := GtoUi.box(Color("ffedd5") if is_player else Color(0, 0, 0, 0), 20)
	sb.content_margin_left = 10
	sb.content_margin_right = 18
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", sb)
	var h := GtoUi.hbox(14)
	p.add_child(h)
	var place := GtoUi.label(str(row.place), 32, GtoUi.C_NAVY, 900)
	place.custom_minimum_size = Vector2(36, 0)
	h.add_child(place)
	h.add_child(_face(row.id, 64))
	var n := GtoUi.label(_participant_name(row.id), 30, GtoUi.C_INK, 900 if is_player else 800, HORIZONTAL_ALIGNMENT_LEFT)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(n)
	h.add_child(GtoUi.label(str(row.points), 34, GtoUi.C_BLUE, 900, HORIZONTAL_ALIGNMENT_RIGHT))
	return p
func _on_hub_go() -> void:
	if _tournament.is_finished():
		show_final()
	else:
		show_explain(_tournament.current_event())
func show_explain(id: String) -> void:
	_state = "explain"
	_event_id = id
	var s := _new_screen()
	_yard_bg(s, 0.35)
	_gradient(s, Rect2(0, 640, W, 640), Color(GtoUi.C_NAVY, 0.0), Color(GtoUi.C_NAVY, 0.8))
	var card := GtoUi.panel(Color(1, 1, 1, 0.97), 36, 28)
	_place(s, card, Vector2(28, 40), Vector2(664, 0))
	var v := GtoUi.vbox(14)
	card.add_child(v)
	v.add_child(GtoUi.label(_event_name(id), 50, GtoUi.C_NAVY, 900))
	var speaker := GtoUi.label(I18n.t("speaker.tiger"), 24, GtoUi.C_ORANGE, 900, HORIZONTAL_ALIGNMENT_LEFT)
	v.add_child(speaker)
	var text := GtoUi.wrap(GtoUi.label(I18n.t("explain." + id), 28, GtoUi.C_INK, 700, HORIZONTAL_ALIGNMENT_LEFT))
	text.custom_minimum_size = Vector2(600, 0)
	v.add_child(text)
	var norms := GtoUi.hbox(10)
	norms.alignment = BoxContainer.ALIGNMENT_CENTER
	for pair: Array in[[3, "gold"], [2, "silver"], [1, "bronze"]]:
		var cell := GtoUi.vbox(2)
		cell.add_child(GtoUi.tex(GtoArt.MEDALS[pair[0]], Vector2(150, 96)))
		cell.add_child(GtoUi.label(GtoData.norm_text(id, pair[1]), 26, GtoUi.medal_color(pair[0]).darkened(0.25), 900))
		cell.custom_minimum_size = Vector2(190, 0)
		norms.add_child(cell)
	v.add_child(norms)
	_place(s, GtoUi.tex(_pose_for_event(id), Vector2(300, 400), TextureRect.STRETCH_KEEP_ASPECT), Vector2(20, 700), Vector2(300, 400))
	_place(s, GtoUi.tex(GtoArt.TIGER.explain, Vector2(360, 520), TextureRect.STRETCH_KEEP_ASPECT), Vector2(340, 590), Vector2(360, 520))
	var go := GtoUi.button(I18n.t("practice.start" if _practice_mode else "explain.go"), "primary", 36, 108)
	go.name = "GoButton"
	go.pressed.connect(start_attempt)
	if _practice_mode:
		var back := GtoUi.button(I18n.t("common.back"), "ghost", 28, 108)
		back.name = "PracticeBackButton"
		back.pressed.connect(show_practice_menu)
		_place(s, back, Vector2(40, 1130), Vector2(200, 108))
		_place(s, go, Vector2(260, 1130), Vector2(420, 108))
	else:
		_place(s, go, Vector2(60, 1130), Vector2(600, 108))
func start_attempt() -> void:
	_close_pause()
	_state = "event"
	var id := _practice_event_id if _practice_mode else _tournament.current_event()
	_event_id = id
	var attempt_no := int(_practice_attempts.get(id, 0)) + 1 if _practice_mode else _tournament.attempts_used(id) + 1
	if _practice_mode:
		_practice_attempts[id] = attempt_no
	var s := _new_screen()
	_event = EVENT_SCRIPTS[id].new()
	_event.configure(attempt_no, {} if _practice_mode else _tournament.rival_values(id))
	_event.hint_changed.connect(_on_hint)
	_event.attempt_finished.connect(_on_attempt_finished)
	s.add_child(_event)
	var hud := ColorRect.new()
	hud.color = Color(GtoUi.C_NAVY, float(TuningStore.get_value("ui.hud.opacity", 0.94)))
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(s, hud, Vector2.ZERO, Vector2(W, 110))
	var name_l := GtoUi.label(_event_name(id), 36, GtoUi.C_WHITE, 900, HORIZONTAL_ALIGNMENT_LEFT)
	_place(s, name_l, Vector2(26, 8), Vector2(560, 54))
	var attempt_text := I18n.t("practice.attempt", { "n": attempt_no }) if _practice_mode else I18n.t("hud.attempt", { "n": attempt_no, "total": GtoData.ATTEMPTS })
	var att := GtoUi.label(attempt_text, 24, GtoUi.C_YELLOW, 800, HORIZONTAL_ALIGNMENT_LEFT)
	_place(s, att, Vector2(26, 60), Vector2(560, 36))
	var pause := GtoUi.button(I18n.t("hud.pause"), "ghost", 30, 76)
	pause.name = "PauseButton"
	pause.focus_mode = Control.FOCUS_NONE
	pause.pressed.connect(_toggle_pause)
	_place(s, pause, Vector2(620, 17), Vector2(80, 76))
	var strip := GtoUi.panel(Color(1, 1, 1, 0.97), 26, 10)
	_place(s, strip, Vector2(16, 870), Vector2(688, 104))
	var h := GtoUi.hbox(12)
	strip.add_child(h)
	h.add_child(GtoUi.tex(GtoArt.TIGER_FACE, Vector2(84, 84)))
	_hint_label = GtoUi.wrap(GtoUi.label("", 24, GtoUi.C_INK, 800, HORIZONTAL_ALIGNMENT_LEFT))
	_hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint_label.custom_minimum_size = Vector2(560, 84)
	h.add_child(_hint_label)
	var pad_bg := ColorRect.new()
	pad_bg.color = Color(GtoUi.C_NAVY, 1.0)
	pad_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(s, pad_bg, Vector2(0, 860), Vector2(W, 420))
	s.move_child(pad_bg, 0)
	_on_hint(_initial_hint(id))
func _initial_hint(id: String) -> String:
	return I18n.t("throw.hint_angle" if id == "throw" else id + ".hint")
func _on_hint(text: String) -> void:
	if _hint_label != null and is_instance_valid(_hint_label):
		_hint_label.text = text
func _on_attempt_finished(result: Dictionary) -> void:
	if _event == null or _state != "event":
		return
	if _practice_mode:
		var value: Variant = null if bool(result.get("foul", false)) else result.get("value")
		if GtoData.is_better(_event_id, value, _practice_best.get(_event_id)):
			_practice_best[_event_id] = value
	else:
		_tournament.add_attempt(_event_id, result)
	_event.process_mode = Node.PROCESS_MODE_DISABLED
	_show_attempt_result(result)
func _show_attempt_result(result: Dictionary) -> void:
	_state = "result"
	var id := _event_id
	var foul := bool(result.get("foul", false))
	var value: Variant = null if foul else result.get("value", null)
	var medal := GtoData.medal_for(id, value)
	var attempt_no := int(result.get("attempt", 1))
	var o := _overlay("result")
	var card := GtoUi.panel(Color(1, 1, 1, 0.98), 40, 30)
	_place(o, card, Vector2(36, 120), Vector2(648, 0))
	var v := GtoUi.vbox(12)
	card.add_child(v)
	var heading := I18n.t("practice.title") if _practice_mode else I18n.t("result.attempt_title", { "n": attempt_no })
	v.add_child(GtoUi.label(heading + " · " + _event_name(id), 26, GtoUi.C_MUTED, 800))
	var value_l := GtoUi.label(I18n.t("result.foul") if foul else GtoData.format_value(id, value), 80 if not foul else 56, GtoUi.C_RED if foul else GtoUi.C_NAVY, 900)
	value_l.name = "ResultValue"
	v.add_child(value_l)
	var medal_row := GtoUi.hbox(16)
	medal_row.alignment = BoxContainer.ALIGNMENT_CENTER
	if medal > 0:
		medal_row.add_child(GtoUi.tex(GtoArt.MEDALS[medal], Vector2(120, 190)))
	var mlabel := GtoUi.label(I18n.t("medal." + GtoData.medal_key(medal)), 38, GtoUi.medal_color(medal).darkened(0.2) if medal > 0 else GtoUi.C_MUTED, 900)
	medal_row.add_child(mlabel)
	v.add_child(medal_row)
	var fb := PanelContainer.new()
	var fsb := GtoUi.box(Color("eff6ff"), 26)
	fsb.content_margin_left = 14
	fsb.content_margin_right = 16
	fsb.content_margin_top = 14
	fsb.content_margin_bottom = 14
	fb.add_theme_stylebox_override("panel", fsb)
	var fh := GtoUi.hbox(14)
	fb.add_child(fh)
	var tiger := GtoUi.tex(GtoArt.TIGER_FACE, Vector2(110, 110))
	tiger.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	fh.add_child(tiger)
	var fv := GtoUi.vbox(8)
	fv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fh.add_child(fv)
	var react := GtoUi.wrap(GtoUi.label(I18n.t("react." + GtoData.medal_key(medal)), 26, GtoUi.C_INK, 800, HORIZONTAL_ALIGNMENT_LEFT))
	react.custom_minimum_size = Vector2(440, 0)
	fv.add_child(react)
	var advice := GtoUi.wrap(GtoUi.label(I18n.t(str(result.get("advice", ""))), 24, GtoUi.C_BLUE, 800, HORIZONTAL_ALIGNMENT_LEFT))
	advice.custom_minimum_size = Vector2(440, 0)
	fv.add_child(advice)
	v.add_child(fb)
	var best: Variant = _practice_best.get(id) if _practice_mode else _tournament.best_value(id)
	if _practice_mode or attempt_no > 1:
		v.add_child(GtoUi.label(I18n.t("practice.best" if _practice_mode else "result.best", { "value": GtoData.format_value(id, best) }), 28, GtoUi.C_NAVY, 900))
	if _practice_mode:
		var retry := GtoUi.button(I18n.t("practice.retry"), "primary", 34, 100)
		retry.name = "PracticeRetryButton"
		retry.pressed.connect(start_attempt)
		v.add_child(retry)
		var choose := GtoUi.button(I18n.t("practice.choose"), "ghost", 28, 88)
		choose.name = "PracticeChooseButton"
		choose.pressed.connect(show_practice_menu)
		v.add_child(choose)
	elif attempt_no < GtoData.ATTEMPTS:
		var retry := GtoUi.button(I18n.t("result.retry"), "primary", 34, 100)
		retry.name = "RetryButton"
		retry.pressed.connect(start_attempt)
		v.add_child(retry)
		var keep := GtoUi.button(I18n.t("result.keep"), "ghost", 28, 80)
		keep.name = "KeepButton"
		keep.pressed.connect(_complete_event)
		v.add_child(keep)
	else:
		var next := GtoUi.button(I18n.t("common.next"), "primary", 34, 100)
		next.name = "NextButton"
		next.pressed.connect(_complete_event)
		v.add_child(next)
	_pop_in.call_deferred(card)
	if medal > 0:
		AudioDirector.play_cue("gto.medal")
	else:
		AudioDirector.play_cue("game.defeat")
func _complete_event() -> void:
	var id := _event_id
	var ranked := _tournament.finish_event()
	show_summary(id, ranked)
func show_summary(id: String, ranked: Array) -> void:
	_state = "summary"
	var s := _new_screen()
	_yard_bg(s, 0.6)
	var title := GtoUi.outlined(GtoUi.label(I18n.t("summary.title", { "event": _event_name(id) }), 46, GtoUi.C_WHITE, 900), GtoUi.C_NAVY, 12)
	_place(s, title, Vector2(0, 40), Vector2(W, 80))
	var card := GtoUi.panel(Color(1, 1, 1, 0.97), 32, 18)
	_place(s, card, Vector2(28, 140), Vector2(664, 0))
	var v := GtoUi.vbox(8)
	card.add_child(v)
	var player_place := 4
	for row: Dictionary in ranked:
		var is_player: bool = row.id == "player"
		if is_player:
			player_place = int(row.place)
		var p := PanelContainer.new()
		var sb := GtoUi.box(Color("ffedd5") if is_player else Color("f8fafc"), 22)
		sb.content_margin_left = 10
		sb.content_margin_right = 14
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6
		p.add_theme_stylebox_override("panel", sb)
		var h := GtoUi.hbox(12)
		p.add_child(h)
		var pl := GtoUi.label(str(row.place), 34, GtoUi.C_NAVY, 900)
		pl.custom_minimum_size = Vector2(34, 0)
		h.add_child(pl)
		h.add_child(_face(row.id, 70))
		var nb := GtoUi.vbox(0)
		nb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nb.alignment = BoxContainer.ALIGNMENT_CENTER
		nb.add_child(GtoUi.label(_participant_name(row.id), 28, GtoUi.C_INK, 900, HORIZONTAL_ALIGNMENT_LEFT))
		nb.add_child(GtoUi.label(GtoData.format_value(id, row.value), 24, GtoUi.C_MUTED, 800, HORIZONTAL_ALIGNMENT_LEFT))
		h.add_child(nb)
		h.add_child(_medal_icon(GtoData.medal_for(id, row.value), Vector2(48, 76)))
		var pts := GtoUi.label(I18n.t("summary.points", { "points": row.points }), 32, GtoUi.C_GREEN.darkened(0.2), 900, HORIZONTAL_ALIGNMENT_RIGHT)
		pts.custom_minimum_size = Vector2(70, 0)
		h.add_child(pts)
		v.add_child(p)
	var medal := _tournament.player_medal(id)
	_place(s, GtoUi.tex(GtoArt.TIGER.cheer if medal > 0 or player_place <= 2 else GtoArt.TIGER.advice, Vector2(330, 470), TextureRect.STRETCH_KEEP_ASPECT), Vector2(380, 640), Vector2(330, 470))
	_place(s, GtoUi.tex(GtoArt.BOY.celebrate if player_place <= 2 else GtoArt.BOY.ready, Vector2(260, 400), TextureRect.STRETCH_KEEP_ASPECT), Vector2(40, 700), Vector2(260, 400))
	var bubble := GtoUi.panel(Color(1, 1, 1, 0.97), 26, 16)
	_place(s, bubble, Vector2(40, 560), Vector2(400, 0))
	var bl := GtoUi.wrap(GtoUi.label(I18n.t("summary.place", { "place": player_place }) + " · " + I18n.t("medal." + GtoData.medal_key(medal)), 26, GtoUi.C_NAVY, 900))
	bl.custom_minimum_size = Vector2(360, 0)
	bubble.add_child(bl)
	var go := GtoUi.button(I18n.t("summary.to_table"), "primary", 34, 108)
	go.name = "GoButton"
	go.pressed.connect(show_hub)
	_place(s, go, Vector2(60, 1130), Vector2(600, 108))
	AudioDirector.play_cue("score.reward")
func show_final() -> void:
	_state = "final"
	var place := _tournament.player_place()
	var player_points := int(_tournament.points.player)
	var new_best := SaveStore.record_tournament(place, player_points, _tournament.summary_for_save())
	TuningStore.end_run()
	var s := _new_screen()
	_yard_bg(s, 0.45)
	_gradient(s, Rect2(0, 0, W, 520), Color(GtoUi.C_NAVY, 0.7), Color(GtoUi.C_NAVY, 0.0))
	var title := GtoUi.outlined(GtoUi.label(I18n.t("final.title"), 56, GtoUi.C_WHITE, 900), GtoUi.C_NAVY, 12)
	_place(s, title, Vector2(0, 30), Vector2(W, 76))
	var place_col: Color = [GtoUi.C_GOLD, GtoUi.C_SILVER, GtoUi.C_BRONZE, GtoUi.C_WHITE][place - 1]
	var place_l := GtoUi.outlined(GtoUi.label(I18n.t("final.place", { "place": place }), 104, place_col, 900), GtoUi.C_NAVY, 18)
	place_l.name = "FinalPlace"
	_place(s, place_l, Vector2(0, 100), Vector2(W, 130))
	var pts := GtoUi.outlined(GtoUi.label(I18n.t("final.points", { "points": player_points }) + ("   ★ " + I18n.t("final.new_best") if new_best else ""), 26, GtoUi.C_YELLOW, 900), GtoUi.C_NAVY, 8)
	_place(s, pts, Vector2(0, 228), Vector2(W, 40))
	var card := GtoUi.panel(Color(1, 1, 1, 0.96), 32, 16)
	_place(s, card, Vector2(28, 280), Vector2(664, 0))
	var mv := GtoUi.vbox(6)
	card.add_child(mv)
	mv.add_child(GtoUi.label(I18n.t("final.medals"), 26, GtoUi.C_NAVY, 900))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation",6)
	grid.add_theme_constant_override("v_separation",12)
	for id: String in GtoData.EVENT_ORDER:
		var cell := GtoUi.vbox(2)
		cell.custom_minimum_size = Vector2(148,0)
		cell.add_child(_medal_icon(_tournament.player_medal(id),Vector2(148,70)))
		var name_label := GtoUi.wrap(GtoUi.label(_event_name(id),18,GtoUi.C_INK,800))
		name_label.custom_minimum_size = Vector2(148,42)
		cell.add_child(name_label)
		cell.add_child(GtoUi.label(GtoData.format_value(id,_tournament.best_value(id)),20,GtoUi.C_MUTED,800))
		grid.add_child(cell)
	mv.add_child(grid)
	var podium := place <= 3
	_place(s, GtoUi.tex(GtoArt.BOY.celebrate if podium else GtoArt.BOY.think, Vector2(190, 240), TextureRect.STRETCH_KEEP_ASPECT), Vector2(100, 880), Vector2(190, 240))
	_place(s, GtoUi.tex(GtoArt.TIGER.cheer, Vector2(210, 270), TextureRect.STRETCH_KEEP_ASPECT), Vector2(405, 850), Vector2(210, 270))
	var bubble := GtoUi.panel(Color(1, 1, 1, 0.97), 26, 18)
	_place(s, bubble, Vector2(28, 690), Vector2(664, 0))
	var bv := GtoUi.vbox(4)
	bubble.add_child(bv)
	var words := "final.win" if place == 1 else("final.podium" if podium else "final.other")
	var tl := GtoUi.wrap(GtoUi.label(I18n.t(words), 24, GtoUi.C_INK, 800, HORIZONTAL_ALIGNMENT_LEFT))
	tl.custom_minimum_size = Vector2(620, 0)
	bv.add_child(tl)
	var boy_line := GtoUi.label("— " + I18n.t("final.boy_win" if podium else "final.boy_other"), 24, GtoUi.C_BLUE, 900, HORIZONTAL_ALIGNMENT_LEFT)
	bv.add_child(boy_line)
	var again := GtoUi.button(I18n.t("final.again"), "primary", 32, 100)
	again.name = "AgainButton"
	again.pressed.connect(_start_tournament)
	_place(s, again, Vector2(28, 1140), Vector2(400, 100))
	var menu := GtoUi.button(I18n.t("common.menu"), "ghost", 28, 100)
	menu.pressed.connect(show_title)
	_place(s, menu, Vector2(444, 1140), Vector2(248, 100))
	AudioDirector.play_cue("game.victory" if podium else "score.reward")
func _toggle_pause() -> void:
	if get_tree().paused:
		_resume()
		return
	if _state not in["event", "hub", "explain", "summary"]:
		return
	get_tree().paused = true
	AudioDirector.set_game_paused(true)
	_quit_confirm = false
	_build_pause()
func _build_pause() -> void:
	for child: Node in _pause_root.get_children():
		child.queue_free()
		_pause_root.remove_child(child)
	var o := Control.new()
	o.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_root.add_child(GtoUi.full(o))
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.05, 0.15, 0.7)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	o.add_child(GtoUi.full(dim))
	var card := GtoUi.panel(Color(1, 1, 1, 0.98), 36, 32)
	_place(o, card, Vector2(80, 360), Vector2(560, 0))
	var v := GtoUi.vbox(18)
	card.add_child(v)
	v.add_child(GtoUi.label(I18n.t("pause.title"), 56, GtoUi.C_NAVY, 900))
	if _quit_confirm:
		var q := GtoUi.wrap(GtoUi.label(I18n.t("practice.quit_confirm" if _practice_mode else "pause.quit_confirm"), 28, GtoUi.C_INK, 800))
		q.custom_minimum_size = Vector2(490, 0)
		v.add_child(q)
		var yes := GtoUi.button(I18n.t("pause.quit_yes"), "primary", 32, 96)
		yes.pressed.connect(_quit_to_title)
		v.add_child(yes)
		var back := GtoUi.button(I18n.t("common.back"), "ghost", 28, 84)
		back.pressed.connect(func() -> void:
			_quit_confirm = false
			_build_pause()
		)
		v.add_child(back)
		return
	var resume := GtoUi.button(I18n.t("pause.resume"), "primary", 34, 100)
	resume.name = "ResumeButton"
	resume.pressed.connect(_resume)
	v.add_child(resume)
	if _state == "event" and _event != null and not _event.is_finishing():
		var restart := GtoUi.button(I18n.t("pause.restart"), "blue", 28, 88)
		restart.pressed.connect(func() -> void:
			_resume()
			if _event != null:
				_event.restart()
		)
		v.add_child(restart)
	if _practice_mode:
		var choose := GtoUi.button(I18n.t("practice.choose"), "blue", 28, 88)
		choose.name = "PracticeChooseButton"
		choose.pressed.connect(show_practice_menu)
		v.add_child(choose)
	var quit := GtoUi.button(I18n.t("pause.quit"), "ghost", 28, 84)
	quit.pressed.connect(func() -> void:
		_quit_confirm = true
		_build_pause()
	)
	v.add_child(quit)
	resume.grab_focus.call_deferred()
func _resume() -> void:
	_close_pause()
func _close_pause() -> void:
	if get_tree().paused:
		get_tree().paused = false
		AudioDirector.set_game_paused(false)
	for child: Node in _pause_root.get_children():
		child.queue_free()
		_pause_root.remove_child(child)
func _quit_to_title() -> void:
	_close_pause()
	if not _practice_mode:
		TuningStore.end_run()
	_tournament = null
	show_title()
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _state == "event" and not get_tree().paused:
		_toggle_pause()
