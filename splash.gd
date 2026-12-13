extends GPUParticles3D

func setup(strength: float) -> void:
	scale = Vector3.ONE * strength
	emitting = true
	# Delete this node once the droplets are gone
	finished.connect(queue_free)
