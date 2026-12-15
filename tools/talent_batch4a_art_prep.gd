extends SceneTree
# Art of VFX batch 4-A (2026-12-15): Wheel to Wheel, Solo Run, Shockwave, Sandwich Escape, Drift Master. Run:
#   godot --headless --path <studio> --script res://tools/talent_batch4a_art_prep.gd -- <folder with the 7 GPT PNGs>
#   godot --headless --path <studio> --script res://tools/talent_batch4a_art_prep.gd -- once   (ONCE, on the 11-25 Drift Master tails and
#     the 11-26 Wheel to Wheel spark fans: tails fade sooner, fans turn orange)
# GPT art is opaque on black: it is cropped to its content, shrunk, and black becomes transparency (alpha = brightest channel),
# which looks the same when drawn additively. The Game shows 11 source px as 1 screen px, so hair lines would vanish: every
# picture gets a blurred copy of itself added until a line is LINE_SOURCE_PX wide in the size the preset draws it.
# One-sided pictures (their right side) are also written mirrored as _l: a preset cannot flip (scale > 0).
const OUT := "res://assets/vfx/"
const LINE_SOURCE_PX := 19.0 # ~1.7 screen px
# name -> [texture size, size drawn by the preset (source px), blurred copy gain, sharp copy gain, mirrored copy too, square crop, (line width x)]
const ART := {
	"talent_wheel_to_wheel_pressure_arc": [Vector2i(256, 512), Vector2(130, 480), 4.5, 1.5, true, false, 1.7],
	"talent_solo_run_strands": [Vector2i(128, 512), Vector2(140, 760), 2.2, 1.3, true, false],
	"talent_solo_run_road_lines": [Vector2i(128, 512), Vector2(230, 760), 4.5, 1.5, false, false],
	"talent_shockwave_ground_rings": [Vector2i(512, 512), Vector2(700, 700), 4.0, 1.6, false, true],
	"talent_shockwave_broken_ring_a": [Vector2i(512, 512), Vector2(520, 520), 0.9, 1.1, false, true],
	"talent_shockwave_broken_ring_b": [Vector2i(512, 512), Vector2(520, 520), 0.9, 1.1, false, true],
	"talent_sandwich_escape_side_beam": [Vector2i(128, 512), Vector2(230, 760), 0.8, 1.0, true, false]}
const PINK := Color(1.0, 0.32, 0.78)


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("Pass the folder that holds the GPT PNGs, or once.")
		quit(1)
		return
	if args[0] == "once":
		for base_name in ["talent_drift_master_neon_tail", "talent_drift_master_tail_haze"]: _trim(base_name)
		for base_name in ["talent_wheel_to_wheel_spark_fan_l", "talent_wheel_to_wheel_spark_fan_r"]: _orange(base_name)
		quit(0)
		return
	for base_name in ART: _gpt(args[0], base_name)
	_shade()
	_paint("talent_flow_glint", Vector2i(64, 256), Color.WHITE, _glint)
	_paint("talent_drift_master_wheel_ring", Vector2i(64, 128), PINK, _wheel_ring)
	quit(0)


func _gpt(folder: String, base_name: String) -> void:
	var row: Array = ART[base_name]
	var size: Vector2i = row[0]
	var image := Image.load_from_file(folder.path_join(base_name + ".png"))
	image.convert(Image.FORMAT_RGB8)
	var box := _content(image)
	if row[5]: # rings: square around the middle of the content
		var half := maxi(box.size.x, box.size.y) / 2
		box = Rect2i(box.get_center() - Vector2i(half, half), Vector2i(half, half) * 2)
	box = box.grow(12)
	var crop := Image.create(box.size.x, box.size.y, false, Image.FORMAT_RGB8) # black outside the picture
	var inside := box.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	crop.blit_rect(image, inside, inside.position - box.position)
	var sharp := crop.duplicate() as Image
	sharp.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
	var line: Vector2 = Vector2(size) / (row[1] as Vector2) * LINE_SOURCE_PX * 0.5 * (row[6] if row.size() > 6 else 1.0)
	var soft := crop
	soft.resize(maxi(roundi(size.x / line.x), 4), maxi(roundi(size.y / line.y), 4), Image.INTERPOLATE_LANCZOS)
	soft.resize(size.x, size.y, Image.INTERPOLATE_CUBIC)
	var out := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			var a := sharp.get_pixel(x, y)
			var b := soft.get_pixel(x, y)
			var edge := clampf(minf(minf(x, size.x - 1 - x), minf(y, size.y - 1 - y)) / 5.0, 0.0, 1.0)
			out.set_pixel(x, y, _lit((a.r * row[3] + b.r * row[2]) * edge, (a.g * row[3] + b.g * row[2]) * edge, (a.b * row[3] + b.b * row[2]) * edge))
	if row[4]:
		_save(out, base_name + "_r")
		out.flip_x()
		_save(out, base_name + "_l")
	else:
		_save(out, base_name)
	print("  crop %s of %s" % [box, image.get_size()])


