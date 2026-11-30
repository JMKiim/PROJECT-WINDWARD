extends RefCounted
## Output pixels belong to the native window, not to the 3D render scale.
const SIZES := [Vector2i(800,450),Vector2i(960,540),Vector2i(1280,720),Vector2i(1366,768),Vector2i(1600,900),Vector2i(1920,1080),Vector2i(2560,1440),Vector2i(3840,2160)]

static func available() -> bool:
	return OS.has_feature("pc") and DisplayServer.get_name()!="headless" and not Engine.is_embedded_in_editor()

static func fullscreen(window: Window) -> bool:
	return window.mode in [Window.MODE_FULLSCREEN,Window.MODE_EXCLUSIVE_FULLSCREEN]

static func current(window: Window) -> Dictionary:
	if fullscreen(window): return {"mode":"fullscreen"}
	return {"mode":"window","size":window.size}

static func snapshot(window: Window) -> Dictionary:
	return {"mode":window.mode,"size":window.size,"position":window.position,"screen":window.current_screen}

static func valid_shape(profile: Dictionary) -> bool:
	if profile.get("mode")=="fullscreen": return true
	if profile.get("mode")!="window" or typeof(profile.get("size"))!=TYPE_VECTOR2I: return false
	var size: Vector2i=profile.size
	return size.x>0 and size.y>0

static func fits(window: Window,size: Vector2i) -> bool:
	var area := DisplayServer.screen_get_usable_rect(window.current_screen)
	# Fullscreen has no frame to measure. Reserve room for a decorated window.
	var frame := Vector2i(24,64)
	if window.mode==Window.MODE_WINDOWED:
		frame=(window.get_size_with_decorations()-window.size).max(Vector2i.ZERO)
	var capacity := area.size-frame
	return size.x>=640 and size.y>=360 and size.x<=capacity.x and size.y<=capacity.y

static func choices(window: Window) -> Array[Vector2i]:
	var result: Array[Vector2i]=[]
	for size in SIZES:
		if fits(window,size): result.append(size)
	if window.mode==Window.MODE_WINDOWED and fits(window,window.size) and not result.has(window.size):
		result.append(window.size)
	return result

static func request(window: Window,profile: Dictionary) -> bool:
	if not available() or not valid_shape(profile): return false
	if profile.mode=="fullscreen":
		window.mode=Window.MODE_FULLSCREEN
		return true
	if not fits(window,profile.size): return false
	var work := DisplayServer.screen_get_usable_rect(window.current_screen)
	window.mode=Window.MODE_WINDOWED
	window.size=profile.size
	var frame_offset := window.position-window.get_position_with_decorations()
	window.position=work.position+(work.size-window.get_size_with_decorations())/2+frame_offset
	return true

static func matches(window: Window,profile: Dictionary) -> bool:
	if profile.get("mode")=="fullscreen":
		return fullscreen(window) and window.size==DisplayServer.screen_get_size(window.current_screen)
	return window.mode==Window.MODE_WINDOWED and window.size==profile.get("size")

static func restore(window: Window,before: Dictionary) -> void:
	var screen := clampi(before.screen,0,DisplayServer.get_screen_count()-1)
	# Let the OS restore its normal rectangle when leaving maximized/fullscreen.
	if before.mode==Window.MODE_WINDOWED:
		window.mode=Window.MODE_WINDOWED
		if window.current_screen!=screen: window.current_screen=screen
		window.size=before.size
		var work := DisplayServer.screen_get_usable_rect(screen)
		if work.has_point(before.position) or work.intersects(Rect2i(before.position,Vector2i(before.size.x,32))):
			window.position=before.position
		else:
			# The original title bar may belong to a disconnected screen.
			window.position=work.position+Vector2i(16,48)
	else:
		if window.current_screen!=screen: window.current_screen=screen
		window.mode=before.mode
