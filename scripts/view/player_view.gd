extends Node3D
## Stage 2 technical placeholder hero (NOT the final commercial model).
## Compact futuristic silhouette: dark hull, diamond nose, swept fins, glowing core,
## and CPUParticles3D trail. Exposes attach_hero_glb() so Stage 4 can drop in a real
## rigged GLB hero with skeletal animations without rewriting gameplay logic.

var placeholder_rig: Node3D
var external_hero: Node3D = null
var shockwave_ring: MeshInstance3D
var _wave_mat: StandardMaterial3D
var _wave_timer: float = 0.0


func _ready() -> void:
	placeholder_rig = Node3D.new()
	add_child(placeholder_rig)

	var hull_mat := StandardMaterial3D.new()
	hull_mat.albedo_color = Color(0.08, 0.10, 0.16)
	hull_mat.metallic = 0.7
	hull_mat.roughness = 0.35

	var core_mat := StandardMaterial3D.new()
	core_mat.albedo_color = Color(0.2, 0.9, 1.0)
	core_mat.emission_enabled = true
	core_mat.emission = Color(0.2, 0.9, 1.0)
	core_mat.emission_energy_multiplier = 4.0

	_add_box(Vector3(0.62, 0.74, 0.9), Vector3(0.0, -0.08, 0.0), Vector3.ZERO, hull_mat)
	_add_box(Vector3(0.34, 0.34, 0.4), Vector3(0.0, -0.05, -0.55), Vector3(0.0, 0.0, PI / 4.0), hull_mat)
	_add_box(Vector3(0.6, 0.05, 0.6), Vector3(0.5, -0.12, 0.15), Vector3(0.0, 0.0, 0.35), hull_mat)
	_add_box(Vector3(0.6, 0.05, 0.6), Vector3(-0.5, -0.12, 0.15), Vector3(0.0, 0.0, -0.35), hull_mat)

	var core := MeshInstance3D.new()
	var core_mesh := SphereMesh.new()
	core_mesh.radius = 0.2
	core_mesh.height = 0.4
	core.mesh = core_mesh
	core.material_override = core_mat
	core.position = Vector3(0.0, 0.18, 0.0)
	placeholder_rig.add_child(core)

	var glow := OmniLight3D.new()
	glow.light_color = Color(0.3, 0.9, 1.0)
	glow.omni_range = 6.0
	glow.light_energy = 1.5
	glow.position = Vector3(0.0, 0.3, 0.0)
	placeholder_rig.add_child(glow)

	var trail := CPUParticles3D.new()
	trail.amount = 48
	trail.lifetime = 0.45
	trail.local_coords = false
	trail.direction = Vector3(0.0, 0.0, 1.0)
	trail.spread = 12.0
	trail.initial_velocity_min = 1.0
	trail.initial_velocity_max = 3.0
	trail.gravity = Vector3.ZERO
	var trail_mesh := SphereMesh.new()
	trail_mesh.radius = 0.07
	trail_mesh.height = 0.14
	trail_mesh.material = core_mat
	trail.mesh = trail_mesh
	trail.position = Vector3(0.0, 0.0, 0.5)
	placeholder_rig.add_child(trail)

	# Expanding NULL BREAKER shockwave ring
	shockwave_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.9
	torus.outer_radius = 1.15
	shockwave_ring.mesh = torus
	_wave_mat = StandardMaterial3D.new()
	_wave_mat.albedo_color = Color(0.25, 0.96, 1.0, 0.92)
	_wave_mat.emission_enabled = true
	_wave_mat.emission = Color(0.35, 0.92, 1.0)
	_wave_mat.emission_energy_multiplier = 4.2
	_wave_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shockwave_ring.material_override = _wave_mat
	shockwave_ring.visible = false
	add_child(shockwave_ring)


## Stage 4 extension hook: attach a real rigged GLB/GLTF hero model here.
func attach_hero_glb(scene: PackedScene) -> void:
	if external_hero and is_instance_valid(external_hero):
		external_hero.queue_free()
	placeholder_rig.visible = false
	external_hero = scene.instantiate() as Node3D
	if external_hero:
		add_child(external_hero)


func trigger_shockwave() -> void:
	_wave_timer = 0.55
	shockwave_ring.visible = true
	shockwave_ring.scale = Vector3.ONE * 0.6


func _process(delta: float) -> void:
	if _wave_timer > 0.0:
		_wave_timer = maxf(0.0, _wave_timer - delta)
		var p: float = 1.0 - (_wave_timer / 0.55)
		shockwave_ring.scale = Vector3.ONE * (0.6 + p * 11.0)
		_wave_mat.albedo_color.a = (1.0 - p) * 0.92
		if _wave_timer <= 0.0:
			shockwave_ring.visible = false


func _add_box(size: Vector3, at: Vector3, rot: Vector3, material: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = material
	mi.position = at
	mi.rotation = rot
	placeholder_rig.add_child(mi)
