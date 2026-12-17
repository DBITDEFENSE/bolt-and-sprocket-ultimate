extends Node3D
## Backplate uses the existing blocking volume. Controls sit forward of the steel
## door. The actual game flag drives the lever and meter even on a client.
const FACE := Vector3(90,0,0)
const ACROSS := Vector3(0,0,90)
const IVORY := Color("fff1bd")
var handle: Node3D
var needle: Node3D
var running: Node3D
var stopped: Node3D
var status: Label3D
var powered := false
var swing: Tween


func _ready() -> void:
	var panel := Props.group(self,"Switchgear",Vector3.ZERO)
	for x: float in [-0.31,0.31]:
		Props.obox(panel,Vector3(x,0,-0.19),Vector3(0.053,1.53,0.08),"iron")
		for y: float in [-0.7,0.7]:
			Props.cyl(panel,Vector3(x,y,-0.14),0.021,0.04,"brass",FACE)
		Props.pipe(panel,Vector3(x,0.46,0),Vector3(x,1.81,0),0.036,"rust")
		for y: float in [0.62,1.35,1.76]:
			Props.cyl(panel,Vector3(x,y,0),0.054,0.09,"iron")
		Props.pipe(panel,Vector3(x,-0.52,0),Vector3(x,-1.29,0),0.041,"iron")
		for y: float in [-0.63,-1.17]:
			Props.cyl(panel,Vector3(x,y,0),0.054,0.066,"brass")
	Props.obox(panel,Vector3(0,0,0.265),Vector3(0.78,1.09,0.06),"enamel:#234640")
	Props.obox(panel,Vector3(0,0.281,0.31),Vector3(0.68,0.415,0.045),"black_paint")
	for x: float in [-0.35,0.35]:
		for y: float in [-0.503,0.504]:
			Props.cyl(panel,Vector3(x,y,0.302),0.018,0.021,"brass",FACE)
	for x: float in [-0.246,0.246]:
		Props.cyl(panel,Vector3(x,0.32,0.339),0.053,0.043,"brass",FACE)
		Props.stencil(panel,Vector3(x,0.211,0.335),180,"STOP" if x<0 else "RUN",26,IVORY,0.00165)
	Props.cyl(panel,Vector3(0,0.30,0.342),0.153,0.044,"brass",FACE)
	Props.cyl(panel,Vector3(0,0.30,0.368),0.132,0.014,"gauge_face",FACE)
	for i in 13:
		var a := deg_to_rad(-109.0 + i*18.0)
		var r := Vector3(sin(a),cos(a),0)
		Props.obox(panel,Vector3(0,0.30,0.38)+r*0.106, Vector3(0.007,0.032 if i%3==0 else 0.016,0.006),"red_paint" if i>9 else "char",Vector3(0,0,-rad_to_deg(a)))
	Props.stencil(panel,Vector3(0,0.235,0.38),180,"V",24,Color("39211b"),0.0018)
	Props.obox(panel,Vector3(0,-0.186,0.31),Vector3(0.52,0.44,0.046),"char")
	for x: float in [-0.18,0.18]:
		Props.obox(panel,Vector3(x,-0.166,0.351),Vector3(0.045,0.389,0.048),"brass")
		Props.cyl(panel,Vector3(x,-0.169,0.391),0.05,0.06,"iron",FACE)
	for i in 6:
		Props.obox(panel,Vector3(-0.125+i*0.05,-0.483,0.306),Vector3(0.026,0.06,0.023),"char")
	Props.obox(panel,Vector3(0,0.866,0.13),Vector3(1.41,0.26,0.053),"brass")
	Props.obox(panel,Vector3(0,0.866,0.166),Vector3(1.369,0.223,0.025),"enamel:#172d32")
	Props.stencil(panel,Vector3(0,0.866,0.18),180,"PUMP   /   POWER",31,IVORY)
	Props.bake(panel)
	handle = Props.group(self,"KnifeSwitch",Vector3(0,-0.169,0.388))
	for x: float in [-0.177,0.177]:
		Props.obox(handle,Vector3(x,0,0.105),Vector3(0.034,0.037,0.236),"brass")
	Props.cyl(handle,Vector3(0,0,0.213),0.043,0.449,"red_paint",ACROSS)
	for x: float in [-0.20,0.20]:
		Props.cyl(handle,Vector3(x,0,0.213),0.047,0.016,"brass",ACROSS)
	Props.bake(handle)
	needle = Props.group(self,"Voltmeter",Vector3(0,0.30,0.389))
	Props.obox(needle,Vector3(0,0.051,0),Vector3(0.008,0.112,0.006),"red_paint")
	Props.cyl(needle,Vector3.ZERO,0.014,0.014,"char",FACE)
	status = Props.stencil(self,Vector3(0,0.093,0.337),180,"",26,IVORY,0.0016)
	stopped = bulb(-0.246,Color("ff5636"))
	running = bulb(0.246,Color("77ffd1"))
	refresh(true)
	GLBus.flag_changed.connect(_flag)


func bulb(x: float, tint: Color) -> MeshInstance3D:
	var lens := Props.cyl(self,Vector3(x,0.32,0.37),0.037,0.025,"gauge_face",FACE)
	lens.material_override = Interactable.greybox_mat(tint,1.75)
	return lens


func _flag(key: StringName, _state: Variant) -> void:
	if key == &"deep_light":
		refresh()


func refresh(snap := false) -> void:
	var lit := GameState.has_flag(&"deep_light")
	if lit == powered and not snap:
		return
	powered = lit
	status.text = "ON LINE" if lit else "OFF LINE"
	status.modulate = Color("99ffd9" if lit else "ff9f69")
	running.visible = lit
	stopped.visible = not lit
	var arm := -0.91 if lit else 0.91
	var meter := -1.15 if lit else 1.84
	if swing:
		swing.kill()
	if snap:
		handle.rotation.x = arm
		needle.rotation.z = meter
	else:
		swing = create_tween().set_parallel()
		swing.tween_property(handle,"rotation:x",arm,0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		swing.tween_property(needle,"rotation:z",meter,0.61).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
