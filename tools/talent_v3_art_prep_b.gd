extends "res://tools/talent_v2_art_prep.gd"
# Art for the talent effects of VFX batch 4-C stage 2 (2026-12-16). Run:
#   godot --headless --path <studio> --script res://tools/talent_v3_art_prep_b.gd -- <folder with the 5 GPT PNGs>
# From GPT pictures on black (light becomes alpha):
#   flame_tongue_a/b/c: root at the bottom (72 px below the middle), tip up.
#   chain_link_thick (steel, normal blend) + chain_link_thick_heat (its glow, additive): one tile along X, steel masked by
#     its known outline because it is as dark as the background, squeezed along X so more links fit between two cars.
#   chain_shard: a broken link with hot ends, normal blend.
# Painted: ice_track_a/b (two frozen lines on the road), sun_shaft, scan_wave_a/b (a thick arc bulging to the front),
#   chain_shade (dark band under the chain, normal blend), road_shade_teal, road_glow_cyan / lime / orange.
const CYAN := Color(0.12, 0.85, 0.95)


func _generate() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		for letter in ["a", "b", "c"]: _flame(args[0], "talent_flame_tongue_" + letter)
		_chain(args[0])
		_shard(args[0])
	for row in [["a", 5.0], ["b", 37.0]]:
		_paint("talent_ice_track_" + row[0], Vector2i(96, 256), _ice.bind(row[1]))
		_paint("talent_scan_wave_" + row[0], Vector2i(384, 224), _scan.bind(row[1]))
	_paint("talent_sun_shaft", Vector2i(128, 384), _shaft)
	_paint("talent_chain_shade", Vector2i(64, 64), func(uv: Vector2) -> float: return 1.0 - smoothstep(0.45, 1.0, absf(uv.y * 2.0 - 1.0)), Color(0.02, 0.01, 0.01))
	_paint("talent_road_shade_teal", Vector2i(128, 128), _glow, Color(0.0, 0.14, 0.2))
	_paint("talent_road_glow_cyan", Vector2i(256, 256), _glow, CYAN)
	_paint("talent_road_glow_lime", Vector2i(256, 256), _glow, Color(0.5, 1.0, 0.12))
	_paint("talent_road_glow_orange", Vector2i(256, 256), _glow, Color(1.0, 0.4, 0.1))


func _source(folder: String, base_name: String) -> Image:
	var image := Image.load_from_file(folder.path_join(base_name + ".png"))
	image.convert(Image.FORMAT_RGBA8)
	return image


## Light on black -> the same light with alpha.
func _lit(c: Color) -> Color:
	var light := maxf(c.r, maxf(c.g, c.b))
	return Color(c.r / light, c.g / light, c.b / light, smoothstep(0.02, 0.12, light) * light) if light > 0.004 else Color(1.0, 0.4, 0.1, 0.0)


func _flame(folder: String, base_name: String) -> void:
	var image := _source(folder, base_name)
	image.resize(128, 256, Image.INTERPOLATE_LANCZOS)
	for y in image.get_height():
		for x in image.get_width(): image.set_pixel(x, y, _lit(image.get_pixel(x, y)))
	_save(image, base_name)


func _box(p: Vector2, half: Vector2, radius: float) -> float:
	var q := p.abs() - half + Vector2(radius, radius)
	return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - radius


func _heat_of(c: Color) -> float:
	return clampf((c.r - c.b - 0.16) / 0.4, 0.0, 1.0)


## Steel read from above at 11 px to 1: lifted so it is grey metal on dark asphalt, not a hole.
func _steel(c: Color, mask: float) -> Color:
	var grey := clampf(0.27 + c.get_luminance() * 1.65, 0.0, 0.92) # clearly lighter than the road, or only the glowing rim is seen
	return Color(grey * 0.98, grey * 0.94, grey * 0.96, mask).lerp(Color(minf(0.35 + c.r * 0.75, 1.0), c.g * 0.8 + 0.08, c.b * 0.6 + 0.05, mask), _heat_of(c))


