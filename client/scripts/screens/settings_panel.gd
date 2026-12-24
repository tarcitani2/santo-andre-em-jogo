class_name SettingsPanel
extends CanvasLayer
## Volume, window and motion of this computer.

@onready var volume: HSlider = %Volume
@onready var fullscreen: CheckBox = %Fullscreen
@onready var calm: CheckBox = %Calm
@onready var done: Button = %Done


func _ready() -> void:
	volume.value = Preferences.volume
	fullscreen.button_pressed = Preferences.fullscreen
	calm.button_pressed = Preferences.calm
	volume.value_changed.connect(_on_volume_changed)
	fullscreen.toggled.connect(func(on: bool) -> void:
		Preferences.fullscreen = on
		Preferences.apply(get_window()))
	calm.toggled.connect(func(on: bool) -> void: Preferences.calm = on)
	done.pressed.connect(close)


func open() -> void:
	show()
	done.grab_focus()


func close() -> void:
	Preferences.save()
	hide()


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _on_volume_changed(value: float) -> void:
	Preferences.volume = value
	Preferences.apply(get_window())
	Sounds.play(&"tick")