## Light on black -> colour with transparency.
func _lit(r: float, g: float, b: float) -> Color:
	var a := maxf(r, maxf(g, b))
	if a < 0.012: return Color(1.0, 1.0, 1.0, 0.0)
	return Color(minf(r / a, 1.0), minf(g / a, 1.0), minf(b / a, 1.0), minf(a, 1.0))


func _content(image: Image) -> Rect2i:
	var small := image.duplicate() as Image
	small.resize(image.get_width() / 4, image.get_height() / 4, Image.INTERPOLATE_LANCZOS)
	var low := Vector2i(99999, 99999)
	var high := Vector2i.ZERO
	for y in small.get_height():
		for x in small.get_width():
			var c := small.get_pixel(x, y)
			if maxf(c.r, maxf(c.g, c.b)) > 0.06:
				low = Vector2i(mini(low.x, x), mini(low.y, y))
				high = Vector2i(maxi(high.x, x + 1), maxi(high.y, y + 1))
	return Rect2i(low * 4, (high - low) * 4)


## Dark wide copy of broken ring a (normal blend): keeps the blue pieces readable on a bright road.
func _shade() -> void:
	var ring := Image.load_from_file(ProjectSettings.globalize_path(OUT + "talent_shockwave_broken_ring_a.png"))
	var soft := ring.duplicate() as Image
	soft.resize(40, 40, Image.INTERPOLATE_LANCZOS)
	soft.resize(512, 512, Image.INTERPOLATE_CUBIC)
	for y in 512:
		for x in 512: soft.set_pixel(x, y, Color(0.01, 0.03, 0.12, clampf(soft.get_pixel(x, y).a * 1.7, 0.0, 0.8)))
	_save(soft, "talent_shockwave_broken_ring_shade")


func _paint(base_name: String, size: Vector2i, color: Color, light_at: Callable) -> void:
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			var light: float = light_at.call((Vector2(x + 0.5, y + 0.5) / Vector2(size)) * 2.0 - Vector2.ONE)
			var c := color.lerp(Color.WHITE, clampf(light - 0.75, 0.0, 1.0) * 1.6)
			image.set_pixel(x, y, Color(c.r, c.g, c.b, clampf(light, 0.0, 1.0)))
	_save(image, base_name)


## Streak with a bright head at the top and a long tail.
func _glint(p: Vector2) -> float:
	var t := (p.y + 1.0) * 0.5
	var along := smoothstep(0.02, 0.22, t) * pow(1.0 - t, 1.1) * 1.35
	var width := lerpf(0.42, 0.2, t)
	return along * (exp(-pow(p.x / (width * 0.45), 2.0)) + 0.35 * exp(-pow(p.x / width, 2.0))) * clampf((1.0 - absf(p.x)) * 4.0, 0.0, 1.0)


## Rear wheel from above: a flat upright oval of light.
func _wheel_ring(p: Vector2) -> float:
	var r := (p / Vector2(0.62, 0.72)).length()
	return (exp(-pow((r - 1.0) / 0.2, 2.0)) * 1.1 + 0.4 * exp(-pow((r - 1.0) / 0.5, 2.0))) * clampf((1.0 - maxf(absf(p.x), absf(p.y))) * 5.0, 0.0, 1.0)


## The rear 40 % of a tail texture fades sooner.
func _trim(base_name: String) -> void:
	var image := Image.load_from_file(ProjectSettings.globalize_path(OUT + base_name + ".png"))
	image.convert(Image.FORMAT_RGBA8)
	var h := image.get_height()
	for y in h:
		var keep := 1.0 - smoothstep(0.55, 0.92, float(y) / h)
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			image.set_pixel(x, y, Color(c.r, c.g, c.b, c.a * keep))
	_save(image, base_name)


## Lemon sparks -> orange ones (white-hot parts stay bright).
func _orange(base_name: String) -> void:
	var image := Image.load_from_file(ProjectSettings.globalize_path(OUT + base_name + ".png"))
	image.convert(Image.FORMAT_RGBA8)
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			image.set_pixel(x, y, Color(c.r, c.g * 0.68, c.b * 0.35, c.a))
	_save(image, base_name)


func _save(image: Image, base_name: String) -> void:
	image.save_png(ProjectSettings.globalize_path(OUT + base_name + ".png"))
	print("wrote %s %s" % [base_name, image.get_size()])
