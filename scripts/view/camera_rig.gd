extends Camera3D
## Chase camera. Follows the runner and rolls smoothly with gravity angle.
## Stage 2 adds wider obstacle look-ahead and brief impact/pulse shake.

const BACK: float = 9.2
const LIFT: float = 3.2
const AHEAD: float = 15.0
const FOLLOW_RATE: float = 10.5

var focus: Vector3 = Vector3.ZERO
var _shake: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	fov = 74.0
	near = 0.1
	far = 600.0
	current = true


func add_shake(amount: float) -> void:
	_shake = minf(1.0, _shake + amount)


func snap(target_pos: Vector3, roll: float) -> void:
	focus = target_pos
	_shake = 0.0
	_apply(roll)


func follow(target_pos: Vector3, roll: float, dt: float) -> void:
	focus = focus.lerp(target_pos, 1.0 - exp(-FOLLOW_RATE * dt))
	_shake = maxf(0.0, _shake - dt * 3.0)
	_apply(roll)


func _apply(roll: float) -> void:
	var up_vec := Vector3(sin(roll), cos(roll), 0.0)
	var offset := Vector3.ZERO
	if _shake > 0.001:
		offset = Vector3(_rng.randf_range(-_shake, _shake), _rng.randf_range(-_shake, _shake), 0.0) * 0.45
	var cam_pos: Vector3 = focus + up_vec * LIFT + Vector3(0.0, 0.0, BACK) + offset
	var target: Vector3 = focus + up_vec * 0.8 + Vector3(0.0, 0.0, -AHEAD)
	look_at_from_position(cam_pos, target, up_vec)
