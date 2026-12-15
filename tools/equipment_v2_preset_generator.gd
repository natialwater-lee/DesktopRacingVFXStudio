extends "res://tools/talent_v2_preset_generator.gd"
# Special equipment of VFX batch 4-B (2026-12-16), built like the talents of 4-A v2 (see the parent script). Run:
#   godot --headless --path <studio> --script res://tools/equipment_v2_preset_generator.gd
# Super Booster Mk.IV (also worn by Mk.V). START = the 0.5 s in which the machine unfolds, LOOP = thrust, END = it folds.
#   START  energy from all around is sucked into the nozzles, which get brighter and brighter
#   LOOP   fire runs out of both nozzles; rings of energy are shot backwards one after another, left on the road, growing
#          and tearing; blue light on the road, sparks scattered behind
#   END    one last big ring, the fire dies down

const CHARGE_SEC := 0.5
const FIRE_WIDTH := 1.2 # the fire is this much thicker than its pictures, not longer
const NOZZLES := Vector2(0.0, 86.67) # source px from REAR_CENTER: between the Game's two flame sockets
const NOZZLE_L := -72.0
const NOZZLE_R := 70.22
const ICE := [0.6, 0.86, 1.0, 1.0]
const DEEP := [0.2, 0.5, 1.0, 1.0]
const WARM := [1.0, 0.66, 0.3, 1.0]


func _generate() -> bool:
	category = "SPECIAL_EQUIPMENT"
	return _write("equipment.super_booster.mk4", "Super Booster Mk.IV", _booster(1.0), [], _breath())


