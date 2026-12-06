extends OmniLight3D
## Gentle fire flicker for torch / fireplace lights.
var base := -1.0
var t := 0.0
func _ready() -> void:
	base = light_energy
	t = randf() * 10.0
func _process(delta: float) -> void:
	t += delta
	light_energy = base * (0.85 + 0.1 * sin(t * 9.0) + 0.06 * sin(t * 23.0 + 1.3))
