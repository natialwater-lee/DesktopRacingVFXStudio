extends "res://tools/talent_v2_art_prep.gd"
# Art for the special equipment effects of VFX batch 4-B (2026-12-16), painted from noise. Run:
#   godot --headless --path <studio> --script res://tools/equipment_v2_art_prep.gd
# booster_jet_long: the whole jet of one nozzle, root at the top, smooth with a clean edge and a white core; free room on both
# sides because the bend shader moves the tail inside the picture. booster_flame_a/b: one tongue of blue-white fire that runs
# through the jet. booster_blast_ring_a/b: a ring of energy shot out of the nozzles, seen at an angle (wide, short).
# Colours are in the picture: white hot, cyan, deep blue edge. booster_heat_mark: piece of a glowing line on the road, white;
# it fades evenly to both ends, so pieces half a length apart add up to one even line.

func _generate() -> void:
	_paint_hot("booster_jet_long", Vector2i(128, 256), _jet)
	_paint("booster_heat_mark", Vector2i(16, 128), _heat_mark)
	for row in [["a", 5.0], ["b", 37.0]]:
		_paint_hot("booster_flame_" + row[0], Vector2i(128, 320), _flame.bind(row[1]))
		_paint_hot("booster_blast_ring_" + row[0], Vector2i(320, 176), _blast_ring.bind(row[1]))


func _jet(uv: Vector2) -> float:
	var y := uv.y
	var x := absf(uv.x * 2.0 - 1.0) / 0.265 # 1 = edge of the jet, the rest of the picture is room for the bend
	var grain := _warp.get_noise_2d(uv.x * 14.0, y * 1.6) # long straight fibres
	var swell := _warp.get_noise_2d(3.0, y * 3.0) * 0.12
	var width := lerpf(0.62, 1.0, smoothstep(0.0, 0.2, y)) * pow(clampf(1.0 - pow(y, 1.35), 0.0, 1.0), 0.85) * (1.0 + grain * 0.3 + swell)
	var across := x / maxf(width, 0.01)
	var rim := 1.0 - smoothstep(0.8, 1.0, across)
	var core := 1.0 - smoothstep(0.26, 0.66, across + grain * 0.3)
	return clampf(lerpf(0.36, 1.0, core * lerpf(1.0, 0.55, smoothstep(0.5, 1.0, y))), 0.0, 1.0) * rim * smoothstep(0.0, 0.02, y) * (1.0 - smoothstep(0.9, 1.0, y))


func _heat_mark(uv: Vector2) -> float:
	return (1.0 - absf(uv.y * 2.0 - 1.0)) * (1.0 - smoothstep(0.45, 0.95, absf(uv.x * 2.0 - 1.0)))


func _flame(uv: Vector2, seed: float) -> float:
	var y := uv.y
	var width := lerpf(0.5, 0.95, smoothstep(0.0, 0.28, y)) * pow(clampf(1.0 - y, 0.0, 1.0), 0.75)
	var x := (uv.x * 2.0 - 1.0) + _warp.get_noise_2d(y * 3.2, seed) * 0.2 * y
	var lick := _warp.get_noise_2d(uv.x * 2.5 + seed, y * 4.0) * 0.18
	var across := absf(x) / maxf(width * (1.0 + lick), 0.02)
	var puff := clampf(_cloud.get_noise_3d(uv.x * 3.5, y * 4.5, seed) * 1.0 + 0.6, 0.0, 1.0)
	var body := pow(clampf(1.0 - across, 0.0, 1.0), 1.15) * lerpf(0.6, 1.0, puff)
	return clampf(body * lerpf(1.35, 0.7, y), 0.0, 1.0) * smoothstep(0.0, 0.1, y) * (1.0 - smoothstep(0.8, 1.0, y)) * (1.0 - smoothstep(0.85, 1.0, absf(uv.x * 2.0 - 1.0)))


func _blast_ring(uv: Vector2, seed: float) -> float:
	var p := uv * 2.0 - Vector2.ONE
	var angle := p.angle()
	var around := Vector2.from_angle(angle)
	var rim := 0.74 + _warp.get_noise_2d(around.x * 1.6 + seed, around.y * 1.6) * 0.06
	var r := p.length()
	var tear := clampf(_cloud.get_noise_3d(around.x * 2.6, around.y * 2.6, seed + r * 1.2) * 0.7 + 0.8, 0.0, 1.0)
	var line := exp(-pow((r - rim) / 0.085, 2.0)) * lerpf(0.9, 1.5, tear)
	var mist := exp(-pow((r - rim) / 0.16, 2.0)) * 0.22 * tear # a little body around the line
	var thrown := exp(-maxf(r - rim, 0.0) / 0.12) * smoothstep(rim - 0.02, rim, r) * 0.15 * tear
	var depth := lerpf(0.62, 1.0, smoothstep(-0.8, 0.8, p.y)) # the far (rear) side is the front of the blast
	return clampf(line + mist + thrown, 0.0, 1.0) * depth * (1.0 - smoothstep(0.88, 1.0, r))


## Like _paint, coloured by its own brightness. The jet stays nearly solid up to its edge.
func _paint_hot(base_name: String, size: Vector2i, light_at: Callable) -> void:
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			var light: float = light_at.call(Vector2((x + 0.5) / size.x, (y + 0.5) / size.y))
			var color := Color(0.06, 0.28, 1.0).lerp(Color(0.3, 0.78, 1.0), smoothstep(0.05, 0.5, light)).lerp(Color.WHITE, smoothstep(0.5, 0.95, light))
			image.set_pixel(x, y, Color(color, smoothstep(0.02, 0.3, light) if base_name == "booster_jet_long" else light))
	_save(image, base_name)
