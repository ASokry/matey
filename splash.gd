extends GPUParticles3D
## A one-off burst of droplets (splash.tscn). Whoever spawns it calls setup()
## right after adding it to the scene. It deletes itself when the last droplet
## is gone. The ships also reuse it for splinters when a cannonball hits.


## Starts the burst. `strength` scales the whole effect: 1.0 is normal size,
## 0.5 half, 1.5 half again bigger.
func setup(strength: float) -> void:
	scale = Vector3.ONE * strength
	emitting = true
	# A one-shot particle system sends "finished" when it's done.
	finished.connect(queue_free)
