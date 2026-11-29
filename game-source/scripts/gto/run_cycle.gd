extends RefCounted
## Whole-character frames share one scale, waist anchor and ground baseline.
## One stride unit represents one footfall, so a full cycle spans two units.
const FRAME_COUNT := 8
const FRAME_SIZE := Vector2(512, 512)
const FOOT_ANCHOR := Vector2(256, 496)
const BODY_HEIGHT := 480.0
const FRAME_DIRECTORY := "res://assets/game/characters/run/"
static var _frames: Array[Texture2D] = []

func _init() -> void:
	_ensure_frames()

static func frame_index(stride: float) -> int:
	return int(floor(fposmod(stride, 2.0) * FRAME_COUNT / 2.0)) % FRAME_COUNT

static func _ensure_frames() -> void:
	if _frames.size() == FRAME_COUNT:
		return
	var loaded: Array[Texture2D] = []
	for i in range(FRAME_COUNT):
		var path := FRAME_DIRECTORY + "%02d.png" % (i + 1)
		var image := Image.new()
		var error := image.load_png_from_buffer(FileAccess.get_file_as_bytes(path))
		if error != OK:
			push_error("Run animation frame could not be loaded: " + path)
			return
		loaded.append(ImageTexture.create_from_image(image))
	_frames = loaded

func draw_on(canvas: CanvasItem, foot: Vector2, height: float, stride: float, rotation: float = 0.0, flip: bool = false) -> void:
	if _frames.size() != FRAME_COUNT:
		return
	var scale := height / BODY_HEIGHT
	# Reflect the drawing transform, keeping the texture rectangle positive.
	# A negative rectangle can be culled when the runner turns left.
	canvas.draw_set_transform(foot, rotation, Vector2(-1.0 if flip else 1.0, 1.0))
	canvas.draw_texture_rect(_frames[frame_index(stride)], Rect2(-FOOT_ANCHOR * scale, FRAME_SIZE * scale), false)
	canvas.draw_set_transform(Vector2.ZERO)
