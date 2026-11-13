extends Control

@onready var safe_area: MarginContainer = %SafeArea

#@onready var fps_lab: Label = $InfoBox/fps

@onready var play_button: Button = %PlayButton
@onready var garage_button: Button = %GarageButton
#@onready var cars_button: Button = %CarsButton
@onready var settings_button: Button = %SettingsButton
@onready var quit_button: Button = %QuitButton
@onready var settings_panel: Control = %SettingsPanel
@onready var main_panel: Control = %MainPanel
@onready var title_label: Label = %TitleLabel

@onready var currency_label: Label = %CurrencyLabel
@onready var currency_chip: Control = %CurrencyChip
@onready var selected_car_label: Label = %SelectedCarLabel
@onready var car_card_button: Button = %CarCardButton
@onready var top_right: MarginContainer = $TopRight

@export var track_select_scene_path: String = "res://Files/CarTrackSelect/scenes/ui/TrackSelect.tscn"
@export var showroom_scene_path: String = "res://Files/CarOwnership/scenes/ui/Showroom.tscn"
@export var garage_scene_path: String = "res://Files/CarGarage/scenes/ui/GarageMenu.tscn"
@export var car_select_scene_path: String = "res://Files/CarOwnership/scenes/ui/CarSelect.tscn"

const BASE_MARGINS := Vector4(64, 36, 48, 32)

var _target_left: float = 64.0

func _ready() -> void:
	settings_panel.visible = false
	settings_panel.back_pressed.connect(_on_settings_back)

	_apply_safe_insets()
	get_viewport().size_changed.connect(_apply_safe_insets)

	_connect_button_animations(play_button)
	_connect_button_animations(garage_button)
	#_connect_button_animations(cars_button)
	_connect_button_animations(settings_button)
	_connect_button_animations(quit_button)

	car_card_button.pressed.connect(_on_car_card_pressed)
	play_button.pressed.connect(_on_play_pressed)
	garage_button.pressed.connect(_on_garage_pressed)
	#cars_button.pressed.connect(_on_cars_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	
	# Keep the money and the selected car up to date (these used to be refreshed only once, when the menu opened).
	Garage.currency_changed.connect(_on_currency_changed)
	PlayerCars.car_selected.connect(_on_car_selected)

	_refresh_currency()
	_refresh_selected_car()
	
	_animate_intro()

func _animate_intro() -> void:
	title_label.modulate.a = 0.0
	main_panel.modulate.a = 0.0

	var tween := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(title_label, "modulate:a", 1.0, 0.5)
	tween.tween_property(main_panel, "modulate:a", 1.0, 0.5).set_delay(0.15)
	# Slide the whole left column in (a container re-lays out its children, so animate its margin instead).
	tween.tween_method(func(v: float) -> void: safe_area.add_theme_constant_override("margin_left", int(v)), 0.0, _target_left, 0.7)

	_pulse_play_button()

## A slow glow pulse on the PLAY button so the main action draws the eye.
func _pulse_play_button() -> void:
	var base: StyleBoxFlat = play_button.get_theme_stylebox("normal") as StyleBoxFlat
	if base == null:
		return
	var glow: StyleBoxFlat = base.duplicate() as StyleBoxFlat
	play_button.add_theme_stylebox_override("normal", glow)
	var t := create_tween().set_loops()
	t.tween_property(glow, "shadow_size", 30, 1.1).set_trans(Tween.TRANS_SINE)
	t.tween_property(glow, "shadow_size", 12, 1.1).set_trans(Tween.TRANS_SINE)

