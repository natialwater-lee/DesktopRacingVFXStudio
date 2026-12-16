extends "res://tools/talent_v2_preset_generator.gd"
# Writes the talent presets of VFX batch 4-C (2026-12-16), same parts and formula as batch 4-A v2. Run:
#   godot --headless --path <studio> --script res://tools/talent_v3_preset_generator.gd
# Wind Racer        air splits at the nose, wraps both flanks in thick lumps and loosens at the tail
# Absolute Defense  a light wall on both sides, seen from above as a band 70 wide whose inner edge is the brightest.
#                   _ripple_left / _right / _rear: one shot, played by the Game where a car comes close or a block succeeds
# Energy Conversion blue electricity curls around the car into it; _release: orange -> mint left behind, while boosting

const AIR := [0.45, 0.78, 1.0, 1.0]
const PALE_AIR := [0.75, 0.92, 1.0, 1.0]
const WHITE := [1.0, 1.0, 1.0, 1.0]
const ORANGE := [1.0, 0.5, 0.12, 1.0]
const MINT := [0.2, 1.0, 0.72, 1.0]
const DEEP_BLUE := [0.16, 0.45, 1.0, 1.0]


func _generate() -> bool:
	var ok := _write("talent.wind_racer", "Wind Racer", _wind(), [], _breath())
	ok = _write("talent.absolute_defense", "Absolute Defense", _defense(), ["defense_impact"], _breath() + [_osc("drift", 0.37), _osc("drift_b", 0.53, 70.0)]) and ok
	for side in [["left", -1.0], ["right", 1.0], ["rear", 0.0]]:
		ok = _write("talent.absolute_defense_ripple_" + side[0], "Absolute Defense Ripple " + side[0].capitalize(), _defense_ripple(side[1]), [], []) and ok
	ok = _write("talent.energy_conversion", "Energy Conversion", _energy(), [], _breath()) and ok
	ok = _write("talent.energy_conversion_release", "Energy Conversion Release", _energy_release(), [], _breath()) and ok
	return ok


## Particles on a curve: from `a` towards `b`, bent by `c` (start speed + constant pull). `turn`: the picture turns along
## the curve (its long side on the path). Offset = a.
func _curve(a: Vector2, c: Vector2, b: Vector2, life: float, turn := true, spread := 14.0) -> Dictionary:
	var v := (c - a) * 2.0 / life
	var pull := (a - c * 2.0 + b) * 2.0 / (life * life)
	var first := rad_to_deg(atan2(v.x, -v.y))
	var swing := rad_to_deg((c - a).angle_to(b - c)) / life
	var p := {"direction_degrees": fposmod(first, 360.0), "spread_degrees": spread, "speed_min": v.length() * 0.92, "speed_max": v.length() * 1.08,
		"acceleration": [pull.x, pull.y]}
	if turn: p.merge({"rotation_min_degrees": first - 188.0, "rotation_max_degrees": first - 172.0,
		"angular_velocity_min_degrees_per_second": swing - absf(swing) * 0.15, "angular_velocity_max_degrees_per_second": swing + absf(swing) * 0.15})
	return p


## Stays with the car.
func _local(id: String, tex: String, at: Vector2, sort: int, rate: float, life: float, p: Dictionary) -> Dictionary:
	var layer := _world(id, tex, at, sort, rate, life, p)
	layer["space_mode"] = "VEHICLE_LOCAL"
	return layer


func _burst(id: String, tex: String, at: Vector2, sort: int, count: float, life: float, p: Dictionary) -> Dictionary:
	var layer := _once(id, tex, at, sort, count, life, p)
	layer["space_mode"] = "VEHICLE_LOCAL"
	return layer


