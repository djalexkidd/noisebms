extends Node2D
class_name ModField

# Lanes, notes and judge line of a playfield under the mods of a modchart. The playfield still makes and judges the notes,
# this only draws them: each point of a lane goes through point() (mods of the lanes) then project() (mods of the field).
# A copy (Modchart.addField()) is another ModField, driven by the one of the played field ("a").
# Without any mod it covers the normal lanes exactly.

const LANE_LENGTH : float = Playfield.PERFECT_YPOS
# Centre of the lanes, the field turns around it
const PIVOT : Vector2 = Vector2(Playfield.PLAYFIELD_WIDTH / 2.0, LANE_LENGTH / 2.0)
# Distance of the eye, for the perspective (px)
const EYE : float = 900.0
# Notes appear over this distance at the end of the lanes, and the missed ones fade out over this one (px)
const FADE_IN : float = 60.0
const FADE_OUT : float = 80.0
# Judge line of the reversed lanes
const REVERSE_Y : float = 40.0
# The lanes are cut in pieces of this length when they bend (px)
const BEND_STEP : float = 32.0
# The loop of the game is faster than any screen: at most one drawing per interval (usec)
const REDRAW_USEC : int = 4000
const TRAIL_COPIES : int = 4
const NOTE_HEIGHT : float = 6.0
# Added to the height of the notes and the keys by the thick mod
const THICK : float = 20.0
const KEY_HEIGHT : float = 14.0
const KEY_WHITE : Color = Color(0.85, 0.87, 0.9)
const KEY_BLACK : Color = Color(0.2, 0.22, 0.32)
const KEY_SCRATCH : Color = Color(0.45, 0.1, 0.12)
const KEY_LIT : Color = Color(1.0, 0.25, 0.2)
const BENDING : Array = ["drunk", "beat", "bumpy"]

var field : Playfield
var modchart : Modchart
# The field can go to the middle of the screen: one playfield is played
var canCenter : bool = false

# Name of this field in the mods, its copies, and the mods of all the fields with its own ones
var fieldName : String = "a"
var copies : Array = []
var mods : Dictionary = {}

var beat : float = 0.0
var lastDraw : int = 0
# Mods of the field for this drawing
var basis3 : Basis
var move : Vector3
var slant : float
# Mods of each lane for this drawing: position of its judge line, direction of its notes (1 up, -1 down)
var laneX : PackedFloat32Array
var laneY : PackedFloat32Array
var laneZ : PackedFloat32Array
var direction : PackedFloat32Array
var size : PackedFloat32Array
var stealth : PackedFloat32Array
var dark : PackedFloat32Array
var turn : PackedFloat32Array
var place : PackedInt32Array
var laneAlpha : PackedFloat32Array
var drunk : float
var bumpy : float
var shake : float
var white : float
var noteHeight : float
var speedMod : float
var brake : float
var boost : float
var wave : float
var randomSpeed : float
var dizzy : float
var hiddenMod : float
var suddenMod : float
var custom : Array = []
var step : float
var seconds : float
var path : PackedVector3Array
var modPoint : ModPoint = ModPoint.new()
# Triangles of the drawing, sent at once
var vertices : PackedVector2Array
var colors : PackedColorArray
var indices : PackedInt32Array

func _ready() -> void:
	laneX.resize(8)
	laneY.resize(8)
	laneZ.resize(8)
	direction.resize(8)
	size.resize(8)
	stealth.resize(8)
	dark.resize(8)
	turn.resize(8)
	place.resize(8)
	laneAlpha.resize(8)
	for i in 8:
		place[i] = (7 if i == 7 else i) if field.mirrored else (0 if i == 7 else i + 1)

func _process(_delta : float) -> void:
	if fieldName == "a" and Time.get_ticks_usec() - lastDraw >= REDRAW_USEC * (2 if copies else 1):
		lastDraw = Time.get_ticks_usec()
		refresh()

