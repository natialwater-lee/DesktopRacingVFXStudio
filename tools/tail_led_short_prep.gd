extends SceneTree
# VFX batch 1 (2026-12-14, 지훈): tail lights become two short LEDs, one per rear corner, a third of the old bar each.
# Cut from assets/vfx/tail_led_bar.png (256 x 64, bar x 30..226): the left end x 0..63 and the right end x 194..256 are
# joined, so the short bar keeps both rounded ends and its glow (bar about 65 px, two LED cells). Writes
# assets/vfx/tail_led_short.png (125 x 64). Run:
#   godot --headless --path <studio> --script res://tools/tail_led_short_prep.gd
const SOURCE := "res://assets/vfx/tail_led_bar.png"
const OUT := "res://assets/vfx/tail_led_short.png"
const LEFT_END := 63
const RIGHT_START := 194


func _init() -> void:
	var source := Image.load_from_file(ProjectSettings.globalize_path(SOURCE))
	source.convert(Image.FORMAT_RGBA8)
	var right_width := source.get_width() - RIGHT_START
	var out := Image.create(LEFT_END + right_width, source.get_height(), false, Image.FORMAT_RGBA8)
	out.blit_rect(source, Rect2i(0, 0, LEFT_END, source.get_height()), Vector2i.ZERO)
	out.blit_rect(source, Rect2i(RIGHT_START, 0, right_width, source.get_height()), Vector2i(LEFT_END, 0))
	out.save_png(ProjectSettings.globalize_path(OUT))
	print("TAIL_LED_SHORT %dx%d" % [out.get_width(), out.get_height()])
	quit(0)
