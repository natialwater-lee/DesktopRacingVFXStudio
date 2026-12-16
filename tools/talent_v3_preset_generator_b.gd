extends "res://tools/talent_v3_preset_generator.gd"
# Writes the talent presets of VFX batch 4-C stage 2, first bundle (2026-12-16). Run:
#   godot --headless --path <studio> --script res://tools/talent_v3_preset_generator_b.gd
# Zero Zone        light bursts ahead, deep blue energy shoots past both flanks, short and fast
# Underdog Revolt  short separate flames leap up around the car: seen from above, quickly longer and wider, then gone,
#                  leaning outwards and back
# Snow Boarder     two frozen lines per rear wheel stay on the road, powder and small crystals fly
# Photosynthesis   golden light sinks into the car slowly (large -> small), the body breathes lime
# Night Vision     thick waves of light roll forward over the road ahead
# Chain Bind       thick hot steel chain (_shackle: the bound car, _break: it snaps). Steel with normal blend, only its glow is added

const ZERO := [0.22, 0.48, 1.0, 1.0]
const PALE_ZERO := [0.5, 0.74, 1.0, 1.0]
const FIRE := [1.0, 0.5, 0.2, 1.0]
const ICE := [0.25, 0.95, 1.0, 1.0]
const PALE_ICE := [0.75, 1.0, 1.0, 1.0]
const LIME := [0.62, 1.0, 0.2, 1.0]
const LIME_SIZE := Vector2(468, 648) # hugs the car: larger it reads as a green floor and hides the gold
const SUN := [1.0, 0.8, 0.3, 1.0]
const CYAN := [0.15, 0.9, 1.0, 1.0]
const HOT := [1.0, 0.55, 0.2, 1.0]

const CHAIN_W := 165.0 # the steel fills 90 % of it: 150 px, 1.6 x the first version
const CHAIN_SAG := 55.0
const RING_AT := Vector2(0.0, -5.0)   # from FRONT
const CLAMP_AT := Vector2(0.0, 10.0)
const EYE_AT := Vector2(0.0, 40.0)    # from REAR_CENTER = end of the chain
const BAND_AT := Vector2(0.0, -10.0)


func _generate() -> bool:
	var ok := _write("talent.zero_zone", "Zero Zone", _zero(), ["intensity"], _breath())
	ok = _write("talent.underdog_revolt", "Underdog Revolt", _underdog(), [], _breath() + _leaps()) and ok
	ok = _write("talent.snow_boarder", "Snow Boarder", _snow(), [], _breath()) and ok
	ok = _write("talent.photosynthesis", "Photosynthesis", _sunlight(), [], _breath() + [_osc("breath3", 0.33, -90.0)]) and ok
	ok = _write("talent.night_vision", "Night Vision", _night(), [], _breath()) and ok
	var link_inputs := ["link_distance_ratio", "link_lock_pulse"]
	ok = _write_linked("talent.chain_bind", "Chain Bind", _chain(), link_inputs, _breath() + [_osc("sway", 0.83), _osc("sway_b", 1.37, 60.0)]) and ok
	ok = _write("talent.chain_bind_shackle", "Chain Bind Shackle", _shackle(), link_inputs, _breath()) and ok
	ok = _write_linked("talent.chain_bind_break", "Chain Bind Break", _snap(), [], []) and ok
	return ok


func _ramp(id: String, from: float, until: float, a := 0.0, b := 1.0) -> Dictionary:
	return _tm("%s.ramp_%d" % [id, roundi(from * 100.0)], "VISUAL_OPACITY_MULTIPLIER", from, until, a, b)


func _box(w: float, h: float) -> Dictionary:
	return {"emitter": {"shape": "BOX", "size": [w, h]}}


# --- Zero Zone

func _rush(size: float, alpha: float, color: Array) -> Dictionary:
	return _join(_box(40.0, 120.0), {"size_start": size * 0.6, "size_end": size, "size_multiplier_min": 0.75, "size_multiplier_max": 1.25, "alpha_start": alpha, "alpha_end": 0.15, "color_rgba": color})


