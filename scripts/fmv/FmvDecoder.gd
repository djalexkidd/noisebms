extends RefCounted
class_name FmvDecoder

# Decodes a video with the ffmpeg program: Godot only reads Ogg Theora, the videos of the BMS are MPEG, WMV or MP4.
# ffmpeg writes raw frames (YUV4MPEG) in a pipe, a thread reads them a bit ahead of the song. The sound is ignored.

# The video is drawn small, a bigger one is reduced (px)
const MAX_WIDTH : int = 960
const MAX_FPS : int = 60
# Frames decoded ahead
const QUEUE_SIZE : int = 16
# A pipe never gives more at once
const READ_SIZE : int = 65536
const HEADER_MAX : int = 256
# Each frame starts with "FRAME\n"
const FRAME_HEADER : int = 6
const NEWLINE : int = 10

# Size and frame rate of the decoded video, known with the first frame
var size : Vector2i = Vector2i.ZERO
var fps : float = 0.0

var process : Dictionary = {}
var thread : Thread
var mutex : Mutex = Mutex.new()
var slots : Semaphore = Semaphore.new()
# Next frames in order (planar YUV 4:2:0), and the number of the first one
var frames : Array[PackedByteArray] = []
var firstFrame : int = 0
var ended : bool = false
var quitting : bool = false

# ffmpeg program, looked for once: beside the game, then in the PATH. "" when there is none
static var program : String = ""
static var searched : bool = false

static func find_program() -> String:
	if searched:
		return program
	searched = true
	# No other program can be run on the web and Android
	if not OS.has_feature("pc"):
		return ""
	var file : String = "ffmpeg.exe" if OS.has_feature("windows") else "ffmpeg"
	var beside : String = OS.get_executable_path().get_base_dir().path_join(file)
	for candidate in [beside, "ffmpeg"]:
		if candidate == beside and not FileAccess.file_exists(beside):
			continue
		if OS.execute(candidate, ["-version"]) == 0:
			program = candidate
			break
	return program

func open(path : String) -> bool:
	var filters : String = "scale=iw*sar:ih,setsar=1,scale=trunc(min(iw\\,%d)/2)*2:-2:out_color_matrix=bt601:out_range=tv,format=yuv420p" % MAX_WIDTH
	# Only local files: a playlist renamed as a video must not reach the network
	process = OS.execute_with_pipe(find_program(), ["-nostdin", "-loglevel", "quiet", "-threads", "2", "-protocol_whitelist", "file",
		"-i", ProjectSettings.globalize_path(path), "-an", "-sn", "-vf", filters, "-fps_mode", "cfr", "-fpsmax", str(MAX_FPS),
		"-f", "yuv4mpegpipe", "-protocol_whitelist", "file,pipe", "pipe:1"])
	if process.is_empty():
		ended = true
		return false
	for k in QUEUE_SIZE:
		slots.post()
	thread = Thread.new()
	thread.start(readFrames)
	return true

# Thread: read the header, then the frames while there is room for them
func readFrames() -> void:
	var pipe : FileAccess = process["stdio"]
	var header : PackedByteArray = []
	while header.size() < HEADER_MAX and (header.is_empty() or header[-1] != NEWLINE):
		var byte : PackedByteArray = pipe.get_buffer(1)
		if byte.is_empty():
			break
		header.append_array(byte)
	# YUV4MPEG2 W512 H512 F30:1 ...
	var width : int = 0
	var height : int = 0
	var rate : float = 0.0
	for field in header.get_string_from_ascii().strip_edges().split(" "):
		match field.left(1):
			"W":
				width = field.substr(1).to_int()
			"H":
				height = field.substr(1).to_int()
			"F":
				var parts : PackedStringArray = field.substr(1).split(":")
				rate = parts[0].to_float() / maxf(parts[1].to_float(), 1.0) if parts.size() == 2 else 0.0
	if width > 0 and height > 0 and rate > 0.0:
		mutex.lock()
		size = Vector2i(width, height)
		fps = rate
		mutex.unlock()
		var frameSize : int = FRAME_HEADER + width * height * 3 / 2
		while true:
			slots.wait()
			if quitting:
				break
			var frame : PackedByteArray = []
			while frame.size() < frameSize:
				var data : PackedByteArray = pipe.get_buffer(mini(READ_SIZE, frameSize - frame.size()))
				if data.is_empty():
					break
				frame.append_array(data)
			if frame.size() < frameSize:
				break
			mutex.lock()
			frames.append(frame)
			mutex.unlock()
	mutex.lock()
	ended = true
	mutex.unlock()

# Newest decoded frame at a time of the video (seconds), the older ones are dropped. Empty when there is nothing new
func takeFrame(time : float) -> PackedByteArray:
	var frame : PackedByteArray = []
	mutex.lock()
	while not frames.is_empty() and firstFrame <= time * fps:
		frame = frames.pop_front()
		firstFrame += 1
		slots.post()
	mutex.unlock()
	return frame

# The last frame was taken and its time is over
func isOver(time : float) -> bool:
	mutex.lock()
	var over : bool = ended and frames.is_empty() and (fps <= 0.0 or time * fps >= firstFrame)
	mutex.unlock()
	return over

# Stop ffmpeg, which ends the read of the thread
func close() -> void:
	if thread == null:
		return
	quitting = true
	OS.kill(process["pid"])
	slots.post()
	thread.wait_to_finish()
	thread = null
	process.clear()
	frames.clear()
