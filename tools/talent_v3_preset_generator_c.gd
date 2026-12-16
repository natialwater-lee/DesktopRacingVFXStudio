extends "res://tools/talent_v3_preset_generator_b.gd"
# Writes the talent presets of VFX batch 4-C stage 2, second bundle (2026-12-16). Run:
#   godot --headless --path <studio> --script res://tools/talent_v3_preset_generator_c.gd
# These talents keep (part of) the layers they already have: the preset file is read, the layers below are put in or
# replaced by id, everything else stays as it is, so the script can be run again.
# Engineer       a wide scan light goes over the body with rests; blue circuits light up section by section, orange engine and
#                two exhausts (stronger while boosting), data bits scatter backwards. Corner brackets only in START and END
# Pit Stop Ace   START: mint light on the road ahead and beside the car (seen from under the pit roof), golden rings on all
#                four wheels. _launch: one shot the Game plays when the car leaves its pit box
# Rain Surfer    + blue road glow, water thrown to both sides, spray rising once at the end
# Rebound        + mint road glow, light grains from the wheels, a last flash
# The road light of all of them hugs the car: as wide as the road it reads as a coloured floor.
# Final Lap      + red sunset glow, checker pieces and white light torn off the flags that stay on the road; only behind the car

const PIT_MINT := [0.25, 1.0, 0.78, 1.0]
const WATER := [0.72, 0.9, 1.0, 1.0]


func _generate() -> bool:
	var ok := _engineer()
	ok = _pit_stop_ace() and ok
	ok = _rain_surfer() and ok
	ok = _rebound() and ok
	ok = _final_lap() and ok
	return ok