func _zero() -> Dictionary:
	var start := [_glow("start.body", Vector2(0, -60), Vector2(720, 1150), 0, 0.95, "fx.road_glow_blue", [_ramp("start.body", 0.0, 0.3)]),
		_flash("start.ahead", Vector2(0, -470), 0.45, 110.0, 420.0, 1.0, PALE_ZERO)]
	var loop := [_glow("loop.body", Vector2(0, 0), Vector2(700, 1080), 0, 0.95, "fx.road_glow_blue", _breathe("loop.body", 0.6)),
		_glow("loop.ahead", Vector2(0, -430), Vector2(460, 620), 0, 0.8, "fx.road_glow_blue", _breathe("loop.ahead", 0.4, true))]
	var end := [_flash("end.flash", Vector2(0, -100), 0.45, 300.0, 520.0, 0.9, ZERO)]
	for side in [["l", -1.0, 7.3, 5.9], ["r", 1.0, 6.7, 6.3]]:
		var m := Vector2(side[1], 1.0)
		var ahead := Vector2(26, -480) * m
		# from the point ahead, split by the nose, past the flank: short and fast
		loop.append(_local("loop.rush_%s_a" % side[0], "fx.energy_streak_a", ahead, 3, side[2], 0.4, _join(_rush(210.0, 1.0, PALE_ZERO), _curve(ahead, Vector2(165, -230) * m, Vector2(140, 330) * m, 0.4, true, 7.0))))
		loop.append(_local("loop.rush_%s_b" % side[0], "fx.air_flow_b", ahead, 2, side[3], 0.46, _join(_rush(220.0, 1.0, ZERO), _curve(ahead, Vector2(235, -260) * m, Vector2(225, 290) * m, 0.46, true, 9.0))))
		start.append(_burst("start.rush_" + side[0], "fx.energy_streak_a", ahead, 3, 4.0, 0.5, _join(_join(_rush(300.0, 0.75, PALE_ZERO), _curve(ahead, Vector2(210, -230) * m, Vector2(190, 520) * m, 0.5, true, 44.0)), _box(150.0, 260.0))))
		end.append(_burst("end.rush_" + side[0], "fx.energy_streak_b", Vector2(120, 60) * m, 3, 3.0, 0.45, _join(_box(70.0, 260.0), {"size_start": 200.0, "size_end": 330.0, "size_multiplier_min": 0.75, "size_multiplier_max": 1.25, "color_rgba": PALE_ZERO,
			"direction_degrees": 180.0, "spread_degrees": 10.0, "speed_min": 700.0, "speed_max": 1500.0, "rotation_min_degrees": -6.0, "rotation_max_degrees": 6.0})))
	start.append(_local("start.more", "fx.air_flow_b", Vector2(0, -420), 2, 12.0, 0.45, _join(_box(330.0, 60.0), {"size_start": 150.0, "size_end": 220.0, "color_rgba": ZERO, "alpha_end": 0.1, "direction_degrees": 180.0, "spread_degrees": 4.0,
		"speed_min": 1500.0, "speed_max": 1900.0, "rotation_min_degrees": -5.0, "rotation_max_degrees": 5.0})))
	loop.append(_world("loop.trail", "fx.energy_streak_c", Vector2(0, 340), 2, 8.3, 0.5, _join(_trail(ZERO, 1.0, 80.0), _join(_box(260.0, 60.0), {"size_start": 210.0, "size_end": 190.0}))))
	loop.append(_world("loop.sparks", "fx.talent_impact_ember", Vector2(0, -60), 5, 11.0, 0.5, _join(_fleck(PALE_ZERO, 34.0, 8.0), _box(330.0, 560.0))))
	loop.append(_world("loop.mist", "fx.energy_mist_a", Vector2(0, 330), 1, 4.1, 0.8, _join(_mist(ZERO, 0.55), _box(260.0, 60.0))))
	end.append(_once("end.sparks", "fx.talent_impact_ember", Vector2.ZERO, 5, 14.0, 0.8, _join(_fleck(PALE_ZERO, 38.0, 8.0), {"speed_min": 100.0, "speed_max": 800.0})))
	return _phases(0.5, start, loop, 0.45, end)


# --- Underdog Revolt

const FLAME_ROOT := 72.0 # px below the middle of the picture
# id, picture, root on the car, where the tip points (0 front, 90 right, 180 back), scale, leaps per second
const FLAMES := [["l1", "b", Vector2(-92, -40), 232.0, 1.25, 1.31], ["r1", "a", Vector2(92, -90), 130.0, 1.2, 1.17], ["l2", "a", Vector2(-96, 150), 214.0, 1.5, 1.07],
	["r2", "c", Vector2(96, 120), 144.0, 1.5, 1.43], ["b1", "c", Vector2(-52, 232), 192.0, 1.45, 1.23], ["b2", "b", Vector2(56, 232), 166.0, 1.55, 1.57]]

func _leaps() -> Array:
	var sources := []
	for i in FLAMES.size(): sources.append(_osc("leap_" + FLAMES[i][0], FLAMES[i][5], 360.0 * fposmod(i * 0.381, 1.0)))
	return sources


func _flame(id: String, row: Array, size: float, mods: Array) -> Dictionary:
	var turn: float = row[3]
	var scale: float = row[4] * size
	var at: Vector2 = row[2]
	return _sprite(id, "fx.flame_tongue_" + row[1], at + Vector2(0, -FLAME_ROOT * scale).rotated(deg_to_rad(turn)), Vector2(scale, scale), 3, 1.0, mods, Vector2(0, FLAME_ROOT), "ADDITIVE", turn)


