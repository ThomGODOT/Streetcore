extends Control

var car_path: NodePath  # optional: only used for the old fixed-car workflow

@export var Turbo_Visible = false
@export var Max_PSI = 13.0
@export var RPM_Range = 9000.0
@export var Redline = 7000.0

var rt_m: SVD_BODY

var currentrpm = 0.0
var currentrpmwheel = 0.0
var currentrpmspeed = 0.0
var currentpsi = 0.0

var generated = []

func _ready() -> void:
	_build_dial()
	if not car_path.is_empty():
		set_car(get_node(car_path))

## Called once the car exists
func set_car(car_node: SVD_BODY) -> void:
	rt_m = car_node

func _build_dial() -> void:
	$turbo.visible = Turbo_Visible
	$turbo/maxpsi.text = str(int(Max_PSI))

	if len(generated) > 0:
		for i in generated:
			i.queue_free()
		generated.clear()

	var lowangle = -120
	var highangle = 120

	var maximum = int(RPM_Range / 1000.0)
	var red = Redline / 1000.0 - 0.001

	for i in range(maximum + 1):
		var dist = float(i) / float(maximum)
		var dist2 = (float(i) + 0.25) / float(maximum)
		var dist3 = (float(i) + 0.5) / float(maximum)
		var dist4 = (float(i) + 0.75) / float(maximum)

		var d = $tacho/major.duplicate(true)
		$tacho.add_child(d)
		d.rotation = deg_to_rad(lowangle * (1.0 - dist) + highangle * dist)
		d.visible = true
		d.get_node("tetx").text = str(i)
		d.get_node("tetx").rotation = -d.rotation
		generated.append(d)

		if float(i) > red:
			d.color = Color(1, 0, 0)

		if len(d.get_node("tetx").text) > 1:
			d.get_node("tetx").position.y += 5

		if not i == maximum:
			d = $tacho/minor.duplicate(true)
			$tacho.add_child(d)
			d.rotation = deg_to_rad(lowangle * (1.0 - dist2) + highangle * dist2)
			d.visible = true
			generated.append(d)
			if float(i + 0.25) > red:
				d.color = Color(1, 0, 0)

			d = $tacho/minor.duplicate(true)
			$tacho.add_child(d)
			d.rotation = deg_to_rad(lowangle * (1.0 - dist3) + highangle * dist3)
			d.visible = true
			generated.append(d)
			if float(i + 0.5) > red:
				d.color = Color(1, 0, 0)

			d = $tacho/minor.duplicate(true)
			$tacho.add_child(d)
			d.rotation = deg_to_rad(lowangle * (1.0 - dist4) + highangle * dist4)
			d.visible = true
			generated.append(d)
			if float(i + 0.75) > red:
				d.color = Color(1, 0, 0)

func _process(_delta: float) -> void:
	if rt_m == null:
		return

	currentrpm = rt_m.rpm
	currentrpmwheel = rt_m.rpm_speed
	currentrpmspeed = rt_m.rpm_windspeed

	$tacho/needle.rotation = deg_to_rad(-120.0 + 240.0 * (abs(currentrpm) / RPM_Range))
	$tacho/needle_wheel.rotation = deg_to_rad(-120.0 + 240.0 * (abs(currentrpmwheel) / RPM_Range))
	$tacho/needle_speed.rotation = deg_to_rad(-120.0 + 240.0 * (abs(currentrpmspeed) / RPM_Range))

	$turbo/needle.rotation = deg_to_rad(-90.0 + 180.0 * (currentpsi / Max_PSI))
	if $turbo/needle.rotation < deg_to_rad(-90.0):
		$turbo/needle.rotation = deg_to_rad(-90.0)