# The played field reads the timeline and draws the copies with it
func refresh() -> void:
	modchart.compute(modchart.beatAt(field.currentSongPos))
	while copies.size() < modchart.copies.size():
		var copy : ModField = ModField.new()
		copy.field = field
		copy.modchart = modchart
		copy.canCenter = canCenter
		copy.fieldName = modchart.copies[copies.size()]
		copies.append(copy)
		add_sibling(copy)
	var all : Array = [self] + copies
	for one in all:
		one.readMods()
		one.queue_redraw()
	# The nearest one is drawn last
	if copies:
		var order : Array = all.duplicate()
		order.sort_custom(func(a, b): return a.move.z < b.move.z or (a.move.z == b.move.z and all.find(a) < all.find(b)))
		var first : int = all.map(func(one): return one.get_index()).min()
		for k in order.size():
			if order[k].get_index() != first + k:
				field.move_child(order[k], first + k)

func mod(name : String) -> float:
	return mods.get(name, Modchart.restValue(name))

func laneMod(mod : String, i : int) -> float:
	return mods.get(mod, 0.0) + mods.get(mod + str(i + 1), 0.0)

# Values of the mods at the current time
func readMods() -> void:
	seconds = field.currentSongPos
	beat = modchart.beatAt(seconds)
	mods.clear()
	for key in modchart.values:
		var name : String = key
		if key.contains("."):
			if key.get_slice(".", 0) != fieldName:
				continue
			name = key.get_slice(".", 1)
		var rest : float = Modchart.restValue(name)
		mods[name] = mods.get(name, rest) + modchart.values[key] - rest
	visible = mod("hide") < 1.0
	if fieldName == "a":
		field.fadeDeck(1.0 - clampf(mod("nodeck"), 0.0, 1.0))
	basis3 = Basis.from_euler(Vector3(deg_to_rad(mod("rotationx")), deg_to_rad(mod("rotationy")),
		deg_to_rad(mod("rotationz")))) * Basis.from_scale(
		Vector3(mod("zoomx"), mod("zoomy"), mod("zoomz")) * mod("zoom"))
	move = Vector3(mod("movex"), mod("movey"), mod("movez"))
	if canCenter:
		move.x += mod("center") * (get_viewport_rect().size.x / 2.0 - field.position.x - PIVOT.x)
	white = clampf(mod("white"), 0.0, 1.0)
	noteHeight = NOTE_HEIGHT + THICK * maxf(mod("thick"), 0.0)
	slant = mod("skewx")
	drunk = mod("drunk") * 20.0
	bumpy = mod("bumpy") * 40.0
	shake = mod("beat") * 20.0 * beatShake()
	custom.clear()
	for name in modchart.customMods:
		if mods.has(name) and mods[name] != 0.0:
			custom.append([modchart.customMods[name], mods[name]])
	speedMod = mod("xmod")
	brake = mod("brake")
	boost = mod("boost")
	wave = mod("wave")
	randomSpeed = mod("randomspeed")
	dizzy = mod("dizzy")
	hiddenMod = mod("hidden")
	suddenMod = mod("sudden")
	var bends : bool = not custom.is_empty() or BENDING.any(func(name : String) -> bool: return mods.has(name))
	step = BEND_STEP if bends else LANE_LENGTH
	var flip : float = mod("flip")
	var invert : float = mod("invert")
	var tipsy : float = mod("tipsy") * 16.0
	for i in 8:
		var x : float = field.laneX(i) - PIVOT.x
		x = lerpf(x, -x, flip)
		# The keys change places two by two, the 7th key and the scratch stay
		if i < 6:
			x += invert * Playfield.KEY_WIDTH * (1.0 if i % 2 == 0 else -1.0)
		laneX[i] = x + mods.get("movex" + str(i + 1), 0.0)
		var reverse : float = laneMod("reverse", i)
		if place[i] >= 4:
			reverse += mod("split")
		if place[i] % 2 == 1:
			reverse += mod("alternate")
		if place[i] >= 2 and place[i] <= 5:
			reverse += mod("cross")
		# Back to normal at 2, so that these mods can be added
		reverse = pingpong(reverse, 1.0)
		var y : float = lerpf(lerpf(LANE_LENGTH, REVERSE_Y, reverse), PIVOT.y, laneMod("centered", i))
		laneY[i] = y - PIVOT.y + tipsy * cos(seconds * 2.4 + place[i] * 1.8) + mods.get("movey" + str(i + 1), 0.0)
		laneZ[i] = mods.get("movez" + str(i + 1), 0.0)
		direction[i] = 1.0 - 2.0 * reverse
		size[i] = pow(0.5, laneMod("tiny", i))
		stealth[i] = 1.0 - clampf(laneMod("stealth", i), 0.0, 1.0)
		dark[i] = 1.0 - clampf(laneMod("dark", i), 0.0, 1.0)
		laneAlpha[i] = 1.0 - clampf(laneMod("nolanes", i), 0.0, 1.0)
		turn[i] = deg_to_rad(laneMod("confusion", i))