func _underdog() -> Dictionary:
	var start := [_glow("start.body", Vector2(0, 60), Vector2(820, 1040), 0, 0.95, "fx.road_glow_orange", [_ramp("start.body", 0.0, 0.2)]),
		_burst("start.ember_burst", "fx.underdog_revolt_ember_burst", Vector2(0, 170), 4, 1.0, 0.8, {"size_start": 260.0, "size_end": 400.0})]
	var loop := [_glow("loop.body", Vector2(0, 60), Vector2(820, 1040), 0, 0.95, "fx.road_glow_orange", [
		_mod("loop.body.a", _src("leap_l2"), -1.0, 1.0, 0.6, 1.0, "VISUAL_OPACITY_MULTIPLIER"), _mod("loop.body.b", _src("leap_r2"), -1.0, 1.0, 0.7, 1.0, "VISUAL_OPACITY_MULTIPLIER")])]
	for i in FLAMES.size():
		var row: Array = FLAMES[i]
		var id: String = "loop.flame_" + row[0]
		var leap := _src("leap_" + row[0])
		# gone for a little less than half of every wave, otherwise up and down in about 0.45 s; every leap has another height
		loop.append(_flame(id, row, 1.0, [_mod(id + ".long", leap, -0.25, 1.0, 0.2, 1.15, "TRANSFORM_SCALE_Y"), _mod(id + ".wide", leap, -0.25, 0.8, 0.45, 1.1, "TRANSFORM_SCALE_X"),
			_mod(id + ".lit", leap, -0.25, 0.2, 0.0, 1.0, "VISUAL_OPACITY_MULTIPLIER"), _mod(id + ".height", _src("slow" if i % 2 == 0 else "slower"), -1.0, 1.0, 0.75, 1.1, "TRANSFORM_SCALE_Y"),
			_mod(id + ".lean", _src("flutter"), -1.0, 1.0, -9.0, 9.0, "TRANSFORM_ROTATION_DEGREES")]))
		if i >= 1 and i <= 4: # they leap higher, one after the other
			id = "start.flame_" + row[0]
			var at := 0.05 * i
			start.append(_flame(id, row, 1.3, [_tm(id + ".up", "TRANSFORM_SCALE_Y", at, at + 0.2, 0.15, 1.2), _tm(id + ".wide", "TRANSFORM_SCALE_X", at, at + 0.2, 0.4, 1.1),
				_tm(id + ".down", "TRANSFORM_SCALE_Y", at + 0.25, 0.7, 1.0, 0.25), _ramp(id, at, at + 0.07), _ramp(id, 0.55, 0.7, 1.0, 0.0)]))
	# torn off flames and embers: thrown up, then they lie on the road and go out
	loop.append(_world("loop.torn", "fx.flame_tongue_c", Vector2(0, 300), 2, 3.1, 0.42, _join(_box(230.0, 60.0), {"size_start": 130.0, "size_end": 60.0, "size_multiplier_min": 0.7, "size_multiplier_max": 1.2, "alpha_start": 0.8, "color_rgba": WHITE,
		"direction_degrees": 180.0, "spread_degrees": 70.0, "speed_min": 60.0, "speed_max": 260.0, "rotation_min_degrees": 150.0, "rotation_max_degrees": 210.0})))
	var ember := {"size_start": 40.0, "size_end": 10.0, "size_multiplier_min": 0.5, "size_multiplier_max": 1.6, "color_rgba": FIRE, "rotation_max_degrees": 360.0, "direction_degrees": 180.0, "spread_degrees": 200.0, "speed_min": 120.0, "speed_max": 620.0}
	loop.append(_world("loop.embers", "fx.talent_impact_ember", Vector2(0, 90), 5, 17.0, 0.9, _join(ember, _box(250.0, 340.0))))
	var end := [_flash("end.flash", Vector2(0, 60), 0.45, 300.0, 520.0, 0.9, FIRE),
		_burst("end.flames", "fx.flame_tongue_a", Vector2(0, 170), 3, 5.0, 0.42, _join(_box(220.0, 260.0), {"size_start": 130.0, "size_end": 290.0, "size_multiplier_min": 0.75, "size_multiplier_max": 1.2, "color_rgba": WHITE, "direction_degrees": 180.0, "spread_degrees": 70.0,
			"speed_min": 200.0, "speed_max": 450.0, "rotation_min_degrees": 145.0, "rotation_max_degrees": 215.0})),
		_once("end.embers", "fx.talent_impact_ember", Vector2(0, 60), 5, 24.0, 1.1, _join(ember, _join(_box(260.0, 400.0), {"size_start": 46.0, "spread_degrees": 360.0, "speed_max": 900.0})))]
	return _phases(0.7, start, loop, 0.45, end)


# --- Snow Boarder

func _crystal(size: float, size_end: float, fast: float) -> Dictionary:
	return _join(_box(230.0, 120.0), {"size_start": size, "size_end": size_end, "size_multiplier_min": 0.5, "size_multiplier_max": 1.5, "color_rgba": PALE_ICE, "direction_degrees": 180.0, "spread_degrees": 230.0,
		"speed_min": 100.0, "speed_max": fast, "rotation_max_degrees": 360.0, "angular_velocity_min_degrees_per_second": -300.0, "angular_velocity_max_degrees_per_second": 300.0})


func _ice_track(color: Array) -> Dictionary:
	return {"size_start": 150.0, "size_end": 140.0, "size_multiplier_min": 0.95, "size_multiplier_max": 1.1, "color_rgba": color, "rotation_min_degrees": -2.0, "rotation_max_degrees": 2.0}


func _alpha(layer: Dictionary) -> Dictionary:
	layer["blend_mode"] = "ALPHA"
	return layer


