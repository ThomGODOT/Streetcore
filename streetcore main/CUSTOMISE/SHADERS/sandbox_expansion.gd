extends Node

const ARM_SPEED_LIMIT_KMH: float = 2.0
const SPEED_START_THRESHOLD_KMH: float = 0.5
const TARGET_TEST_SPEED_KMH: float = 100.0

var _sandbox: Node
var _telemetry_label: Label
var _test_button: Button
var _cancel_button: Button
var _recover_button: Button
var _reset_stats_button: Button

var _test_state: String = "idle"
var _test_start_usec: int = 0
var _test_pause_started_usec: int = 0
var _last_test_seconds: float = -1.0
var _peak_speed_kmh: float = 0.0
var _refresh_timer: float = 0.0

func setup(sandbox: Node, world_page: VBoxContainer) -> void:
	_sandbox = sandbox
	process_mode = Node.PROCESS_MODE_ALWAYS
	if _sandbox == null or world_page == null:
		return

	var card := _sandbox.call("_add_card", world_page, "VEHICLE TEST TOOLS") as VBoxContainer
	if card == null:
		return
	
	var note := _sandbox.call(
		"_make_label",
		"Acceleration timer, peak-speed readout and vehicle recovery.",
		11,
		Color(0.62, 0.68, 0.75, 1.0)
	) as Label
	if note != null:
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.add_child(note)
	
	_telemetry_label = _sandbox.call(
		"_make_label",
		"Speed: 0 km/h  |  Peak: 0 km/h\n0–100 km/h: Ready",
		12,
		Color(0.94, 0.96, 0.99, 1.0)
	) as Label
	if _telemetry_label != null:
		_telemetry_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.add_child(_telemetry_label)
	
	var grid := _sandbox.call("_make_grid", card, 2) as GridContainer
	if grid == null:
		return
	
	_test_button = _sandbox.call("_make_button", "ARM 0–100 TEST", true) as Button
	if _test_button != null:
		_test_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_test_button.pressed.connect(_on_test_button_pressed)
		grid.add_child(_test_button)
	
	_cancel_button = _sandbox.call("_make_button", "CANCEL TEST", false) as Button
	if _cancel_button != null:
		_cancel_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_cancel_button.pressed.connect(_on_cancel_test_pressed)
		grid.add_child(_cancel_button)
	
	_recover_button = _sandbox.call("_make_button", "RECOVER VEHICLE", false) as Button
	if _recover_button != null:
		_recover_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_recover_button.pressed.connect(_on_recover_pressed)
		grid.add_child(_recover_button)
	
	_reset_stats_button = _sandbox.call("_make_button", "RESET TEST STATS", false) as Button
	if _reset_stats_button != null:
		_reset_stats_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_reset_stats_button.pressed.connect(_on_reset_stats_pressed)
		grid.add_child(_reset_stats_button)
	
	_sandbox.call("_make_touch_friendly", card)
	_refresh_button_states()

func _process(delta: float) -> void:
	if _sandbox == null or not is_instance_valid(_sandbox):
		return
	
	if _get_car() == null and (_test_state == "armed" or _test_state == "running"):
		_test_state = "idle"
		_test_start_usec = 0
		_test_pause_started_usec = 0
		_set_status("Acceleration test cancelled because the vehicle was disconnected.")
	
	var speed_kmh: float = _get_speed_kmh()
	_peak_speed_kmh = maxf(_peak_speed_kmh, speed_kmh)
	var tree_paused: bool = get_tree().paused
	var now_usec: int = Time.get_ticks_usec()
	
	if _test_state == "running":
		if tree_paused:
			if _test_pause_started_usec == 0:
				_test_pause_started_usec = now_usec
		elif _test_pause_started_usec != 0:
			_test_start_usec += now_usec - _test_pause_started_usec
			_test_pause_started_usec = 0
	
	if not tree_paused and _test_state == "armed" and speed_kmh > SPEED_START_THRESHOLD_KMH:
		_test_state = "running"
		_test_start_usec = now_usec
		_test_pause_started_usec = 0
		_set_status("0–100 test started. Accelerate to 100 km/h.")
	elif not tree_paused and _test_state == "running":
		if speed_kmh >= TARGET_TEST_SPEED_KMH:
			_last_test_seconds = _get_elapsed_test_seconds(now_usec)
			_test_state = "finished"
			_test_pause_started_usec = 0
			_set_status("0–100 km/h test finished in %.2f seconds." % _last_test_seconds)
	
	_refresh_timer -= delta
	if _refresh_timer <= 0.0:
		_refresh_timer = 0.2
		_refresh_readout(speed_kmh)
		_refresh_button_states()

