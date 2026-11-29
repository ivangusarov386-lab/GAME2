extends Control
const Cycle = preload("res://scripts/gto/run_cycle.gd")
const Jump = preload("res://scripts/gto/events/long_jump_event.gd")
const Sprint = preload("res://scripts/gto/events/sprint_event.gd")

func _ready() -> void:
	# Each physical leg must take a turn leading; a full cycle repeats exactly.
	for phase in [0.0, 0.4, 1.0, 2.1, 5.0]:
		for side in range(2):
			var pose := Cycle.joint_pose(phase, side)
			var loop := Cycle.joint_pose(phase + TAU, side)
			var swapped := Cycle.joint_pose(phase + PI, 1 - side)
			assert(pose[1].distance_to(loop[1]) < 0.001)
			assert((pose[1] - pose[0]).distance_to(swapped[1] - swapped[0]) < 0.001)
	var front := Cycle.joint_pose(0.0, 0)
	var rear := Cycle.joint_pose(0.0, 1)
	assert(front[1].x > front[0].x)
	assert(rear[1].x < rear[0].x)
	for hz in [30, 60, 120]:
		var jump := Jump.new()
		jump.configure(1, {})
		add_child(jump)
		jump.set_process(false)
		jump.state = "run"
		jump.v = 5.6
		jump.x = 1.0
		jump._tick(1.0 / hz)
		assert(jump.stride > 0.0)
		assert(is_equal_approx(jump.stride, (jump.x - 1.0) / 1.2))
		jump.x = Jump.BOARD - 0.1
		jump.on_action()
		assert(jump.state == "flight")
		var expected := snappedf(Jump.distance_for(0.1, jump.window), 0.01)
		for frame in range(hz + 1):
			jump._tick(1.0 / hz)
		assert(jump.state == "landed")
		assert(is_equal_approx(jump.distance, expected))
		jump.state = "foul"
		jump.v = 4.0
		var previous := jump.stride
		jump._tick(1.0 / hz)
		assert(jump.stride > previous)
		jump.free()
	assert(is_equal_approx(Sprint.apply_tap(4.0, false, 1.0), 5.0))
	assert(is_equal_approx(Sprint.apply_tap(4.0, true, 1.0), 2.2))
	print("PASS: leg alternation, cycle continuity, run/jump/landing at 30/60/120 Hz, foul deceleration and sprint tap rules")
	get_tree().quit()