func _read(id: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://presets/examples/%s.vfx.json" % id))


func _put(preset: Dictionary, phase: String, layers: Array) -> void:
	var ids := layers.map(func(layer: Dictionary) -> String: return layer.id)
	preset.phases[phase].layers = preset.phases[phase].layers.filter(func(layer: Dictionary) -> bool: return not layer.id in ids) + layers


func _layer(preset: Dictionary, phase: String, id: String) -> Dictionary:
	for layer in preset.phases[phase].layers:
		if layer.id == id: return layer
	return {}


func _sources(preset: Dictionary, sources: Array) -> void:
	var ids := sources.map(func(source: Dictionary) -> String: return source.id)
	preset["runtime_modulation_sources"] = preset.get("runtime_modulation_sources", []).filter(func(source: Dictionary) -> bool: return not source.id in ids) + sources


func _over(layer: Dictionary) -> Dictionary:
	layer["render_plane"] = "OVER_VEHICLE"
	return layer


# --- Engineer

func _engineer() -> bool:
	var preset := _read("talent.engineer")
	for phase in ["start", "loop", "end"]:
		preset.phases[phase].layers = preset.phases[phase].layers.filter(func(layer: Dictionary) -> bool: return layer.id.contains("bracket") and phase != "loop")
	preset.runtime_modulation_sources = preset.runtime_modulation_sources.filter(func(source: Dictionary) -> bool: return source.id == "bracket.intro")
	preset.runtime_modulation_sources[0].frequency_hz = 1.0 / 0.62
	# one wave per section, a third of a turn apart: the light runs from the bonnet to the engine
	_sources(preset, [_phase("t", 1.0 / PERIOD), _osc("sweep", 0.41, -90.0), _osc("drag", 0.97, 30.0), _osc("flow_a", 0.83, 60.0), _osc("flow_b", 0.83, -60.0), _osc("flow_c", 0.83, 180.0)] + _breath())
	preset.phases.start.duration_seconds = 0.6
	preset.phases.end.duration_seconds = 0.45
	var scan := func(id: String, mods: Array) -> Dictionary: return _over(_sprite(id, "fx.engineer_scan_line", Vector2.ZERO, Vector2(1.1, 2.6), 4, 1.0, mods))
	var start := [scan.call("start.scan", [_tm("start.scan.move", "TRANSFORM_OFFSET_Y", 0.02, 0.5, -258.0, 258.0), _ramp("start.scan", 0.5, 0.6, 1.0, 0.0)])]
	var loop := [_glow("loop.body", Vector2.ZERO, Vector2(500, 720), 0, 1.0, "fx.road_glow_blue", _breathe("loop.body", 0.6)),
		# at both ends of the way it is gone for a while
		scan.call("loop.scan", [_mod("loop.scan.move", _src("sweep"), -0.8, 0.8, -250.0, 250.0, "TRANSFORM_OFFSET_Y"), _mod("loop.scan.drag", _src("drag"), -1.0, 1.0, -45.0, 45.0, "TRANSFORM_OFFSET_Y"),
			_mod("loop.scan.front", _src("sweep"), -0.92, -0.72, 0.0, 1.0, "VISUAL_OPACITY_MULTIPLIER"), _mod("loop.scan.rear", _src("sweep"), 0.72, 0.92, 1.0, 0.0, "VISUAL_OPACITY_MULTIPLIER")])]
	var lit_at := {"a": 0.08, "b": 0.22, "c": 0.36}
	for part in ["a", "b", "c"]:
		var id: String = "circuit_" + part
		start.append(_over(_sprite("start." + id, "fx." + id, Vector2.ZERO, Vector2.ONE, 3, 1.0, [_ramp("start." + id, lit_at[part], lit_at[part] + 0.08)])))
		loop.append(_over(_sprite("loop." + id, "fx." + id, Vector2.ZERO, Vector2.ONE, 3, 1.0, [_mod("loop.%s.flow" % id, _src("flow_" + part), -0.35, 0.75, 0.12, 1.0, "VISUAL_OPACITY_MULTIPLIER"),
			_mod("loop.%s.breath" % id, _src("slower" if part == "b" else "slow"), -1.0, 1.0, 0.75, 1.0, "VISUAL_OPACITY_MULTIPLIER")])))
	var boost := _input("boost_active")
	for side in [["l", -1.0, "a", "flow_a"], ["r", 1.0, "c", "flow_b"]]:
		var m := Vector2(side[1], 1.0)
		# the root of the flame sits at the exhaust; without boost it only glimmers
		var id: String = "loop.exhaust_" + side[0]
		loop.append(_sprite(id, "fx.flame_tongue_" + side[2], Vector2(44, 226 + FLAME_ROOT * 0.9) * m, Vector2(0.9, 0.9), 3, 1.0, [_mod(id + ".boost", boost, 0.0, 1.0, 0.6, 1.0, "VISUAL_OPACITY_MULTIPLIER"),
			_mod(id + ".long", boost, 0.0, 1.0, 0.62, 1.7, "TRANSFORM_SCALE_Y"), _mod(id + ".wide", boost, 0.0, 1.0, 0.75, 1.15, "TRANSFORM_SCALE_X"),
			_mod(id + ".lick", _src("flutter"), -1.0, 1.0, 0.8, 1.1, "TRANSFORM_SCALE_Y"), _mod(id + ".flow", _src(side[3]), -1.0, 1.0, 0.85, 1.1, "TRANSFORM_SCALE_Y")], Vector2(0, FLAME_ROOT), "ADDITIVE", 180.0))
		loop.append(_world("loop.bits_" + side[0], "fx.data_bit", Vector2(118, 20) * m, 5, 11.3 if side[0] == "l" else 9.1, 0.95, _join(_box(50.0, 380.0), {"size_start": 33.0, "size_end": 16.0, "size_multiplier_min": 0.6, "size_multiplier_max": 1.4,
			"color_rgba": PALE_BLUE, "direction_degrees": fposmod(128.0 * side[1], 360.0), "spread_degrees": 50.0, "speed_min": 60.0, "speed_max": 330.0})))
	loop.append(_glow("loop.heat", Vector2(0, 300), Vector2(430, 420), 1, 0.85, "fx.road_glow_orange", [_mod("loop.heat.boost", boost, 0.0, 1.0, 0.5, 1.0, "VISUAL_OPACITY_MULTIPLIER"),
		_mod("loop.heat.flutter", _src("flutter"), -1.0, 1.0, 0.8, 1.0, "VISUAL_OPACITY_MULTIPLIER"), _mod("loop.heat.long", boost, 0.0, 1.0, 0.8, 1.3, "TRANSFORM_SCALE_Y")]))
	_put(preset, "start", start)
	_put(preset, "loop", loop)
	_put(preset, "end", [_over(_burst("end.circuit", "fx.circuit_all", Vector2.ZERO, 3, 1.0, 0.45, {"size_start": 256.0, "size_end": 256.0}))])
	return _save(preset)


# --- Pit Stop Ace

func _pit_stop_ace() -> bool:
	var preset := _read("talent.pit_stop_ace")
	# light running out over the road, not a ball: it starts under the car and tears into pieces
	var start := []
	for row in [["start.ahead", "fx.energy_mist_b", Vector2(0, -230), 5.0, _join(_box(130.0, 60.0), {"spread_degrees": 70.0, "speed_min": 120.0, "speed_max": 620.0})],
		["start.beside", "fx.energy_mist_a", Vector2(0, -20), 9.0, _join(_box(110.0, 360.0), {"spread_degrees": 360.0, "speed_min": 330.0, "speed_max": 680.0})]]:
		start.append(_burst(row[0], row[1], row[2], 1, row[3], 1.0, _join(row[4], {"size_start": 105.0, "size_end": 300.0, "size_multiplier_min": 0.7, "size_multiplier_max": 1.3, "color_rgba": PIT_MINT, "rotation_max_degrees": 360.0})))
	for side in [["l", -84.0], ["r", 84.0]]:
		var front := _layer(preset, "start", "start.wheel_" + side[0]).duplicate(true)
		front.id = "start.front_wheel_" + side[0]
		front.transform.offset = [side[1], -150.0]
		start.append(front)
	_put(preset, "start", start)
	var ok := _save(preset)
	var leave := [_flash("start.wheels", Vector2(0, 60), 0.5, 300.0, 460.0, 1.0, GOLD),
		_once("start.lines", "fx.pit_stop_ace_launch_line", Vector2(0, 60), 2, 4.0, 1.1, _join(_box(250.0, 120.0), {"size_start": 230.0, "size_end": 250.0})),
		_once("start.sparks", "fx.talent_impact_ember", Vector2(0, 160), 4, 14.0, 0.6, _join(_box(200.0, 60.0), {"size_start": 60.0, "size_end": 14.0, "size_multiplier_min": 0.6, "size_multiplier_max": 1.3, "color_rgba": GOLD,
			"direction_degrees": 180.0, "spread_degrees": 110.0, "speed_min": 150.0, "speed_max": 760.0, "rotation_max_degrees": 360.0}))]
	return _write("talent.pit_stop_ace_launch", "Pit Stop Ace Launch", _phases(1.1, leave, [], 0.1, []), [], []) and ok


# --- Rain Surfer

func _drops(life: float) -> Dictionary:
	return {"size_start": 62.0, "size_end": 34.0, "size_multiplier_min": 0.6, "size_multiplier_max": 1.5, "color_rgba": WATER, "spread_degrees": 60.0, "speed_min": 160.0, "speed_max": 640.0,
		"rotation_max_degrees": 360.0, "lifetime_seconds": life}


func _spray(side: float, count: float) -> Dictionary:
	return _burst("", "fx.race_rain_spray_mist", Vector2(125.0 * side, 120), 3, count, 0.5, _join(_box(50.0, 220.0), {"size_start": 90.0, "size_end": 250.0, "size_multiplier_min": 0.8, "size_multiplier_max": 1.25, "color_rgba": WATER,
		"direction_degrees": fposmod(118.0 * side, 360.0), "spread_degrees": 40.0, "speed_min": 260.0, "speed_max": 560.0, "rotation_max_degrees": 360.0}))


func _rain_surfer() -> bool:
	var preset := _read("talent.rain_surfer")
	_sources(preset, [_phase("t", 1.0 / PERIOD)] + _breath())
	var start := []
	var loop := [_glow("loop.road", Vector2(0, 30), Vector2(540, 760), 0, 1.0, "fx.road_glow_blue", _breathe("loop.road", 0.65))]
	var end := []
	for side in [["l", -1.0, 17.3], ["r", 1.0, 14.9]]:
		var spray := _spray(side[1], 4.0)
		spray.id = "start.spray_" + side[0]
		start.append(spray)
		loop.append(_world("loop.drops_" + side[0], "fx.weather_rain_droplet", Vector2(105.0 * side[1], 120), 4, side[2], 0.75, _join(_join(_drops(0.75), _box(40.0, 240.0)), {"direction_degrees": fposmod(112.0 * side[1], 360.0)})))
		var last := _spray(side[1], 5.0)
		last.id = "end.spray_" + side[0]
		end.append(last)
	end.append(_once("end.drops", "fx.weather_rain_droplet", Vector2(0, 110), 4, 22.0, 0.9, _join(_join(_drops(0.9), _box(240.0, 260.0)), {"spread_degrees": 360.0, "speed_max": 800.0})))
	_put(preset, "start", start)
	_put(preset, "loop", loop)
	_put(preset, "end", end)
	return _save(preset)


# --- Rebound

func _rebound() -> bool:
	var preset := _read("talent.rebound")
	var road := _local("loop.road", AURA, Vector2(0, 60), 0, 2.3, 1.5, {"size_start": 270.0, "size_end": 320.0, "size_multiplier_min": 0.9, "size_multiplier_max": 1.1, "alpha_start": 0.6, "color_rgba": MINT})
	_put(preset, "loop", [road, _world("loop.grains", "fx.talent_impact_ember", Vector2(0, 190), 4, 21.0, 0.95, _join(_box(230.0, 70.0), {"size_start": 70.4, "size_end": 12.8, "size_multiplier_min": 0.5, "size_multiplier_max": 1.5,
		"color_rgba": [0.55, 1.0, 0.85, 1.0], "direction_degrees": 180.0, "spread_degrees": 170.0, "speed_min": 40.0, "speed_max": 340.0, "rotation_max_degrees": 360.0}))])
	_put(preset, "end", [_flash("end.flash", Vector2(0, 60), 0.4, 280.0, 400.0, 0.9, MINT)])
	return _save(preset)


# --- Final Lap

func _final_lap() -> bool:
	var preset := _read("talent.final_lap")
	_sources(preset, [_phase("t", 1.0 / PERIOD)] + _breath())
	var at := Vector2(0, 330)
	var size := Vector2(600, 640)
	_put(preset, "start", [_glow("start.sunset", at, size, 0, 1.0, "fx.road_glow_red", [_ramp("start.sunset", 0.1, 0.5)])])
	for side in ["l", "r"]: # torn off: they stay on the road, far enough apart not to read as a kerb
		var pieces := _layer(preset, "loop", "loop.pieces_" + side)
		pieces["space_mode"] = WORLD
		pieces.parameters.emission_rate_per_second = 2.2
		pieces.transform.offset[1] = 112.0 # near the end of the short flag (the pictures are 0.55 x the first length)
		for part in ["body_", "sheen_"]: # the short flag flutters as much as the long one did
			for phase in ["start", "loop"]: _layer(preset, phase, phase + "." + part + side).visual_bend["span_source_px"] = 297.0
	var grain := {"size_start": 34.0, "size_end": 9.0, "size_multiplier_min": 0.5, "size_multiplier_max": 1.6, "color_rgba": WHITE, "direction_degrees": 180.0, "spread_degrees": 130.0, "speed_min": 40.0, "speed_max": 330.0, "rotation_max_degrees": 360.0}
	_put(preset, "loop", [_glow("loop.sunset", at, size, 0, 1.0, "fx.road_glow_red", _breathe("loop.sunset", 0.6)),
		_world("loop.grains", "fx.talent_impact_ember", Vector2(0, 300), 4, 15.0, 0.95, _join(grain, _box(480.0, 70.0)))])
	_put(preset, "end", [_once("end.pieces", "fx.final_lap_flag_piece", Vector2(0, 210), 4, 16.0, 0.95, _join(_box(500.0, 400.0), {"size_start": 78.0, "size_end": 45.0, "size_multiplier_min": 0.6, "size_multiplier_max": 1.3, "direction_degrees": 0.0, "spread_degrees": 200.0,
			"speed_min": 100.0, "speed_max": 800.0, "rotation_max_degrees": 360.0, "angular_velocity_min_degrees_per_second": -260.0, "angular_velocity_max_degrees_per_second": 260.0}), "ALPHA"),
		_once("end.grains", "fx.talent_impact_ember", Vector2(0, 230), 5, 18.0, 0.9, _join(grain, _join(_box(480.0, 400.0), {"size_start": 42.0, "direction_degrees": 0.0, "spread_degrees": 200.0, "speed_max": 700.0})))])
	return _save(preset)