## k: size of everything that grows with the mark.
func _booster(k: float) -> Dictionary:
	var road := NOZZLES + Vector2(0.0, 330.0 * k)
	var start := [
		_glow("start.road", NOZZLES, Vector2(900, 900) * k, 0, 1.0, "fx.road_glow_blue", [_tm("start.road.in", "VISUAL_OPACITY_MULTIPLIER", 0.0, 0.5, 0.0, 1.0),
			_tm("start.road.x", "TRANSFORM_SCALE_X", 0.0, 0.5, 1.25, 0.8), _tm("start.road.y", "TRANSFORM_SCALE_Y", 0.0, 0.5, 1.25, 0.8)])]
	# light rays and grains from every side, faster and brighter the closer they get
	for row in [["side_l", 270.0, 560.0], ["side_r", 90.0, 560.0], ["rear_l", 222.0, 640.0], ["rear_r", 138.0, 640.0], ["rear", 180.0, 680.0]]:
		start.append(_inhale("start.ray_" + row[0], "fx.booster_flame_b", row[1], row[2] * k, 24.0, 0.3, 150.0 * k, 75.0, ICE))
	for row in [["l", 250.0, 520.0], ["r", 110.0, 520.0], ["front_l", 318.0, 560.0], ["front_r", 42.0, 560.0]]:
		start.append(_inhale("start.grain_" + row[0], "fx.talent_impact_ember", row[1], row[2] * k, 30.0, 0.32, 34.0, 16.0, ICE))
	start.append(_local("start.cloud", "fx.energy_mist_a", NOZZLES, 1, 22.0, 0.32, {"size_start": 560.0 * k, "size_end": 90.0, "alpha_start": 0.15, "alpha_end": 1.0, "color_rgba": DEEP,
		"rotation_max_degrees": 360.0, "angular_velocity_min_degrees_per_second": 120.0, "angular_velocity_max_degrees_per_second": 260.0}))
	var loop := [
		_glow("loop.road", road, Vector2(720, 1250) * k, 0, 1.0, "fx.road_glow_blue", _breathe("loop.road", 0.68)),
		_glow("loop.body", NOZZLES, Vector2(760, 720) * k, 0, 0.8, "fx.road_glow_blue", _breathe("loop.body", 0.6, true)),
		# ignition: two rings at once, a blast of light, sparks
		_once("loop.burst_flash", AURA, NOZZLES, 2, 1.0, 0.45, {"size_start": 240.0 * k, "size_end": 640.0 * k, "alpha_start": 1.0, "color_rgba": DEEP}),
		_once("loop.burst_ring", "fx.booster_blast_ring_a", NOZZLES + Vector2(0.0, 40.0), 4, 1.0, 0.6, _blast(210.0 * k, 720.0 * k, 420.0)),
		_once("loop.burst_sparks", "fx.talent_impact_ember", NOZZLES, 5, 26.0, 0.8, _scatter(34.0, 300.0, 1700.0, 100.0, ICE)),
		# the pulse: 6.1 rings a second and 1.3 much bigger ones (together under 8 a second)
		_world("loop.rings", "fx.booster_blast_ring_b", NOZZLES + Vector2(0.0, 30.0), 4, 6.1, 0.55, _blast(150.0 * k, 480.0 * k, 480.0)),
		_world("loop.rings_big", "fx.booster_blast_ring_a", NOZZLES + Vector2(0.0, 30.0), 4, 1.3, 0.7, _blast(200.0 * k, 680.0 * k, 420.0)),
		_world("loop.mist", "fx.energy_mist_b", NOZZLES + Vector2(0.0, 220.0), 1, 8.3, 0.8, _merged(_mist(DEEP, 0.5), {"emitter": {"shape": "BOX", "size": [150.0, 80.0]}, "size_start": 130.0 * k, "size_end": 330.0 * k})),
		_world("loop.sparks", "fx.talent_impact_ember", NOZZLES + Vector2(0.0, 60.0), 5, 34.0, 0.75, _scatter(30.0, 150.0, 1300.0, 80.0, ICE)),
		_world("loop.sparks_warm", "fx.talent_impact_ember", NOZZLES + Vector2(0.0, 60.0), 5, 8.3, 0.65, _scatter(26.0, 150.0, 900.0, 60.0, WARM))]
	var end := [
		_once("end.ring", "fx.booster_blast_ring_a", NOZZLES + Vector2(0.0, 40.0), 4, 1.0, 0.7, _blast(200.0 * k, 820.0 * k, 350.0)),
		_once("end.flash", AURA, NOZZLES, 2, 1.0, 0.5, {"size_start": 420.0 * k, "size_end": 620.0 * k, "alpha_start": 0.9, "color_rgba": DEEP}),
		_once("end.sparks", "fx.talent_impact_ember", NOZZLES, 5, 22.0, 0.9, _scatter(30.0, 100.0, 1200.0, 110.0, ICE))]
	for nozzle in [["l", NOZZLE_L, 19.0, 11.9], ["r", NOZZLE_R, 17.3, 13.1]]:
		var at := NOZZLES + Vector2(nozzle[1], 0.0)
		start.append(_glow("start.flare_" + nozzle[0], at, Vector2(230, 230) * k, 6, 1.0, "fx.super_booster_flare", _swell("start.flare_" + nozzle[0])))
		# fire: short white-hot tongues at the nozzle (the car's own light), long ones that stay on the road and bend with the path
		loop.append(_local("loop.core_" + nozzle[0], "fx.booster_flame_a", at + Vector2(0.0, 70.0), 6, nozzle[2], 0.2, _tongue(120.0 * k, 165.0 * k, 500.0, 900.0, 0.8)))
		loop.append(_world("loop.fire_" + nozzle[0], "fx.booster_flame_b", at + Vector2(0.0, 230.0), 3, nozzle[2] * 1.2, 0.34, _tongue(190.0 * k, 230.0 * k, 0.0, 350.0, 0.5)))
		loop.append(_world("loop.tail_" + nozzle[0], "fx.energy_streak_b", at + Vector2(0.0, 330.0), 2, nozzle[3], 0.55, _merged(_trail(DEEP, 0.42, 220.0), {"emitter": {"shape": "BOX", "size": [40.0, 80.0]}, "size_start": 260.0 * k, "size_end": 340.0 * k})))
		end.append(_particle("end.fire_" + nozzle[0], "fx.booster_flame_b", at + Vector2(0.0, 120.0), 6, _merged(_tongue(190.0 * k, 45.0, -260.0, -160.0, 1.0), {"burst_count": 3.0, "lifetime_seconds": 0.5})))
	for layer in start + loop + end:
		layer["anchors"] = ["REAR_CENTER"]
		if ["loop.core_", "loop.fire_", "loop.tail_", "end.fire_"].any(func(part: String) -> bool: return str(layer.id).begins_with(part)): layer.transform.scale = [FIRE_WIDTH, 1.0]
	return _phases(CHARGE_SEC, start, loop, 0.5, end)


