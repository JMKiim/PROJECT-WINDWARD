extends CanvasLayer
const OPTIONS := preload("res://src/ui/graphics_options.gd")
const OUTPUT := preload("res://src/ui/display_options.gd")
const CONFIRM_MS := 12000
const SETTLE_MS := 1500
const ROWS := [
	["화면","render_scale","3D 렌더 배율",["75%","85%","100%"],[75,85,100]],
	["화면","fps_limit","FPS 제한",["제한 없음","30","60","120"],[0,30,60,120]],
	["화면","vsync","수직동기화",["끄기","켜기"],[false,true]],
	["품질","msaa","안티앨리어싱(MSAA)",["끄기","2배","4배","8배"],[0,1,2,3]],
	["품질","shadows","그림자",["끄기","켜기"],[false,true]],
	["품질","shadow_distance","그림자 거리",["30m","60m","100m","160m"],[30,60,100,160]],
	["품질","water_detail","수면 메시 디테일",["낮음","중간","높음","매우 높음"],[128,192,256,384]],
	["품질","texture_filter","모델 텍스처 필터",["원본 설정","이방성 8배"],[0,1]],
	["품질","ambient_percent","환경광 밝기",["60%","100%","140%"],[60,100,140]]]
var scene: Node3D
var model := OPTIONS.new()
var applied := {}
var panel: PanelContainer
var status: Label
var preset: OptionButton
var controls := {}
var was_paused := false
var previous_mouse_mode := Input.MOUSE_MODE_VISIBLE
var opened := false
var settings_box: VBoxContainer
var confirm_box: VBoxContainer
var mode_choice: OptionButton
var size_choice: OptionButton
var output_hint: Label
var countdown: Label
var keep: Button
var undo: Button
var apply_button: Button
var pending_display := {}
var opened_display := {}
var before_display := {}
var deadline := 0
var settle_deadline := 0
var startup := false
func _ready() -> void:
	process_mode=Node.PROCESS_MODE_ALWAYS; layer=20
	model.storage_path=String(get_tree().get_meta("graphics_config_path","user://graphics.cfg"))
	model.load_config(); model.bind(scene); model.apply(get_viewport()); applied=model.values.duplicate()
	var entry := Button.new()
	entry.text="그래픽 설정 · F10"
	entry.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	entry.offset_left=20; entry.offset_top=-56; entry.offset_right=240; entry.offset_bottom=-16
	entry.pressed.connect(open_panel); add_child(entry)
	panel=PanelContainer.new(); panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left=-350; panel.offset_top=-325; panel.offset_right=350; panel.offset_bottom=325
	add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+side,20)
	panel.add_child(margin)
	var stack := VBoxContainer.new(); margin.add_child(stack)
	var box := VBoxContainer.new(); box.add_theme_constant_override("separation",12); stack.add_child(box); settings_box=box
	var title := Label.new(); title.text="그래픽 설정"; title.add_theme_font_size_override("font_size",26); box.add_child(title)
	var hint := Label.new(); hint.text="설정 중에는 항해가 멈춰요. 품질 옵션은 물리·조작 정확도를 바꾸지 않아요."
	hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; hint.add_theme_font_size_override("font_size",14); box.add_child(hint)
	preset=OptionButton.new()
	for label in ["낮음","중간","높음(기본)","매우 높음","사용자 설정"]: preset.add_item(label)
	preset.item_selected.connect(_preset_selected); box.add_child(preset)
	var tabs := TabContainer.new(); tabs.custom_minimum_size=Vector2(640,270); box.add_child(tabs)
	var pages := {}
	for name in ["화면","품질","향후 효과"]:
		var page := VBoxContainer.new(); page.name=name; page.add_theme_constant_override("separation",10); tabs.add_child(page); pages[name]=page
	mode_choice=_output_row(pages["화면"],"화면 모드"); mode_choice.add_item("창 모드"); mode_choice.add_item("전체 화면 (테두리 없음)")
	size_choice=_output_row(pages["화면"],"출력 해상도")
	mode_choice.item_selected.connect(_mode_selected); size_choice.item_selected.connect(_size_selected)
	for row in ROWS:
		var line := HBoxContainer.new(); pages[row[0]].add_child(line)
		var label := Label.new(); label.text=row[2]; label.custom_minimum_size.x=300; line.add_child(label)
		var choice := OptionButton.new(); choice.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		for label_text in row[3]: choice.add_item(label_text)
		choice.item_selected.connect(_value_selected.bind(row[1],row[4])); line.add_child(choice); controls[row[1]]=choice
	output_hint=Label.new(); output_hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; pages["화면"].add_child(output_hint)
	var unsupported := Label.new()
	unsupported.text="아래 항목은 아직 설정할 수 없어요.\n\n텍스처 해상도 단계 · 그림자 해상도/부드러움\n간접광/주변 차폐 · 수면 반사/포말 품질\n렌즈플레어 · 블룸 · 광선 · 피사계 심도 · 모션블러"
	pages["향후 효과"].add_child(unsupported)
	var device := Label.new(); device.text="렌더러: "+RenderingServer.get_current_rendering_method()+" · "+RenderingServer.get_video_adapter_name(); device.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; box.add_child(device)
	status=Label.new(); status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; box.add_child(status)
	var actions := HBoxContainer.new(); box.add_child(actions)
	for item in [["그래픽 기본값",_defaults],["적용·저장",apply_pending],["취소·닫기",close_panel]]:
		var button := Button.new(); button.text=item[0]; button.pressed.connect(item[1]); actions.add_child(button)
		if item[1]==apply_pending: apply_button=button
	confirm_box=VBoxContainer.new(); confirm_box.add_theme_constant_override("separation",16); stack.add_child(confirm_box)
	var question := Label.new(); question.text="이 화면 설정을 유지할까요?"; question.add_theme_font_size_override("font_size",26); confirm_box.add_child(question)
	countdown=Label.new(); confirm_box.add_child(countdown)
	var confirm_actions := HBoxContainer.new(); confirm_box.add_child(confirm_actions)
	undo=Button.new(); undo.text="되돌리기"; undo.pressed.connect(_cancel_preview); confirm_actions.add_child(undo)
	keep=Button.new(); keep.text="유지·저장"; keep.pressed.connect(_confirm_preview); confirm_actions.add_child(keep)
	confirm_box.hide(); _sync(); panel.hide(); set_process(false)
	if OUTPUT.available() and not model.saved_display.is_empty():
		_start_display(model.saved_display,true)

