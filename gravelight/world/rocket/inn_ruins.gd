extends RefCounted
## The footprints feed both the alternate navigation bake and the exposed masonry.
const BLOCKS := [
	[Vector3(1.45,0,0), Vector3(3.14,1.85,0.57)],
	[Vector3(0,0,1.71), Vector3(0.62,1.39,3.0)],
	[Vector3(11.94,0,0.46), Vector3(2.37,2.93,1.1)],
	[Vector3(20.98,0,0), Vector3(5.9,1.31,0.64)],
	[Vector3(23.82,0,2.53), Vector3(0.71,2.01,4.5)],
	[Vector3(3.4,0,13.6), Vector3(4.95,1.1,3.64)],
	[Vector3(10.28,0,10.05), Vector3(3.1,1.18,1.74)],
	[Vector3(17.63,0,5.2), Vector3(2.4,1.22,2.75)],
	[Vector3(15.62,0,15.73), Vector3(5.04,1.9,0.64)],
	[Vector3(22.8,0,15.73), Vector3(2.38,1.38,0.64)],
	[Vector3(0.37,0,6.17), Vector3(0.7,1.03,1.98)]
]


static func build(root: Node3D) -> void:
	var g := Node3D.new()
	g.name = "BurnScar"
	var rng := RandomNumberGenerator.new()
	rng.seed = 802
	# The original cellar lid and the bar hatch remain usable under the scar.
	for bounds: Vector4 in [Vector4(0,0,6.15,16), Vector4(7.05,0,24,16), Vector4(6.15,0,7.05,5.15), Vector4(6.15,6.05,7.05,16)]:
		Props.block(g,Vector3(bounds.x,0,bounds.y),Vector3(bounds.z,0.026,bounds.w),"rock_floor")
	for row: Array in BLOCKS:
		var p: Vector3 = row[0]
		var size: Vector3 = row[1]
		var obstacle := StaticBody3D.new()
		obstacle.position = p+Vector3.UP*size.y*0.5
		g.add_child(obstacle)
		var collider := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		collider.shape = box
		obstacle.add_child(collider)
		var high := size.y > 1.3
		var depth := size.y
		var long_x := size.x > size.z
		Props.obox(g,p+Vector3.UP*depth*0.42,Vector3(size.x,depth*0.84,size.z),"brick_cellar" if high else "rock_dark")
		for i in 16:
			var at := Vector3(rng.randf_range(-0.47,0.47)*size.x,depth*rng.randf_range(0.72,0.98),rng.randf_range(-0.46,0.46)*size.z)
			Props.obox(g,p+at,Vector3(0.48,0.28,0.36), "brick_cellar" if i%3 else "rock",Vector3(i*7,i*31,i*3))
		var post := p + Vector3.UP*depth
		Props.strut(g,p,post+Vector3(0.24,rng.randf_range(0.37,1.58),0.18),0.23,"char")
		var axis := (Vector3.RIGHT*size.x if long_x else Vector3.BACK*size.z)*0.54
		Props.strut(g,post-axis,post+axis+Vector3.UP*0.28,0.21,"beam")
		for i in 13:
			var at := p + Vector3(cos(i)*size.x,0,sin(i)*size.z)*rng.randf_range(0.52,0.9)
			Props.obox(g,at,Vector3(0.52,0.18,0.39),"rock_dark" if i%2 else "brick_cellar", Vector3(8,i*33,i%5))
	# Low broken brickwork and ash interrupt the rectangular floor outline.
	for i in 18:
		var theta := i*2.4
		var at := Vector3(12+10.4*sin(theta),0.023,8+6.65*cos(theta))
		Props.ball(g,at,Vector3(3.7,0.026,1.98),"char").rotation.y = theta
		for j in 5:
			var offset := Vector3(rng.randf_range(-0.75,0.75),0.063,rng.randf_range(-0.65,0.65))
			Props.obox(g,at+offset,Vector3(0.33,0.15,0.16),"brick_cellar" if j%2 else "rock",Vector3(i*4,j*43,5))
	for i in 110:
		var at := Vector3(rng.randf_range(0.7,23.5),0.04,rng.randf_range(0.4,15.6))
		if at.distance_to(Vector3(6.6,0,5.6)) < 1.65:
			continue
		Props.obox(g,at, Vector3(rng.randf_range(0.25,1.87),0.07,0.13),"char" if i%3 else "beam",Vector3(2,i*29,-3))
	for at: Vector3 in [Vector3(3,1.13,13), Vector3(17.9,1.24,5), Vector3(11.9,2.94,0.4), Vector3(10,1.2,10)]:
		Props.ball(g,at,Vector3(0.69,0.12,0.47),"candle")
		if DisplayServer.get_name() != "headless":
			Props.flames(g,at,0.9,1.15,26)
			Props.smoke(g,at+Vector3.UP,1.32,5.2,32)
			Props.embers(g,at,0.8,10)
			var light := OmniLight3D.new()
			g.add_child(light)
			light.position = at+Vector3.UP
			light.light_color = Color("ff772b")
			light.light_energy = 9.0
			light.omni_range = 10.0
			light.omni_attenuation = 0.64
	Props.bake(g)
	root.add_child(g)
	if DisplayServer.get_name()=="headless":
		return
	# Toss a limited number of beams and stones. The permanent rubble
	# matches the navigation mesh, loose fragments only hit the scenery.
	for i in 22:
		var chip := RigidBody3D.new()
		chip.collision_layer = 0
		chip.collision_mask = 1
		var at := Vector3(rng.randf_range(3,21),rng.randf_range(3.1,5.4),rng.randf_range(2,13))
		chip.position = at
		var collider := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(1.63,0.16,0.18) if i%4==0 else Vector3(0.42,0.28,0.32)
		collider.shape = shape
		chip.add_child(collider)
		Props.obox(chip,Vector3.ZERO,shape.size,"beam" if i%4==0 else "brick_cellar")
		g.add_child(chip)
		chip.linear_velocity = (at-Vector3(12,0,8)).normalized()*6+Vector3.UP*rng.randf_range(1,6)
		chip.angular_velocity = Vector3(1,i%5,3)
		g.get_tree().create_timer(5+i*0.12).timeout.connect(chip.queue_free)