func _snow() -> Dictionary:
	var start := [_glow("start.body", Vector2(0, 40), Vector2(760, 1040), 0, 1.0, "fx.road_glow_cyan", [_ramp("start.body", 0.0, 0.3)]),
		_flash("start.flash", Vector2(0, 150), 0.5, 170.0, 460.0, 0.8, ICE),
		_once("start.crystals", "fx.energy_shard", Vector2(0, 180), 5, 14.0, 0.8, _crystal(46.0, 16.0, 1000.0))]
	var loop := [_glow("loop.body", Vector2(0, 40), Vector2(720, 1020), 0, 0.95, "fx.road_glow_cyan", _breathe("loop.body", 0.6)),
		# dark under the lines, or they vanish on white snow
		_alpha(_world("loop.shade", "fx.road_shade_teal", Vector2(0, 260), 0, 9.0, 0.95, {"size_start": 250.0, "size_end": 220.0, "alpha_start": 0.85}))]
	for side in [["l", -1.0, 4.3, "a"], ["r", 1.0, 3.7, "b"]]:
		var m := Vector2(side[1], 1.0)
		start.append(_alpha(_burst("start.powder_" + side[0], "fx.snow_boarder_powder_fan", Vector2(140, 250) * m, 3, 1.0, 0.65, {"size_start": 150.0, "size_end": 260.0, "alpha_start": 0.95,
			"direction_degrees": fposmod(140.0 * side[1], 360.0), "speed_min": 260.0, "speed_max": 260.0, "rotation_min_degrees": -20.0 * side[1], "rotation_max_degrees": -20.0 * side[1]})))
		loop.append(_world("loop.track_" + side[0], "fx.ice_track_" + side[3], Vector2(84, 230) * m, 2, 17.0, 0.9, _ice_track(ICE)))
		loop.append(_alpha(_world("loop.powder_" + side[0], "fx.energy_mist_" + side[3], Vector2(125, 150) * m, 3, side[2], 0.7, _join(_box(50.0, 190.0), {"size_start": 60.0, "size_end": 190.0, "size_multiplier_min": 0.7, "size_multiplier_max": 1.3,
			"alpha_start": 0.85, "color_rgba": [0.93, 0.98, 1.0, 1.0], "direction_degrees": fposmod(125.0 * side[1], 360.0), "spread_degrees": 40.0, "speed_min": 120.0, "speed_max": 420.0, "rotation_max_degrees": 360.0}))))
	loop.append(_world("loop.crystals", "fx.energy_shard", Vector2(0, 200), 5, 9.0, 0.8, _crystal(34.0, 10.0, 520.0)))
	loop.append(_world("loop.breakup", "fx.talent_impact_ember", Vector2(0, 330), 4, 14.0, 1.1, _join(_box(230.0, 80.0), {"size_start": 30.0, "size_end": 8.0, "size_multiplier_min": 0.4, "size_multiplier_max": 1.5, "color_rgba": ICE,
		"spread_degrees": 360.0, "speed_min": 10.0, "speed_max": 130.0, "rotation_max_degrees": 360.0})))
	loop.append(_world("loop.drift", "fx.energy_mist_b", Vector2(0, 340), 1, 3.1, 1.1, _join(_mist([0.6, 0.97, 1.0, 1.0], 0.45), _box(280.0, 70.0))))
	var end := [_flash("end.flash", Vector2(0, 160), 0.4, 200.0, 470.0, 0.9, ICE),
		_once("end.crystals", "fx.energy_shard", Vector2(0, 160), 5, 18.0, 0.9, _crystal(48.0, 14.0, 900.0)),
		_once("end.track", "fx.ice_track_b", Vector2(0, 230), 2, 4.0, 0.8, _join(_ice_track(PALE_ICE), _join(_box(190.0, 60.0), {"size_end": 175.0})))]
	return _phases(0.6, start, loop, 0.4, end)


# --- Photosynthesis

func _toward_car(from: Vector2, life: float, reach := 0.85) -> Dictionary:
	var v := -from * reach / life
	return {"direction_degrees": fposmod(rad_to_deg(atan2(v.x, -v.y)), 360.0), "spread_degrees": 16.0, "speed_min": v.length() * 0.8, "speed_max": v.length() * 1.15}


