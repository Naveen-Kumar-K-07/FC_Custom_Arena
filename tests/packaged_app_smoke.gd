extends SceneTree
## Run against APK assets extracted into a clean directory with no source tree.
var failures:=0
func check(ok:bool, label:String) -> void:
	if ok:
		print("PASS: PACKAGED | ", label)
	else:
		failures+=1
		push_error("FAIL: PACKAGED | "+label)

func button(node:Node, text:String) -> Button:
	if node is Button and node.text==text:
		return node
	for child in node.get_children():
		var match_button:=button(child,text)
		if match_button!=null:
			return match_button
	return null

func _initialize() -> void:
	if OS.get_environment("FCA_PACK_TEST")!="1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(1)
		return
	run.call_deferred()

func frames(n:int) -> void:
	for i in range(n):
		await process_frame

func run() -> void:
	check(FileAccess.file_exists("res://data/players.json"),"APK contains editable catalogue source data")
	check(root.has_node("PlayerDB") and root.get_node("PlayerDB").players.size()==40,"Packaged autoload loads 40 fictional players")
	var scene:PackedScene=load("res://scenes/main_menu.tscn")
	if scene==null:
		check(false,"Compiled main menu loads")
		quit(1)
		return
	var menu:Control=scene.instantiate()
	root.add_child(menu)
	await frames(3)
	check(button(menu,"PLAYER COLLECTION")!=null and button(menu,"PLAY MATCH")!=null and button(menu,"LOCAL MULTIPLAYER")!=null,"Compiled main menu loads with offline and LAN navigation")
	button(menu,"PLAYER COLLECTION").pressed.emit()
	await frames(3)
	check(is_instance_valid(menu.collection_screen),"Packaged collection instantiates")
	menu.show_home()
	button(menu,"PLAY MATCH").pressed.emit()
	await frames(4)
	var match_node:Node3D=menu.match_screen
	check(is_instance_valid(match_node) and match_node.all_players.size()==22 and match_node.ball!=null,"Packaged 3D match constructs 22 players and physical football")
	check(match_node.hud.controls.action_rects.has("PASS"),"Packaged kickoff exposes the circular pass control")
	menu.show_home()
	button(menu,"LOCAL MULTIPLAYER").pressed.emit()
	await frames(3)
	check(is_instance_valid(menu.lan_lobby) and menu.lan_lobby.host_button!=null,"Packaged ENet lobby instantiates")
	menu.queue_free()
	await frames(2)
	print("Packaged app smoke test: ", "PASS" if failures==0 else "FAIL"," (",failures," failures)")
	quit(0 if failures==0 else 1)