# Movement of the "beat" mod: a jolt around each beat, to the other side each time
func beatShake() -> float:
	var at : float = beat + 0.2
	var part : float = at - floorf(at)
	if part >= 0.5:
		return 0.0
	var amount : float = pow(part / 0.2, 2.0) if part < 0.2 else 1.0 - pow((part - 0.2) / 0.3, 2.0)
	return amount if posmod(int(floorf(at)), 2) == 0 else -amount

# Distance of a note before the judge line (px) from its time before it
func distance(time : float, noteTime : float = 0.0) -> float:
	var d : float = time * field.scrollSpeed() * speedMod
	if d <= 0.0:
		return d
	# Each note has its own speed, up to twice faster
	if randomSpeed != 0.0:
		d *= 1.0 + randomSpeed * fposmod(sin(noteTime * 91.7) * 4375.85, 1.0)
	if brake != 0.0:
		d *= lerpf(1.0, clampf(d / LANE_LENGTH, 0.0, 1.0), brake)
	if boost != 0.0:
		d = lerpf(d, d * 1.5 * LANE_LENGTH / (d + LANE_LENGTH / 1.2), boost)
	return d + wave * 20.0 * sin(d / 38.0)

# Position of a point of a lane, from the centre of the field
func point(i : int, d : float) -> Vector3:
	var p := Vector3(laneX[i], laneY[i] - d * direction[i], laneZ[i])
	if drunk != 0.0:
		p.x += drunk * cos(seconds * 2.0 + place[i] * 0.4 + d * 0.02)
	if shake != 0.0:
		p.x += shake * cos(d / 30.0)
	if bumpy != 0.0:
		p.z += bumpy * sin(d / 24.0)
	for one in custom:
		modPoint.lane = i
		modPoint.place = place[i]
		modPoint.distance = d
		modPoint.beat = beat
		modPoint.x = p.x
		modPoint.y = p.y
		modPoint.z = p.z
		one[0].call(one[1], modPoint)
		p = Vector3(modPoint.x, modPoint.y, modPoint.z)
	return p

# From the centre of the field to the playfield, with the mods of the field and the perspective
func project(p : Vector3) -> Vector2:
	p.x -= slant * p.y
	p = basis3 * p
	p.z += move.z
	var near : float = EYE / maxf(EYE - p.z, 100.0)
	return Vector2(PIVOT.x + move.x + p.x * near, PIVOT.y + move.y + p.y * near)

# Where the mods of the field put a point of the playfield, for the judgement
func fieldPoint(at : Vector2) -> Vector2:
	return project(Vector3(at.x - PIVOT.x, at.y - PIVOT.y, 0.0))

# Opacity of a note at a distance
func noteAlpha(i : int, d : float) -> float:
	var alpha : float = stealth[i]
	if d > LANE_LENGTH:
		alpha *= 1.0 - (d - LANE_LENGTH) / FADE_IN
	elif d < 0.0:
		alpha *= 1.0 + d / FADE_OUT
	alpha *= 1.0 - hiddenMod * (1.0 - smoothstep(120.0, 240.0, d))
	alpha *= 1.0 - suddenMod * smoothstep(200.0, 320.0, d)
	return clampf(alpha, 0.0, 1.0)

func quad(a : Vector2, b : Vector2, c : Vector2, d : Vector2, from : Color, to : Color) -> void:
	var k : int = vertices.size()
	vertices.append(a)
	vertices.append(b)
	vertices.append(c)
	vertices.append(d)
	colors.append(from)
	colors.append(from)
	colors.append(to)
	colors.append(to)
	for corner in [0, 1, 2, 0, 2, 3]:
		indices.append(k + corner)

