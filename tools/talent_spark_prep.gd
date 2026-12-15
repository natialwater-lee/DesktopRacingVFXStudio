extends SceneTree
# Talent activation spark art (VFX batch 4-A, 2026-12-15, draft E), made by script (no GPT art). White only: the Game tints the
# whole effect per talent (tint_rgb).
#   assets/vfx/talent_spark_star.png (256 x 256): glint with a long vertical and a shorter horizontal needle and a hot core.
#   assets/vfx/talent_spark_bar.png  (128 x 64): soft light band across the car, bright front edge (top), fading tail.
#   assets/vfx/talent_spark_sweep_1..4.png (192 x 320, SCALE source px per texel): one car outline cut into four overlapping
#     steps by the distance from the driver's seat, each step with its front and rear part. Lit 1 -> 4, the light runs from the
#     seat to the nose and the tail at once.
# Run: godot --headless --path <studio> --script res://tools/talent_spark_prep.gd [-- thick]   (thick = drafts E3 / E4)
const DIR := "res://assets/vfx/"
const SEAT_Y := -75.0 # source px, about a third of the car from the nose; one value for every car
const SCALE := 2.2
const HALF := Vector2(104.0, 236.0) # outline half size, source px
var line := 9.0 # hot line half width, source px (11 = 1 screen px)
var step := 0


func _init() -> void:
	if "thick" in OS.get_cmdline_user_args(): line = 17.0
	_draw("talent_spark_star", Vector2i(256, 256), _star)
	_draw("talent_spark_bar", Vector2i(128, 64), _bar)
	for i in 4:
		step = i
		_draw("talent_spark_sweep_%d" % (i + 1), Vector2i(192, 320), _sweep)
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
	return _needle(p.y, p.x, 0.98, 0.12) + _needle(p.x, p.y, 0.86, 0.11) \
		+ 0.6 * _needle(d.x, d.y, 0.45, 0.06) + 0.6 * _needle(d.y, d.x, 0.45, 0.06) \
		+ 1.1 * exp(-pow(p.length() / 0.15, 2.0)) + 0.35 * exp(-pow(p.length() / 0.35, 2.0)) * clampf((1.0 - p.length()) * 3.0, 0.0, 1.0)


func _bar(p: Vector2) -> float:
	var y := p.y - 0.35 * p.x * p.x # bowed: the middle leads
	var along := exp(-pow((y + 0.45) / 0.16, 2.0)) if y < -0.45 else exp(-pow((y + 0.45) / 0.55, 2.0))
	return along * pow(clampf(1.0 - p.x * p.x, 0.0, 1.0), 0.8) * clampf((1.0 - absf(p.y)) * 6.0, 0.0, 1.0)


func _sweep(p: Vector2) -> float:
	var s := p * Vector2(96.0, 160.0) * SCALE
	# rounded body, a little narrower at the nose
	var half := Vector2(HALF.x * lerpf(0.84, 1.0, clampf((s.y + HALF.y) / 170.0, 0.0, 1.0)), HALF.y)
	var q := s.abs() - half + Vector2.ONE * 62.0
	var d := absf(Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - 62.0)
	var light := exp(-pow(d / line, 2.0)) + 0.4 * exp(-pow(d / (line * 2.6), 2.0))
	# 0 at the seat, 1 at the nose and at the tail
	var away := (SEAT_Y - s.y) / (HALF.y + SEAT_Y) if s.y < SEAT_Y else (s.y - SEAT_Y) / (HALF.y - SEAT_Y)
	var width := 1.0 / 3.0 # neighbours overlap to a constant sum
	return light * clampf(1.0 - absf(minf(away, 1.0) - step * width) / width, 0.0, 1.0)