func _output_row(page: Control,title: String) -> OptionButton:
	var line := HBoxContainer.new(); page.add_child(line)
	var label := Label.new(); label.text=title; label.custom_minimum_size.x=300; line.add_child(label)
	var choice := OptionButton.new(); choice.size_flags_horizontal=Control.SIZE_EXPAND_FILL; line.add_child(choice)
	return choice

func _output_controls() -> void:
	var window := get_window()
	mode_choice.disabled=not OUTPUT.available()
	var full: bool=pending_display.get("mode")=="fullscreen"
	mode_choice.select(1 if full else 0)
	size_choice.clear()
	if mode_choice.disabled:
		size_choice.add_item("실행 창에서 관리"); size_choice.disabled=true
		output_hint.text="창 설정은 독립 게임 창에서 변경할 수 있어요. 편집기의 게임 임베딩을 끈 뒤 F5로 실행하세요."
	elif full:
		var native := DisplayServer.screen_get_size(window.current_screen)
		size_choice.add_item("%d × %d (모니터 기본)" % [native.x,native.y]); size_choice.disabled=true
		output_hint.text="전체 화면은 모니터 기본 해상도를 사용해요. 3D 렌더 배율은 따로 조절할 수 있어요."
	else:
		var sizes := OUTPUT.choices(window)
		var selected: Vector2i=pending_display.get("size",Vector2i.ZERO)
		if selected==window.size and not sizes.has(selected): sizes.append(selected)
		for size in sizes:
			size_choice.add_item("%d × %d" % [size.x,size.y]); size_choice.set_item_metadata(size_choice.item_count-1,size)
		size_choice.select(sizes.find(selected)); size_choice.disabled=sizes.is_empty()
		output_hint.text="출력 해상도는 게임 창의 실제 크기예요. 변경하면 12초 동안 미리 볼 수 있어요."
	apply_button.text="화면 미리보기" if OUTPUT.available() and pending_display!=opened_display else "적용·저장"

func _mode_selected(index: int) -> void:
	var window := get_window()
	if index==1: pending_display={"mode":"fullscreen"}
	elif not OUTPUT.fullscreen(window): pending_display=OUTPUT.current(window)
	else:
		var sizes := OUTPUT.choices(window)
		if sizes.is_empty():
			_output_controls(); status.text="이 모니터에 맞는 창 크기가 없어요."; return
		var selected: Vector2i=Vector2i(1280,720) if Vector2i(1280,720) in sizes else sizes.back()
		pending_display={"mode":"window","size":selected}
	_output_controls()

func _size_selected(index: int) -> void:
	pending_display={"mode":"window","size":size_choice.get_item_metadata(index)}
	_output_controls()

func _start_display(profile: Dictionary,on_start: bool) -> void:
	var window := get_window()
	var previous := OUTPUT.snapshot(window)
	if not OUTPUT.request(window,profile):
		_display_problem(on_start); return
	before_display=previous; pending_display=profile.duplicate(); startup=on_start
	var now := Time.get_ticks_msec()
	settle_deadline=now+SETTLE_MS; deadline=now+CONFIRM_MS; set_process(true)
	if not startup:
		settings_box.hide(); confirm_box.show(); keep.disabled=true
		countdown.text="새 화면을 적용하고 있어요."; undo.grab_focus()