func _sunlight() -> Dictionary:
	var start := [_glow("start.gold", Vector2.ZERO, Vector2(900, 1150), 0, 1.0, "fx.road_glow_gold", [_ramp("start.gold", 0.0, 0.2), _ramp("start.gold", 0.45, 0.7, 1.0, 0.45)]),
		_glow("start.lime", Vector2.ZERO, LIME_SIZE, 1, 1.0, "fx.road_glow_lime", [_ramp("start.lime", 0.35, 0.7)]),
		_burst("start.rays", "fx.photosynthesis_sun_rays", Vector2(0, -30), 4, 1.0, 0.6, {"size_start": 430.0, "size_end": 120.0, "color_rgba": SUN}),
		_burst("start.touch", AURA, Vector2.ZERO, 3, 1.0, 0.85, {"size_start": 480.0, "size_end": 330.0, "alpha_start": 0.7, "color_rgba": LIME})]
	var loop := [_glow("loop.lime", Vector2.ZERO, LIME_SIZE, 1, 1.0, "fx.road_glow_lime", [_mod("loop.lime.breath", _src("breath3"), -1.0, 1.0, 0.45, 1.0, "VISUAL_OPACITY_MULTIPLIER"),
			_mod("loop.lime.swell", _src("breath3"), -1.0, 1.0, 0.9, 1.1, "TRANSFORM_SCALE_X"), _mod("loop.lime.swell_y", _src("breath3"), -1.0, 1.0, 0.92, 1.06, "TRANSFORM_SCALE_Y")]),
		_glow("loop.gold", Vector2(0, -20), Vector2(620, 860), 0, 0.8, "fx.road_glow_gold", [_mod("loop.gold.breath", _src("breath3"), -1.0, 1.0, 1.0, 0.4, "VISUAL_OPACITY_MULTIPLIER")]),
		_local("loop.outline", "fx.photosynthesis_energy_aura_a", Vector2.ZERO, 2, 1.5, 1.3, {"size_start": 330.0, "size_end": 365.0, "alpha_start": 0.8})]
	# seen from above, what comes down is large and shrinks into the car
	for row in [["a", Vector2(-250, -330), 6.1], ["b", Vector2(270, -120), 5.3], ["c", Vector2(-60, 400), 4.7]]:
		loop.append(_local("loop.motes_" + row[0], "fx.talent_impact_ember", row[1], 5, row[2], 1.1, _join(_join(_box(300.0, 300.0), {"size_start": 78.0, "size_end": 16.0, "size_multiplier_min": 0.5, "size_multiplier_max": 1.5,
			"alpha_start": 0.35, "alpha_end": 1.0, "color_rgba": SUN, "rotation_max_degrees": 360.0}), _toward_car(row[1], 1.1))))
	for row in [["a", Vector2(-170, -250), 1.9, 0.8, 145.0], ["b", Vector2(190, -190), 1.5, 0.95, 222.0]]: # shafts lean towards the car
		var shaft := _join(_box(150.0, 200.0), {"size_start": 380.0, "size_end": 190.0, "size_multiplier_min": 0.75, "size_multiplier_max": 1.2, "alpha_start": 0.8, "alpha_end": 0.25, "color_rgba": SUN,
			"rotation_min_degrees": row[4] + 172.0, "rotation_max_degrees": row[4] + 188.0})
		var from: Vector2 = row[1]
		var layer := _local("loop.shaft_" + row[0], "fx.sun_shaft", from, 6, row[2], row[3], _join(shaft, _toward_car(from, row[3], 0.75)))
		layer["render_plane"] = "OVER_VEHICLE"
		loop.append(layer)
		layer = _burst("start.shaft_" + row[0], "fx.sun_shaft", from * 1.15, 6, 3.0, 0.65, _join(_join(shaft, _toward_car(from * 1.15, 0.65, 0.8)), {"size_start": 470.0, "alpha_start": 1.0}))
		layer["render_plane"] = "OVER_VEHICLE"
		start.append(layer)
	loop.append(_world("loop.leaves", "fx.energy_spark", Vector2(0, 120), 4, 5.0, 1.2, _join(_fleck(LIME, 56.0, 14.0), {"speed_min": 20.0, "speed_max": 260.0})))
	var end := [_flash("end.flash", Vector2.ZERO, 0.5, 300.0, 560.0, 1.0, LIME),
		_burst("end.outline", "fx.photosynthesis_energy_aura_b", Vector2.ZERO, 2, 1.0, 0.5, {"size_start": 340.0, "size_end": 440.0}),
		_once("end.motes", "fx.talent_impact_ember", Vector2.ZERO, 5, 24.0, 1.1, _join(_fleck(SUN, 60.0, 12.0), {"spread_degrees": 360.0, "speed_min": 80.0, "speed_max": 700.0}))]
	return _phases(0.7, start, loop, 0.5, end)


# --- Night Vision

func _wave(size: float, size_end: float, slow: float, fast: float, alpha := 1.0) -> Dictionary:
	return {"emitter": {"shape": "BOX", "size": [50.0, 30.0]}, "size_start": size, "size_end": size_end, "size_multiplier_min": 0.85, "size_multiplier_max": 1.2, "alpha_start": alpha, "color_rgba": CYAN,
		"direction_degrees": 0.0, "spread_degrees": 5.0, "speed_min": slow, "speed_max": fast, "rotation_min_degrees": -6.0, "rotation_max_degrees": 6.0}


