extends CanvasLayer
class_name ModScreen

# Effects of a modchart over the whole screen (mod_screen.gdshader), under the DECIDE screen

const LAYER : int = 5
const EFFECTS : Array = ["glitch", "chroma", "tint", "negative"]
# The torn blocks move this many times per second (like the frames of an old video)
const GLITCH_RATE : float = 30.0

var modchart : Modchart
var rect : ColorRect = ColorRect.new()

func _ready() -> void:
	layer = LAYER
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.material = ShaderMaterial.new()
	rect.material.shader = preload("res://scenes/game/mod_screen.gdshader")
	rect.hide()
	add_child(rect)

func _process(_delta : float) -> void:
	# Nothing is copied from the screen without an effect
	rect.visible = EFFECTS.any(func(mod : String) -> bool: return modchart.value(mod) > 0.001)
	if rect.visible:
		for mod in EFFECTS:
			rect.material.set_shader_parameter(mod, modchart.value(mod))
		rect.material.set_shader_parameter("seed", floorf(fmod(Time.get_ticks_msec() / 1000.0, 100.0) * GLITCH_RATE))
