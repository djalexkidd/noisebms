extends Control

# Asked before the first play of a modchart, or when its file changed: a script can do anything on this machine

signal answered(accepted : bool)

const PANEL : Rect2 = Rect2(200, 170, 880, 380)
const ORANGE : Color = Color(1, 0.55, 0.1)
# The key that chose the song does not answer
const GUARD_MS : int = 400

var fileName : String = ""
# "#WARNING" line of the modchart
var notice : String = ""
var opened : int = 0

func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	opened = Time.get_ticks_msec()

func _process(_delta : float) -> void:
	if Time.get_ticks_msec() - opened < GUARD_MS:
		return
	if MenuTurntable.black_pressed() or Input.is_action_just_pressed("ui_cancel"):
		answer(false)
	elif MenuTurntable.white_pressed() or Input.is_action_just_pressed("ui_accept"):
		answer(true)

func answer(accepted : bool) -> void:
	set_process(false)
	answered.emit(accepted)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.85))
	draw_rect(PANEL, Color(0.07, 0.07, 0.09))
	draw_rect(PANEL, ORANGE, false, 2.0)
	var lines : Array = [["MODCHART", 32, ORANGE, 60], [fileName, 16, Color.WHITE, 110],
		["This modchart is a script.", 16, Color.WHITE, 160],
		["It can run any code on your computer.", 16, Color.WHITE, 186],
		["Only play it if you trust its author.", 16, Color.WHITE, 212],
		["You will be asked again if the file changes.", 14, Playfield.LABEL_COLOR, 236],
		[notice, 15, Color(1, 0.9, 0.2), 268],
		["WHITE KEY / ENTER : PLAY", 20, Color(0.4, 1, 0.5), 305], ["BLACK KEY / ESC : BACK", 20, Color(1, 0.4, 0.35), 345]]
	for line in lines:
		draw_string(Playfield.FONT, PANEL.position + Vector2(0, line[3]), line[0], HORIZONTAL_ALIGNMENT_CENTER, PANEL.size.x, line[1], line[2])
