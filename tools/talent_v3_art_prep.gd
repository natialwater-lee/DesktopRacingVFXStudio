extends "res://tools/talent_v2_art_prep.gd"
# Art for the talent effects of VFX batch 4-C (2026-12-16), painted from noise. Run:
#   godot --headless --path <studio> --script res://tools/talent_v3_art_prep.gd
# air_flow_a/b/c (white, tinted): a thick lump of air lying along Y with wavy bright folds.
# shield_film_a/b (blue): the LEFT light wall seen from above, 1 px = 1 source px: a band 70 wide and 640 long whose inner
#   edge (right) is the brightest, ends bent inwards; turned 180 degrees for the right wall. road_shade_blue: dark blue
#   laid under it with normal blend, so the light reads on a bright road. shield_ripple (white): waves on the wall.
# energy_arc_a/b (blue): a thick arc of electricity bulging to the left, turned 180 degrees for the right side.

const WALL_HALF := 320.0
const WALL_WIDTH := 70.0


func _generate() -> void:
	for row in [["a", 3.0], ["b", 29.0], ["c", 71.0]]:
		_paint("talent_air_flow_" + row[0], Vector2i(176, 448), _air_flow.bind(row[1]))
	for row in [["a", 11.0], ["b", 53.0]]:
		_paint_blue("talent_shield_film_" + row[0], Vector2i(192, 704), _film.bind(row[1]))
		_paint_blue("talent_energy_arc_" + row[0], Vector2i(192, 448), _arc.bind(row[1]))
	_paint("talent_road_shade_blue", Vector2i(256, 256), _glow, Color(0.01, 0.05, 0.2))
	_paint("talent_shield_ripple", Vector2i(256, 256), _ripple)


func _air_flow(uv: Vector2, seed: float) -> float:
	var x := uv.x * 2.0 - 1.0
	var ends := smoothstep(0.0, 0.35, uv.y) * (1.0 - smoothstep(0.5, 1.0, uv.y))
	var spine := _warp.get_noise_2d(uv.y * 1.7, seed) * 0.45
	var half := lerpf(0.3, 0.62, uv.y) # opens towards the tail
	var across := (x - spine) / half
	var puff := clampf(_cloud.get_noise_3d(uv.x * 2.6, uv.y * 3.2, seed) * 0.9 + 0.6, 0.0, 1.0)
	var body := exp(-across * across * 1.1) * 1.05 * puff
	var folds := 0.0
	for i in 4: # soft folds, like cloth in the wind
		var at := -0.85 + 0.55 * i + _warp.get_noise_2d(uv.y * 2.6 + i * 3.1, seed + i * 17.0) * 0.75
		var width := 0.17 + 0.1 * _warp.get_noise_2d(uv.y * 3.0, seed - i * 7.0)
		folds += exp(-pow((across - at) / maxf(width, 0.04), 2.0)) * (0.35 + 0.5 * puff)
	return clampf(body + folds * 0.7 * exp(-across * across * 0.6), 0.0, 1.0) * ends * (1.0 - smoothstep(0.8, 1.0, absf(x)))


## px from the picture's centre; the wall's inner edge is at x = +36 in the middle, bending right (to the car) at the ends.
func _film(uv: Vector2, seed: float) -> float:
	var p := Vector2((uv.x - 0.5) * 192.0, (uv.y - 0.5) * 704.0)
	var t := absf(p.y) / WALL_HALF
	if t > 1.05: return 0.0
	var inner := 30.0 + 48.0 * pow(t, 5.0) + _warp.get_noise_2d(p.y / 130.0, seed) * 7.0
	var out := inner - p.x # distance outwards from the inner edge
	if out < -12.0: return 0.0
	var edge := exp(-pow(out / (5.0 if out < 0.0 else 9.0), 2.0))
	var flow := clampf(_cloud.get_noise_3d(p.x / 55.0, p.y / 150.0, seed) * 1.1 + 0.6, 0.0, 1.0)
	var wave := 0.5 + 0.5 * sin(p.y / 23.0 + _warp.get_noise_2d(p.x / 40.0, p.y / 90.0 + seed) * 5.0)
	var band := lerpf(1.0, 0.42, clampf(out / WALL_WIDTH, 0.0, 1.0)) * (1.0 - smoothstep(0.72, 1.08, out / WALL_WIDTH)) * smoothstep(-6.0, 2.0, out)
	return clampf(edge * 0.22 + band * (0.5 + 0.3 * flow + 0.12 * wave), 0.0, 1.0) * (1.0 - smoothstep(0.72, 1.03, t))


func _arc(uv: Vector2, seed: float) -> float:
	var p := Vector2(uv.x * 192.0, (uv.y * 2.0 - 1.0) * 224.0)
	var y := p.y / 224.0
	var ends := pow(clampf(1.0 - absf(y), 0.0, 1.0), 0.6)
	var spine := 64.0 + 80.0 * y * y + _warp.get_noise_2d(y * 2.4, seed) * 14.0
	var light := exp(-pow((p.x - spine) / lerpf(16.0, 44.0, ends), 2.0)) * 0.95 # the thick soft body
	for i in 3: # strands winding through it, sharper turns than a flow
		var bend := _warp.get_noise_2d(y * 3.6, seed + i * 13.0) * 48.0 + _warp.get_noise_2d(y * 12.0, seed + i * 5.0) * 7.0
		var width := (11.0 if i == 0 else 5.0) * (0.55 + 0.45 * ends)
		light += exp(-pow((p.x - spine - bend * ends) / width, 2.0)) * (1.0 if i == 0 else 0.65) * clampf(0.7 + _cloud.get_noise_2d(y * 6.0, seed + i * 3.0), 0.2, 1.0)
	return clampf(light, 0.0, 1.0) * smoothstep(0.0, 0.3, ends) * smoothstep(0.0, 14.0, p.x)


func _ripple(uv: Vector2) -> float:
	var p := uv * 2.0 - Vector2.ONE
	var r := p.length() + _warp.get_noise_2d(p.x * 1.8, p.y * 1.8) * 0.06
	var light := 0.0
	for row in [[0.76, 0.13, 1.0], [0.4, 0.1, 0.75]]:
		light += exp(-pow((r - row[0]) / row[1], 2.0)) * row[2]
	return clampf(light + 0.4 * (1.0 - smoothstep(0.2, 0.85, r)), 0.0, 1.0) * (0.75 + 0.5 * _cloud.get_noise_2d(p.x * 2.0, p.y * 2.0)) * (1.0 - smoothstep(0.9, 1.0, p.length()))


func _paint_blue(base_name: String, size: Vector2i, light_at: Callable) -> void:
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			var light: float = light_at.call(Vector2((x + 0.5) / size.x, (y + 0.5) / size.y))
			var color := Color(0.04, 0.3, 1.0).lerp(Color(0.2, 0.66, 1.0), smoothstep(0.1, 0.6, light)).lerp(Color(0.85, 0.97, 1.0), smoothstep(0.72, 1.1, light))
			image.set_pixel(x, y, Color(color, light))
	_save(image, base_name)