func _get_car() -> Node3D:
	if _sandbox == null or not is_instance_valid(_sandbox):
		return null
	return _sandbox.call("get_sandbox_car") as Node3D

func _get_rigid_body() -> RigidBody3D:
	if _sandbox == null or not is_instance_valid(_sandbox):
		return null
	return _sandbox.call("get_sandbox_rigid_body") as RigidBody3D

func _get_speed_kmh() -> float:
	var car := _get_car()
	if car == null or not is_instance_valid(car):
		return 0.0
		
	if _has_property(car, "speed_kmh"):
		var speed_value: Variant = car.get("speed_kmh")
		if speed_value != null and is_finite(float(speed_value)):
			return absf(float(speed_value))
	
	var body := _get_rigid_body()
	if body != null and is_instance_valid(body):
		return body.linear_velocity.length() * 3.6
	return 0.0

func _has_property(object: Object, property_name: String) -> bool:
	if object == null or not is_instance_valid(object):
		return false
	for entry in object.get_property_list():
		if String(entry.get("name", "")) == property_name:
			return true
	return false

func _get_elapsed_test_seconds(now_usec: int = -1) -> float:
	if _test_start_usec <= 0:
		return 0.0
	if now_usec < 0:
		now_usec = Time.get_ticks_usec()
	if _test_pause_started_usec != 0:
		now_usec = _test_pause_started_usec
	return maxf(0.0, float(now_usec - _test_start_usec) / 1000000.0)

func _refresh_readout(speed_kmh: float) -> void:
	if _telemetry_label == null or not is_instance_valid(_telemetry_label):
		return
	
	var test_text: String = "Ready"
	match _test_state:
		"armed":
			test_text = "Armed — accelerate from a stop"
		"running":
			test_text = "Running: %.2f s" % _get_elapsed_test_seconds()
		"finished":
			test_text = "Last result: %.2f s" % _last_test_seconds
		"idle":
			if _last_test_seconds >= 0.0:
				test_text = "Last result: %.2f s" % _last_test_seconds
		
	_telemetry_label.text = "Speed: %.0f km/h  |  Peak: %.0f km/h\n0–100 km/h: %s" % [speed_kmh, _peak_speed_kmh, test_text]

func _refresh_button_states() -> void:
	var car := _get_car()
	var body := _get_rigid_body()
	if _recover_button != null:
		_recover_button.disabled = car == null or body == null
	if _test_button != null:
		_test_button.disabled = car == null
	if _cancel_button != null:
		_cancel_button.disabled = _test_state == "idle" or _test_state == "finished"
	if _reset_stats_button != null:
		_reset_stats_button.disabled = car == null

func _on_test_button_pressed() -> void:
	if _get_car() == null:
		_set_status("No vehicle connected — acceleration test unavailable.")
		return
	var speed_kmh := _get_speed_kmh()
	if speed_kmh > ARM_SPEED_LIMIT_KMH:
		_set_status("Bring the vehicle to a stop before arming the 0–100 test.")
		return
	
	_test_state = "armed"
	_test_start_usec = 0
	_test_pause_started_usec = 0
	_last_test_seconds = -1.0
	_set_status("0–100 test armed. Accelerate when ready.")
	_refresh_readout(speed_kmh)
	_refresh_button_states()

func _on_cancel_test_pressed() -> void:
	_test_state = "idle"
	_test_start_usec = 0
	_test_pause_started_usec = 0
	_set_status("Acceleration test cancelled.")
	_refresh_readout(_get_speed_kmh())
	_refresh_button_states()

func _on_recover_pressed() -> void:
	if _get_car() == null or _get_rigid_body() == null:
		_set_status("Vehicle recovery requires a connected rigid-body car.")
		return
	_sandbox.call("recover_sandbox_car")
	_refresh_readout(_get_speed_kmh())

func _on_reset_stats_pressed() -> void:
	_peak_speed_kmh = _get_speed_kmh()
	_last_test_seconds = -1.0
	_test_start_usec = 0
	_test_pause_started_usec = 0
	_test_state = "idle"
	_set_status("Sandbox test statistics reset.")
	_refresh_readout(_get_speed_kmh())
	_refresh_button_states()

func _set_status(message: String) -> void:
	if _sandbox != null and is_instance_valid(_sandbox):
		_sandbox.call("_set_status", message)
