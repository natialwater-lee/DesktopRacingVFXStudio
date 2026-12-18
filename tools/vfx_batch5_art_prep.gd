extends SceneTree
# VFX batch 5 "driving texture" art (GPT, white on pure black). Run:
#   godot --headless --path <studio> --script res://tools/vfx_batch5_art_prep.gd -- <folder with the GPT PNGs>
# Writes res://assets/vfx/<name>.png (white RGB, alpha = brightness) and prints checks.
# - drive_air_sheet_a / _b: the high-speed wind's wide air sheets (cropped to the sheet, 64 px wide).
# - drive_air_puff: the wind's rounded air puff particle (64 px wide).
# - slipstream_band: the slipstream tunnel band for LINK_STRIP. The GPT band does not tile top to bottom, so its middle
#   is cut out and its two ends are cross-faded into each other (seamless), then it is turned to run along +X (Line2D
#   maps U along the line). 256 x 64.
const OUT := "res://assets/vfx/"
const ALPHA_FLOOR := 0.02 # brightness below this is black (GPT black is not always 0)


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("Pass the folder that holds the GPT PNGs.")
		quit(1)
		return
	var src: String = args[0]
	_save(_fit_width(_crop(_alpha_from_brightness(_load(src, "drive_air_sheet_a.png"))), 64), "drive_air_sheet_a")
	_save(_fit_width(_crop(_alpha_from_brightness(_load(src, "drive_air_sheet_b.png"))), 64), "drive_air_sheet_b")
	_save(_fit_width(_crop(_alpha_from_brightness(_load(src, "drive_air_puff.png"))), 64), "drive_air_puff")
	var band := _crop(_alpha_from_brightness(_load(src, "slipstream_band.png")))
	var tiled := _seamless_vertical(band, 0.18, 0.30)
	tiled.resize(64, 256, Image.INTERPOLATE_LANCZOS)
	print("slipstream_band seam max alpha diff (row 0 vs last row): %.3f" % _seam_diff(tiled))
	tiled.rotate_90(CLOCKWISE)
	_save(tiled, "slipstream_band")
	quit(0)


func _load(folder: String, file_name: String) -> Image:
	var image := Image.load_from_file(folder.path_join(file_name))
	image.convert(Image.FORMAT_RGBA8)
	print("%s %dx%d" % [file_name, image.get_width(), image.get_height()])
	return image


## White RGB, alpha = brightness (black background becomes clear). RGB stays white where alpha is 0 so filtering does
## not darken the soft edges.
func _alpha_from_brightness(image: Image) -> Image:
	var out := Image.create(image.get_width(), image.get_height(), false, Image.FORMAT_RGBA8)
	for y in image.get_height():
		for x in image.get_width():
			var v := image.get_pixel(x, y).get_luminance()
			out.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf((v - ALPHA_FLOOR) / (1.0 - ALPHA_FLOOR), 0.0, 1.0)))
	return out


## Crops to the pixels with any alpha, plus a 2% margin so the softest edge is kept.
func _crop(image: Image) -> Image:
	var used := image.get_used_rect()
	var margin := int(maxf(used.size.x, used.size.y) * 0.02)
	used = used.grow(margin).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	print("  bbox %s" % str(used))
	return image.get_region(used)


func _fit_width(image: Image, width: int) -> Image:
	var height := maxi(1, int(round(float(image.get_height()) * width / image.get_width())))
	image.resize(width, height, Image.INTERPOLATE_LANCZOS)
	return image


## Cuts away the faded top and bottom (cut of the height each), then blends the last `overlap` of the kept part into its
## first rows so the strip repeats without a seam.
func _seamless_vertical(image: Image, cut: float, overlap: float) -> Image:
	var top := int(image.get_height() * cut)
	var kept := image.get_region(Rect2i(0, top, image.get_width(), image.get_height() - 2 * top))
	var blend := int(kept.get_height() * overlap)
	var height := kept.get_height() - blend
	var out := Image.create(kept.get_width(), height, false, Image.FORMAT_RGBA8)
	for y in height:
		for x in kept.get_width():
			var c := kept.get_pixel(x, y)
			if y < blend:
				var t := float(y) / blend
				c = kept.get_pixel(x, y + height).lerp(c, t)
			out.set_pixel(x, y, c)
	return out


func _save(image: Image, base_name: String) -> void:
	image.save_png(ProjectSettings.globalize_path(OUT + base_name + ".png"))
	print("wrote %s %dx%d" % [base_name, image.get_width(), image.get_height()])


func _seam_diff(image: Image) -> float:
	var worst := 0.0
	var last := image.get_height() - 1
	for x in image.get_width():
		worst = maxf(worst, absf(image.get_pixel(x, 0).a - image.get_pixel(x, last).a))
	return worst