# A band along a lane between two distances, from left to right of its centre
func band(i : int, d1 : float, d2 : float, left : float, right : float, from : Color, to : Color) -> void:
	var pieces : int = maxi(ceili((d2 - d1) / step), 1)
	var a : Vector2
	var b : Vector2
	for k in pieces + 1:
		var part : float = float(k) / pieces
		var p : Vector3 = point(i, lerpf(d1, d2, part))
		var a2 : Vector2 = project(p + Vector3(left, 0, 0))
		var b2 : Vector2 = project(p + Vector3(right, 0, 0))
		if k > 0:
			quad(a, b, b2, a2, from.lerp(to, part - 1.0 / pieces), from.lerp(to, part))
		a = a2
		b = b2

# A flat rectangle on a lane, turned by the confusion and dizzy mods
func plate(i : int, d : float, rect : Rect2, color : Color) -> void:
	if color.a <= 0.0:
		return
	var p : Vector3 = point(i, d)
	var corners : Array = [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	var angle : float = turn[i] + dizzy * maxf(d, 0.0) * 0.01
	for k in 4:
		var corner : Vector2 = corners[k].rotated(angle)
		corners[k] = project(p + Vector3(corner.x, corner.y, 0.0))
	quad(corners[0], corners[1], corners[2], corners[3], color, color)

func _draw() -> void:
	vertices.clear()
	colors.clear()
	indices.clear()
	# Not before the mods are read once
	if size[0] == 0.0 or not visible:
		return
	var skin : Dictionary = field.skin
	for i in 8:
		var half : float = field.laneWidth[i] / 2.0
		var lanes : float = laneAlpha[i]
		if lanes > 0.0:
			var color : Color = skin["lane_black"] if i < 7 and i % 2 == 1 else skin["lane"]
			if field.disabled[i]:
				color = Color(0.12, 0.12, 0.14)
			color.a *= lanes
			path.clear()
			var pieces : int = ceili(LANE_LENGTH / step)
			for k in pieces + 1:
				path.append(point(i, LANE_LENGTH * k / pieces))
			strip(i, -half, half, color)
			var line : Color = Color(skin["separator"], skin["separator"].a * lanes)
			strip(i, -half - 0.5, -half + 0.5, line)
			strip(i, half - 0.5, half + 0.5, line)
		if field.pressed[i] and not field.disabled[i]:
			band(i, 0.0, Playfield.LANE_LIGHT_HEIGHT, -half, half, Color(skin["beam"], 0.65 * dark[i]), Color(skin["beam"], 0.0))
	drawMeasures()
	var first : int = vertices.size()
	for i in 8:
		drawReceptor(i)
	for i in 8:
		for note in field.get_node("container%d" % (i + 1)).get_children():
			if not note.is_queued_for_deletion():
				drawNote(i, note)
	drawTrail(first)
	if not indices.is_empty():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), indices, vertices, colors)
	drawBursts()

# Copies of the judge line and the notes on both sides, fainter and fainter, at this distance (px)
func drawTrail(first : int) -> void:
	var offset : float = mod("trail")
	if absf(offset) < 0.5:
		return
	var last : int = vertices.size()
	for copy in range(1, TRAIL_COPIES + 1):
		var shift := Vector2(offset * copy, 0.0)
		var alpha : float = 0.55 * (1.0 - float(copy) / (TRAIL_COPIES + 1))
		for side in [shift, -shift]:
			for k in range(first, last, 4):
				quad(vertices[k] + side, vertices[k + 1] + side, vertices[k + 2] + side, vertices[k + 3] + side,
					Color(colors[k], colors[k].a * alpha), Color(colors[k + 2], colors[k + 2].a * alpha))

# A strip all along a lane, from the points of this lane kept in path
func strip(i : int, left : float, right : float, color : Color) -> void:
	for k in path.size() - 1:
		quad(project(path[k] + Vector3(left, 0, 0)), project(path[k] + Vector3(right, 0, 0)),
			project(path[k + 1] + Vector3(right, 0, 0)), project(path[k + 1] + Vector3(left, 0, 0)), color, color)

