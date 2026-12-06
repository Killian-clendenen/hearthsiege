extends SceneTree
func _init() -> void:
	for dir in ["res://assets/chars","res://assets/weapons","res://assets/nature","res://assets/furniture","res://assets/dungeon","res://assets/hex"]:
		for f in DirAccess.get_files_at(dir):
			if not (f.ends_with(".glb") or f.ends_with(".gltf")): continue
			var ps: PackedScene = load(dir + "/" + f)
			if ps == null:
				print("FAILED ", f); continue
			var n: Node3D = ps.instantiate()
			var aabb := AABB()
			var first := true
			var meshes := []
			for mi in n.find_children("*", "MeshInstance3D", true, false):
				var t: Transform3D = Transform3D.IDENTITY
				var p: Node = mi
				while p != n and p != null:
					if p is Node3D: t = (p as Node3D).transform * t
					p = p.get_parent()
				var a: AABB = t * (mi as MeshInstance3D).get_aabb()
				aabb = a if first else aabb.merge(a)
				first = false
				meshes.append(mi.name)
			var extra := ""
			if dir.ends_with("chars"):
				var ap: AnimationPlayer = n.find_children("*", "AnimationPlayer", true, false)[0]
				extra = " anims=%d meshes=%s" % [ap.get_animation_list().size(), str(meshes)]
				var sk: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]
				extra += " skel=%s bones=%d" % [sk.get_path(), sk.get_bone_count()]
			print("%s/%s size=%s pos=%s%s" % [dir.get_file(), f, aabb.size, aabb.position, extra])
			n.free()
	quit()
