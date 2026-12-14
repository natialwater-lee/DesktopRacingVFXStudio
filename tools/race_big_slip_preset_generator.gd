extends SceneTree
# Race big slip effects (VFX batch 3, dev-brief-vfx-batch3-v1, 2026-12-15 지훈). Run:
#   godot --headless --path <studio> --script res://tools/race_big_slip_preset_generator.gd
# Two one-shot packages. Every car gets the same effect (no HERO layer); the Game starts them on a big slip and colours
# each start with tint_rgb, so the art is white / grey. No screen shake, no full-screen flash, no pulse above 8 Hz.
# (The overtake rush and the P1 change halo of the first mockups were removed, 지훈 12-15.)
# Vehicle packages use source px (car canvas 256 x 512, about 10.5 source px = 1 screen px at race size; +X = the car's
# right, -Y = forward). The world package uses world px at track scale 1 (a car ~24 x 49, road ~49 wide).
#   race.big_slip_smoke  WORLD_AREA where the big slip started (root at the car, local -Y = the car's heading), stays there
#                        1.2 s while it spreads and fades. Three weather sets, the Game keeps one with skip_layer_ids:
#                        smoke_* (clear / heatwave: road smoke puffs + dragged trails), mist_* + spray (rain: spray fans
#                        off the rear wheels + mist puffs; mist_day_* = a lighter second copy the Game adds in day rain,
#                        about x1.5 density on a bright road), powder_* + flakes (snow).
#   race.big_slip_sparks VEHICLE_LOCAL on the sliding car, 0.45 s: friction sparks off the outer rear wheel (sparks_l /
#                        sparks_r: the Game keeps the side the car slides toward). Brighter at night through the tint.
const OUT_DIR := "res://presets/examples/"
const VfxPresetPipelineModel := preload("res://src/app/vfx_preset_pipeline.gd")

# GPT art (지훈 2026-12-15), trimmed and turned to the Studio axis (front = up): race_road_smoke_puff 256 x 256,
# race_road_smoke_trail 74 x 256 (clump up, tail down), race_rain_spray_mist 112 x 256 (narrow end up, fans out down).
const SMOKE_PUFF := "fx.race_road_smoke_puff"
const SMOKE_TRAIL := "fx.race_road_smoke_trail"
const RAIN_SPRAY := "fx.race_rain_spray_mist"

const SMOKE_SECONDS := 1.2
const SPARK_SECONDS := 0.45 # 지훈 12-15: 0.3 s was too short in the clips


func _init() -> void:
	_write("race.big_slip_smoke", _big_slip_smoke())
	_write("race.big_slip_sparks", _big_slip_sparks())
	quit(0)


func _preset(id: String, display: String, category: String, space: String, duration: float, layers: Array) -> Dictionary:
	return {
		"schema_version": 1.0,
		"preset_id": id,
		"display_name": display,
		"category": category,
		"lifecycle": {"mode": "START_LOOP_END"},
		"default_space_mode": space,
		"runtime_inputs": [],
		"runtime_modulation_sources": [{"id": "start.t", "type": "LINEAR_PHASE", "frequency_hz": 1.0 / duration}],
		# Everything is in START; the Game stops each start with normal_stop_after_seconds = duration.
		"phases": {
			"start": {"duration_seconds": duration, "layers": layers},
			"loop": {"layers": []},
			"end": {"duration_seconds": 0.05, "layers": []},
		},
	}


