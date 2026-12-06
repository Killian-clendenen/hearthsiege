extends Node
func _ready():
	var d := DirAccess.open("res://scripts")
	for f in d.get_files():
		if f.ends_with(".gd"):
			var s = load("res://scripts/" + f)
			print(f, " ok=", s != null and s.can_instantiate())
	get_tree().quit()
