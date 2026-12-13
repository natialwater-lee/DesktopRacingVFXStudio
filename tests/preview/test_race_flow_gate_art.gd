extends RefCounted
# Race flow gate art drawn by tools/race_flow_gate_art_prep.gd (VFX batch 2, 2026-12-14): sizes, white-only, margins, and that
# the two strip tiles join left-right without a seam (the column pair across the seam repeats an interior pair exactly).

const TILES := ["res://assets/vfx/gate_light_film.png", "res://assets/vfx/gate_checker_tile.png"]
const CHIP := "res://assets/vfx/finish_checker_chip.png"
const TILE_SIZE := Vector2i(256, 68)
const CHIP_SIZE := Vector2i(32, 32)
const SHIFT := 192 # 3 periods of 64 px: column x and x - 192 sit at the same place in the pattern
const EPS := 1.0 / 255.0


static func run(t: TestAssert) -> void:
	for path in TILES:
		var image := _load(path)
		if image == null or image.get_size() != TILE_SIZE:
			t.expect_true(false, "%s is %s" % [path, str(TILE_SIZE)])
			continue
		t.expect_true(_white_only(image), "%s is white only (alpha carries the brightness)" % path)
		t.expect_true(_rows_clear(image, [0, 1, TILE_SIZE.y - 2, TILE_SIZE.y - 1]), "%s keeps a 2 px clear margin top and bottom" % path)
		t.expect_true(_seam_matches_interior(image), "%s: the columns across the left-right seam match the same pattern place inside" % path)
		t.expect_true(_seam_step_within_interior(image), "%s: the step across the seam is no larger than the steps inside" % path)
		t.expect_true(_max_alpha(image) <= 0.76 and _max_alpha(image) >= 0.5, "%s stays a faint film (alpha max 0.5..0.76)" % path)
	var chip := _load(CHIP)
	t.expect_true(chip != null and chip.get_size() == CHIP_SIZE, "finish checker chip is 32 x 32")
	if chip != null:
		t.expect_true(_white_only(chip), "finish checker chip is white only")
		t.expect_true(_rows_clear(chip, [0, 1, 30, 31]) and _columns_clear(chip, [0, 1, 30, 31]), "finish checker chip keeps a 2 px clear margin")
		t.expect_true(chip.get_pixel(16, 16).a >= 0.8, "finish checker chip has a bright body")


static func _load(path: String) -> Image:
	var image := Image.load_from_file(ProjectSettings.globalize_path(path))
	return image if image != null and not image.is_empty() else null


static func _white_only(image: Image) -> bool:
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			if absf(c.r - 1.0) > EPS or absf(c.g - 1.0) > EPS or absf(c.b - 1.0) > EPS:
				return false
	return true


static func _rows_clear(image: Image, rows: Array) -> bool:
	for y in rows:
		for x in image.get_width():
			if image.get_pixel(x, y).a > 0.0:
				return false
	return true


static func _columns_clear(image: Image, columns: Array) -> bool:
	for x in columns:
		for y in image.get_height():
			if image.get_pixel(x, y).a > 0.0:
				return false
	return true


static func _seam_matches_interior(image: Image) -> bool:
	# Joined copies put column 255 next to column 0. With a 64 px pattern, column 0 must equal column 192 and column 255
	# must equal column 63, so the pair (255 | 0) is the interior pair (63 | 64) or (191 | 192) again.
	var last := image.get_width() - 1
	for y in image.get_height():
		if absf(image.get_pixel(0, y).a - image.get_pixel(SHIFT, y).a) > EPS:
			return false
		if absf(image.get_pixel(last, y).a - image.get_pixel(last - SHIFT, y).a) > EPS:
			return false
	return true


static func _seam_step_within_interior(image: Image) -> bool:
	var last := image.get_width() - 1
	var interior := 0.0
	var seam := 0.0
	for y in image.get_height():
		for x in last:
			interior = maxf(interior, absf(image.get_pixel(x + 1, y).a - image.get_pixel(x, y).a))
		seam = maxf(seam, absf(image.get_pixel(0, y).a - image.get_pixel(last, y).a))
	return seam <= interior + EPS


static func _max_alpha(image: Image) -> float:
	var best := 0.0
	for y in image.get_height():
		for x in image.get_width():
			best = maxf(best, image.get_pixel(x, y).a)
	return best