# --- race.big_slip_smoke --------------------------------------------------------------------------------------------
# Root at the car where the big slip started (world px, local -Y = the car's heading). Puffs at the rear wheels and a
# little behind, staggered by 0.05..0.15 s, grow ~x2 and drift back while they fade (gone by 1.2 s). ALPHA (smoke is not
# light). WORLD plane = on the road under the cars.
func _big_slip_smoke() -> Dictionary:
	var d := SMOKE_SECONDS
	var t := func(s: float) -> float: return s / d
	var layers: Array = []
	# Per weather set four layers [texture, x, y, size (world px along the long side at start), delay, drift x, drift y,
	# rotation, grow, opacity]. Trails / spray fans keep rotation 0 (their head at the wheel, the tail back).
	var sets := {
		"smoke": [
			[SMOKE_PUFF, -7.0, 15.0, 13.0, 0.0, -3.0, 6.0, 0.0, 2.2, 0.8],
			[SMOKE_PUFF, 7.0, 15.0, 13.0, 0.03, 3.0, 6.0, 120.0, 2.2, 0.8],
			[SMOKE_TRAIL, -6.0, 30.0, 26.0, 0.06, -3.0, 10.0, 0.0, 1.6, 0.75],
			[SMOKE_TRAIL, 6.0, 31.0, 24.0, 0.1, 3.0, 11.0, 0.0, 1.6, 0.75],
		],
		"mist": [
			[RAIN_SPRAY, -8.0, 27.0, 26.0, 0.0, -4.0, 8.0, 0.0, 1.5, 0.95],
			[RAIN_SPRAY, 8.0, 27.0, 26.0, 0.02, 4.0, 8.0, 0.0, 1.5, 0.95],
			[SMOKE_PUFF, -5.0, 20.0, 12.0, 0.06, -4.0, 9.0, 60.0, 2.0, 0.55],
			[SMOKE_PUFF, 5.0, 22.0, 11.0, 0.1, 4.0, 10.0, 200.0, 2.0, 0.55],
		],
		# Day rain: the same spray fans and puffs again, lighter (with mist_* about x1.5 density on a bright road).
		"mist_day": [
			[RAIN_SPRAY, -8.0, 27.0, 26.0, 0.0, -4.0, 8.0, 0.0, 1.5, 0.5],
			[RAIN_SPRAY, 8.0, 27.0, 26.0, 0.02, 4.0, 8.0, 0.0, 1.5, 0.5],
			[SMOKE_PUFF, -5.0, 20.0, 12.0, 0.06, -4.0, 9.0, 60.0, 2.0, 0.3],
			[SMOKE_PUFF, 5.0, 22.0, 11.0, 0.1, 4.0, 10.0, 200.0, 2.0, 0.3],
		],
		"powder": [
			["fx.snow_boarder_powder_fan", -7.0, 14.0, 12.0, 0.0, -3.0, 6.0, 0.0, 2.2, 0.8],
			["fx.snow_boarder_powder_fan", 7.0, 14.0, 12.0, 0.03, 3.0, 6.0, 40.0, 2.2, 0.8],
			["fx.snow_boarder_powder_fan", -4.0, 22.0, 10.0, 0.08, -4.0, 9.0, 110.0, 2.2, 0.8],
			["fx.snow_boarder_powder_fan", 5.0, 25.0, 9.0, 0.14, 4.0, 10.0, 200.0, 2.2, 0.8],
		],
	}
	var long_side := {SMOKE_PUFF: 256.0 * 0.85, SMOKE_TRAIL: 256.0, RAIN_SPRAY: 256.0, "fx.snow_boarder_powder_fan": 128.0 * 0.8}
	for set_name in ["smoke", "mist", "mist_day", "powder"]:
		var rows: Array = sets[set_name]
		for i in rows.size():
			var p: Array = rows[i]
			var id := "start.%s_%d" % [set_name, i]
			var texture: String = p[0]
			var scale: float = float(p[3]) / float(long_side[texture])
			var delay: float = p[4]
			var grow: float = p[8]
			var layer := _wsprite(id, "ALPHA", texture, Vector2(float(p[1]), float(p[2])), Vector2(scale, scale), float(p[9]), i, [
				_t_mod(id + ".rise", "VISUAL_OPACITY_MULTIPLIER", t.call(delay), t.call(delay + 0.08), 0.0, 1.0),
				_t_mod(id + ".fade", "VISUAL_OPACITY_MULTIPLIER", t.call(delay + 0.3), t.call(1.2), 1.0, 0.0),
				_t_mod(id + ".grow_x", "TRANSFORM_SCALE_X", t.call(delay), t.call(1.2), 1.0, grow),
				_t_mod(id + ".grow_y", "TRANSFORM_SCALE_Y", t.call(delay), t.call(1.2), 1.0, grow),
				_t_mod(id + ".drift_x", "TRANSFORM_OFFSET_X", t.call(delay), t.call(1.2), 0.0, float(p[5]), "ADD"),
				# a fan / trail grows from its centre: drift it back by half its growth so the head stays near the wheel
				_t_mod(id + ".drift_y", "TRANSFORM_OFFSET_Y", t.call(delay), t.call(1.2), 0.0,
					float(p[6]) + (float(p[3]) * (grow - 1.0) * 0.5 if texture in [SMOKE_TRAIL, RAIN_SPRAY] else 0.0), "ADD"),
			])
			if float(p[7]) != 0.0:
				layer["modulations"].append(_t_mod(id + ".turn", "TRANSFORM_ROTATION_DEGREES", t.call(delay), t.call(1.2), 0.0, 25.0, "ADD"))
			layer["transform"]["rotation_degrees"] = float(p[7])
			layers.append(layer)
	# Rain: a fan of droplets thrown back off the rear wheels. Snow: flakes the same way.
	layers.append(_wparticles("start.spray", "fx.weather_rain_droplet", 9, 0.45, 2.6, 1.4, 0.85))
	layers.append(_wparticles("start.flakes", "fx.weather_snow_chunk", 9, 0.55, 2.2, 1.2, 0.9))
	return _preset("race.big_slip_smoke", "Race Big Slip Smoke", "SLIP", "WORLD_AREA", d, layers)


