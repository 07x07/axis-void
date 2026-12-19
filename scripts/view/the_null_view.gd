extends Node3D
## Visual representation of THE NULL pursuer and its expanding destruction wave.
## Uses mobile-friendly materials and CPUParticles3D (tested compatibility with Mali-G52 / Galaxy M32).

var core_pivot: Node3D
var shards: Array[MeshInstance3D] = []
var distortion_ring: MeshInstance3D
var destruction_wave: MeshInstance3D
var _wave_mat: StandardMaterial3D
var _time: float = 0.0


func _ready() -> void:
	scale = Vector3.ONE * 0.35
	core_pivot = Node3D.new()
	add_child(core_pivot)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.04, 0.01, 0.08)
	body_mat.roughness = 0.45
	body_mat.metallic = 0.55

	var fissure_mat := StandardMaterial3D.new()
	fissure_mat.albedo_color = Color(0.75, 0.16, 1.0)
	fissure_mat.emission_enabled = true
	fissure_mat.emission = Color(0.78, 0.18, 1.0)
	fissure_mat.emission_energy_multiplier = 3.2

	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(6.8, 6.8, 4.2)
	body.mesh = bm
	body.material_override = body_mat
	body.rotation_degrees = Vector3(22.0, 45.0, 12.0)
	core_pivot.add_child(body)

	# Glowing violet fissure strips slicing through the dark monolith
	for rot_deg in [Vector3(0.0, 0.0, 28.0), Vector3(0.0, 0.0, -34.0)]:
		var crack := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(7.4, 0.38, 4.6)
		crack.mesh = cm
		crack.material_override = fissure_mat
		crack.rotation_degrees = rot_deg
		core_pivot.add_child(crack)

	# Orbiting fragments
	var shard_mesh := PrismMesh.new()
	shard_mesh.size = Vector3(1.3, 2.5, 1.0)
	for i in range(8):
		var sh := MeshInstance3D.new()
		sh.mesh = shard_mesh
		sh.material_override = body_mat if i % 2 == 0 else fissure_mat
		core_pivot.add_child(sh)
		shards.append(sh)

	# Space distortion halo
	distortion_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 4.6
	tm.outer_radius = 5.4
	distortion_ring.mesh = tm
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.68, 0.14, 1.0, 0.45)
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(0.68, 0.14, 1.0)
	ring_mat.emission_energy_multiplier = 2.6
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	distortion_ring.material_override = ring_mat
	core_pivot.add_child(distortion_ring)

	# Destruction wave ring sweeping ahead into track panels
	destruction_wave = MeshInstance3D.new()
	var wm := TorusMesh.new()
	wm.inner_radius = 5.6
	wm.outer_radius = 6.3
	destruction_wave.mesh = wm
	_wave_mat = StandardMaterial3D.new()
	_wave_mat.albedo_color = Color(0.9, 0.22, 1.0, 0.72)
	_wave_mat.emission_enabled = true
	_wave_mat.emission = Color(0.9, 0.22, 1.0)
	_wave_mat.emission_energy_multiplier = 3.5
	_wave_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	destruction_wave.material_override = _wave_mat
	add_child(destruction_wave)

	var glow := OmniLight3D.new()
	glow.light_color = Color(0.75, 0.18, 1.0)
	glow.omni_range = 24.0
	glow.light_energy = 3.8
	add_child(glow)


func update_null(null_z: float, danger: float, dt: float) -> void:
	_time += dt
	position = Vector3(sin(_time * 0.85) * 2.4 + 3.0, 5.8 - danger * 1.4, null_z)
	core_pivot.rotation.z += dt * (0.65 + danger * 0.85)
	distortion_ring.rotation.x = sin(_time * 1.5) * 0.5
	distortion_ring.rotation.y += dt * 1.1

	for i in range(shards.size()):
		var a: float = _time * (0.85 + float(i % 3) * 0.3) + float(i) * (TAU / float(shards.size()))
		var r: float = 5.2 + sin(_time * 2.0 + float(i)) * 0.9
		shards[i].position = Vector3(cos(a) * r, sin(a) * r, sin(_time * 1.4 + float(i)) * 1.8)
		shards[i].rotation = Vector3(_time + float(i), _time * 0.6, a)

	var wp: float = fmod(_time * (1.2 + danger * 0.8), 1.0)
	destruction_wave.position = Vector3(0.0, 0.0, -2.5 - wp * 7.0)
	destruction_wave.scale = Vector3.ONE * (0.88 + wp * 0.85)
	_wave_mat.albedo_color.a = (1.0 - wp) * 0.75
