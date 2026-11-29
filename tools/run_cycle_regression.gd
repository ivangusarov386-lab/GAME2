extends Control
const Cycle = preload("res://scripts/gto/run_cycle.gd")
const Jump = preload("res://scripts/gto/events/long_jump_event.gd")
const Sprint = preload("res://scripts/gto/events/sprint_event.gd")

func _ready() -> void:
	# Validate the actual shipped images, cache sharing, and complete two-step loop.
	var animation := Cycle.new()
	assert(animation._frames.size() == 8)
	var texture := animation._frames[0]
	var second_animation := Cycle.new()
	assert(second_animation._frames[0] == texture)
	var distinct_images := {}
	for i in range(8):
		var image: Image = animation._frames[i].get_image()
		assert(image.get_size() == Vector2i(512, 512))
		assert(image.get_pixel(0, 0).a == 0.0)
		distinct_images[hash(image.get_data())] = true
		assert(Cycle.frame_index(i * 0.25 + 0.001) == i)
		assert(Cycle.frame_index(i * 0.25 + 2.001) == i)
	assert(distinct_images.size() == 8)
	assert(Cycle.frame_index(1.0) == 4)
	assert(Cycle.frame_index(2.0) == 0)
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
	print("PASS: 8 distinct PNG frames, shared texture cache, two-step cycle, run/jump/landing at 30/60/120 Hz, foul deceleration and sprint tap rules")
	get_tree().quit()
