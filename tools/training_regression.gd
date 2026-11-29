extends Control
const GameMain = preload("res://tests/training_main.gd")

func _press(game: Control, button_name: String) -> void:
	var button = game.find_child(button_name, true, false)
	assert(button is Button, "Missing button: " + button_name)
	button.pressed.emit()

func _finish(game: Control, value: float, foul: bool = false) -> void:
	game._event.set_process(false)
	game._event.finish({"value": value, "foul": foul, "advice": "advice.shuttle.good"}, 0.0)
	game._event._process(0.01)
	assert(game._state == "result")

func _ready() -> void:
	SaveStore.set_tutorial_completed(false)
	var saved = SaveStore._data.duplicate(true)
	var saved_file = FileAccess.get_file_as_bytes(SaveStore.SAVE_PATH)
	var game = GameMain.new()
	add_child(game)
	_press(game, "PracticeButton")
	assert(game._practice_mode and game._state == "practice" and game._tournament == null)
	assert(not TuningStore.is_ranked_eligible())
	assert(not SaveStore.is_tutorial_completed())
	await get_tree().process_frame
	for id: String in GtoData.EVENT_ORDER:
		var button = game.find_child("PracticeEvent_" + id, true, false)
		assert(button is Button and button.get_global_rect().end.y <= 1070)
	for id: String in GtoData.EVENT_ORDER:
		_press(game, "PracticeEvent_" + id)
		assert(game._state == "explain" and game._practice_event_id == id)
		_press(game, "PracticeBackButton")
		assert(game._state == "practice")
		_press(game, "PracticeEvent_" + id)
		_press(game, "GoButton")
		assert(game._event.event_id == id and game._event.attempt == 1)
		assert(game._event.rival_values.is_empty())
		var gold = float(GtoData.event_def(id).gold)
		_finish(game, gold, true)
		assert(not game._practice_best.has(id))
		for number in range(2, 6):
			_press(game, "PracticeRetryButton")
			assert(game._event.attempt == number and game._state == "event")
			var value = gold
			if number == 3: value = float(GtoData.event_def(id).bronze)
			if number >= 4: value = gold + (-0.1 if GtoData.lower_better(id) else 1.0)
			_finish(game, value, number == 5)
			var expected = gold if number < 4 else gold + (-0.1 if GtoData.lower_better(id) else 1.0)
			assert(is_equal_approx(float(game._practice_best[id]), expected))
			assert(game._tournament == null and SaveStore._data == saved)
			assert(game.find_child("KeepButton", true, false) == null)
			assert(game.find_child("NextButton", true, false) == null)
			await get_tree().process_frame
		_press(game, "PracticeChooseButton")
		assert(game._state == "practice" and game._practice_attempts[id] == 5)
		await get_tree().process_frame
	# Switching from pause cancels the current event, resumes the tree, and keeps session bests.
	_press(game, "PracticeEvent_pushup")
	_press(game, "GoButton")
	var old_event = game._event
	game._toggle_pause()
	assert(get_tree().paused)
	await get_tree().process_frame
	_press(game, "PracticeChooseButton")
	assert(not get_tree().paused and game._state == "practice" and game._event == null)
	assert(not old_event.is_inside_tree() and game._practice_best.size() == 8)
	_press(game, "PracticeEvent_sprint")
	_press(game, "GoButton")
	assert(game._event.attempt == 6)
	game._toggle_pause()
	await get_tree().process_frame
	game._quit_to_title()
	assert(game._state == "title" and not game._practice_mode and not get_tree().paused)
	assert(game._practice_attempts.is_empty() and game._practice_best.is_empty())
	_press(game, "PracticeButton")
	assert(game._practice_attempts.is_empty() and game._practice_best.is_empty())
	_press(game, "PracticeMenuButton")
	assert(SaveStore._data == saved)
	assert(FileAccess.get_file_as_bytes(SaveStore.SAVE_PATH) == saved_file)
	# Normal tournament still has two attempts and persists exactly one complete tournament.
	game._start_tournament(42)
	assert(not game._practice_mode and game._state == "hub")
	assert(TuningStore.is_ranked_eligible())
	for id: String in GtoData.EVENT_ORDER:
		_press(game, "GoButton")
		_press(game, "GoButton")
		assert(game._event.attempt == 1 and game._event.rival_values.size() == 3)
		_finish(game, float(GtoData.event_def(id).bronze))
		_press(game, "RetryButton")
		assert(game._event.attempt == 2)
		_finish(game, float(GtoData.event_def(id).gold))
		assert(game.find_child("RetryButton", true, false) == null)
		_press(game, "NextButton")
		assert(game._state == "summary")
		_press(game, "GoButton")
		await get_tree().process_frame
	assert(SaveStore._data == saved and game._tournament.is_finished())
	_press(game, "GoButton")
	assert(game._state == "final" and SaveStore.get_tournaments() == int(saved.tournaments) + 1)
	assert(SaveStore.get_best_points() == 80)
	print("PASS: all eight practice events; unlimited retries; foul/lower/higher bests; pause switching; fresh session; saves unchanged; normal two-attempt tournament and final save")
	get_tree().quit()