func _merged(a: Dictionary, b: Dictionary) -> Dictionary:
	a.merge(b, true)
	return a


## Carried along with the car.
func _local(id: String, tex: String, at: Vector2, sort: int, rate: float, life: float, p: Dictionary) -> Dictionary:
	var layer := _world(id, tex, at, sort, rate, life, p)
	layer.erase("space_mode")
	return layer


## Pieces born `reach` away on the side `angle` (0 front, 90 right, 180 rear) that end in the nozzles.
func _inhale(id: String, tex: String, angle: float, reach: float, rate: float, life: float, size: float, size_end: float, color: Array) -> Dictionary:
	var out := Vector2.from_angle(deg_to_rad(angle - 90.0))
	return _local(id, tex, NOZZLES + out * reach, 5, rate, life, {"emitter": {"shape": "BOX", "size": [190.0, 190.0]}, "size_start": size, "size_end": size_end,
		"size_multiplier_min": 0.6, "size_multiplier_max": 1.35, "alpha_start": 0.25, "alpha_end": 1.0, "color_rgba": color, "direction_degrees": fposmod(angle + 180.0, 360.0),
		"spread_degrees": 10.0, "speed_min": reach / life * 0.8, "speed_max": reach / life, "rotation_min_degrees": angle + 168.0, "rotation_max_degrees": angle + 192.0})


## A ring thrown backwards over the road.
func _blast(size: float, size_end: float, speed: float) -> Dictionary:
	return {"size_start": size, "size_end": size_end, "size_multiplier_min": 0.85, "size_multiplier_max": 1.15, "alpha_start": 1.0, "direction_degrees": 180.0,
		"speed_min": speed * 0.85, "speed_max": speed * 1.15, "rotation_min_degrees": -7.0, "rotation_max_degrees": 7.0}


func _tongue(size: float, size_end: float, slow: float, fast: float, alpha: float) -> Dictionary:
	return {"emitter": {"shape": "BOX", "size": [24.0, 40.0]}, "size_start": size, "size_end": size_end, "size_multiplier_min": 0.8, "size_multiplier_max": 1.2, "alpha_start": alpha,
		"direction_degrees": 180.0 if fast > 0.0 else 0.0, "spread_degrees": 8.0, "speed_min": minf(absf(slow), absf(fast)), "speed_max": maxf(absf(slow), absf(fast)), "rotation_min_degrees": -5.0, "rotation_max_degrees": 5.0}


func _scatter(size: float, slow: float, fast: float, spread: float, color: Array) -> Dictionary:
	return {"emitter": {"shape": "BOX", "size": [190.0, 60.0]}, "size_start": size, "size_end": 6.0, "size_multiplier_min": 0.5, "size_multiplier_max": 1.7, "color_rgba": color,
		"direction_degrees": 180.0, "spread_degrees": spread, "speed_min": slow, "speed_max": fast, "rotation_max_degrees": 360.0}


## A nozzle filling with light over START.
func _swell(id: String) -> Array:
	var mods := [_tm(id + ".in", "VISUAL_OPACITY_MULTIPLIER", 0.0, 0.5, 0.1, 1.0)]
	for axis in ["X", "Y"]: mods.append(_tm(id + ".size_" + axis.to_lower(), "TRANSFORM_SCALE_" + axis, 0.05, 0.5, 0.35, 1.3))
	return mods