# --- race.big_slip_sparks -------------------------------------------------------------------------------------------
# Off the outer rear wheel (x +-118, y +150): a burst of white-hot sparks thrown back and out, plus the small spark fan.
func _big_slip_sparks() -> Dictionary:
	var d := SPARK_SECONDS
	var t := func(s: float) -> float: return s / d
	var layers: Array = []
	for side in [-1.0, 1.0]:
		var s := "l" if side < 0.0 else "r"
		var wheel := Vector2(side * 118.0, 150.0)
		layers.append({
			"id": "start.sparks_" + s, "type": "PARTICLE", "importance": "CORE", "blend_mode": "ADDITIVE",
			"render_plane": "UNDER_VEHICLE", "anchors": ["CENTER"], "enabled": true, "sort_order": 4.0,
			"transform": {"offset": [wheel.x, wheel.y], "rotation_degrees": 0.0, "scale": [1.0, 1.0]},
			# direction: degrees clockwise from forward (180 = straight back); back and outward on this side.
			"parameters": {"emission_mode": "BURST", "burst_count": 16, "emitter": {"shape": "CIRCLE", "radius": 20.0},
				"sprite_asset_ref": "fx.wheel_to_wheel_spark", "lifetime_seconds": 0.42,
				"direction_degrees": fposmod(180.0 - side * 35.0, 360.0), "spread_degrees": 50.0,
				"speed_min": 300.0, "speed_max": 650.0, "acceleration": [0.0, 0.0],
				"size_start": 110.0, "size_end": 30.0, "size_multiplier_min": 0.8, "size_multiplier_max": 1.2,
				"alpha_start": 1.0, "alpha_end": 0.0, "color_rgba": [1.0, 1.0, 1.0, 1.0],
				"rotation_min_degrees": 0.0, "rotation_max_degrees": 360.0,
				"angular_velocity_min_degrees_per_second": 0.0, "angular_velocity_max_degrees_per_second": 0.0},
		})
		var fan := "start.fan_" + s
		var fan_texture := "fx.wheel_to_wheel_spark_fan_l" if side < 0.0 else "fx.wheel_to_wheel_spark_fan_r"
		var fan_layer := _vsprite(fan, "UNDER_VEHICLE", "ADDITIVE", fan_texture, wheel + Vector2(side * 30.0, 50.0), Vector2(0.55, 0.55), 0.9, 3, [
			_t_mod(fan + ".rise", "VISUAL_OPACITY_MULTIPLIER", 0.0, t.call(0.03), 0.0, 1.0),
			_t_mod(fan + ".fall", "VISUAL_OPACITY_MULTIPLIER", t.call(0.15), t.call(0.45), 1.0, 0.0),
		])
		fan_layer["transform"]["rotation_degrees"] = side * 150.0 # the fan opens back and outward
		layers.append(fan_layer)
	return _preset("race.big_slip_sparks", "Race Big Slip Sparks", "SLIP", "VEHICLE_LOCAL", d, layers)


