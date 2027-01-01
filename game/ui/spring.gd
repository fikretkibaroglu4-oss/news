class_name Spring
extends RefCounted
## Critically damped spring. Retargeting keeps position and velocity, so motion can be
## interrupted at any moment without a jump.

var pos: Vector3
var vel := Vector3.ZERO
var target: Vector3
var omega: float


func _init(start: Vector3, response := 0.35) -> void:
	pos = start
	target = start
	omega = TAU / response


func step(dt: float) -> bool:
	if UI.reduce_motion:
		pos = target
		vel = Vector3.ZERO
		return false
	var x := pos - target
	var e := exp(-omega * dt)
	var k := vel + x * omega
	pos = target + (x + k * dt) * e
	vel = (vel - k * omega * dt) * e
	if (pos - target).length() < 0.0005 and vel.length() < 0.001:
		pos = target
		vel = Vector3.ZERO
		return false
	return true


func jump(to: Vector3) -> void:
	pos = to
	target = to
	vel = Vector3.ZERO
