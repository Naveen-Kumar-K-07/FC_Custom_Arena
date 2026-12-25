extends Control
signal back_requested
const UI=preload("res://scripts/arena_ui.gd")
const Protocol=preload("res://scripts/lan_protocol.gd")
const Match=preload("res://scenes/lan_match.tscn")
var screen:Control
var host_button:Button
var join_button:Button
var start_button:Button
var cancel_button:Button
var ip_field:LineEdit
var host_info:Label
var local_team:Label
var opponent_team:Label
var status_label:Label
var match_screen:Node3D

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme=UI.theme()
	screen=Control.new()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(screen)
	var bg:=ColorRect.new()
	bg.color=UI.BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.add_child(bg)
	var margin:=MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+edge,30)
	screen.add_child(margin)
	var body:=VBoxContainer.new()
	body.add_theme_constant_override("separation",16)
	margin.add_child(body)
	var top:=HBoxContainer.new()
	body.add_child(top)
	UI.button(top,"‹ HOME",leave_lobby,120)
	UI.title(top,"LOCAL MULTIPLAYER",38,UI.CYAN)
	UI.spacer(top)
	UI.text(top,"UDP %d"%Protocol.PORT,18,UI.GOLD,true)
	UI.text(body,"Connect two devices to the same Wi-Fi or hotspot. No internet service or account is used.",20,UI.MUTED)
	var columns:=HBoxContainer.new()
	columns.size_flags_vertical=Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation",20)
	body.add_child(columns)
	var host_panel:=PanelContainer.new()
	host_panel.add_theme_stylebox_override("panel",UI.box(UI.PANEL,UI.BORDER,16))
	host_panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	columns.add_child(host_panel)
	var host_box:=VBoxContainer.new()
	host_box.add_theme_constant_override("separation",16)
	host_panel.add_child(host_box)
	UI.title(host_box,"HOST A MATCH",32,UI.INK)
	UI.text(host_box,"Share your device's local IPv4 address with your friend.",18,UI.MUTED)
	host_info=UI.text(host_box,"",24,UI.CYAN,true)
	host_info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	host_info.size_flags_vertical=Control.SIZE_EXPAND_FILL
	host_button=UI.button(host_box,"HOST MATCH",func(): LanSession.host())
	start_button=UI.button(host_box,"START MATCH",func(): LanSession.start_match())
	var join_panel:=PanelContainer.new()
	join_panel.add_theme_stylebox_override("panel",UI.box(UI.PANEL,UI.BORDER,16))
	join_panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	columns.add_child(join_panel)
	var join_box:=VBoxContainer.new()
	join_box.add_theme_constant_override("separation",16)
	join_panel.add_child(join_box)
	UI.title(join_box,"JOIN A MATCH",32,UI.INK)
	UI.text(join_box,"Enter the host's local IPv4 address.",18,UI.MUTED)
	ip_field=LineEdit.new()
	ip_field.placeholder_text="192.168.1.20"
	ip_field.max_length=15
	ip_field.custom_minimum_size.y=58
	join_box.add_child(ip_field)
	join_button=UI.button(join_box,"JOIN MATCH",func(): LanSession.join(ip_field.text))
	var spacer:=Control.new()
	spacer.size_flags_vertical=Control.SIZE_EXPAND_FILL
	join_box.add_child(spacer)
	local_team=UI.text(join_box,"",20,UI.CYAN,true)
	opponent_team=UI.text(join_box,"",20,UI.INK,true)
	status_label=UI.text(body,"",21,UI.GOLD,true)
	status_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	cancel_button=UI.button(body,"DISCONNECT / CANCEL",func(): LanSession.close("Disconnected."))
	LanSession.changed.connect(refresh)
	LanSession.match_started.connect(open_match)
	LanSession.match_ended.connect(return_to_lobby)
	refresh()

func refresh() -> void:
	var state:String=LanSession.state
	var ips:=LanSession.addresses()
	host_info.text="\n".join(ips) if not ips.is_empty() else "No private IPv4 found.\nConnect to Wi-Fi or enable hotspot."
	host_button.disabled=state!=LanSession.IDLE
	join_button.disabled=state!=LanSession.IDLE
	ip_field.editable=state==LanSession.IDLE
	start_button.disabled=not LanSession.is_host or state!=LanSession.LOBBY
	cancel_button.disabled=state==LanSession.IDLE
	local_team.text="Your club: "+ClubStore.get_profile().name
	opponent_team.text="Opponent: "+str(LanSession.opponent.club.name) if not LanSession.opponent.is_empty() else "Opponent: not connected"
	status_label.text=LanSession.status

func open_match(_fixture: Dictionary) -> void:
	if is_instance_valid(match_screen):
		return
	screen.hide()
	match_screen=Match.instantiate()
	match_screen.back_requested.connect(func(): LanSession.close("You left the match."))
	add_child(match_screen)

func return_to_lobby(_reason: String) -> void:
	if is_instance_valid(match_screen):
		remove_child(match_screen)
		match_screen.queue_free()
	match_screen=null
	screen.show()
	refresh()

func leave_lobby() -> void:
	if LanSession.state!=LanSession.IDLE:
		LanSession.close("Disconnected.")
	back_requested.emit()
