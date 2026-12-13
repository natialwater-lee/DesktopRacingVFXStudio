extends SceneTree
# Prepares the GPT art for VFX batch 1 (2026-12-13: standard boost plasma ignition, LED tail lights, talent activation
# impact). Run:
#   godot --headless --path <studio> --script res://tools/vfx_batch1_art_prep.gd -- <folder with the GPT PNGs>
# (originals stay in C:\GodotProjects\art_inbox\vfx-batch1, outside the repos). Writes res://assets/vfx/<name>.png and
# prints checks: size against the art request, real alpha (no baked checkerboard: coverage of alpha > 0.98 must stay
# small), 2 px border, and for the impact art (tinted by the Game's tint_rgb) that no pixel carries colour.
# Requests: docs/handoffs/2026-12-13-*-gpt-art-request.md
const OUT := "res://assets/vfx/"
const FILES := {
	"booster_plasma_core": Vector2i(64, 320), "booster_jet_plasma": Vector2i(96, 384), "booster_plasma_ember": Vector2i(64, 128),
	"tail_led_bar": Vector2i(256, 64), "tail_led_dot": Vector2i(64, 64), "tail_road_glow": Vector2i(256, 192),
	"tail_light_streak": Vector2i(32, 128),
	"talent_impact_hex_ring": Vector2i(512, 512), "talent_impact_ember": Vector2i(64, 64), "talent_impact_scan_line": Vector2i(512, 48),
}
const GREY_ONLY := ["talent_impact_hex_ring", "talent_impact_ember", "talent_impact_scan_line"]


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("Pass the folder that holds the GPT PNGs.")
		quit(1)
		return
	var problems := 0
	for base_name in FILES:
		var image := Image.load_from_file(String(args[0]).path_join(base_name + ".png"))
		if image == null:
			print("MISSING ", base_name)
			problems += 1
			continue
		image.convert(Image.FORMAT_RGBA8)
		var notes: Array[String] = []
		if image.get_size() != FILES[base_name]:
			notes.append("size %s, request %s" % [image.get_size(), FILES[base_name]])
		var opaque := 0
		var max_sat := 0.0
		for y in image.get_height():
			for x in image.get_width():
				var c := image.get_pixel(x, y)
				if c.a > 0.98: opaque += 1
				if c.a > 0.05: max_sat = maxf(max_sat, absf(c.r - c.g) + absf(c.g - c.b))
		if opaque > image.get_width() * image.get_height() * 0.5:
			notes.append("over half the pixels are opaque (baked background?)")
		if GREY_ONLY.has(base_name) and max_sat > 0.03:
			notes.append("colour in tint art (max channel spread %.2f)" % max_sat)
		problems += notes.size()
		_save(_cleared(image), base_name)
		print("%s %s alpha max %.2f bbox %s %s" % ["OK " if notes.is_empty() else "CHECK", base_name, _alpha_max(image), image.get_used_rect(), ", ".join(notes)])
	print("VFX_BATCH1_ART_PREP problems=%d" % problems)
	quit(0 if problems == 0 else 1)


## Zeroes the 2 px border (a faint edge alpha would show as a frame when scaled).
func _cleared(image: Image) -> Image:
	var w := image.get_width()
	var h := image.get_height()
	for y in h:
		for x in w:
			if x < 2 or y < 2 or x >= w - 2 or y >= h - 2:
				var c := image.get_pixel(x, y)
				image.set_pixel(x, y, Color(c.r, c.g, c.b, 0.0))
	return image


func _save(image: Image, base_name: String) -> void:
	image.save_png(ProjectSettings.globalize_path(OUT + base_name + ".png"))


func _alpha_max(image: Image) -> float:
	var m := 0.0
	for y in image.get_height():
		for x in image.get_width():
			m = maxf(m, image.get_pixel(x, y).a)
	return m