func _join(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := a.duplicate()
	out.merge(b, true)
	return out


func _flash(id: String, at: Vector2, life: float, size: float, size_end: float, alpha: float, color: Array) -> Dictionary:
	return _burst(id, AURA, at, 1, 1.0, life, {"size_start": size, "size_end": size_end, "alpha_start": alpha, "color_rgba": color})


# --- Wind Racer

func _lump(size: float, size_end: float, alpha: float, color: Array) -> Dictionary:
	return {"emitter": {"shape": "BOX", "size": [36.0, 190.0]}, "size_start": size, "size_end": size_end, "size_multiplier_min": 0.75, "size_multiplier_max": 1.25,
		"alpha_start": alpha, "color_rgba": color}


func _wind() -> Dictionary:
	var start := [_glow("start.body", Vector2.ZERO, Vector2(760, 1040), 0, 0.85, "fx.road_glow_blue", [_tm("start.body.in", "VISUAL_OPACITY_MULTIPLIER", 0.0, 0.4, 0.0, 1.0)]),
		_flash("start.nose", Vector2(0.0, -235.0), 0.45, 130.0, 300.0, 0.8, AIR)]
	var loop := [_glow("loop.body", Vector2.ZERO, Vector2(760, 1040), 0, 0.85, "fx.road_glow_blue", _breathe("loop.body", 0.55))]
	var end := [_flash("end.flash", Vector2(0.0, 40.0), 0.5, 400.0, 560.0, 0.7, AIR)]
	for side in [["l", -1.0, 5.3, 3.7], ["r", 1.0, 4.7, 4.1]]:
		var m := Vector2(side[1], 1.0)
		var nose := Vector2(60, -190) * m
		start.append(_burst("start.split_" + side[0], "fx.air_flow_b", nose, 3, 3.0, 0.6, _join(_lump(110.0, 300.0, 1.0, PALE_AIR), _curve(nose, Vector2(330, -170) * m, Vector2(270, 260) * m, 0.6, true, 30.0))))
		start.append(_local("start.flow_" + side[0], "fx.air_flow_a", nose, 3, 5.3, 0.72, _join(_lump(150.0, 300.0, 1.0, PALE_AIR), _curve(nose, Vector2(225, -70) * m, Vector2(120, 430) * m, 0.72))))
		# two lumps per side at rates with no common beat: one hugging the flank, one wider
		loop.append(_local("loop.flow_%s_a" % side[0], "fx.air_flow_a", nose, 3, side[2], 0.72, _join(_lump(150.0, 300.0, 1.0, PALE_AIR), _curve(nose, Vector2(225, -70) * m, Vector2(120, 430) * m, 0.72))))
		loop.append(_local("loop.flow_%s_b" % side[0], "fx.air_flow_c", nose, 3, side[3], 0.85, _join(_lump(120.0, 330.0, 0.9, AIR), _curve(nose, Vector2(290, -40) * m, Vector2(200, 460) * m, 0.85))))
		var open := Vector2(120, 20) * m
		end.append(_burst("end.open_" + side[0], "fx.air_flow_a", open, 3, 2.0, 0.5, _join(_join(_lump(230.0, 340.0, 0.9, AIR), _curve(open, Vector2(230, 90) * m, Vector2(390, 300) * m, 0.5, true, 40.0)), {"emitter": {"shape": "BOX", "size": [40.0, 340.0]}})))
	# over the roof, thin; the tail curls and loosens into mist that stays on the road
	var roof := _local("loop.roof", "fx.air_flow_b", Vector2(0.0, -230.0), 6, 1.7, 0.6, _join(_lump(120.0, 230.0, 0.3, AIR), {"direction_degrees": 180.0, "speed_min": 700.0, "speed_max": 900.0, "rotation_min_degrees": -8.0, "rotation_max_degrees": 8.0}))
	roof["render_plane"] = "OVER_VEHICLE"
	loop.append(roof)
	loop.append(_world("loop.curl", "fx.energy_mist_a", Vector2(0.0, 300.0), 2, 5.3, 1.0, _join(_mist(AIR, 0.75), {"emitter": {"shape": "BOX", "size": [300.0, 80.0]}, "angular_velocity_min_degrees_per_second": -150.0, "angular_velocity_max_degrees_per_second": 150.0})))
	loop.append(_world("loop.mist", "fx.energy_mist_b", Vector2(0.0, 340.0), 1, 3.7, 1.4, _join(_mist(AIR, 0.3), {"emitter": {"shape": "BOX", "size": [320.0, 80.0]}})))
	loop.append(_world("loop.strand", "fx.energy_streak_c", Vector2(0.0, 330.0), 3, 2.3, 0.8, _join(_trail(PALE_AIR, 0.5, 90.0), {"emitter": {"shape": "BOX", "size": [290.0, 60.0]}, "size_start": 200.0, "size_end": 230.0})))
	return _phases(0.6, start, loop, 0.5, end)


# --- Absolute Defense

const WALL_X := 150.0 # centre of the film picture: the bright inner edge is 120 from the middle of the car

func _wall(id: String, side: float, film: String, opacity: float, mods: Array) -> Dictionary:
	return _sprite(id, "fx.shield_film_" + film, Vector2(WALL_X * side, 10.0), Vector2.ONE, 3, opacity, mods + [_mod(id + ".hit", _input("defense_impact"), 0.0, 1.0, 1.0, 1.5, "VISUAL_OPACITY_MULTIPLIER")],
		Vector2.ZERO, "ADDITIVE", 0.0 if side < 0.0 else 180.0)


func _defense() -> Dictionary:
	var ramp := func(id: String, from: float, until: float) -> Array: return [_tm(id + ".in", "VISUAL_OPACITY_MULTIPLIER", from, until, 0.0, 1.0)]
	var glow_size := Vector2(860, 1180)
	var start := [
		_sprite("start.shade", "fx.road_shade_blue", Vector2.ZERO, Vector2(900, 1150) / AURA_PX, 0, 0.85, ramp.call("start.shade", 0.1, 0.5), Vector2.ZERO, "ALPHA"),
		_glow("start.body", Vector2.ZERO, glow_size, 1, 0.9, "fx.road_glow_blue", ramp.call("start.body", 0.0, 0.25)),
		_flash("start.flash", Vector2.ZERO, 0.6, 240.0, 520.0, 0.9, BLUE)]
	var loop := [
		_sprite("loop.shade", "fx.road_shade_blue", Vector2.ZERO, Vector2(900, 1150) / AURA_PX, 0, 0.85, [], Vector2.ZERO, "ALPHA"),
		_glow("loop.body", Vector2.ZERO, glow_size, 1, 0.9, "fx.road_glow_blue", _breathe("loop.body", 0.62))]
	var end := [_flash("end.flash", Vector2.ZERO, 0.45, 420.0, 560.0, 0.8, BLUE)]
	for side in [["l", -1.0, 6.7, 3.7], ["r", 1.0, 5.9, 4.1]]:
		var id: String = "start.wall_" + side[0]
		start.append(_wall(id, side[1], "a", 0.95, ramp.call(id, 0.12, 0.45) + [_tm(id + ".out", "TRANSFORM_OFFSET_X", 0.12, 0.5, -95.0 * side[1], 0.0), _tm(id + ".rise", "TRANSFORM_SCALE_Y", 0.12, 0.6, 0.55, 1.0)]))
		# two films sliding along the wall at their own pace, never bright together for long
		id = "loop.wall_%s_a" % side[0]
		loop.append(_wall(id, side[1], "a", 0.9, [_mod(id + ".flow", _src("slow"), -1.0, 1.0, 0.62 if side[1] < 0.0 else 1.0, 1.0 if side[1] < 0.0 else 0.62, "VISUAL_OPACITY_MULTIPLIER"),
			_mod(id + ".slide", _src("drift"), -1.0, 1.0, -22.0, 22.0, "TRANSFORM_OFFSET_Y")]))
		id = "loop.wall_%s_b" % side[0]
		loop.append(_wall(id, side[1], "b", 0.7, [_mod(id + ".flow", _src("flutter"), -1.0, 1.0, 0.35, 1.0, "VISUAL_OPACITY_MULTIPLIER"),
			_mod(id + ".slide", _src("drift_b"), -1.0, 1.0, 26.0 * side[1], -26.0 * side[1], "TRANSFORM_OFFSET_Y")]))
		# light running along the wall from front to back
		var front := Vector2(150.0 * side[1], -290.0)
		var run := {"direction_degrees": 180.0, "spread_degrees": 5.0, "emitter": {"shape": "BOX", "size": [50.0, 60.0]}, "rotation_max_degrees": 360.0}
		loop.append(_local("loop.grain_" + side[0], "fx.talent_impact_ember", front, 5, side[2], 0.75, _join(run, {"size_start": 36.0, "size_end": 12.0, "size_multiplier_min": 0.5, "size_multiplier_max": 1.6, "color_rgba": PALE_BLUE, "speed_min": 560.0, "speed_max": 900.0})))
		loop.append(_local("loop.wave_" + side[0], "fx.energy_mist_a", front, 4, side[3], 0.95, _join(run, {"size_start": 48.0, "size_end": 86.0, "size_multiplier_min": 0.7, "size_multiplier_max": 1.3, "alpha_start": 0.95, "color_rgba": [0.3, 0.75, 1.0, 1.0], "speed_min": 430.0, "speed_max": 680.0})))
		var turn := 0.0 if side[1] < 0.0 else 180.0
		end.append(_burst("end.wall_" + side[0], "fx.shield_film_b", Vector2(WALL_X * side[1], 10.0), 3, 1.0, 0.4, {"size_start": 352.0, "size_end": 372.0, "color_rgba": WHITE, "rotation_min_degrees": turn, "rotation_max_degrees": turn,
			"direction_degrees": fposmod(90.0 * side[1], 360.0), "speed_min": 110.0, "speed_max": 110.0}))
		end.append(_once("end.shards_" + side[0], "fx.talent_impact_ember", Vector2(165.0 * side[1], 0.0), 5, 14.0, 0.95, {"emitter": {"shape": "BOX", "size": [70.0, 600.0]}, "size_start": 44.0, "size_end": 10.0,
			"size_multiplier_min": 0.5, "size_multiplier_max": 1.7, "color_rgba": PALE_BLUE, "direction_degrees": fposmod(90.0 * side[1], 360.0), "spread_degrees": 150.0, "speed_min": 40.0, "speed_max": 420.0, "rotation_max_degrees": 360.0}))
	return _phases(0.6, start, loop, 0.45, end)


## side -1 left, 1 right, 0 rear: waves spread over that wall and it lights up for a moment.
func _defense_ripple(side: float) -> Dictionary:
	var at := Vector2(150.0 * side, -10.0) if side != 0.0 else Vector2(0.0, 290.0)
	var turn := 0.0 if side < 0.0 else (180.0 if side > 0.0 else -90.0)
	var wall := Vector2(WALL_X * side, 10.0) if side != 0.0 else Vector2(0.0, 285.0)
	var ring := {"color_rgba": PALE_BLUE, "rotation_max_degrees": 360.0}
	var half := 352.0 if side != 0.0 else 215.0
	var thrown := fposmod(90.0 * side, 360.0) if side != 0.0 else 180.0
	var layers := [
		_burst("one_shot.wave", "fx.shield_ripple", at, 6, 1.0, 0.65, _join(ring, {"size_start": 80.0, "size_end": 260.0})),
		_burst("one_shot.wave_b", "fx.shield_ripple", at, 6, 1.0, 0.7, _join(ring, {"size_start": 30.0, "size_end": 170.0})),
		_burst("one_shot.wall", "fx.shield_film_b", wall, 4, 1.0, 0.5, {"size_start": half, "size_end": half * 1.03, "color_rgba": WHITE, "rotation_min_degrees": turn, "rotation_max_degrees": turn}),
		_once("one_shot.sparks", "fx.talent_impact_ember", at, 6, 12.0, 0.6, {"emitter": {"shape": "BOX", "size": [40.0, 200.0] if side != 0.0 else [200.0, 40.0]}, "size_start": 40.0, "size_end": 10.0, "size_multiplier_min": 0.5,
			"size_multiplier_max": 1.6, "color_rgba": PALE_BLUE, "direction_degrees": thrown, "spread_degrees": 120.0, "speed_min": 120.0, "speed_max": 800.0, "rotation_max_degrees": 360.0})]
	for layer in [layers[0], layers[1]]: layer["render_plane"] = "OVER_VEHICLE" # the neighbour hides its own side of them
	for way in [["a", -1.0], ["b", 1.0]]: # and the wave runs along the wall, away from where it was touched; from a little beside it, or the two pile up to a white core
		var along := Vector2(0.0, way[1]) if side != 0.0 else Vector2(way[1], 0.0)
		layers.append(_burst("one_shot.run_" + way[0], "fx.energy_mist_a", at + along * 110.0, 5, 2.0, 0.55, {"emitter": {"shape": "BOX", "size": [40.0, 40.0]}, "size_start": 95.0, "size_end": 60.0, "color_rgba": PALE_BLUE,
			"direction_degrees": fposmod(rad_to_deg(atan2(along.x, -along.y)), 360.0), "spread_degrees": 8.0, "speed_min": 250.0, "speed_max": 620.0 if side != 0.0 else 380.0, "rotation_max_degrees": 360.0}))
	return _phases(0.7, layers, [], 0.05, [])


# --- Energy Conversion: everything turns clockwise around the car and falls into it

func _around(degrees: float, reach: float) -> Vector2:
	return Vector2(sin(deg_to_rad(degrees)) * 300.0, -cos(deg_to_rad(degrees)) * 440.0) * reach


## From outside, around the flank, under the car: smaller and brighter on the way.
func _swirl(from: float, reach: float, life: float) -> Dictionary:
	return _curve(_around(from, reach), _around(from + 58.0, reach * 1.12), _around(from + 125.0, 0.3), life)


func _energy() -> Dictionary:
	var start := [_glow("start.body", Vector2.ZERO, Vector2(780, 1060), 0, 0.95, "fx.road_glow_blue", [_tm("start.body.in", "VISUAL_OPACITY_MULTIPLIER", 0.15, 0.6, 0.0, 1.0)]),
		_flash("start.gather", Vector2.ZERO, 0.65, 760.0, 190.0, 0.4, DEEP_BLUE)] # wide light shrinking into the car
	start[1]["parameters"]["alpha_end"] = 1.0
	var loop := [_glow("loop.body", Vector2.ZERO, Vector2(780, 1060), 0, 0.95, "fx.road_glow_blue", _breathe("loop.body", 0.5))]
	var pictures := ["a", "b", "c", "b", "a", "c"]
	var rates := [2.9, 2.3, 3.1, 2.7, 2.2, 3.3]
	for i in 6:
		var from := 60.0 * i + 12.0
		var strand := {"emitter": {"shape": "BOX", "size": [70.0, 70.0]}, "size_start": 190.0, "size_end": 70.0, "size_multiplier_min": 0.75, "size_multiplier_max": 1.2, "alpha_start": 0.4, "alpha_end": 1.0, "color_rgba": DEEP_BLUE if i % 2 == 0 else BLUE}
		loop.append(_local("loop.in_%d" % i, "fx.energy_streak_" + pictures[i], _around(from, 1.0), 3, rates[i], 0.62, _join(strand, _swirl(from, 1.0, 0.62))))
		if i % 2 == 0:
			start.append(_local("start.more_%d" % i, "fx.energy_streak_" + pictures[i], _around(from, 1.0), 3, 3.1, 0.62, _join(strand, _swirl(from, 1.0, 0.62))))
			start.append(_burst("start.in_%d" % i, "fx.energy_streak_" + pictures[i], _around(from, 1.35), 3, 3.0, 0.6, _join(_join(strand, _swirl(from, 1.35, 0.6)), {"spread_degrees": 50.0, "alpha_start": 0.6})))
	for row in [["a", 40.0, 8.3], ["b", 215.0, 7.1]]: # grains in the same current
		loop.append(_local("loop.grain_" + row[0], "fx.energy_spark", _around(row[1], 1.1), 5, row[2], 0.6, _join(_join(_swirl(row[1], 1.1, 0.6), {"spread_degrees": 70.0}),
			{"emitter": {"shape": "BOX", "size": [260.0, 260.0]}, "size_start": 50.0, "size_end": 22.0, "size_multiplier_min": 0.5, "size_multiplier_max": 1.5, "alpha_start": 0.7, "alpha_end": 1.0, "color_rgba": PALE_BLUE})))
	for side in [["l", -1.0, "a", 2.7], ["r", 1.0, "b", 2.4]]: # thick arcs wrapping the flanks
		var turn := 0.0 if side[1] < 0.0 else 180.0
		var arc := {"emitter": {"shape": "BOX", "size": [30.0, 70.0]}, "size_start": 235.0, "size_end": 275.0, "size_multiplier_min": 0.85, "size_multiplier_max": 1.15, "alpha_end": 0.1, "color_rgba": WHITE,
			"direction_degrees": 0.0 if side[1] < 0.0 else 180.0, "speed_min": 120.0, "speed_max": 260.0, "rotation_min_degrees": turn - 9.0, "rotation_max_degrees": turn + 9.0,
			"angular_velocity_min_degrees_per_second": 10.0, "angular_velocity_max_degrees_per_second": 45.0}
		var at := Vector2(138.0 * side[1], 40.0 if side[1] < 0.0 else -30.0)
		loop.append(_local("loop.arc_" + side[0], "fx.energy_arc_" + side[2], at, 4, side[3], 0.48, arc))
		start.append(_local("start.arc_" + side[0], "fx.energy_arc_" + side[2], at, 4, 3.3, 0.55, arc)) # still there when the LOOP sends its first
	for row in [["b", 1.9], ["d", 1.3]]: # flashes on the body
		var bolt := _arcs("loop.bolt_" + row[0], row[0], row[1])
		bolt["parameters"].merge({"sprite_asset_ref": "fx.bolt_blue_" + row[0], "emitter": {"shape": "BOX", "size": [120.0, 280.0]}, "size_start": 130.0, "size_end": 145.0}, true)
		loop.append(bolt)
	var end := [_flash("end.flash", Vector2.ZERO, 0.45, 260.0, 600.0, 1.0, BLUE),
		_burst("end.arcs", "fx.energy_arc_a", Vector2.ZERO, 4, 4.0, 0.4, {"emitter": {"shape": "BOX", "size": [160.0, 260.0]}, "size_start": 150.0, "size_end": 250.0, "color_rgba": WHITE, "spread_degrees": 360.0, "speed_min": 250.0, "speed_max": 450.0, "rotation_max_degrees": 360.0}),
		_once("end.grains", "fx.energy_spark", Vector2.ZERO, 5, 22.0, 0.9, _join(_blue_spark(250.0, 1300.0), {"size_start": 52.0, "size_end": 12.0}))]
	return _phases(0.7, start, loop, 0.4, end)


## While the car boosts: orange fire at the rear turning mint on the road behind.
func _energy_release() -> Dictionary:
	var rear := Vector2(0.0, 330.0)
	var start := [_burst("start.puff", "fx.energy_streak_c", Vector2(0.0, 300.0), 3, 4.0, 0.45, {"emitter": {"shape": "BOX", "size": [120.0, 30.0]}, "size_start": 130.0, "size_end": 330.0, "size_multiplier_min": 0.7, "size_multiplier_max": 1.2,
		"color_rgba": ORANGE, "direction_degrees": 180.0, "spread_degrees": 24.0, "speed_min": 300.0, "speed_max": 900.0, "rotation_min_degrees": -12.0, "rotation_max_degrees": 12.0}),
		_flash("start.flash", Vector2(0.0, 220.0), 0.4, 160.0, 340.0, 0.9, ORANGE)]
	var loop := [
		_world("loop.fire_a", "fx.energy_streak_a", rear, 4, 9.1, 0.34, _join(_trail(ORANGE, 0.95, 120.0), {"emitter": {"shape": "BOX", "size": [110.0, 40.0]}, "size_start": 190.0, "size_end": 240.0})),
		_world("loop.fire_b", "fx.energy_streak_c", rear, 4, 7.3, 0.42, _join(_trail([1.0, 0.68, 0.25, 1.0], 0.8, 120.0), {"emitter": {"shape": "BOX", "size": [110.0, 40.0]}, "size_start": 160.0, "size_end": 220.0})),
		_world("loop.mint_a", "fx.energy_streak_b", Vector2(0.0, 560.0), 2, 7.9, 1.0, _join(_trail(MINT, 1.0, 160.0), {"size_start": 320.0, "size_end": 400.0})),
		_world("loop.mint_b", "fx.energy_streak_a", Vector2(0.0, 600.0), 2, 5.9, 1.2, _join(_trail([0.35, 0.95, 0.9, 1.0], 0.85, 190.0), {"size_start": 300.0, "size_end": 390.0})),
		_world("loop.mist", "fx.energy_mist_a", Vector2(0.0, 560.0), 1, 4.3, 1.1, _mist(MINT, 0.6)),
		_world("loop.embers", "fx.talent_impact_ember", rear, 5, 15.0, 0.7, _join(_fleck([1.0, 0.6, 0.22, 1.0], 32.0, 7.0), {"emitter": {"shape": "BOX", "size": [170.0, 50.0]}}))]
	var end := [_once("end.embers", "fx.talent_impact_ember", rear, 5, 10.0, 0.8, _join(_fleck([0.6, 1.0, 0.8, 1.0], 30.0, 7.0), {"speed_min": 100.0, "speed_max": 600.0}))]
	return _phases(0.2, start, loop, 0.3, end)
