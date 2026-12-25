extends "res://scripts/match_hud.gd"
const Laws=preload("res://scripts/match_laws.gd")
var notice:Label
var restart_hint:Label
var interval_panel:PanelContainer
var interval_title:Label
var interval_score:Label
var interval_stats:Label
var next_button:Button

func _ready() -> void:
	super._ready()
	home_button.text="LEAVE"
	reset_button.hide()
	notice=UI.text(overlay,"LOCAL Wi-Fi",14,UI.CYAN,true)
	notice.anchor_left=1
	notice.anchor_right=1
	notice.offset_left=-285
	notice.offset_right=-16
	notice.offset_top=83
	notice.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	notice.mouse_filter=Control.MOUSE_FILTER_IGNORE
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
	interval_panel=PanelContainer.new()
	interval_panel.add_theme_stylebox_override("panel",UI.box(Color("102436f9"),Color("559d92"),18))
	overlay.add_child(interval_panel)
	interval_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	interval_panel.offset_left=-260
	interval_panel.offset_right=260
	interval_panel.offset_top=-157
	interval_panel.offset_bottom=157
	var body:=VBoxContainer.new()
	body.add_theme_constant_override("separation",12)
	interval_panel.add_child(body)
	interval_title=UI.title(body,"HALF TIME",38,UI.CYAN)
	interval_title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	interval_score=UI.title(body,"",44,UI.INK)
	interval_score.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	interval_stats=UI.text(body,"",18,UI.MUTED)
	interval_stats.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	next_button=UI.button(body,"SECOND HALF",func(): match_host.next_period())
	UI.button(body,"LEAVE MATCH",back_requested.emit)
	interval_panel.hide()

func _process(delta: float) -> void:
	super._process(delta)
	if not is_instance_valid(match_host):
		return
	var ready:bool=LanSession.state==LanSession.PLAYING and (match_host.authority_host or match_host.last_snapshot_seq>=0)
	var host:bool=match_host.authority_host
	var viewer:int=match_host.viewer_team()
	var state:String=match_host.state
	var is_restart:=state==Laws.RESTART
	var is_interval:=state in [Laws.HALF_TIME,Laws.FULL_TIME]
	var own_restart:bool=is_restart and match_host.restart_team==viewer
	var seconds:int=match_host.clock_seconds()
	clock_label.text="%02d:%02d"%[int(seconds/60.0),seconds%60]
	var h:String=match_host.team_abbreviation(Game.HOME)
	var a:String=match_host.team_abbreviation(Game.AWAY)
	score_label.text="%s  %d : %d  %s"%[h,match_host.score_home,match_host.score_away,a]
	notice.text="LOCAL Wi-Fi  ·  YOU: "+(h if host else a)
	if not ready:
		notice.text="Waiting for both devices…"
	elif not host and Time.get_ticks_msec()-LanSession.last_snapshot_ms>1000:
		notice.text="Connection delayed…"
	controls.set_actions(Laws.allowed_actions(match_host.restart_kind) if own_restart else [])
	controls.disabled=not ready or match_host.match_paused or is_interval or (is_restart and not own_restart)
	pause_button.disabled=not host or not ready or is_interval
	pause_button.text=("RESUME" if match_host.match_paused else "PAUSE") if host else "HOST"
	status.text="LOADING" if not ready else ("PAUSED BY HOST" if match_host.match_paused else ("1ST HALF" if match_host.half==1 else "2ND HALF"))
	restart_hint.visible=ready and is_restart and not match_host.match_paused
	if restart_hint.visible:
		if not own_restart:
			restart_hint.text="Opponent • "+match_host.restart_kind
		elif match_host.restart_wait<0.45:
			restart_hint.text="Preparing "+match_host.restart_kind.to_lower()+"…"
		else:
			restart_hint.text=match_host.restart_kind+" • "+(" / ".join(Laws.allowed_actions(match_host.restart_kind)))
	interval_panel.visible=ready and is_interval
	if interval_panel.visible:
		var local_score:int=match_host.score_home if host else match_host.score_away
		var other_score:int=match_host.score_away if host else match_host.score_home
		interval_title.text="HALF TIME" if state==Laws.HALF_TIME else ("FULL TIME • "+("DRAW" if local_score==other_score else ("WIN" if local_score>other_score else "LOSS")))
		interval_score.text="%s  %d : %d  %s"%[h,match_host.score_home,match_host.score_away,a]
		interval_stats.text="Shots %d / %d    Fouls %d / %d\nOffside %d / %d    Stops %d / %d"%[match_host.shots[0],match_host.shots[1],match_host.fouls[0],match_host.fouls[1],match_host.offsides[0],match_host.offsides[1],match_host.keeper_catches[0]+match_host.keeper_parries[0],match_host.keeper_catches[1]+match_host.keeper_parries[1]]
		next_button.text=("SECOND HALF" if state==Laws.HALF_TIME else "REMATCH") if host else "WAITING FOR HOST"
		next_button.disabled=not host
