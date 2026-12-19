extends Node3D
## Builds visible geometry for TrackData: panels, glowing seams, barriers,
## rotating architectural rings, towering monoliths, floating shards, energy
## crystals, and real-time disintegration behind THE NULL's destruction wave.

const TrackData = preload("res://scripts/core/track_data.gd")

var panel_entries: Array[Dictionary] = []
var barrier_entries: Array[Dictionary] = []
var decor_entries: Array[Dictionary] = []
var crystal_entries: Array[Dictionary] = []
var hazard_entries: Array[Dictionary] = []
var _time: float = 0.0


func build(track) -> void:
	for c in get_children():
		c.queue_free()
	panel_entries.clear()
	barrier_entries.clear()
	decor_entries.clear()
	crystal_entries.clear()
	hazard_entries.clear()

	var panel_mats: Array = [
		_mat(Color(0.09, 0.11, 0.20)),
		_mat(Color(0.12, 0.09, 0.20)),
		_mat(Color(0.08, 0.13, 0.19)),
		_mat(Color(0.13, 0.10, 0.18)),
	]
	var seam_mat: StandardMaterial3D = _mat(Color(0.0, 0.0, 0.0), Color(0.1, 0.9, 1.0), 2.5)
	var barrier_mat: StandardMaterial3D = _mat(Color(0.28, 0.03, 0.16), Color(1.0, 0.14, 0.42), 2.4)
	var crystal_mat: StandardMaterial3D = _mat(Color(0.0, 0.95, 1.0), Color(0.0, 0.96, 1.0), 3.0)

	for p in track.parts:
		var aabb: AABB = p["aabb"]
		if String(p["kind"]) == "panel":
			var mi := _add_box(aabb, panel_mats[int(p["surface"])])
			var seam: AABB = TrackData.panel_aabb(int(p["surface"]), float(p["z"]), 0.12).grow(0.02)
			var si := _add_box(seam, seam_mat)
			panel_entries.append({
				"node": mi,
				"seam": si,
				"z": float(p["z"]) + aabb.size.z * 0.5,
				"base_pos": mi.position,
				"base_seam": si.position,
				"destroyed": false,
			})
		else:
			var bi := _add_box(aabb, barrier_mat)
			barrier_entries.append({
				"node": bi,
				"z": float(p["z"]) + aabb.size.z * 0.5,
				"destroyed": false,
			})

	# Build Stage 2 dynamic hazard visuals
	var laser_mat := _mat(Color(1.0, 0.14, 0.32), Color(1.0, 0.14, 0.32), 3.2)
	laser_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var wall_mat := _mat(Color(0.18, 0.72, 1.0), Color(0.2, 0.85, 1.0), 2.8)
	wall_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wall_mat.albedo_color.a = 0.72
	var crumble_mat := _mat(Color(0.85, 0.36, 0.08), Color(1.0, 0.42, 0.1), 1.6)
	var block_mat := _mat(Color(0.24, 0.18, 0.32), Color(0.95, 0.32, 0.18), 1.4)
	var bar_mat := _mat(Color(0.95, 0.25, 0.95), Color(0.95, 0.25, 0.95), 2.6)

	for h in track.dynamic_hazards:
		var kind: String = String(h["kind"])
		var surf: int = int(h["surface"])
		var hz: float = (float(h["z_min"]) + float(h["z_max"])) * 0.5
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		var base_pos := Vector3(0.0, -TrackData.HALF_W + 1.1, hz)
		var rot := Vector3.ZERO
		match surf:
			1:
				base_pos = Vector3(-TrackData.HALF_W + 1.1, 0.0, hz)
				rot = Vector3(0.0, 0.0, -PI * 0.5)
			2:
				base_pos = Vector3(0.0, TrackData.HALF_W - 1.1, hz)
				rot = Vector3(0.0, 0.0, PI)
			3:
				base_pos = Vector3(TrackData.HALF_W - 1.1, 0.0, hz)
				rot = Vector3(0.0, 0.0, PI * 0.5)

		match kind:
			"moving_block":
				bm.size = Vector3(2.3, 2.1, 2.2)
				mi.material_override = block_mat
			"laser":
				bm.size = Vector3(7.8, 0.35, 0.35)
				mi.material_override = laser_mat.duplicate()
			"crumbling":
				bm.size = Vector3(6.8, 0.45, 2.8)
				base_pos = base_pos * 0.99
				mi.material_override = crumble_mat
			"energy_wall":
				bm.size = Vector3(7.6, 2.8, 0.5)
				mi.material_override = wall_mat
			"rotating_bar":
				bm.size = Vector3(7.6, 0.55, 0.55)
				base_pos = Vector3(0.0, 0.0, hz)
				rot = Vector3.ZERO
				mi.material_override = bar_mat

		mi.mesh = bm
		mi.position = base_pos
		mi.rotation = rot
		add_child(mi)
		hazard_entries.append({"node": mi, "data": h, "base_pos": base_pos, "base_rot": rot})

	# Place collectible energy crystals along track segments
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261220
	for seg in range(1, track.segment_count - 1):
		if seg % 2 == 0:
			var cz: float = -float(seg) * TrackData.SEG_LEN - 4.5
			var surf: int = seg % 4
			var cpos := Vector3(0.0, -TrackData.HALF_W + 1.15, cz)
			match surf:
				1: cpos = Vector3(-TrackData.HALF_W + 1.15, 0.0, cz)
				2: cpos = Vector3(0.0, TrackData.HALF_W - 1.15, cz)
				3: cpos = Vector3(TrackData.HALF_W - 1.15, 0.0, cz)
			var cm := MeshInstance3D.new()
			var cbox := BoxMesh.new()
			cbox.size = Vector3(0.45, 0.85, 0.45)
			cm.mesh = cbox
			cm.material_override = crystal_mat
			cm.position = cpos
			cm.rotation_degrees = Vector3(32.0, 45.0, 0.0)
			add_child(cm)
			crystal_entries.append({"node": cm, "pos": cpos, "collected": false})

	_add_decor(track.length)


