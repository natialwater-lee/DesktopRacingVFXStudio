extends SceneTree
# Race flow gate art (VFX batch 2, 2026-12-14, 지훈: drawn by script, not GPT; v1 art request items 2 / 3 / 5):
#   assets/vfx/gate_light_film.png (256 x 68): the faint hologram film across the finish line. One soft scan line along the
#     middle + 4 faint ribs, inside a soft band. Tiles left-right (period 64 px, the whole width is 4 periods).
#   assets/vfx/gate_checker_tile.png (256 x 68): checker light on the film, 32 px cells, 2 rows x 8 cells, dim cells faint (not
#     empty), two bright cells dimmer (hologram flicker). Tiles left-right: the row alternates across the seam.
#   assets/vfx/finish_checker_chip.png (32 x 32): a small checker chip particle (22 px square, soft 2 px edge, brighter top-left).
# Race size: the film and the tile show ~24 px wide (scale ~0.094), so every line is >= 16 px on the canvas (>= 1.5 screen px).
# White / grey only (RGB white, the alpha carries the brightness): the Game tints them with tint_rgb. 2 px alpha-0 margin top
# and bottom (left / right none on the tiles: they join). Run:
#   godot --headless --path <studio> --script res://tools/race_flow_gate_art_prep.gd
const FILM_OUT := "res://assets/vfx/gate_light_film.png"
const CHECKER_OUT := "res://assets/vfx/gate_checker_tile.png"
const CHIP_OUT := "res://assets/vfx/finish_checker_chip.png"
const TILE_W := 256
const TILE_H := 68
const MARGIN := 2
const PERIOD := 64.0 # film ribs and checker pairs: 4 periods across the tile
const CELL := 32.0
# Irregular cells (column, row) -> brightness. Kept off columns 0, 1, 6 and 7 so the seam test can compare them.
const DIM_CELLS := {Vector2i(2, 0): 0.6, Vector2i(4, 1): 0.7}


func _init() -> void:
	_film()
	_checker()
	_chip()
	quit(0)


static func _band(y: float) -> float:
	# 1 inside the margin-free rows, fading softly over 8 px at the top and bottom.
	var inner_top := float(MARGIN)
	var inner_bottom := float(TILE_H - MARGIN)
	if y < inner_top or y >= inner_bottom:
		return 0.0
	return smoothstep(0.0, 8.0, y - inner_top) * smoothstep(0.0, 8.0, inner_bottom - y)


func _film() -> void:
	var image := Image.create(TILE_W, TILE_H, false, Image.FORMAT_RGBA8)
	var mid := TILE_H * 0.5
	for y in TILE_H:
		var py := y + 0.5
		var band := _band(py)
		var dy := absf(py - mid)
		var base := 0.2 * exp(-pow(dy / 18.0, 2.0))
		# Scan line: flat core 18 px (1.7 screen px), soft 4 px shoulders.
		var scan := 0.55 * (1.0 - smoothstep(9.0, 13.0, dy))
		for x in TILE_W:
			var px := x + 0.5
			# Rib: 16 px wide centred at 32 + 64k, soft edges.
			var rib_d := absf(fposmod(px, PERIOD) - PERIOD * 0.5)
			var rib := 0.12 * (1.0 - smoothstep(8.0, 12.0, rib_d))
			var alpha := clampf(maxf(scan, base + rib), 0.0, 1.0) * band
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	image.save_png(ProjectSettings.globalize_path(FILM_OUT))
	print("FILM %dx%d" % [TILE_W, TILE_H])


func _checker() -> void:
	var image := Image.create(TILE_W, TILE_H, false, Image.FORMAT_RGBA8)
	for y in TILE_H:
		var py := y + 0.5
		var band := _band(py)
		var cy := py - MARGIN
		var row := clampi(int(floor(cy / CELL)), 0, 1)
		var ly := fposmod(cy, CELL)
		for x in TILE_W:
			var px := x + 0.5
			var col := int(floor(px / CELL)) % 8
			var lx := fposmod(px, CELL)
			var edge := minf(minf(lx, CELL - lx), minf(ly, CELL - ly))
			var alpha := 0.1
			if (col + row) % 2 == 0:
				var soft := smoothstep(0.0, 3.0, edge)
				var centre := 1.0 - Vector2(lx - CELL * 0.5, ly - CELL * 0.5).length() / (CELL * 0.7071)
				var bright := 0.75 * (0.85 + 0.15 * clampf(centre, 0.0, 1.0)) * float(DIM_CELLS.get(Vector2i(col, row), 1.0))
				alpha = maxf(alpha, bright * soft)
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha * band))
	image.save_png(ProjectSettings.globalize_path(CHECKER_OUT))
	print("CHECKER %dx%d" % [TILE_W, TILE_H])


func _chip() -> void:
	var size := 32
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half := 11.0 # 22 px square
	var c := size * 0.5
	for y in size:
		for x in size:
			var p := Vector2(x + 0.5 - c, y + 0.5 - c)
			var outside := maxf(absf(p.x), absf(p.y)) - half # < 0 inside the square
			var body := 1.0 - smoothstep(-2.0, 0.0, outside)
			var halo := 0.3 * (1.0 - smoothstep(0.0, 3.0, outside)) if outside > 0.0 else 0.0
			var inner := 0.8 + 0.2 * (1.0 - p.length() / (half * 1.4142))
			var corner := 0.12 * clampf(1.0 - (p - Vector2(-half, -half)).length() / 14.0, 0.0, 1.0)
			var alpha := clampf(maxf(body * minf(inner + corner, 1.0), halo), 0.0, 1.0)
			if x < MARGIN or y < MARGIN or x >= size - MARGIN or y >= size - MARGIN:
				alpha = 0.0
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	image.save_png(ProjectSettings.globalize_path(CHIP_OUT))
	print("CHIP %dx%d" % [size, size])
