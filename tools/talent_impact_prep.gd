extends SceneTree
# Talent activation impact art (VFX batch 1, 2026-12-14, 지훈 12-14 redesign), drawn by script (no GPT art):
#   assets/vfx/talent_impact_hex_disc.png (512 x 512): a white hexagon grid filling a disc, thick lines so it reads at race
#     size (cell 64 px flat to flat, line 14 px; drawn x1.56 in the preset = cell ~9 screen px, line ~2 screen px), soft
#     halo on the lines, faint cell fill, fading out over the outer 20 % of the radius.
#   assets/vfx/talent_impact_aura.png (256 x 256): soft white radial glow (Gaussian, 0 at the edge) for the car aura.
# White / grey only: the Game tints the whole effect with tint_rgb. Run:
#   godot --headless --path <studio> --script res://tools/talent_impact_prep.gd
const HEX_OUT := "res://assets/vfx/talent_impact_hex_disc.png"
const AURA_OUT := "res://assets/vfx/talent_impact_aura.png"
const HEX_SIZE := 512
const APOTHEM := 32.0 # flat-to-flat 64 px
const LINE_HALF := 7.0
const HALO := 7.0


func _init() -> void:
	_hex_disc()
	_aura()
	quit(0)


func _hex_disc() -> void:
	var image := Image.create(HEX_SIZE, HEX_SIZE, false, Image.FORMAT_RGBA8)
	var center := Vector2(HEX_SIZE, HEX_SIZE) * 0.5
	var radius := HEX_SIZE * 0.5 - 4.0
	var s := APOTHEM * 2.0 / sqrt(3.0) # centre to vertex, flat-top
	var normals := [Vector2(0.0, 1.0), Vector2(cos(PI / 6.0), sin(PI / 6.0)), Vector2(cos(5.0 * PI / 6.0), sin(5.0 * PI / 6.0))]
	for y in HEX_SIZE:
		for x in HEX_SIZE:
			var p := Vector2(x + 0.5, y + 0.5) - center
			var r := p.length()
			if r >= radius:
				continue
			# Nearest flat-top hex centre (axial, cube rounding).
			var q := (2.0 / 3.0 * p.x) / s
			var rr := (-1.0 / 3.0 * p.x + sqrt(3.0) / 3.0 * p.y) / s
			var cube := _cube_round(Vector3(q, rr, -q - rr))
			var hex_center := Vector2(s * 1.5 * cube.x, s * sqrt(3.0) * (cube.y + cube.x * 0.5))
			var local := p - hex_center
			var reach := 0.0
			for n in normals:
				reach = maxf(reach, absf(local.dot(n)))
			var edge := absf(APOTHEM - reach)
			var line := clampf(LINE_HALF + 0.5 - edge, 0.0, 1.0)
			var halo := 0.35 * exp(-pow(maxf(edge - LINE_HALF, 0.0) / HALO, 2.0))
			var alpha := maxf(maxf(line, halo), 0.08)
			alpha *= clampf((radius - r) / (radius * 0.2), 0.0, 1.0)
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	image.save_png(ProjectSettings.globalize_path(HEX_OUT))
	print("HEX_DISC %dx%d" % [HEX_SIZE, HEX_SIZE])


func _cube_round(c: Vector3) -> Vector3:
	var r := Vector3(round(c.x), round(c.y), round(c.z))
	var d := (r - c).abs()
	if d.x > d.y and d.x > d.z:
		r.x = -r.y - r.z
	elif d.y > d.z:
		r.y = -r.x - r.z
	else:
		r.z = -r.x - r.y
	return r


func _aura() -> void:
	var size := 256
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half := size * 0.5
	for y in size:
		for x in size:
			var r := Vector2(x + 0.5 - half, y + 0.5 - half).length() / half
			var alpha := 0.0 if r >= 1.0 else exp(-3.0 * r * r) * clampf((1.0 - r) / 0.25, 0.0, 1.0)
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	image.save_png(ProjectSettings.globalize_path(AURA_OUT))
	print("AURA %dx%d" % [size, size])