func reset_visuals() -> void:
	for e in panel_entries:
		e["destroyed"] = false
		var n: MeshInstance3D = e["node"]
		var s: MeshInstance3D = e["seam"]
		n.position = e["base_pos"]
		n.rotation = Vector3.ZERO
		n.scale = Vector3.ONE
		n.visible = true
		s.position = e["base_seam"]
		s.rotation = Vector3.ZERO
		s.scale = Vector3.ONE
		s.visible = true
	for b in barrier_entries:
		b["destroyed"] = false
		var bn: MeshInstance3D = b["node"]
		bn.visible = true
	for he in hazard_entries:
		var h: Dictionary = he["data"]
		h["destroyed"] = false
		h["crumble_timer"] = -1.0
		var hn: MeshInstance3D = he["node"]
		hn.position = he["base_pos"]
		hn.rotation = he["base_rot"]
		hn.visible = true
	for c in crystal_entries:
		c["collected"] = false
		var cn: MeshInstance3D = c["node"]
		cn.visible = true


func update_world(destruction_z: float, player_pos: Vector3, dt: float) -> int:
	_time += dt
	# Collapse track panels behind THE NULL destruction wave
	for e in panel_entries:
		if not e["destroyed"] and float(e["z"]) > destruction_z:
			e["destroyed"] = true
		if e["destroyed"]:
			var n: MeshInstance3D = e["node"]
			var s: MeshInstance3D = e["seam"]
			if n.visible:
				n.position.y -= dt * 12.0
				n.rotation.z += dt * 1.1
				n.scale = n.scale.lerp(Vector3(0.1, 0.1, 0.1), clampf(dt * 2.2, 0.0, 1.0))
				s.position = n.position
				s.rotation = n.rotation
				s.scale = n.scale
				if n.scale.x < 0.18:
					n.visible = false
					s.visible = false

	# Animate rotating rings
	for d in decor_entries:
		if d["kind"] == "ring":
			(d["node"] as MeshInstance3D).rotation.z += dt * 0.42

	# Animate Stage 2 dynamic hazards
	for he in hazard_entries:
		var h: Dictionary = he["data"]
		var hn: MeshInstance3D = he["node"]
		if bool(h.get("destroyed", false)):
			hn.visible = false
			continue
		var kind: String = String(h["kind"])
		var phase: float = float(h.get("phase", 0.0))
		var spd: float = float(h.get("speed", 1.65))
		var surf: int = int(h["surface"])
		match kind:
			"moving_block":
				var off: float = sin(_time * spd + phase) * 2.4
				var bp: Vector3 = he["base_pos"]
				if surf == 0 or surf == 2:
					hn.position = Vector3(bp.x + off, bp.y, bp.z)
				else:
					hn.position = Vector3(bp.x, bp.y + off, bp.z)
			"laser":
				var active: bool = sin(_time * 2.1 + phase) > 0.15
				var lm := hn.material_override as StandardMaterial3D
				if lm:
					lm.albedo_color.a = 0.92 if active else 0.18
					lm.emission_energy_multiplier = 3.6 if active else 0.4
			"crumbling":
				var ct: float = float(h.get("crumble_timer", -1.0))
				if ct >= 0.0:
					hn.position = (he["base_pos"] as Vector3) + Vector3(sin(_time * 40.0) * 0.18, 0.0, 0.0)
			"rotating_bar":
				hn.rotation.z = _time * 1.15 + phase

	# Crystal spin & pickup check
	var collected_now: int = 0
	for c in crystal_entries:
		if c["collected"]:
			continue
		var cn: MeshInstance3D = c["node"]
		cn.rotation.y += dt * 2.8
		if cn.position.distance_to(player_pos) < 1.85:
			c["collected"] = true
			cn.visible = false
			collected_now += 1
	return collected_now