func _chain(folder: String) -> void:
	var image := _source(folder, "talent_chain_link_thick")
	var heat := image.duplicate() as Image
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			var p := Vector2(x + 0.5, y + 0.5)
			var ring := maxf(_box(p - Vector2(255, 128), Vector2(182, 90), 78.0), -_box(p - Vector2(256, 129), Vector2(126, 37), 36.0))
			var bars := minf(_box(p - Vector2(43, 128), Vector2(100, 26), 24.0), _box(p - Vector2(469, 128), Vector2(100, 26), 24.0))
			image.set_pixel(x, y, _steel(c, 1.0 - smoothstep(-2.0, 1.0, minf(ring, bars))))
			var light := _lit(c)
			light.a *= _heat_of(c)
			heat.set_pixel(x, y, light)
	for row in [[image, ""], [heat, "_heat"]]:
		row[0] = row[0].get_region(Rect2i(0, 28, 512, 200))
		row[0].resize(256, 160, Image.INTERPOLATE_LANCZOS)
		_save(row[0], "talent_chain_link_thick" + row[1])


func _shard(folder: String) -> void:
	var image := _source(folder, "talent_chain_shard")
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			var r := Vector2(x - 116.0, y - 124.0).length()
			var ring := (1.0 - smoothstep(94.0, 100.0, r)) * smoothstep(30.0, 42.0, r)
			image.set_pixel(x, y, _steel(c, ring * smoothstep(0.035, 0.1, maxf(c.r, maxf(c.g, c.b)))))
	image.resize(128, 128, Image.INTERPOLATE_LANCZOS)
	_save(image, "talent_chain_shard")


## Two lines of ice along Y with cracks between them; breaks up at the ends so the pieces left on the road join.
func _ice(uv: Vector2, seed: float) -> float:
	var x := uv.x * 2.0 - 1.0
	var ends := smoothstep(0.0, 0.22, uv.y) * (1.0 - smoothstep(0.78, 1.0, uv.y))
	var light := 0.0
	for at in [-0.36, 0.36]:
		var wave: float = at + _warp.get_noise_2d(uv.y * 3.0, seed + at * 9.0) * 0.09
		light += exp(-pow((x - wave) / 0.17, 2.0)) * (0.75 + 0.5 * _cloud.get_noise_2d(uv.y * 5.0, seed + at * 3.0))
		light += exp(-pow((x - wave) / 0.4, 2.0)) * 0.22
	var crack := absf(_cloud.get_noise_2d(uv.x * 3.0 + seed, uv.y * 5.0))
	light += (1.0 - smoothstep(0.0, 0.07, crack)) * 0.4 * (1.0 - smoothstep(0.4, 0.8, absf(x)))
	return clampf(light, 0.0, 1.0) * ends * (1.0 - smoothstep(0.8, 1.0, absf(x)))


## One soft shaft of sunlight along Y, wider and weaker towards the bottom.
func _shaft(uv: Vector2) -> float:
	var x := uv.x * 2.0 - 1.0
	var half := lerpf(0.2, 0.62, uv.y)
	var light := exp(-pow(x / half, 2.0)) * (0.65 + 0.5 * _cloud.get_noise_2d(x / half * 1.6, uv.y * 0.6))
	return clampf(light, 0.0, 1.0) * smoothstep(0.0, 0.25, uv.y) * (1.0 - smoothstep(0.55, 1.0, uv.y)) * (1.0 - smoothstep(0.8, 1.0, absf(x)))


## A thick band of light bulging up (to the front): sharp outer lip, soft inside, fading at both ends.
func _scan(uv: Vector2, seed: float) -> float:
	var p := Vector2((uv.x - 0.5) * 384.0, uv.y * 224.0 - 250.0)
	var angle := atan2(p.x, -p.y)
	var r := p.length() + _warp.get_noise_2d(angle * 1.6, seed) * 16.0
	var inside := 215.0 - r # distance behind the lip
	if inside < -12.0: return 0.0
	var width := 52.0 + 26.0 * _warp.get_noise_2d(angle * 2.2, seed + 9.0)
	var puff := clampf(_cloud.get_noise_3d(p.x / 80.0, p.y / 80.0, seed) * 0.9 + 0.65, 0.0, 1.0)
	var light := exp(-pow(inside / (7.0 if inside < 0.0 else 16.0), 2.0)) * 0.6 + exp(-maxf(inside, 0.0) / width) * 0.75 * puff * smoothstep(-12.0, 0.0, inside)
	return clampf(light, 0.0, 1.0) * (1.0 - smoothstep(0.42, 0.82, absf(angle))) * smoothstep(0.0, 10.0, uv.y * 224.0)
