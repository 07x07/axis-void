extends RefCounted
## Pure deterministic simulation for THE NULL pursuer and destruction wave.
## No scene-tree dependency; testable directly in headless CI.

const START_GAP: float = 34.0
const MIN_GAP: float = 2.4
const MAX_GAP: float = 52.0
const BASE_CATCH_SPEED: float = 0.85
const SURGE_BONUS: float = 2.8

var z: float = 34.0
var gap: float = START_GAP
var surge_timer: float = 0.0
var stun_timer: float = 0.0
var elapsed: float = 0.0
var pulse_energy: float = 40.0
var pulse_charges: int = 1
var max_charges: int = 3


func reset(player_z: float = 0.0) -> void:
	gap = START_GAP
	z = player_z + gap
	surge_timer = 0.0
	stun_timer = 0.0
	elapsed = 0.0
	pulse_energy = 40.0
	pulse_charges = 1


func add_energy(amount: float) -> bool:
	var gained_charge: bool = false
	pulse_energy += amount
	while pulse_energy >= 100.0:
		pulse_energy -= 100.0
		if pulse_charges < max_charges:
			pulse_charges += 1
			gained_charge = true
	return gained_charge


func can_fire_pulse() -> bool:
	return pulse_charges > 0


func fire_pulse() -> bool:
	if pulse_charges <= 0:
		return false
	pulse_charges -= 1
	gap = minf(MAX_GAP, gap + 18.0)
	stun_timer = 2.2
	surge_timer = 0.0
	return true


func trigger_surge(seconds: float = 1.8) -> void:
	surge_timer = maxf(surge_timer, seconds)


func step(dt: float, player_z: float, player_forward_speed: float, reference_speed: float) -> bool:
	elapsed += dt
	if stun_timer > 0.0:
		stun_timer = maxf(0.0, stun_timer - dt)
	else:
		# Base closing speed increases if player slows below reference speed
		var slow_penalty: float = maxf(0.0, reference_speed - player_forward_speed) * 0.45
		var close_rate: float = BASE_CATCH_SPEED + slow_penalty + minf(elapsed * 0.015, 1.4)
		if surge_timer > 0.0:
			surge_timer = maxf(0.0, surge_timer - dt)
			close_rate += SURGE_BONUS
		gap = maxf(0.0, gap - close_rate * dt)

	z = player_z + gap
	return gap <= MIN_GAP


func danger_ratio() -> float:
	return clampf(1.0 - (gap - MIN_GAP) / (MAX_GAP - MIN_GAP), 0.0, 1.0)


func destruction_z() -> float:
	return z - 4.0
