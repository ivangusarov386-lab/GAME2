extends RefCounted
## Continuous, distance-driven run cycle. Reuses the original artwork without
## mirroring the character or exchanging two nearly identical static poses.
## One stride unit is one footfall; opposite legs are half a cycle apart.
const TEX = preload("res://assets/game/characters/boy_run1.png")
const SIZE = Vector2(414, 560)
const HIPS = [Vector2(169, 336), Vector2(194, 336)]
const KNEES = [Vector2(146, 420), Vector2(302, 407)]
const ANKLES = [Vector2(46, 428), Vector2(334, 493)]
const STEP = 14
var _source := PackedVector2Array()
var _sides := PackedInt32Array()
var _uv := PackedVector2Array()
var _indices := PackedInt32Array()
var _mesh := ArrayMesh.new()

func _init() -> void:
	# Separate meshes meet inside the shorts. Triangles must never bridge legs:
	# a shared triangle stretches across empty space when the legs cross.
	var leg_region := PackedVector2Array([Vector2(194,328),Vector2(414,328),Vector2(414,560),Vector2(240,560),Vector2(240,430),Vector2(207,401),Vector2(213,380)])
	var regions := [leg_region, leg_region]
	for side in range(2):
		for y in range(328, 560, STEP):
			for x in range(0, 414, STEP):
				var cell := PackedVector2Array([Vector2(x,y), Vector2(mini(x+STEP,414),y), Vector2(mini(x+STEP,414),mini(y+STEP,560)), Vector2(x,mini(y+STEP,560))])
				for polygon in Geometry2D.intersect_polygons(cell, regions[side]):
					var triangles := Geometry2D.triangulate_polygon(polygon)
					var offset := _source.size()
					for point in polygon:
						_source.append(point)
						_sides.append(side)
						_uv.append(point / SIZE)
					for index in triangles:
						_indices.append(index + offset)

static func joint_pose(phase: float, side: int) -> Array[Vector2]:
	var t := phase + side * PI
	var hip: Vector2 = HIPS[side]
	var thigh := 0.85 * cos(t) - 0.15
	# Bend the recovering leg, extend the leg contacting the track.
	var bend := 0.25 + 1.5 * maxf(0.0, -sin(t))
	var knee := hip + Vector2(sin(thigh), cos(thigh)) * 105.0
	var ankle := knee + Vector2(sin(thigh - bend), cos(thigh - bend)) * 100.0
	return [hip, knee, ankle]

static func _map_bone(p: Vector2, a: Vector2, b: Vector2, ta: Vector2, tb: Vector2) -> Vector2:
	var old := b - a
	var axis := old.normalized()
	var target := tb - ta
	var new_axis := target.normalized()
	var local := p - a
	return ta + new_axis * local.dot(axis) * target.length() / old.length() + new_axis.orthogonal() * local.dot(axis.orthogonal())

func draw_on(canvas: CanvasItem, foot: Vector2, height: float, stride: float, rotation: float = 0.0) -> void:
	var phase := stride * PI
	var poses := [joint_pose(phase, 0), joint_pose(phase, 1)]
	var points := PackedVector2Array()
	var bottom := 0.0
	for p in _source:
		var moved := p
		var side := _sides[points.size()]
		var hip: Vector2 = HIPS[1]
		var knee: Vector2 = KNEES[1]
		var ankle: Vector2 = ANKLES[1]
		var pose: Array = poses[side]
		var upper := _map_bone(p, hip, knee, pose[0], pose[1])
		var lower := _map_bone(p, knee, ankle, pose[1], pose[2])
		var knee_blend := smoothstep(0.9, 1.1, (p - hip).dot(knee - hip) / hip.distance_squared_to(knee))
		moved = p.lerp(upper.lerp(lower, knee_blend), smoothstep(328.0, 365.0, p.y))
		points.append(moved)
	# Keep the support foot at track height, with natural body rise and fall.
	var sole := [Vector2(331,550),Vector2(350,555),Vector2(405,500),Vector2(325,505)]
	for side in range(2):
		var pose: Array = poses[side]
		for toe: Vector2 in sole:
			bottom = maxf(bottom, _map_bone(toe, KNEES[1], ANKLES[1], pose[1], pose[2]).y)
	var scale := height / SIZE.y
	for i in range(points.size()):
		points[i] = foot + ((points[i] - Vector2(185, bottom)) * scale).rotated(rotation)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_INDEX] = _indices
	var colors := PackedColorArray()
	for side in _sides:
		colors.append(Color(0.78, 0.8, 0.86) if side == 0 else Color.WHITE)
	arrays[Mesh.ARRAY_COLOR] = colors
	_mesh.clear_surfaces()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	canvas.draw_mesh(_mesh, TEX)
	# The head, face and torso retain the original artwork and facing direction.
	var top_left := foot + (Vector2(0, 0) - Vector2(185, bottom)) * scale
	if rotation != 0.0:
		canvas.draw_set_transform(foot, rotation, Vector2.ONE)
		top_left = (Vector2(0, 0) - Vector2(185, bottom)) * scale
	canvas.draw_texture_rect_region(TEX, Rect2(top_left, Vector2(414, 340) * scale), Rect2(0, 0, 414, 340))
	if rotation != 0.0:
		canvas.draw_set_transform(Vector2.ZERO)