func _wparticles(id: String, texture: String, count: int, life: float, size_start: float, size_end: float, alpha: float) -> Dictionary:
	return {
		"id": id, "type": "PARTICLE", "importance": "CORE", "blend_mode": "ALPHA",
		"render_plane": "WORLD", "enabled": true, "sort_order": 8.0,
		"transform": {"offset": [0.0, 16.0], "rotation_degrees": 0.0, "scale": [1.0, 1.0]},
		"parameters": {"emission_mode": "BURST", "burst_count": count, "emitter": {"shape": "CIRCLE", "radius": 6.0},
			"sprite_asset_ref": texture, "lifetime_seconds": life, "direction_degrees": 180.0, "spread_degrees": 120.0,
			"speed_min": 18.0, "speed_max": 40.0, "acceleration": [0.0, 0.0],
			"size_start": size_start, "size_end": size_end, "size_multiplier_min": 0.8, "size_multiplier_max": 1.2,
			"alpha_start": alpha, "alpha_end": 0.0, "color_rgba": [1.0, 1.0, 1.0, 1.0],
			"rotation_min_degrees": 0.0, "rotation_max_degrees": 360.0,
			"angular_velocity_min_degrees_per_second": 0.0, "angular_velocity_max_degrees_per_second": 0.0},
	}


func _vsprite(id: String, plane: String, blend: String, texture: String, offset: Vector2, scale: Vector2, opacity: float, sort_order: int, modulations: Array) -> Dictionary:
	return {
		"id": id, "type": "TEXTURED_SPRITE", "importance": "CORE", "blend_mode": blend,
		"render_plane": plane, "anchors": ["CENTER"], "enabled": true, "sort_order": float(sort_order),
		"transform": {"offset": [offset.x, offset.y], "rotation_degrees": 0.0, "scale": [scale.x, scale.y], "modulation_pivot_local": [0.0, 0.0]},
		"parameters": {"texture_asset_ref": texture, "opacity": opacity},
		"modulations": modulations,
	}


func _wsprite(id: String, blend: String, texture: String, offset: Vector2, scale: Vector2, opacity: float, sort_order: int, modulations: Array) -> Dictionary:
	return {
		"id": id, "type": "TEXTURED_SPRITE", "importance": "CORE", "blend_mode": blend,
		"render_plane": "WORLD", "enabled": true, "sort_order": float(sort_order),
		"transform": {"offset": [offset.x, offset.y], "rotation_degrees": 0.0, "scale": [scale.x, scale.y], "modulation_pivot_local": [0.0, 0.0]},
		"parameters": {"texture_asset_ref": texture, "opacity": opacity},
		"modulations": modulations,
	}


func _t_mod(id: String, target: String, in_min: float, in_max: float, out_min: float, out_max: float, operation := "MULTIPLY") -> Dictionary:
	return {"id": id, "target": target, "operation": operation, "source": {"type": "PRESET_SOURCE", "source_id": "start.t"},
		"mapping": {"type": "LINEAR_RANGE", "input_min": in_min, "input_max": in_max, "output_min": out_min, "output_max": out_max}}


func _write(id: String, preset: Dictionary) -> void:
	var result: VfxResult = VfxPresetPipelineModel.new().build_document_from_value(preset)
	print("%s -> %s" % [id, "VALID" if result.success else "INVALID"])
	for issue in result.issues:
		print("  ", issue.code, " ", issue.message, " ", issue.json_pointer)
	var file := FileAccess.open(OUT_DIR + id + ".vfx.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(preset, "  ", true) + "\n")
	file.close()
