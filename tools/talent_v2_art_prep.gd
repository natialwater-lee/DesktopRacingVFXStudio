extends SceneTree
# Soft art for the talent effects of VFX batch 4-A v2 (2026-12-16), mist and streaks white so every talent tints them. Run:
#   godot --headless --path <studio> --script res://tools/talent_v2_art_prep.gd
# Painted from noise: energy_mist_a/b (round soft cloud), energy_streak_a/b/c (thick wavy band of energy along Y, soft ends).
# road_glow_*: wide soft light. air_wave_a/b: pushed air. light_beam: straight light. wake_arm_l/r: one arm of a bow wave, apex at the top. Made from existing blue art: bolt_red_a..e and bolt_blue_a..e (electric arcs, white core).
const OUT := "res://assets/vfx/"
const BOLTS := [["talent_bolt_red_a", "super_booster_bolt", Rect2(0, 0, 1, 1)],
	["talent_bolt_red_b", "talent_energy_conversion_rear_arc_a", Rect2(0, 0, 0.5, 1)], ["talent_bolt_red_c", "talent_energy_conversion_rear_arc_a", Rect2(0.5, 0, 0.5, 1)],
	["talent_bolt_red_d", "talent_energy_conversion_rear_arc_b", Rect2(0, 0, 0.5, 1)], ["talent_bolt_red_e", "talent_energy_conversion_rear_arc_b", Rect2(0.5, 0, 0.5, 1)]]

var _cloud := FastNoiseLite.new()
var _warp := FastNoiseLite.new()


func _init() -> void:
	_cloud.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_cloud.fractal_octaves = 4
	_cloud.frequency = 1.0
	_warp.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_warp.fractal_octaves = 2
	_warp.frequency = 1.0
	_paint("talent_energy_mist_a", Vector2i(256, 256), _mist.bind(3.0))
	_paint("talent_energy_mist_b", Vector2i(256, 256), _mist.bind(41.0))
	_paint("talent_energy_streak_a", Vector2i(128, 512), _streak.bind(7.0))
	_paint("talent_energy_streak_b", Vector2i(128, 512), _streak.bind(23.0))
	_paint("talent_energy_streak_c", Vector2i(128, 512), _streak.bind(61.0))
	# A TEXTURED_SPRITE takes no colour, so the soft road glow comes in the talent's colour.
	_paint("talent_road_glow_gold", Vector2i(256, 256), _glow, Color(1.0, 0.72, 0.28))
	_paint("talent_road_glow_red", Vector2i(256, 256), _glow, Color(1.0, 0.16, 0.12))
	_paint("talent_road_glow_white", Vector2i(256, 256), _glow, Color(0.86, 0.93, 1.0))
	_paint("talent_road_glow_yellow", Vector2i(256, 256), _glow, Color(1.0, 0.86, 0.16))
	_paint("talent_road_glow_blue", Vector2i(256, 256), _glow, Color(0.2, 0.5, 1.0))
	_paint("talent_air_wave_a", Vector2i(192, 384), _air_wave.bind(5.0))
	_paint("talent_air_wave_b", Vector2i(192, 384), _air_wave.bind(33.0))
	_paint("talent_wake_arm_l", Vector2i(384, 384), func(uv: Vector2) -> float: return _wake_arm(Vector2(1.0 - uv.x, uv.y)))
	_paint("talent_wake_arm_r", Vector2i(384, 384), _wake_arm)
	_paint("talent_light_beam", Vector2i(128, 512), _beam)
	for row in BOLTS:
		_bolt(row[0], row[1], row[2])
		_bolt(str(row[0]).replace("red", "blue"), row[1], row[2], false)
	quit()


## uv 0..1 -> light 0..1.
func _mist(uv: Vector2, seed: float) -> float:
	var p := uv * 2.0 - Vector2.ONE
	var bend := Vector2(_warp.get_noise_2d(uv.x * 2.2 + seed, uv.y * 2.2), _warp.get_noise_2d(uv.x * 2.2, uv.y * 2.2 + seed)) * 0.35
	var fall := 1.0 - smoothstep(0.1, 0.95, (p + bend * 0.6).length())
	var puff := clampf(_cloud.get_noise_3d((uv.x + bend.x) * 2.6, (uv.y + bend.y) * 2.6, seed) * 0.9 + 0.55, 0.0, 1.0)
	return fall * lerpf(0.35, 1.0, puff) * (1.0 - smoothstep(0.85, 1.0, p.length()))


## A crescent of pushed air bulging to the left (-x): soft cloudy body, brighter outer lip. Turned 180 degrees for the right side.
func _air_wave(uv: Vector2, seed: float) -> float:
	var y := uv.y * 2.0 - 1.0
	var lip := 0.16 + 0.55 * y * y + _warp.get_noise_2d(uv.y * 2.5, seed) * 0.06 # x of the outer lip, 0..1
	var inside := uv.x - lip
	if inside < -0.08: return 0.0
	var taper := pow(clampf(1.0 - absf(y), 0.0, 1.0), 0.7)
	var edge := exp(-pow(inside / 0.07, 2.0)) * 0.85
	var puff := clampf(_cloud.get_noise_3d(uv.x * 4.0, uv.y * 6.0, seed) * 0.9 + 0.55, 0.0, 1.0)
	var body := exp(-maxf(inside, 0.0) / 0.3) * 0.95 * puff * smoothstep(-0.05, 0.02, inside)
	return clampf(edge * (0.6 + 0.4 * puff) + body, 0.0, 1.0) * taper * (1.0 - smoothstep(0.85, 1.0, uv.x))