func drawMeasures() -> void:
	for line in field.get_node("sublinecontainer").get_children():
		var d : float = distance(line.get_meta("time") - seconds)
		if line.is_queued_for_deletion() or d < 0.0 or d > LANE_LENGTH:
			continue
		for i in 8:
			var half : float = field.laneWidth[i] / 2.0
			plate(i, d, Rect2(-half, -0.5, half * 2.0, 1.0), Color(Playfield.MEASURE_COLOR, Playfield.MEASURE_COLOR.a * stealth[i] * laneAlpha[i]))

# The judge line of a lane with its key, on the other side of the notes
func drawReceptor(i : int) -> void:
	if dark[i] <= 0.0:
		return
	var half : float = field.laneWidth[i] / 2.0 * size[i]
	var color : Color = KEY_SCRATCH if i == 7 else (KEY_WHITE if i % 2 == 0 else KEY_BLACK)
	if field.pressed[i] or field.hitFlash[i] > 0.5:
		color = KEY_LIT
	var height : float = KEY_HEIGHT + noteHeight - NOTE_HEIGHT
	var top : float = 3.0 if direction[i] >= 0.0 else -3.0 - height * size[i]
	plate(i, 0.0, Rect2(-half + 1.0, top, half * 2.0 - 2.0, height * size[i]), Color(color, dark[i]))
	plate(i, 0.0, Rect2(-half, -3.0, half * 2.0, 6.0), Color(Playfield.JUDGE_LINE_COLOR, dark[i]))

func drawNote(i : int, note : Note) -> void:
	if stealth[i] <= 0.0:
		return
	var d : float = distance(note.hitTime - seconds, 0.0 if note.isLongnote else note.hitTime)
	if d >= LANE_LENGTH + FADE_IN:
		return
	var half : float = (field.laneWidth[i] / 2.0 - Playfield.NOTE_MARGIN) * size[i]
	var tall : float = noteHeight * size[i]
	var color : Color = note.get_node("bar").color.lerp(Color.WHITE, white)
	if note.isLongnote:
		# The body stops at the judge line, the head stays there while it is held
		var end : float = distance(note.hitTime + note.longnoteTime - seconds)
		var from : float = maxf(d, 0.0)
		var to : float = minf(end, LANE_LENGTH + FADE_IN)
		if to > from:
			var body : Color = note.effect.color
			# In pieces for the mods that change the opacity along the lane
			var pieces : int = ceili((to - from) / BEND_STEP)
			for k in pieces:
				var d1 : float = lerpf(from, to, float(k) / pieces)
				var d2 : float = lerpf(from, to, float(k + 1) / pieces)
				band(i, d1, d2, -half, half, Color(body, body.a * noteAlpha(i, d1)), Color(body, body.a * noteAlpha(i, d2)))
		if end >= 0.0 and end < LANE_LENGTH + FADE_IN:
			plate(i, end, Rect2(-half, -tall / 2.0, half * 2.0, tall), Color(color, noteAlpha(i, end)))
		if note.longnoteScore != "":
			d = maxf(d, 0.0) if end >= 0.0 else -FADE_OUT
	if d > -FADE_OUT:
		plate(i, d, Rect2(-half, -tall / 2.0, half * 2.0, tall), Color(color, noteAlpha(i, d)))

# Burst of light where a note was hit, like Playfield.drawBursts()
func drawBursts() -> void:
	for i in 8:
		var f : float = field.hitFlash[i]
		if f <= 0.0 or dark[i] <= 0.0:
			continue
		var p : Vector3 = point(i, 0.0)
		var center : Vector2 = project(p)
		var radius : float = field.laneWidth[i] * (0.35 + 0.5 * (1.0 - f)) * mod("zoom")
		draw_circle(center, radius * 1.5, Color(field.skin["burst"], 0.15 * f))
		draw_circle(center, radius, Color(field.skin["burst"], 0.35 * f))
		draw_circle(center, radius * 0.45, Color(1, 1, 1, 0.75 * f))
