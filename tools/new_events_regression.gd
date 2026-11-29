extends Control
const Press = preload("res://scripts/gto/events/press_event.gd")
const Pushup = preload("res://scripts/gto/events/pushup_event.gd")
const Flex = preload("res://scripts/gto/events/flex_event.gd")
const Shuttle = preload("res://scripts/gto/events/shuttle_event.gd")
const Art = preload("res://scripts/gto/exercise_art.gd")

func _event(script):
	var event = script.new()
	event.configure(1,{})
	add_child(event)
	event.set_process(false)
	return event

func _ticks(event, seconds: float, hz: int):
	for i in range(ceili(seconds*hz)):
		event._tick(1.0/hz)

func _ready() -> void:
	assert(GtoData.EVENT_ORDER.size()==8)
	for id: String in GtoData.EVENT_ORDER:
		assert(I18n.has_key("event."+id) and I18n.has_key("howto."+id) and I18n.has_key("explain."+id))
		var definition = GtoData.event_def(id)
		assert(GtoData.medal_for(id,definition.gold)==3)
		assert(GtoData.medal_for(id,definition.silver)==2)
		assert(GtoData.medal_for(id,definition.bronze)==1)
	for kind in ["press","pushup","flex"]:
		for index in range(4):
			assert(Art.frame(kind,index).get_size()==Vector2(640,640))
	var shuttle_times = []
	for hz in [30,60,120]:
		var press = _event(Press)
		_ticks(press,1.05,hz)
		press.on_side(0)
		_ticks(press,0.5,hz)
		assert(press.state=="top" and press.reps==0)
		press.on_side(0)
		assert(press.mistakes==1 and press.reps==0)
		press.on_side(1)
		_ticks(press,0.5,hz)
		assert(press.reps==1 and press.state=="rest")
		_ticks(press,0.3,hz)
		assert(press.reps==1)
		press.remaining=0.1
		press.on_side(0)
		_ticks(press,0.2,hz)
		assert(press.state=="done" and press.reps==1)
		press.restart()
		assert(press.reps==0 and press.remaining==20.0)
		press.free()
		var push = _event(Pushup)
		_ticks(push,1.05,hz)
		push.set_held(true)
		_ticks(push,0.1,hz)
		push.set_held(false)
		_ticks(push,0.5,hz)
		assert(push.reps==0 and push.mistakes==1)
		push.set_held(true)
		_ticks(push,0.75,hz)
		push.set_held(false)
		assert(push.state=="rise")
		_ticks(push,0.5,hz)
		assert(push.reps==1)
		push._pad.enabled=true
		push._pad._set_held(true)
		_ticks(push,0.3,hz)
		push._pad.notification(Node.NOTIFICATION_PAUSED)
		assert(not push._pad.is_held and push.state=="rest" and push.reps==1)
		push._pad._set_held(false)
		assert(push.reps==1)
		push.free()
		var flex = _event(Flex)
		flex.set_held(true)
		_ticks(flex,2.8,hz)
		flex.set_held(false)
		assert(flex.state=="settle" and absf(flex.distance-14.0)<0.2)
		_ticks(flex,1.0,hz)
		assert(flex.state=="settle")
		_ticks(flex,1.1,hz)
		assert(flex.state=="done" and not flex._result.foul)
		flex.restart()
		flex.set_held(true)
		_ticks(flex,4.1,hz)
		assert(flex.state=="done" and flex._result.foul)
		flex.free()
		var shuttle = _event(Shuttle)
		_ticks(shuttle,1.05,hz)
		shuttle.v=6.0
		shuttle.progress=8.0
		shuttle.on_action()
		assert(shuttle.early_turns==1 and shuttle.leg==0 and not shuttle.turn_armed)
		shuttle.restart()
		_ticks(shuttle,1.05,hz)
		for frame in range(hz*20):
			if shuttle.state=="run" and shuttle.leg<2 and 10.0-shuttle.progress<=0.3:
				shuttle.on_action()
			shuttle._tick(1.0/hz)
			if shuttle.state=="done":break
		assert(shuttle.state=="done" and shuttle.leg==2 and shuttle.missed_turns==0)
		var clean_time = shuttle.finish_time
		assert(GtoData.medal_for("shuttle",clean_time)==3)
		shuttle_times.append(clean_time)
		shuttle.restart()
		for frame in range(hz*20):
			shuttle._tick(1.0/hz)
			if shuttle.state=="done":break
		assert(shuttle.state=="done" and shuttle.missed_turns==2 and shuttle.finish_time>clean_time)
		assert(GtoData.medal_for("shuttle",shuttle.finish_time)<3)
		shuttle.free()
	assert(float(shuttle_times.max())-float(shuttle_times.min())<0.15)
	var cup = GtoTournament.new(42,1.0)
	for id: String in GtoData.EVENT_ORDER:
		cup.add_attempt(id,{"value":GtoData.event_def(id).bronze,"foul":false})
		cup.add_attempt(id,{"value":GtoData.event_def(id).gold,"foul":false})
		assert(cup.best_value(id)==GtoData.event_def(id).gold)
		assert(cup.finish_event().size()==4)
	assert(cup.is_finished() and cup.results.size()==8 and cup.points.player==80)
	var file = FileAccess.open(SaveStore.SAVE_PATH,FileAccess.WRITE)
	file.store_string(JSON.stringify({"version":1,"tournaments":3,"tutorial_version":1,"locale":"ru","best_place":2,"best_points":31,"best_results":{"sprint":6.1,"jump":2.2},"best_medals":{"sprint":1,"jump":2}}))
	file.close()
	SaveStore._load()
	assert(SaveStore.get_best_points()==31 and SaveStore.get_best_result("jump")==2.2 and SaveStore.get_best_result("press")==null)
	SaveStore.record_tournament(1,80,cup.summary_for_save())
	SaveStore._load()
	assert(SaveStore.get_best_points()==80 and SaveStore.get_tournaments()==4)
	assert(SaveStore.medal_counts().gold==8 and SaveStore.get_best_result("flex")==14.0)
	print("PASS: four new mechanics at 30/60/120 Hz; incomplete/invalid reps rejected; hold cancellation; shuttle line contact; eight-event tournament; legacy-save preservation and 80-point reload")
	get_tree().quit()
