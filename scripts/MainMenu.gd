extends Control

@onready var play_button      = find_child("PlayButton", true)
@onready var continue_button  = find_child("ContinueButton", true)
@onready var new_culture_btn  = find_child("NewCultureButton", true)
@onready var name_edit        = find_child("NameEdit", true)
@onready var continue_info    = find_child("ContinueInfo", true)

func _ready():
	if name_edit and GameManager.player_name != "":
		name_edit.text = GameManager.player_name

	_update_ui_state()

func _update_ui_state():
	var has_save = GameManager.has_active_simulation()

	# Botão padrão "JOGAR" → só aparece se NÃO há simulação salva
	if play_button:
		play_button.visible = not has_save

	# Botões de continuação → só aparecem se HÁ simulação salva
	if continue_button:
		continue_button.visible = has_save
	if new_culture_btn:
		new_culture_btn.visible = has_save

	# Info da simulação salva
	if continue_info:
		if has_save:
			var config = ConfigFile.new()
			config.load(GameManager.SAVE_PATH)
			var crop = config.get_value("Simulation", "crop_name", "?")
			var day  = config.get_value("Simulation", "current_day", 0)
			var max_d = 45
			continue_info.text = "Simulação em andamento: %s — Dia %d / %d" % [crop, day, max_d]
			continue_info.visible = true
		else:
			continue_info.visible = false

	_update_play_button_state()

func _update_play_button_state():
	# O botão ativo (jogar OU continuar) exige nome preenchido
	var has_name = name_edit and name_edit.text.strip_edges() != ""
	if play_button:     play_button.disabled     = not has_name
	if continue_button: continue_button.disabled  = not has_name
	if new_culture_btn: new_culture_btn.disabled  = not has_name

func _on_name_edit_text_changed(_new_text):
	_update_play_button_state()

# --- Botão padrão: nova simulação sem histórico ---
func _on_play_button_pressed():
	_save_name_and_play()
	get_tree().change_scene_to_file("res://scenes/CultureSelection.tscn")

# --- Continuar simulação salva ---
func _on_continue_button_pressed():
	_save_name_and_play()
	# A restauração acontece na CultureSelection via flag no GameManager
	GameManager.restoring_simulation = true
	get_tree().change_scene_to_file("res://scenes/CultureSelection.tscn")

# --- Nova cultura: confirmar antes de apagar o progresso anterior ---
func _on_new_culture_button_pressed():
	_save_name_and_play()
	var dialog = ConfirmationDialog.new()
	dialog.title = "Nova Cultura"
	dialog.dialog_text = "Iniciar uma nova cultura apagara o progresso atual.\nTem certeza?"
	dialog.ok_button_text = "SIM, NOVA CULTURA"
	dialog.cancel_button_text = "CANCELAR"
	add_child(dialog)
	dialog.confirmed.connect(_start_new_culture)
	dialog.popup_centered()

func _start_new_culture():
	GameManager.reset_simulation()
	GameManager.restoring_simulation = false
	get_tree().change_scene_to_file("res://scenes/CultureSelection.tscn")

func _save_name_and_play():
	if name_edit:
		GameManager.player_name = name_edit.text.strip_edges()
		GameManager.save_game()

func _on_settings_button_pressed():
	pass

func _on_quit_button_pressed():
	get_tree().quit()

func _on_reset_button_pressed():
	var dialog = ConfirmationDialog.new()
	dialog.title = "ZERAR TUDO?"
	dialog.dialog_text = "Isso apagara seu nivel, maestria e progresso permanentemente.\nTem certeza?"
	dialog.ok_button_text = "SIM, ZERAR"
	dialog.cancel_button_text = "CANCELAR"
	add_child(dialog)
	dialog.confirmed.connect(_do_reset)
	dialog.popup_centered()

func _do_reset():
	GameManager.reset_all_progress()
	GameManager.reset_simulation()
	if name_edit:
		name_edit.text = ""
	_update_ui_state()
	var msg = AcceptDialog.new()
	msg.title = "Sucesso"
	msg.dialog_text = "Progresso resetado com sucesso!"
	add_child(msg)
	msg.popup_centered()
