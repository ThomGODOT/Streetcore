extends Node

@export var car_path: NodePath
@export var hud_path: NodePath

var car: SVD_BODY
var hud: Control

func _ready() -> void:
	car = get_node(car_path) as SVD_BODY
	hud = get_node(hud_path) as Control
	if not car or not hud:
		push_error("InputBridge: set 'Car Path' and 'Hud Path' in the Inspector.")
		return

	var left_btn: Button = hud.get_node("%LeftArrowButton")
	var right_btn: Button = hud.get_node("%RightArrowButton")
	#var gas_btn: Button 
	var brake_btn: Button = hud.get_node("%BrakeButton")
	var gear_up_btn: Button = hud.get_node("%GearUpButton")
	var gear_down_btn: Button = hud.get_node("%GearDownButton")

	left_btn.button_down.connect(func() -> void: car.steer_input = -1.0)
	left_btn.button_up.connect(func() -> void:
		if car.steer_input < 0.0:
			car.steer_input = 0.0
	)

	right_btn.button_down.connect(func() -> void: car.steer_input = 1.0)
	right_btn.button_up.connect(func() -> void:
		if car.steer_input > 0.0:
			car.steer_input = 0.0
	)

	# Brake button drives both regular braking and the handbrake together.
	# Split these into two buttons later if you want them separate.
	brake_btn.button_down.connect(func() -> void:
		car.analog_decelerate = 1.0
		car.analog_handbrake = 1.0
	)
	brake_btn.button_up.connect(func() -> void:
		car.analog_decelerate = 0.0
		car.analog_handbrake = 0.0
	)

	gear_up_btn.pressed.connect(func() -> void: car.shiftgear(1))
	gear_down_btn.pressed.connect(func() -> void: car.shiftgear(-1))
