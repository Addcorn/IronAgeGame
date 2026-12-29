class_name LandShaper
extends RefCounted
## Turns the shapes of a map type into height fields. They are worked out on a
## small grid and smoothly enlarged, which keeps generation quick.

const STEP := 4  ## coarse cells per small grid cell

var size: Vector2i      ## the coarse world
var grid: Vector2i      ## the small grid
## The world's random numbers.
var rng: RandomNumberGenerator
## Noise that bends shapes sideways, so outlines are irregular.
var _warp_x: FastNoiseLite
## Noise that bends shapes up and down.
var _warp_y: FastNoiseLite

## Prepares the small working grid for a map of this size.
func _init(p_size: Vector2i, p_rng: RandomNumberGenerator) -> void:
	size = p_size
	grid = size / STEP + Vector2i.ONE
	rng = p_rng
	_warp_x = _noise()
	_warp_y = _noise()

## A new noise source seeded from the world's random numbers.
func _noise() -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.seed = rng.randi()
	n.frequency = 0.007
	n.fractal_octaves = 4
	return n

## The target height of every coarse cell before noise is added.
func heights(settings: Dictionary) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(grid.x * grid.y)
	out.fill(settings.background)
	for shape in settings.shapes:
		for part in _expand(shape):
			_stamp(out, part, part.height, settings.coast_warp)
	return _enlarge(out)

## How strongly each coarse cell is cut down to sea, from 0 to 1.
func carving(settings: Dictionary) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(grid.x * grid.y)
	for shape in settings.carve:
		for part in _expand(shape):
			part.soft = part.get("soft", 0.5)
			_stamp(out, part, 1.0, settings.coast_warp * 0.35)
	return _enlarge(out)

## A map type's [x, y] pair as a Vector2.
func _point(p: Array) -> Vector2:
	return Vector2(p[0], p[1])

## Turns scatter, gaps and fjords into plain blobs and lines.
func _expand(shape: Dictionary) -> Array:
	var parts := []
	match shape.shape:
		"scatter":
			var area: Array = shape.area
			for i in shape.count:
				var r := rng.randf_range(shape.size[0], shape.size[1])
				parts.append({"shape": "blob",
					"at": [rng.randf_range(area[0], area[2]), rng.randf_range(area[1], area[3])],
					"size": [r, r * rng.randf_range(0.45, 1.0)],
					"angle": rng.randf() * 180.0, "height": shape.height})
		"gaps":
			var turn := rng.randf() * TAU
			for i in shape.count:
				var way := Vector2.from_angle(turn + TAU * i / shape.count + rng.randf_range(-0.3, 0.3))
				var a: Vector2 = _point(shape.at) + way * (shape.radius - 9.0)
				var b: Vector2 = _point(shape.at) + way * (shape.radius + 9.0)
				parts.append({"shape": "line", "points": [[a.x, a.y], [b.x, b.y]], "width": shape.width})
		"fjords":
			for i in shape.count:
				var along: float = (i + rng.randf_range(0.2, 0.8)) / shape.count
				var start := _point(shape.from).lerp(_point(shape.to), along)
				start -= Vector2.from_angle(deg_to_rad(shape.heading)) * 8.0  # begin at sea
				var length := rng.randf_range(shape.length[0], shape.length[1]) + 8.0
				var main := _wander(start, deg_to_rad(shape.heading), length)
				parts.append({"shape": "line", "points": main, "width": shape.width})
				var fork: Array = main[main.size() * 2 / 3]
				var side := deg_to_rad(shape.heading) + (0.9 if rng.randf() < 0.5 else -0.9)
				parts.append({"shape": "line", "points": _wander(_point(fork), side, length * 0.3),
					"width": shape.width * 0.65})
		_:
			parts.append(shape.duplicate())
	return parts

## A crooked path of short steps.
func _wander(from: Vector2, heading: float, length: float) -> Array:
	var points := [[from.x, from.y]]
	var p := from
	var way := heading
	for i in ceili(length / 4.0):
		way = lerpf(way, heading, 0.3) + rng.randf_range(-0.6, 0.6)
		p += Vector2.from_angle(way) * 4.0
		points.append([p.x, p.y])
	return points

## Blends one shape into the small grid.
func _stamp(out: PackedFloat32Array, part: Dictionary, value: float, warp: float) -> void:
	var soft: float = maxf(part.get("soft", 0.35), 0.01)
	var unit := size.x / 100.0  # coarse cells per percent
	var kind: String = part.shape
	var at := Vector2.ZERO
	var half := Vector2.ONE
	var angle := 0.0
	var radius := 0.0
	var width := 1.0
	var points := PackedVector2Array()
	var box := Rect2()
	if kind == "blob":
		at = _point(part.at)
		half = _point(part.size)
		angle = deg_to_rad(part.get("angle", 0.0))
		box = Rect2(at, Vector2.ZERO).grow(maxf(half.x, half.y) * (1.0 + soft))
	elif kind == "ring":
		at = _point(part.at)
		radius = part.radius
		width = part.width
		box = Rect2(at, Vector2.ZERO).grow(radius + width * (1.0 + soft))
	else:
		width = part.width
		for p in part.points:
			points.append(_point(p))
		box = Rect2(points[0], Vector2.ZERO)
		for p in points:
			box = box.expand(p)
		box = box.grow(width * (1.0 + soft))
	box = box.grow(warp)
	var cell := unit / STEP  # small cells per percent
	for gy in range(maxi(int(box.position.y * cell), 0), mini(int(box.end.y * cell) + 2, grid.y)):
		for gx in range(maxi(int(box.position.x * cell), 0), mini(int(box.end.x * cell) + 2, grid.x)):
			var x := gx * STEP
			var y := gy * STEP
			var p := Vector2(x, y) / unit
			p += Vector2(_warp_x.get_noise_2d(x, y), _warp_y.get_noise_2d(x, y)) * warp * 1.6
			var d: float
			if kind == "blob":
				d = ((p - at).rotated(-angle) / half).length()
			elif kind == "ring":
				d = absf(p.distance_to(at) - radius) / width
			else:
				d = INF
				for k in points.size() - 1:
					d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, points[k], points[k + 1])))
				d /= width
			var weight := 1.0 - smoothstep(1.0 - soft, 1.0 + soft, d)
			if weight > 0.0:
				var j := gy * grid.x + gx
				out[j] = lerpf(out[j], value, weight)

## Bilinear enlargement to one value per coarse cell.
func _enlarge(small: PackedFloat32Array) -> PackedFloat32Array:
	var image := Image.create_from_data(grid.x, grid.y, false, Image.FORMAT_RF, small.to_byte_array())
	image.resize(grid.x * STEP, grid.y * STEP, Image.INTERPOLATE_BILINEAR)
	image.crop(size.x, size.y)
	return image.get_data().to_float32_array()
