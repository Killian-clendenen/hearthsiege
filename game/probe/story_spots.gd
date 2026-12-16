extends Node
## v0.13: checks that story props (lore tables, recruits, envoy) aren't inside buildings.
func run(m, args) -> void:
	await m.start_new(424242)
	var w: World = m.world
	await get_tree().create_timer(1.0).timeout
	var space := w.get_world_3d().direct_space_state
	var items := {}
	for id in w.story.books:
		items["book_" + id] = w.story.books[id]
	for n in w.recruits:
		items["recruit_" + n] = w.recruits[n]
	items["envoy"] = w.npcs["envoy"]
	items["courier"] = w.story.courier
	items["remains"] = w.story.remains
	for k in items:
		var node: Node3D = items[k]
		var q := PhysicsShapeQueryParameters3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(1.6, 1.4, 1.6)
		q.shape = bs
		q.transform = Transform3D(Basis(), node.global_position + Vector3.UP * 0.9)
		q.collision_mask = 1
		q.exclude = [node.get_rid()] if node is CollisionObject3D else []
		var hits := space.intersect_shape(q, 16)
		var names := []
		for h in hits:
			var c = h["collider"]
			if c == node or c is Actor or (c is Node and (c as Node).name.begins_with("Terrain")):
				continue
			names.append(str(c.name) + "<" + str(c.get_parent().name if c.get_parent() else "") + ">")
		print("SPOT %s %s -> %s" % [k, node.global_position - Layout.VILLAGE, names])
	get_tree().quit()
