extends SceneTree
# Talent activation spark art (VFX batch 4-A, 2026-12-15), made by script (no GPT art). White / grey only: the Game tints the
# whole effect per talent (tint_rgb).
#   assets/vfx/talent_spark_star.png  (256 x 256): lens-flare glint, a long vertical and a shorter horizontal needle, two faint
#     diagonals, small hot core.
#   assets/vfx/talent_spark_blade.png (64 x 512): light blade, sharp at both ends, hot line with a soft body; front = top.
#   assets/vfx/talent_spark_comet.png / talent_spark_outline.png: white copies of the Pit Stop Ace launch line and the Rain Surfer
#     car outline (brightness kept in alpha).
# Run: godot --headless --path <studio> --script res://tools/talent_spark_prep.gd
const DIR := "res://assets/vfx/"


func _init() -> void:
	_draw("talent_spark_star", Vector2i(256, 256), _star)
	_draw("talent_spark_blade", Vector2i(64, 512), _blade)
	_whiten("talent_pit_stop_ace_launch_line", "talent_spark_comet")
	_whiten("talent_rain_surfer_neon_a", "talent_spark_outline")
	quit(0)


func _draw(name: String, size: Vector2i, alpha_at: Callable) -> void:
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			var p := (Vector2(x + 0.5, y + 0.5) - Vector2(size) * 0.5) / (Vector2(size) * 0.5)
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(alpha_at.call(p), 0.0, 1.0)))
	image.save_png(ProjectSettings.globalize_path(DIR + name + ".png"))
	print("%s %s" % [name, size])


# One needle: along = -1..1 on the needle's own length, across in the same units.
func _needle(along: float, across: float, length: float, width: float) -> float:
	var t := absf(along) / length
	if t >= 1.0: return 0.0
	var w := width * pow(1.0 - t, 1.6) + 0.004
	return pow(1.0 - t, 0.7) * exp(-pow(across / w, 2.0))


func _star(p: Vector2) -> float:
	var d := p.rotated(PI / 4.0)
	return _needle(p.y, p.x, 0.98, 0.095) + _needle(p.x, p.y, 0.78, 0.08) \
		+ 0.55 * _needle(d.x, d.y, 0.42, 0.04) + 0.55 * _needle(d.y, d.x, 0.42, 0.04) \
		+ 1.1 * exp(-pow(p.length() / 0.1, 2.0)) + 0.3 * exp(-pow(p.length() / 0.3, 2.0)) * clampf((1.0 - p.length()) * 3.0, 0.0, 1.0)


func _blade(p: Vector2) -> float:
	# widest a little behind the front tip (top)
	var t := (p.y + 1.0) * 0.5
	var body := pow(clampf(t / 0.25, 0.0, 1.0), 0.8) * pow(clampf((1.0 - t) / 0.75, 0.0, 1.0), 1.1)
	var hot := exp(-pow(p.x / (0.22 * body + 0.02), 2.0))
	var soft := 0.65 * exp(-pow(p.x / (0.55 * body + 0.02), 2.0))
	return body * (hot + soft) * 1.15


func _whiten(source: String, name: String) -> void:
	var image := Image.load_from_file(ProjectSettings.globalize_path(DIR + source + ".png"))
	image.convert(Image.FORMAT_RGBA8)
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, c.a * (0.25 * maxf(c.r, maxf(c.g, c.b)) + 0.75 * minf(c.r, minf(c.g, c.b)) * 1.1 + 0.1)))
	image.save_png(ProjectSettings.globalize_path(DIR + name + ".png"))
	print("%s %s" % [name, image.get_size()])
