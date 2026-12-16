extends "res://tools/talent_v2_art_prep.gd"
# Art for the talent effects of VFX batch 4-C stage 2, second bundle (2026-12-16). Run:
#   godot --headless --path <studio> --script res://tools/talent_v3_art_prep_c.gd
# circuit_a / b / c (Engineer): glowing circuit on the car body, 1 px = 1 source px, front up: a = bonnet, b = cabin,
#   c = engine (its middle and the two pipes are orange). circuit_all = the three together, for one flash.
#   11 px are one screen px, so the lines are thick with a wide soft glow.
# final_lap_flag_*: the first flag art (Studio commit 56804c6) made shorter towards its front end (FLAG_LENGTH); the rear
#   half of the checker and its sheen fades to nothing. An already short picture is left alone.
# data_bit (white, tinted): a small soft square.
const SIZE := Vector2i(256, 512)
const BLUE := Color(0.12, 0.5, 1.0)
const FIRE := Color(1.0, 0.3, 0.05)
const FLAG_LENGTH := 0.55
const CORE := 7.0 # half width of a line, px
# Right half, px from the middle of the car; mirrored to the left.
const LINES := {
	"a": [[Vector2(26, -206), Vector2(26, -150), Vector2(64, -112), Vector2(64, -70)], [Vector2(76, -196), Vector2(76, -140)]],
	"b": [[Vector2(64, -70), Vector2(64, -30), Vector2(82, -8), Vector2(82, 44), Vector2(58, 68)], [Vector2(0, -44), Vector2(30, -18), Vector2(30, 34)]],
	"c": [[Vector2(58, 68), Vector2(58, 104), Vector2(82, 128), Vector2(82, 200)]],
}
const PADS := {"a": [Vector2(26, -206), Vector2(76, -140)], "b": [Vector2(82, 18), Vector2(30, 34)], "c": [Vector2(82, 200)]}
const ENGINE := [[Vector2(0, 92), Vector2(0, 150)], [Vector2(0, 112), Vector2(28, 112), Vector2(28, 150), Vector2(44, 172), Vector2(44, 216)]]


func _generate() -> void:
	for part in ["a", "b", "c"]: _circuit("talent_circuit_" + part, [part])
	_circuit("talent_circuit_all", ["a", "b", "c"])
	for part in ["body_l", "body_r", "sheen_l", "sheen_r", "spill"]: _short_flag("talent_final_lap_flag_" + part, part != "spill")
	_paint("talent_data_bit", Vector2i(48, 48), func(uv: Vector2) -> float:
		var p := (uv * 2.0 - Vector2.ONE).abs()
		var far := maxf(p.x, p.y)
		return clampf((1.0 - smoothstep(0.42, 0.56, far)) + (1.0 - smoothstep(0.4, 1.0, p.length())) * 0.35, 0.0, 1.0))


func _short_flag(base_name: String, fades: bool) -> void:
	var image := Image.load_from_file(ProjectSettings.globalize_path("res://assets/vfx/%s.png" % base_name))
	var used := image.get_used_rect()
	if used.size.y < image.get_height() * 0.6: return
	image.convert(Image.FORMAT_RGBA8)
	var flag := image.get_region(used)
	flag.resize(used.size.x, roundi(used.size.y * FLAG_LENGTH), Image.INTERPOLATE_LANCZOS)
	if fades:
		for y in flag.get_height():
			var keep := clampf(2.0 - 2.0 * (y + 1.0) / flag.get_height(), 0.0, 1.0)
			for x in flag.get_width():
				var color := flag.get_pixel(x, y)
				flag.set_pixel(x, y, Color(color, color.a * keep))
	var result := Image.create(image.get_width(), image.get_height(), false, Image.FORMAT_RGBA8)
	var head := image.get_height() * 195.0 / 768.0 # row of the front end of the flag: it stays where it was
	result.blit_rect(flag, Rect2i(Vector2i.ZERO, flag.get_size()), Vector2i(used.position.x, roundi(head - (head - used.position.y) * FLAG_LENGTH)))
	_save(result, base_name)


func _near(p: Vector2, lines: Array) -> float:
	var best := 1e6
	for line in lines:
		for i in line.size() - 1: best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])))
	return best


func _shine(far: float) -> float:
	return clampf(exp(-pow(far / CORE, 2.0)) + 0.5 * exp(-pow(far / 19.0, 2.0)), 0.0, 1.0)


func _circuit(base_name: String, parts: Array) -> void:
	var image := Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	for y in SIZE.y:
		for x in SIZE.x:
			var p := Vector2(absf(x + 0.5 - SIZE.x * 0.5), y + 0.5 - SIZE.y * 0.5)
			var blue := 0.0
			var fire := 0.0
			for part in parts:
				var far := _near(p, LINES[part])
				for pad in PADS[part]: far = minf(far, maxf(p.distance_to(pad) - 8.0, 0.0))
				blue = maxf(blue, _shine(far))
				if part == "c": fire = clampf(_shine(_near(p, ENGINE)) + 0.45 * exp(-pow(p.distance_to(Vector2(0, 130)) / 46.0, 2.0)), 0.0, 1.0)
			var light := maxf(blue, fire)
			var color := BLUE.lerp(FIRE, fire / maxf(blue + fire, 0.001))
			image.set_pixel(x, y, Color(color.lerp(Color.WHITE, 0.25 * pow(light, 3.0)), light))
	_save(image, base_name)
