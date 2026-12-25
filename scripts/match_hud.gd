extends CanvasLayer
signal action_requested(action: String)
signal back_requested
signal reset_requested
signal pause_requested
signal zoom_requested
signal quality_requested
const UI = preload("res://scripts/arena_ui.gd")
const Game = preload("res://scripts/gameplay_rules.gd")
const Touch = preload("res://scripts/match_touch.gd")
const Radar = preload("res://scripts/match_radar.gd")
var match_host: Node3D
var overlay: Control
var controls: Control
var radar: Control
var score_label: Label
var clock_label: Label
var player_label: Label
var stamina: ProgressBar
var status: Label
var pause_button: Button
var home_button: Button
var reset_button: Button
var view_button: Button
var quality_button: Button
var scoreboard: PanelContainer
var club_abbreviation := "FCA"
var fps_label: Label
var fps_refresh := 0.0

func _ready() -> void:
	layer=12
	club_abbreviation=ClubStore.get_profile().abbreviation
	overlay=Control.new()
	overlay.theme=UI.theme()
	overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	controls=Touch.new()
	overlay.add_child(controls)
	controls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	controls.action_pressed.connect(action_requested.emit)
	var header:=HBoxContainer.new()
	header.anchor_right=1
	header.offset_left=16
	header.offset_right=-16
	header.offset_top=14
	header.mouse_filter=Control.MOUSE_FILTER_IGNORE
	overlay.add_child(header)
	home_button=round_utility(header,"HOME",back_requested.emit)
	UI.spacer(header)
	scoreboard=PanelContainer.new()
	scoreboard.add_theme_stylebox_override("panel",UI.box(Color("142535ed"),Color("548580"),10))
	header.add_child(scoreboard)
	var score_row:=HBoxContainer.new()
	score_row.add_theme_constant_override("separation",16)
	scoreboard.add_child(score_row)
	clock_label=UI.text(score_row,"00:00",16,UI.GOLD,true)
	clock_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	score_label=UI.title(score_row,"",29,UI.INK)
	score_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	UI.spacer(header)
	view_button=round_utility(header,"VIEW",zoom_requested.emit)
	quality_button=round_utility(header,"ECO",quality_requested.emit)
	pause_button=round_utility(header,"PAUSE",pause_requested.emit)
	reset_button=round_utility(header,"RESET",reset_requested.emit)
	# Lower tactical radar and compact selected-player strip; distinct from reference UI.
	radar=Radar.new()
	radar.match_host=match_host
	overlay.add_child(radar)
	radar.anchor_left=0.5
	radar.anchor_right=0.5
	radar.anchor_top=1
	radar.anchor_bottom=1
	radar.offset_left=-112
	radar.offset_right=112
	radar.offset_top=-119
	radar.offset_bottom=-28
	var panel:=PanelContainer.new()
	panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel",UI.box(Color("142535db"),UI.BORDER,8))
	overlay.add_child(panel)
	panel.anchor_left=0
	panel.anchor_right=0
	panel.anchor_top=0
	panel.offset_left=16
	panel.offset_right=283
	panel.offset_top=82
	var detail:=VBoxContainer.new()
	detail.add_theme_constant_override("separation",4)
	panel.add_child(detail)
	player_label=UI.text(detail,"",16,UI.INK,true)
	player_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	stamina=ProgressBar.new()
	stamina.max_value=1
	stamina.show_percentage=false
	stamina.custom_minimum_size.y=8
	stamina.add_theme_stylebox_override("background",UI.box(Color("293c45")))
	stamina.add_theme_stylebox_override("fill",UI.box(UI.CYAN))
	detail.add_child(stamina)
	status=UI.text(overlay,"",16,UI.GOLD,true)
	status.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	status.anchor_left=0.5
	status.anchor_right=0.5
	status.offset_left=-365
	status.offset_right=365
	status.offset_top=83
	status.mouse_filter=Control.MOUSE_FILTER_IGNORE
	fps_label=UI.text(overlay,"",13,UI.INK,true)
	fps_label.position=Vector2(16,147)
	fps_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	fps_label.visible=DeviceSettings.show_fps

func round_utility(parent: Node, value: String, callback: Callable) -> Button:
	var button:=UI.button(parent,value,callback,64)
	button.custom_minimum_size=Vector2(64,64)
	button.add_theme_font_size_override("font_size",12)
	for state in ["normal","hover","pressed","focus","disabled"]:
		var style:=UI.box(Color("142b3adf") if state!="pressed" else Color("285857"),Color("6aa39f") if state!="disabled" else Color("435659"),32)
		style.content_margin_left=3
		style.content_margin_right=3
		button.add_theme_stylebox_override(state,style)
	return button

func _process(delta: float) -> void:
	fps_refresh+=delta
	if is_instance_valid(fps_label) and fps_refresh>=0.5:
		fps_refresh=0.0
		fps_label.visible=DeviceSettings.show_fps
		if fps_label.visible:
			fps_label.text="%d FPS · target %d" % [Engine.get_frames_per_second(),DeviceSettings.frame_target]
	if match_host==null or not is_instance_valid(match_host):
		return
	var attacking: bool=match_host.action_mode()
	controls.set_attack(attacking)
	controls.disabled=not match_host.controls_available() if match_host.has_method("controls_available") else match_host.match_paused
	score_label.text="%s  %d  :  %d  RIV"%[club_abbreviation,match_host.score_home,match_host.score_away]
	var seconds:=int(match_host.elapsed)
	clock_label.text="%02d:%02d"%[int(seconds/60.0),seconds%60]
	if is_instance_valid(match_host.controlled):
		var p: CharacterBody3D=match_host.controlled
		player_label.text=p.record.name+"  ·  "+p.role
		stamina.value=p.stamina
	pause_button.text="RESUME" if match_host.match_paused else "PAUSE"
	quality_button.text="ECO" if match_host.stadium.quality_mode=="Eco" else "STD"
	status.text="PAUSED" if match_host.match_paused else (match_host.message if match_host.message_timer>0 else ("ATTACK" if attacking else "DEFEND") + (" · %d training guests"%match_host.guest_count if match_host.guest_count>0 else ""))
