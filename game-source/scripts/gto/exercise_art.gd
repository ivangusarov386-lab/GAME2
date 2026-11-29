extends RefCounted
## Shared whole-character PNG frames; no generated import cache is required.
static var _textures: Dictionary = {}
static func frame(exercise: String, index: int) -> Texture2D:
	var path := "res://assets/game/characters/%s/%02d.png" % [exercise, clampi(index, 0, 3) + 1]
	if not _textures.has(path):
		var image := Image.new()
		var error := image.load_png_from_buffer(FileAccess.get_file_as_bytes(path))
		if error != OK:
			push_error("Exercise frame could not be loaded: " + path)
			return null
		_textures[path] = ImageTexture.create_from_image(image)
	return _textures[path]

static func draw_pose(canvas: CanvasItem, exercise: String, index: int, baseline: Vector2, width: float = 620.0) -> void:
	var scale := width / 640.0
	canvas.draw_texture_rect(frame(exercise, index), Rect2(baseline - Vector2(320, 616) * scale, Vector2(640, 640) * scale), false)
