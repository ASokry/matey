extends GPUParticles3D
## A one-off burst of droplets that deletes itself when done. Also used by
## the ships for splinters on a hit.
##
## HOW TO USE
##   Instance splash.tscn, add it to the scene, then call setup(strength).


## Starts the burst. `strength` scales it: 1.0 normal, 0.5 half size.
func setup(strength: float) -> void:
	scale = Vector3.ONE * strength
	emitting = true
	finished.connect(queue_free)
