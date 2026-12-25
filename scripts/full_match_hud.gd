extends "res://scripts/match_hud.gd"
const Laws = preload("res://scripts/match_laws.gd")
var intermission: PanelContainer
var period_title: Label
var period_score: Label
var stats_label: Label
var continue_button: Button
var restart_hint: Label

func _ready() -> void:
	super._ready()
	restart_hint=UI.text(overlay,"",17,UI.INK,true)
	restart_hint.anchor_left=0.5
	restart_hint.anchor_right=0.5
	restart_hint.anchor_top=1
	restart_hint.anchor_bottom=1
	restart_hint.offset_left=-400
	restart_hint.offset_right=400
	restart_hint.offset_top=-158
	restart_hint.offset_bottom=-126
	restart_hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	restart_hint.mouse_filter=Control.MOUSE_FILTER_IGNORE
	intermission=PanelContainer.new()
	intermission.add_theme_stylebox_override("panel",UI.box(Color("102436f9"),Color("559d92"),18))
	overlay.add_child(intermission)
	intermission.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	intermission.offset_left=-250
	intermission.offset_right=250
	intermission.offset_top=-150
	intermission.offset_bottom=150
	var body:=VBoxContainer.new()
	body.add_theme_constant_override("separation",12)
	intermission.add_child(body)
	period_title=UI.title(body,"HALF TIME",38,UI.CYAN)
	period_title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	period_score=UI.title(body,"",54,UI.INK)
	period_score.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	stats_label=UI.text(body,"",19,UI.MUTED)
	stats_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	continue_button=UI.button(body,"SECOND HALF",func(): match_host.next_period())
	UI.button(body,"RETURN HOME",back_requested.emit)
	intermission.hide()

func _process(delta: float) -> void:
	super._process(delta)
	if not is_instance_valid(match_host):
		return
	var state: String=match_host.state
	var restart: bool=state==Laws.RESTART
	var interval: bool=state in [Laws.HALF_TIME,Laws.FULL_TIME]
	var seconds: int=match_host.clock_seconds()
	clock_label.text="%02d:%02d"%[int(seconds/60.0),seconds%60]
	controls.set_actions(Laws.allowed_actions(match_host.restart_kind) if restart and match_host.restart_team==Game.HOME else [])
	controls.disabled=match_host.match_paused or interval or (restart and match_host.restart_team!=Game.HOME)
	pause_button.disabled=interval
	view_button.disabled=interval
	quality_button.disabled=interval
	restart_hint.visible=restart and not match_host.match_paused
	if restart_hint.visible:
		if match_host.restart_team!=Game.HOME:
			restart_hint.text="Rival preparing restart…"
		elif match_host.restart_wait<0.45:
			restart_hint.text="Preparing "+match_host.restart_kind.to_lower()+"…"
		elif match_host.restart_kind in [Laws.PENALTY,Laws.FREE_KICK,Laws.INDIRECT]:
			var aim: float=match_host.kick_aim
			var aim_text: String="CENTRE" if absf(aim)<0.12 else ("%s %d%%"%["LEFT" if aim<0 else "RIGHT",int(absf(aim)*100)])
			restart_hint.text="Aim with MOVE  •  "+aim_text+"  •  "+("SHOOT" if match_host.restart_kind==Laws.PENALTY else "PASS / CHIP"+(" / SHOOT" if match_host.restart_kind==Laws.FREE_KICK else ""))
		else:
			restart_hint.text="Aim with MOVE  •  "+(" / ".join(Laws.allowed_actions(match_host.restart_kind)))
	intermission.visible=interval
	if interval:
		status.text="HALF TIME" if state==Laws.HALF_TIME else "FULL TIME"
		period_title.text="HALF TIME" if state==Laws.HALF_TIME else "FULL TIME  ·  "+match_host.result_text()
		period_score.text="%s  %d : %d  RIV"%[club_abbreviation,match_host.score_home,match_host.score_away]
		stats_label.text="Home / Rival\nShots: %d / %d     Fouls: %d / %d\nOffside: %d / %d     Stops: %d / %d"%[match_host.shots[0],match_host.shots[1],match_host.fouls[0],match_host.fouls[1],match_host.offsides[0],match_host.offsides[1],match_host.keeper_catches[0]+match_host.keeper_parries[0],match_host.keeper_catches[1]+match_host.keeper_parries[1]]
		continue_button.text="PLAY SECOND HALF" if state==Laws.HALF_TIME else "PLAY AGAIN"
	elif not match_host.match_paused and restart:
		status.text=match_host.message
	elif not match_host.match_paused and match_host.message_timer<=0:
		status.text="%s  •  %s"%["1ST HALF" if match_host.half==1 else "2ND HALF","ATTACK" if match_host.action_mode() else "DEFEND"]