## The right arm of a bow wave: starts at the top left (the bow), runs down to the right. Sharp bright outer lip, soft foam inside.
func _wake_arm(uv: Vector2) -> float:
	var inside := 0.1 + 0.8 * pow(uv.y, 0.85) + _warp.get_noise_2d(uv.y * 3.0, 17.0) * 0.05 - uv.x
	var ends := smoothstep(0.0, 0.07, uv.y) * (1.0 - smoothstep(0.5, 1.0, uv.y))
	var foam := clampf(_cloud.get_noise_3d(uv.x * 5.0, uv.y * 5.0, 71.0) * 0.9 + 0.55, 0.0, 1.0)
	var lip := exp(-pow(inside / 0.07, 2.0))
	var body := exp(-maxf(inside, 0.0) / 0.26) * 1.1 * foam * smoothstep(-0.03, 0.02, inside)
	return clampf(lip + body, 0.0, 1.0) * ends * smoothstep(0.0, 0.06, uv.x) * (1.0 - smoothstep(0.92, 1.0, uv.x))


## A straight beam of light along Y: hot thin core, soft thick edge, long tapered ends.
func _beam(uv: Vector2) -> float:
	var x := absf(uv.x * 2.0 - 1.0)
	var ends := smoothstep(0.0, 0.22, uv.y) * (1.0 - smoothstep(0.7, 1.0, uv.y))
	return clampf(exp(-pow(x / 0.16, 2.0)) * 0.75 + exp(-pow(x / 0.42, 2.0)) * 0.45, 0.0, 1.0) * ends * (1.0 - smoothstep(0.85, 1.0, x))


## A wide soft glow, slightly cloudy so it looks like light on asphalt.
func _glow(uv: Vector2) -> float:
	var d := (uv * 2.0 - Vector2.ONE).length()
	return pow(clampf(1.0 - d, 0.0, 1.0), 1.4) * (0.9 + 0.2 * _cloud.get_noise_2d(uv.x * 3.0, uv.y * 3.0))


## Three strands winding around each other inside a soft thick body.
func _streak(uv: Vector2, seed: float) -> float:
	var x := uv.x * 2.0 - 1.0
	var ends := smoothstep(0.0, 0.3, uv.y) * (1.0 - smoothstep(0.55, 1.0, uv.y))
	var spine := _warp.get_noise_2d(uv.y * 2.4, seed) * 0.35
	var body := exp(-pow((x - spine) / 0.34, 2.0)) * 0.42
	var light := 0.0
	for i in 3:
		var at := spine + sin(uv.y * TAU * (1.1 + 0.3 * i) + seed + i * 2.1) * 0.26 + _warp.get_noise_2d(uv.y * 5.0, seed + i * 9.0) * 0.25
		var width := 0.075 + 0.05 * (_warp.get_noise_2d(uv.y * 4.0, seed - i * 5.0) + 0.5)
		light += exp(-pow((x - at) / width, 2.0)) * (0.6 + 0.4 * _cloud.get_noise_2d(uv.y * 6.0, seed + i * 3.0))
	return clampf(body + light * 0.75, 0.0, 1.0) * ends * (1.0 - smoothstep(0.8, 1.0, absf(x)))


func _paint(base_name: String, size: Vector2i, light_at: Callable, color := Color.WHITE) -> void:
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			image.set_pixel(x, y, Color(color, light_at.call(Vector2((x + 0.5) / size.x, (y + 0.5) / size.y))))
	_save(image, base_name)


func _bolt(base_name: String, source: String, part: Rect2, red := true) -> void:
	var image := Image.load_from_file(ProjectSettings.globalize_path(OUT + source + ".png"))
	image.convert(Image.FORMAT_RGBA8)
	var full := Vector2(image.get_size())
	image = image.get_region(Rect2i(Vector2i(part.position * full), Vector2i(part.size * full)))
	image = image.get_region(image.get_used_rect())
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			if not red:
				image.set_pixel(x, y, Color(c, c.a * lerpf(0.75, 1.0, c.r)))
				continue
			# white hot core (the pictures are white in the middle, blue at the edge), softer edge
			image.set_pixel(x, y, Color(1.0, lerpf(0.55, 1.0, c.r), lerpf(0.5, 1.0, c.r), c.a * lerpf(0.75, 1.0, c.r)))
	_save(image, base_name)


func _save(image: Image, base_name: String) -> void:
	image.save_png(ProjectSettings.globalize_path(OUT + base_name + ".png"))
	print("wrote ", base_name, " ", image.get_size())