func clear_barriers_near(player_z: float, radius: float = 28.0) -> int:
	var cleared: int = 0
	for b in barrier_entries:
		if not b["destroyed"] and absf(float(b["z"]) - player_z) <= radius:
			b["destroyed"] = true
			(b["node"] as MeshInstance3D).visible = false
			cleared += 1
	for he in hazard_entries:
		var h: Dictionary = he["data"]
		if not bool(h.get("destroyed", false)):
			var hz: float = (float(h["z_min"]) + float(h["z_max"])) * 0.5
			if absf(hz - player_z) <= radius and String(h["kind"]) in ["energy_wall", "moving_block", "laser", "rotating_bar"]:
				h["destroyed"] = true
				(he["node"] as MeshInstance3D).visible = false
				cleared += 1
	return cleared


func _mat(albedo: Color, emit: Color = Color.BLACK, energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = 0.72
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = energy
	return m


func _add_box(aabb: AABB, material: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = aabb.size
	mi.mesh = bm
	mi.material_override = material
	mi.position = aabb.position + aabb.size * 0.5
	add_child(mi)
	return mi


func _add_decor(length: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261219
	var dark: StandardMaterial3D = _mat(Color(0.05, 0.04, 0.11))
	var accent: StandardMaterial3D = _mat(Color(0.06, 0.03, 0.12), Color(0.62, 0.2, 1.0), 1.4)
	var cyan_mat: StandardMaterial3D = _mat(Color(0.0, 0.9, 1.0), Color(0.0, 0.9, 1.0), 1.9)

	# Rotating mega-rings breaking the closed-tunnel feeling
	var z_step: float = 36.0
	var z_cur: float = -24.0
	while z_cur > -length - 60.0:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 10.5
		tm.outer_radius = 11.4
		ring.mesh = tm
		ring.material_override = accent if int(absf(z_cur)) % 72 == 0 else cyan_mat
		ring.position = Vector3(0.0, 0.0, z_cur)
		ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		add_child(ring)
		decor_entries.append({"node": ring, "kind": "ring"})
		z_cur -= z_step

	# Elevated flanking side bridges & stepped terraces (open branching feel)
	var b_z: float = -18.0
	var b_idx: int = 0
	while b_z > -length - 40.0:
		var side: float = -1.0 if (b_idx % 2 == 0) else 1.0
		var elev: float = sin(float(b_idx) * 0.9) * 3.8
		var b_size := Vector3(5.5, 0.75, 22.0)
		var b_pos := Vector3(side * 12.5, elev - 2.0, b_z)
		var bmi := _add_box(AABB(b_pos - b_size * 0.5, b_size), dark if b_idx % 3 != 0 else accent)
		decor_entries.append({"node": bmi, "kind": "side_bridge"})
		b_z -= 28.0
		b_idx += 1

	# Distant monoliths & floating architectural blocks
	for i in range(85):
		var size := Vector3(rng.randf_range(2.0, 8.5), rng.randf_range(4.0, 26.0), rng.randf_range(2.0, 10.0))
		var z: float = rng.randf_range(30.0, -length - 120.0)
		var far_a: float = rng.randf_range(12.0, 38.0) * (1.0 if rng.randf() < 0.5 else -1.0)
		var free_a: float = rng.randf_range(-34.0, 34.0)
		var cube_pos: Vector3 = Vector3(far_a, free_a, z)
		if rng.randf() < 0.5:
			cube_pos = Vector3(free_a, far_a, z)
		var aabb := AABB(cube_pos - size * 0.5, size)
		var mi := _add_box(aabb, accent if rng.randf() < 0.25 else dark)
		decor_entries.append({"node": mi, "kind": "block"})