func _night() -> Dictionary:
	var nose := Vector2(0, -300)
	var grain := [0.6, 1.0, 1.0, 1.0]
	var start := [_glow("start.body", Vector2.ZERO, Vector2(760, 1060), 0, 0.95, "fx.road_glow_cyan", [_ramp("start.body", 0.0, 0.2)]),
		_glow("start.ahead", Vector2(0, -640), Vector2(980, 1150), 0, 1.0, "fx.road_glow_cyan", [_ramp("start.ahead", 0.2, 0.6)]),
		_burst("start.ring", "fx.shield_ripple", Vector2.ZERO, 3, 1.0, 0.65, {"color_rgba": CYAN, "rotation_max_degrees": 360.0, "size_start": 180.0, "size_end": 720.0}),
		_flash("start.flash", Vector2(0, -120), 0.4, 170.0, 420.0, 0.8, CYAN),
		_local("start.wave", "fx.scan_wave_a", nose, 2, 4.3, 0.9, _wave(170.0, 540.0, 850.0, 1000.0))]
	var loop := [_glow("loop.body", Vector2.ZERO, Vector2(700, 1000), 0, 0.75, "fx.road_glow_cyan", _breathe("loop.body", 0.55)),
		_glow("loop.ahead", Vector2(0, -640), Vector2(980, 1150), 0, 1.0, "fx.road_glow_cyan", _breathe("loop.ahead", 0.65, true)),
		_local("loop.wave_a", "fx.scan_wave_a", nose, 2, 1.7, 0.95, _wave(170.0, 540.0, 800.0, 950.0)),
		_local("loop.wave_b", "fx.scan_wave_b", nose, 2, 1.1, 0.8, _wave(130.0, 420.0, 950.0, 1150.0, 0.85)),
		_local("loop.mist", "fx.energy_mist_a", Vector2(0, -380), 1, 3.7, 0.9, _join(_wave(130.0, 300.0, 500.0, 900.0, 0.5), {"spread_degrees": 50.0, "rotation_max_degrees": 360.0})),
		_world("loop.grains", "fx.energy_spark", Vector2(0, -760), 5, 14.0, 0.8, _join(_fleck(grain, 44.0, 12.0), _join(_box(620.0, 620.0), {"speed_min": 10.0, "speed_max": 90.0})))]
	for side in [["l", -1.0, 5.3], ["r", 1.0, 4.7]]: # the eyes of the car
		loop.append(_local("loop.eye_" + side[0], AURA, Vector2(62.0 * side[1], -232.0), 4, side[2], 0.4, {"size_start": 85.0, "size_end": 110.0, "alpha_start": 0.8, "color_rgba": CYAN}))
	var end := [_burst("end.wave", "fx.scan_wave_a", nose, 2, 1.0, 0.7, _join(_wave(260.0, 780.0, 1200.0, 1200.0), {"size_multiplier_min": 1.0, "size_multiplier_max": 1.0})),
		_flash("end.flash", Vector2(0, -300), 0.45, 300.0, 600.0, 0.9, CYAN),
		_once("end.grains", "fx.energy_spark", Vector2(0, -620), 5, 18.0, 0.9, _join(_fleck(grain, 50.0, 12.0), _join(_box(560.0, 620.0), {"direction_degrees": 0.0, "speed_min": 20.0, "speed_max": 400.0})))]
	return _phases(0.6, start, loop, 0.45, end)


# --- Chain Bind

func _write_linked(id: String, display_name: String, phases: Dictionary, inputs: Array, sources: Array) -> bool:
	return _save({"schema_version": 1, "preset_id": id, "display_name": display_name, "category": category, "default_space_mode": "VEHICLE_LOCAL", "lifecycle": {"mode": "START_LOOP_END"}, "runtime_inputs": inputs,
		"link_target": {"source_anchor": "FRONT", "target_anchor": "REAR_CENTER", "target_offset": [EYE_AT.x, EYE_AT.y]}, "runtime_modulation_sources": [_phase("t", 1.0 / PERIOD)] + sources, "phases": phases})


func _at(layer: Dictionary, anchor: String, over := true) -> Dictionary:
	layer["anchors"] = [anchor]
	if over: layer["render_plane"] = "OVER_VEHICLE"
	return layer


func _strip(id: String, part: String, extra: Dictionary, mods: Array) -> Dictionary:
	var row: Array = {"shade": ["fx.chain_shade", "STRETCH", "OVER_VEHICLE", "ALPHA", 1, CHAIN_W * 1.35, 0.8], "glow": ["fx.chain_bind_heat_glow", "STRETCH", "UNDER_VEHICLE", "ADDITIVE", 1, 470.0, 1.0],
		"links": ["fx.chain_link_thick", "TILE", "OVER_VEHICLE", "ALPHA", 2, CHAIN_W, 1.0], "heat": ["fx.chain_link_thick_heat", "TILE", "OVER_VEHICLE", "ADDITIVE", 3, CHAIN_W, 1.0]}[part]
	return {"id": id, "type": "LINK_STRIP", "enabled": true, "importance": "CORE", "anchors": ["FRONT"], "blend_mode": row[3], "render_plane": row[2], "sort_order": row[4], "modulations": mods,
		"parameters": _join({"texture_asset_ref": row[0], "texture_mode": row[1], "width_source_px": row[5], "opacity": row[6], "sag_source_px": CHAIN_SAG, "segments": 12}, extra),
		"transform": {"offset": [RING_AT.x, RING_AT.y], "rotation_degrees": 0.0, "scale": [1.0, 1.0]}}


func _sag(id: String, source: Dictionary, in_min: float, in_max: float, a: float, b: float) -> Dictionary:
	var mod := _mod(id, source, in_min, in_max, a, b, "LINK_SAG_OFFSET")
	mod["operation"] = "ADD"
	return mod


## Two slow waves: the chain swings, also when it is tight.
func _swing(id: String, tension := true) -> Array:
	var mods := [_sag(id + ".sway", _src("sway"), -1.0, 1.0, -26.0, 26.0), _sag(id + ".sway_b", _src("sway_b"), -1.0, 1.0, -15.0, 15.0)]
	if tension: mods.append(_sag(id + ".tension", _input("link_distance_ratio"), 0.7, 1.0, 0.0, -CHAIN_SAG))
	return mods


