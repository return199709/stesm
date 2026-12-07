extends RefCounted
## Registers the input map in code (操作方式 table), so project.godot stays
## readable. Mouse + keyboard and gamepad / Steam Deck.

static func register() -> void:
	_action("focus", [_mouse(MOUSE_BUTTON_LEFT), _axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)])
	_action("reroll", [_key(KEY_R), _button(JOY_BUTTON_Y)])
	_action("pick_1", [_key(KEY_1), _key(KEY_KP_1)])
	_action("pick_2", [_key(KEY_2), _key(KEY_KP_2)])
	_action("pick_3", [_key(KEY_3), _key(KEY_KP_3)])
	_action("pause", [_key(KEY_ESCAPE), _button(JOY_BUTTON_START)])
	_action("aim_left", [_axis(JOY_AXIS_RIGHT_X, -1.0)])
	_action("aim_right", [_axis(JOY_AXIS_RIGHT_X, 1.0)])
	_action("aim_up", [_axis(JOY_AXIS_RIGHT_Y, -1.0)])
	_action("aim_down", [_axis(JOY_AXIS_RIGHT_Y, 1.0)])


static func _action(action: String, events: Array) -> void:
	if InputMap.has_action(action):
		InputMap.erase_action(action)
	InputMap.add_action(action, 0.2)
	for e in events:
		InputMap.action_add_event(action, e)


static func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	return e


static func _mouse(button: MouseButton) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = button
	return e


static func _button(button: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	return e


static func _axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	return e