func _apply_safe_insets() -> void:
	var inset: Vector4 = MenuStyle.get_safe_insets(get_viewport())
	_target_left = BASE_MARGINS.x + inset.x
	safe_area.add_theme_constant_override("margin_left", int(_target_left))
	safe_area.add_theme_constant_override("margin_top", int(BASE_MARGINS.y + inset.y))
	safe_area.add_theme_constant_override("margin_right", int(BASE_MARGINS.z + inset.z))
	safe_area.add_theme_constant_override("margin_bottom", int(BASE_MARGINS.w + inset.w))
	top_right.add_theme_constant_override("margin_top", int(BASE_MARGINS.y + inset.y))
	top_right.add_theme_constant_override("margin_right", int(BASE_MARGINS.z + inset.z))

func _on_car_selected(_id: String) -> void:
	_refresh_selected_car()

func _on_car_card_pressed() -> void:
	if not _open_showroom(0):
		push_warning("Put Showroom.tscn at showroom_scene_path (or set it on MainMenu).")

func _format_number(n: int) -> String:
	var s := str(n)
	var result := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		result = s[i] + result
		count += 1
		if count % 3 == 0 and i != 0:
			result = "," + result
	return result

func _connect_button_animations(button: Button) -> void:
	# Scale from the middle of the button (the default pivot is its top-left corner).
	button.resized.connect(func() -> void: button.pivot_offset = button.size * 0.5)
	button.pivot_offset = button.size * 0.5
	button.button_down.connect(func():
		var t := create_tween()
		t.tween_property(button, "scale", Vector2(0.94, 0.94), 0.08).set_trans(Tween.TRANS_SINE)
	)
	button.button_up.connect(func():
		var t := create_tween()
		t.tween_property(button, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	)

func _on_play_pressed() -> void:
	if ResourceLoader.exists(track_select_scene_path):
		get_tree().change_scene_to_file(track_select_scene_path)
	else:
		push_warning("Set 'track_select_scene_path' on MainMenu to your TrackSelect.tscn.")

## Opens the Showroom on a tab (0 = Cars, 1 = Upgrades, 2 = Paint). Returns false if the scene isn't there.
func _open_showroom(tab: int) -> bool:
	if not ResourceLoader.exists(showroom_scene_path):
		return false
	var root: Window = get_tree().root
	root.set_meta("showroom_start_tab", tab)
	root.set_meta("showroom_return_scene", scene_file_path)   # so the showroom's Back button returns here
	get_tree().change_scene_to_file(showroom_scene_path)
	return true

func _on_garage_pressed() -> void:
	if _open_showroom(1):
		return
	if ResourceLoader.exists(garage_scene_path):
		get_tree().change_scene_to_file(garage_scene_path)
	else:
		push_warning("Put Showroom.tscn at showroom_scene_path (or set it on MainMenu).")

#func _on_cars_pressed() -> void:
	#if _open_showroom(0):
		#return
	#if ResourceLoader.exists(car_select_scene_path):
		#get_tree().change_scene_to_file(car_select_scene_path)
	#else:
		#push_warning("Put Showroom.tscn at showroom_scene_path (or set it on MainMenu).")

func _on_settings_pressed() -> void:
	settings_panel.visible = true
	settings_panel.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(settings_panel, "modulate:a", 1.0, 0.25)
	
	safe_area.hide()
	currency_chip.hide()
	
func _on_settings_back() -> void:
	var t := create_tween()
	t.tween_property(settings_panel, "modulate:a", 0.0, 0.2)
	t.tween_callback(func(): settings_panel.visible = false)
	
	safe_area.show()
	currency_chip.show()
	
func _on_quit_pressed() -> void:
	get_tree().quit()

func _refresh_selected_car() -> void:
	if selected_car_label:
		var data: Dictionary = PlayerCars.get_selected_car_data()
		selected_car_label.text = str(data.get("name", "No car selected"))

func _on_currency_changed(_amount: int) -> void:
	_refresh_currency()

func _refresh_currency() -> void:
	if currency_label:
		currency_label.text = "$ %s" % _format_number(Garage.currency)
	
#func _process(_delta: float) -> void:
	#fps_lab.text = str(Engine.get_frames_per_second())