## Overstretched or just locked = thicker.
func _width(id: String) -> Array:
	return [_mod(id + ".strain_w", _input("link_distance_ratio"), 1.0, 1.5, 1.0, 1.12, "TRANSFORM_SCALE_X"), _mod(id + ".lock_w", _input("link_lock_pulse"), 0.0, 1.0, 1.0, 1.15, "TRANSFORM_SCALE_X")]


## Tighter = hotter, the lock pulse flares, and the heat never stands still.
func _hot(id: String) -> Array:
	return [_mod(id + ".taut", _input("link_distance_ratio"), 0.7, 1.0, 0.8, 1.0, "VISUAL_OPACITY_MULTIPLIER"), _mod(id + ".lock", _input("link_lock_pulse"), 0.0, 1.0, 1.0, 1.4, "VISUAL_OPACITY_MULTIPLIER"),
		_mod(id + ".breath", _src("flutter"), -1.0, 1.0, 0.7, 1.0, "VISUAL_OPACITY_MULTIPLIER")]


func _ember_drop(id: String, at: float, rate: float) -> Dictionary:
	var layer := _at(_local(id, "fx.talent_impact_ember", RING_AT, 5, rate, 0.6, _join(_box(110.0, 150.0), {"size_start": 34.0, "size_end": 8.0, "size_multiplier_min": 0.5, "size_multiplier_max": 1.7, "color_rgba": HOT, "rotation_max_degrees": 360.0,
		"direction_degrees": 180.0, "spread_degrees": 170.0, "speed_min": 60.0, "speed_max": 320.0, "acceleration": [0.0, 900.0]})), "FRONT")
	layer["link_point_t"] = at
	return layer


func _clamp(id: String, heat: bool, mods: Array) -> Dictionary:
	return _at(_sprite(id, "fx.chain_bind_clamp" + ("_heat" if heat else ""), CLAMP_AT, Vector2(0.75, 0.75), 5 if heat else 4, 1.0, mods, Vector2.ZERO, "ADDITIVE" if heat else "ALPHA"), "FRONT")


func _lock(id: String, anchor: String, at: Vector2) -> Dictionary:
	return _at(_sprite(id, "fx.chain_bind_snap_flash", at, Vector2(0.6, 0.6), 6, 1.0, [_mod(id + ".pulse", _input("link_lock_pulse"), 0.0, 1.0, 0.0, 1.0, "VISUAL_OPACITY_MULTIPLIER"),
		_mod(id + ".size", _input("link_lock_pulse"), 0.0, 1.0, 0.7, 1.2, "TRANSFORM_SCALE_X"), _mod(id + ".size_y", _input("link_lock_pulse"), 0.0, 1.0, 0.7, 1.2, "TRANSFORM_SCALE_Y")]), anchor)


func _chain() -> Dictionary:
	var start := []
	var loop := []
	var end := []
	for part in ["shade", "glow", "links", "heat"]:
		var id: String = "start.chain_" + part
		start.append(_strip(id, part, {"reveal_seconds": 0.12}, [_sag(id + ".sag", _src("t"), 0.27 / PERIOD, 0.9 / PERIOD, -CHAIN_SAG, 0.0)] + _swing(id, false)))
		id = "loop.chain_" + part
		loop.append(_strip(id, part, {}, _swing(id) + (_hot(id) if part in ["glow", "heat"] else []) + (_width(id) if part != "glow" else [])))
		id = "end.chain_" + part
		end.append(_strip(id, part, {"retract_seconds": 0.38}, [_sag(id + ".tension", _input("link_distance_ratio"), 0.7, 1.0, 0.0, -CHAIN_SAG)]))
	for heat in [false, true]:
		var id: String = "start.clamp" + ("_heat" if heat else "")
		start.append(_clamp(id, heat, [_tm(id + ".x", "TRANSFORM_SCALE_X", 0.0, 0.3, 1.6, 1.0), _tm(id + ".y", "TRANSFORM_SCALE_Y", 0.0, 0.3, 1.6, 1.0)]))
		id = "loop.clamp" + ("_heat" if heat else "")
		loop.append(_clamp(id, heat, _hot(id) if heat else []))
	loop.append(_lock("loop.lock_flash", "FRONT", RING_AT))
	loop.append(_ember_drop("loop.embers_a", 0.3, 7.3))
	loop.append(_ember_drop("loop.embers_b", 0.72, 5.9))
	end.append(_alpha(_at(_burst("end.clamp", "fx.chain_bind_clamp", CLAMP_AT, 4, 1.0, 0.4, {"size_start": 96.0, "size_end": 96.0}), "FRONT")))
	return _phases(0.9, start, loop, 0.4, end)


