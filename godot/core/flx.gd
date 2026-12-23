class_name Flx
## Matemática de movimento do HaxeFlixel, para o port manter a mesma sensação do original.


## Equivalente a FlxVelocity.computeVelocity(). Aceleração tem prioridade sobre o atrito.
static func compute_velocity(velocity: float, acceleration: float, drag: float, max_velocity: float, delta: float) -> float:
	if acceleration != 0.0:
		velocity += acceleration * delta
	elif drag != 0.0:
		velocity = move_toward(velocity, 0.0, drag * delta)
	if max_velocity != 0.0:
		velocity = clampf(velocity, -max_velocity, max_velocity)
	return velocity
