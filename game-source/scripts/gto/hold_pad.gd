extends GtoPad
## Owns one pointer/key until release. Cancellation never counts as a release.
signal held_changed(held: bool)
signal hold_cancelled
var is_held := false
var _pointer := -999

func cancel_hold() -> void:
	if not is_held:
		return
	is_held = false
	_pointer = -999
	hold_cancelled.emit()
	queue_redraw()

func _set_held(value: bool) -> void:
	if is_held == value:
		return
	is_held = value
	_flash = 1.0 if value else 0.0
	if value:
		AudioDirector.unlock_audio()
	held_changed.emit(value)
	queue_redraw()

func _input(event: InputEvent) -> void:
	if not enabled or not is_visible_in_tree():
		cancel_hold()
		return
	if event is InputEventKey:
		if event.echo:
			return
		if event.is_action_pressed("gto_action") and not is_held:
			_pointer = -2
			_set_held(true)
			get_viewport().set_input_as_handled()
		elif event.is_action_released("gto_action") and _pointer == -2:
			_pointer = -999
			_set_held(false)
			get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch:
		if event.pressed and not is_held and get_global_rect().has_point(event.position):
			_pointer = event.index
			_set_held(true)
			get_viewport().set_input_as_handled()
		elif not event.pressed and is_held and _pointer == event.index:
			_pointer = -999
			_set_held(false)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.pressed and not is_held and get_global_rect().has_point(event.position):
			_pointer = -1
			_set_held(true)
			get_viewport().set_input_as_handled()
		elif not event.pressed and is_held and _pointer == -1:
			_pointer = -999
			_set_held(false)
			get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	super._process(delta)
	if not enabled:
		cancel_hold()
	if is_held:
		_flash = 1.0
		queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		cancel_hold()