func _shackle() -> Dictionary:
	var start := [_at(_glow("start.road", Vector2(0, -130), Vector2(760, 1000), 0, 1.0, "fx.road_glow_orange", [_ramp("start.road", 0.06, 0.15)]), "REAR_CENTER", false)]
	var loop := [_at(_glow("loop.road", Vector2(0, -130), Vector2(720, 960), 0, 0.9, "fx.road_glow_orange", _breathe("loop.road", 0.6)), "REAR_CENTER", false)]
	var end := []
	# the band on the rear bumper and one turn of the chain over the roof: steel (normal blend) + its glow (added)
	for row in [["band", "fx.chain_bind_shackle", BAND_AT, Vector2(0.64, 0.64), 0, 163.84], ["wrap", "fx.chain_link_thick", Vector2(0, -190), Vector2(1.06, 0.82), 2, 140.0]]:
		for heat in [false, true]:
			var tex: String = row[1] + ("_heat" if heat else "")
			var blend := "ADDITIVE" if heat else "ALPHA"
			var id: String = "start." + row[0] + ("_heat" if heat else "")
			start.append(_at(_sprite(id, tex, row[2], row[3], row[4] + int(heat), 1.0, [_ramp(id, 0.0, 0.09), _tm(id + ".x", "TRANSFORM_SCALE_X", 0.06, 0.3, 1.6, 1.0), _tm(id + ".y", "TRANSFORM_SCALE_Y", 0.06, 0.3, 1.6, 1.0)], Vector2.ZERO, blend), "REAR_CENTER"))
			id = "loop." + row[0] + ("_heat" if heat else "")
			loop.append(_at(_sprite(id, tex, row[2], row[3], row[4] + int(heat), 1.0, _hot(id) if heat else [], Vector2.ZERO, blend), "REAR_CENTER"))
			if not heat: end.append(_alpha(_at(_burst("end." + row[0], tex, row[2], row[4], 1.0, 0.35, {"size_start": row[5], "size_end": row[5] * 1.15}), "REAR_CENTER")))
	start.append(_at(_burst("start.hit_flash", "fx.chain_bind_snap_flash", EYE_AT, 6, 1.0, 0.4, {"size_start": 170.0, "size_end": 110.0}), "REAR_CENTER"))
	start.append(_at(_burst("start.hit_sparks", "fx.furious_overtake_spark", EYE_AT, 6, 10.0, 0.5, _snap_spark(60.0, 520.0)), "REAR_CENTER"))
	loop.append(_lock("loop.lock_flash", "REAR_CENTER", EYE_AT))
	end.append(_once("end.embers", "fx.talent_impact_ember", Vector2(0, 120), 5, 14.0, 0.9, _join(_fleck(HOT, 40.0, 8.0), {"spread_degrees": 360.0})))
	return _phases(0.6, start, loop, 0.35, end)


func _snap_spark(size: float, fast: float) -> Dictionary:
	return {"size_start": size, "size_end": 18.0, "size_multiplier_min": 0.6, "size_multiplier_max": 1.4, "color_rgba": [1.0, 0.72, 0.38, 1.0], "direction_degrees": 180.0, "spread_degrees": 360.0, "speed_min": 200.0, "speed_max": fast, "rotation_max_degrees": 360.0}


func _snap() -> Dictionary:
	var layers := []
	for part in ["glow", "links", "heat"]:
		var id: String = "one_shot.chain_" + part
		layers.append(_strip(id, part, {"gap_seconds": 0.3, "gap_sag_source_px": 90.0}, [_ramp(id, 0.3, 0.7, 1.0, 0.0) if part == "links" else _ramp(id, 0.1, 0.5, 1.0, 0.0)]))
	layers.append(_alpha(_at(_burst("one_shot.clamp", "fx.chain_bind_clamp", CLAMP_AT, 4, 1.0, 0.6, {"size_start": 96.0, "size_end": 96.0}), "FRONT")))
	for row in [["snap_flash", "fx.chain_bind_snap_flash", 5, 1.0, 0.35, {"size_start": 120.0, "size_end": 200.0, "rotation_max_degrees": 360.0}, 0.5], ["snap_sparks", "fx.furious_overtake_spark", 6, 16.0, 0.6, _snap_spark(85.0, 800.0), 0.5],
			["release_sparks", "fx.furious_overtake_spark", 6, 6.0, 0.4, _snap_spark(60.0, 420.0), 1.0]]:
		var layer := _at(_burst("one_shot." + row[0], row[1], RING_AT, row[2], row[3], row[4], row[5]), "FRONT")
		layer["link_point_t"] = row[6]
		layers.append(layer)
	# broken links fly to both sides, lie on the road and cool down
	layers.append(_alpha(_once("one_shot.shards", "fx.chain_shard", Vector2(0, -330), 4, 9.0, 1.3, _join(_box(120.0, 160.0), {"size_start": 125.0, "size_end": 100.0, "size_multiplier_min": 0.75, "size_multiplier_max": 1.2, "spread_degrees": 360.0,
		"speed_min": 120.0, "speed_max": 480.0, "rotation_max_degrees": 360.0, "angular_velocity_min_degrees_per_second": -420.0, "angular_velocity_max_degrees_per_second": 420.0}))))
	layers.append(_once("one_shot.embers", "fx.talent_impact_ember", Vector2(0, -330), 5, 18.0, 1.1, _join(_fleck(HOT, 46.0, 8.0), {"spread_degrees": 360.0, "speed_min": 60.0, "speed_max": 700.0})))
	return _phases(0.7, layers, [], 0.05, [])
