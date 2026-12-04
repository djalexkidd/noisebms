extends Node2D

const AREA : Rect2 = Rect2(410, 16, 460, 470)
# KAOS copper bars scaled from 352 to 440 px at full extension.
const BAR_COLORS : Array[Color] = [Color.RED, Color.LIME, Color.BLUE, Color.YELLOW]
const RAMP : Array[int] = [10, 11, 12, 13, 14, 15, 14, 13, 12, 11, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1]
const BAR_HEIGHT : float = 25.0
const BAR_PITCH : float = 45.0
const CAP_WIDTH : float = 40.0
const REST_WIDTH : float = 200.0
const STEP_WIDTH : float = 10.0
const DECAY_TICKS : int = 24
const BAR_MAX_WIDTH : float = REST_WIDTH + STEP_WIDTH * DECAY_TICKS

const MIN_DB : float = -40.0
const RISE_SPEED : float = 18.0
const FALL_SPEED : float = 8.0

var player : ModPlayer
var kaos : bool
var shade : ImageTexture
var levels : PackedFloat32Array = []
var last_tick : int = -1

func _ready() -> void:
	kaos = Global.copper_bars_type == "KAOS"
	texture_filter = TEXTURE_FILTER_NEAREST
	var image : Image = Image.create_empty(1, RAMP.size(), false, Image.FORMAT_RGB8)
	for y in RAMP.size():
		var value : float = RAMP[y] / 15.0
		image.set_pixel(0, y, Color(value, value, value))
	shade = ImageTexture.create_from_image(image)

func _process(delta : float) -> void:
	if player == null:
		return
	if kaos:
		update_kaos_tick()
	else:
		update_levels(delta)

func update_levels(delta : float) -> void:
	var channels : int = player.voices.size()
	levels.resize(channels)
	for c in channels:
		var db : float = linear_to_db(maxf(player.channelLevel(c), 0.00001))
		var target : float = clampf((db - MIN_DB) / -MIN_DB, 0.0, 1.0)
		var speed : float = RISE_SPEED if target > levels[c] else FALL_SPEED
		levels[c] = lerpf(levels[c], target, 1.0 - exp(-speed * delta))
	queue_redraw()

func update_kaos_tick() -> void:
	var tick : int = -1
	if player.playing:
		var time : float = player.songTime()
		if time >= 0.0:
			tick = floori(time * ModModule.PAL_HZ + 0.000001)
	if tick != last_tick:
		last_tick = tick
		queue_redraw()

func _draw() -> void:
	if player == null:
		return
	var channels : int = player.module.copperTicks.size() if kaos else levels.size()
	if channels == 0:
		return
	var pitch : float = minf(BAR_PITCH, AREA.size.y / channels)
	var height : float = BAR_HEIGHT * pitch / BAR_PITCH
	var top : float = AREA.get_center().y - pitch * channels / 2.0
	var center : float = AREA.get_center().x
	for c in channels:
		var width : float = kaos_width(player.module.copperTicks[c]) if kaos else lerpf(REST_WIDTH, BAR_MAX_WIDTH, levels[c])
		var y : float = top + c * pitch + (pitch - height) / 2.0
		var left : float = center - width / 2.0
		draw_texture_rect(shade, Rect2(left, y, CAP_WIDTH, height), false)
		draw_texture_rect(shade, Rect2(left + CAP_WIDTH, y, width - 2 * CAP_WIDTH, height), false, BAR_COLORS[c % BAR_COLORS.size()])
		draw_texture_rect(shade, Rect2(left + width - CAP_WIDTH, y, CAP_WIDTH, height), false)

func kaos_width(triggers : PackedInt32Array) -> float:
	var next : int = triggers.bsearch(last_tick, false)
	var steps : int = maxi(DECAY_TICKS - (last_tick - triggers[next - 1]), 0) if next > 0 else 0
	return REST_WIDTH + steps * STEP_WIDTH