func _display_problem(on_start: bool) -> void:
	if on_start:
		var window := get_window()
		model.load_message="저장한 화면을 이 모니터에서 사용할 수 없어 현재 창으로 시작했어요."
		if window.mode==Window.MODE_WINDOWED and not OUTPUT.fits(window,window.size):
			var sizes := OUTPUT.choices(window)
			if not sizes.is_empty():
				var safe: Vector2i=Vector2i(1280,720) if Vector2i(1280,720) in sizes else sizes.back()
				OUTPUT.request(window,{"mode":"window","size":safe})
	else: status.text="선택한 화면을 적용할 수 없어 이전 설정을 유지해요."
	if opened:
		_read_display()

func _read_display() -> void:
	opened_display=OUTPUT.current(get_window()); pending_display=opened_display.duplicate(); _output_controls()

func _process(_delta: float) -> void:
	if before_display.is_empty(): return
	var now := Time.get_ticks_msec()
	var matches := OUTPUT.matches(get_window(),pending_display)
	if not matches and now>=settle_deadline:
		var was_startup := startup
		_cancel_preview(); _display_problem(was_startup); return
	if startup:
		if matches: _end_preview()
		return
	if now>=deadline:
		_cancel_preview(); status.text="확인 시간이 지나 이전 화면으로 돌아왔어요."; return
	keep.disabled=not matches
	countdown.text="%d초 안에 유지·저장을 누르지 않으면 이전 화면으로 돌아가요." % ceili((deadline-now)/1000.0)

func _end_preview() -> void:
	before_display={}; startup=false; set_process(false)
	confirm_box.hide(); settings_box.show()
	if opened:
		_read_display(); apply_button.grab_focus()

func _cancel_preview() -> void:
	if before_display.is_empty(): return
	OUTPUT.restore(get_window(),before_display); _end_preview()
	model.values=applied.duplicate(); _sync(); status.text="이전 화면으로 돌아왔어요. 변경사항은 저장하지 않았어요."

func _confirm_preview() -> void:
	if before_display.is_empty() or startup: return
	if Time.get_ticks_msec()>=deadline or not OUTPUT.matches(get_window(),pending_display):
		_cancel_preview(); return
	var old_profile := model.saved_display
	model.saved_display=pending_display.duplicate()
	if not _save_graphics():
		model.saved_display=old_profile; _cancel_preview(); status.text="저장하지 못해 이전 화면과 품질로 돌아왔어요."; return
	model.load_message=""
	_end_preview()
func _sync() -> void:
	preset.select(["low","medium","high","very_high","custom"].find(model.preset_name()))
	for row in ROWS: controls[row[1]].select(row[4].find(model.values[row[1]]))
func _value_selected(index: int,key: String,choices: Array) -> void:
	model.values[key]=choices[index]; _sync(); status.text="미적용 변경사항이 있어요."
func _preset_selected(index: int) -> void:
	if index<4: model.select_preset(["low","medium","high","very_high"][index]); _sync(); status.text="프리셋은 적용·저장을 누르면 반영돼요. FPS·동기화·밝기는 유지해요."
func _defaults() -> void:
	model.values=OPTIONS.DEFAULTS.duplicate(); _sync(); status.text="기본값을 선택했어요. 적용·저장을 누르면 반영돼요."
func open_panel() -> void:
	if opened: return
	if startup: _process(0)
	if startup: _cancel_preview()
	opened=true; was_paused=get_tree().paused; previous_mouse_mode=Input.mouse_mode
	var control: Node3D=scene.get_node("Boat").seated_controls
	control.deck.session.wheel_pull.pause()
	if not control.deck.tack.busy(): control.deck.session.request_hike(control.deck.actor.hike)
	for action in ["steer_port","steer_starboard","sheet_in","sheet_out","land_hike_out","land_hike_in"]: Input.action_release(action)
	get_tree().paused=true; Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	model.values=applied.duplicate(); _read_display(); _sync(); status.text=model.load_message; panel.show()
func apply_pending() -> void:
	if not opened or not before_display.is_empty(): return
	if OUTPUT.available() and pending_display!=opened_display:
		_start_display(pending_display,false); return
	_save_graphics()
func _save_graphics() -> bool:
	model.apply(get_viewport())
	var error := model.save_config()
	if error!=OK:
		model.values=applied.duplicate(); model.apply(get_viewport()); _sync(); status.text="설정을 저장하지 못해 이전 설정으로 되돌렸어요."; return false
	applied=model.values.duplicate(); status.text="적용하고 저장했어요."; return true
func close_panel() -> void:
	if not opened: return
	if not before_display.is_empty(): _cancel_preview()
	model.values=applied.duplicate(); _sync(); panel.hide(); opened=false
	get_tree().paused=was_paused
	if get_window().has_focus(): Input.mouse_mode=previous_mouse_mode
func _exit_tree() -> void:
	if not before_display.is_empty(): OUTPUT.restore(get_window(),before_display)
	if opened: get_tree().paused=was_paused
func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode==KEY_F10:
			if opened: close_panel()
			else: open_panel()
			get_viewport().set_input_as_handled()
		elif opened and event.physical_keycode==KEY_ESCAPE:
			if not before_display.is_empty(): _cancel_preview()
			else: close_panel()
			get_viewport().set_input_as_handled()
