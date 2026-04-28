extends Control

# UI References (Busca dinâmica para evitar erros de nó nulo)
@onready var progress_bar = find_child("ProgressBar", true)
@onready var water_label = find_child("WaterLabel", true)
@onready var health_label = find_child("HealthLabel", true)
@onready var day_label = find_child("DayLabel", true)

@onready var ph_input = find_child("PHInput", true)
@onready var ec_input = find_child("ECInput", true)
@onready var temp_input = find_child("TempInput", true)
@onready var date_input = find_child("DateInput", true)

@onready var ph_prev_val = find_child("PHPrevValue", true)
@onready var ph_prev_led = find_child("PHPrevLED", true)
@onready var ph_curr_val = find_child("PHCurrValue", true)
@onready var ph_curr_led = find_child("PHCurrLED", true)

@onready var ec_prev_val = find_child("ECPrevValue", true)
@onready var ec_prev_led = find_child("ECPrevLED", true)
@onready var ec_curr_val = find_child("ECCurrValue", true)
@onready var ec_curr_led = find_child("ECCurrLED", true)

@onready var temp_prev_val = find_child("TempPrevValue", true)
@onready var temp_prev_led = find_child("TempPrevLED", true)
@onready var temp_curr_val = find_child("TempCurrValue", true)
@onready var temp_curr_led = find_child("TempCurrLED", true)

@onready var suggestions_label = find_child("SuggestionsLabel", true)
@onready var finish_button = find_child("Finish", true)
@onready var pause_button = find_child("PauseButton", true)
@onready var annotations_box = find_child("Annotations", true)
@onready var collect_button = find_child("CollectButton", true)
@onready var next_day_button = find_child("NextDayButton", true)
@onready var refill_button = find_child("RefillButton", true)
@onready var crop_preview_container = find_child("CropPreviewContainer", true)

# Texturas genéricas (fallback para quando a cultura não tiver imagem específica)
var FALLBACK_MUDA   = preload("res://Imagens/Muda.png")
var FALLBACK_MEDIA  = preload("res://Imagens/media.png")
var FALLBACK_PRONTA = preload("res://Imagens/Pronta.png")
var FALLBACK_MURCHA = preload("res://Imagens/Murcha.png")
var FALLBACK_MORTA  = preload("res://Imagens/Morta.png")

var measurement_visible: bool = false
var captured_ph: float = 0.0
var captured_ec: float = 0.0
var captured_temp: float = 0.0
var captured_water: float = 0.0

func _ready():
	_update_day_ui()
	_update_history_ui()
	_update_water_ui()
	_update_health_ui()
	_render_preview_field()
	_update_crop_visuals()
	
	# Botão de colheita sempre disponível — texto muda conforme o dia
	if finish_button:
		finish_button.disabled = false
		finish_button.text = "ENCERRAR E VER RESULTADOS"
	
	# Botão de avanço temporal (Garantir conexão única)
	if next_day_button:
		if next_day_button.pressed.is_connected(_on_next_day_pressed):
			next_day_button.pressed.disconnect(_on_next_day_pressed)
		next_day_button.pressed.connect(_on_next_day_pressed)
		
	if refill_button:
		refill_button.pressed.connect(_on_refill_pressed)
	
	# Garantir que os campos estejam sempre editáveis e acessíveis
	for input in [ph_input, ec_input, temp_input]:
		if input:
			input.editable = true
			input.focus_mode = Control.FOCUS_ALL
			if input.has_method("get_line_edit"):
				input.get_line_edit().editable = true
	
	AudioManager.play_sfx("start")

func _process(_delta):
	if progress_bar:
		progress_bar.value = GameManager.growth_progress
	
	var current_max = GameManager.current_crop.growth_time_days if GameManager.current_crop else 45
	var ciclo_completo = GameManager.current_day >= current_max
	
	if finish_button:
		if ciclo_completo:
			finish_button.text = "COLHER (DIA %d COMPLETO!)" % current_max
			finish_button.disabled = false
		else:
			finish_button.text = "ENCERRAR SIMULACAO (Dia %d/%d)" % [GameManager.current_day, current_max]
			finish_button.disabled = false
	
	if pause_button:
		# Pausar disponivel apenas enquanto o ciclo NAO terminou
		pause_button.disabled = ciclo_completo
		if ciclo_completo:
			pause_button.modulate = Color(0.4, 0.4, 0.4, 1.0) # Cinza quando inativo
		else:
			pause_button.modulate = Color(1, 1, 1, 1.0)
	
	if next_day_button:
		next_day_button.disabled = ciclo_completo

func _update_day_ui():
	if day_label:
		var current_max = GameManager.current_crop.growth_time_days if GameManager.current_crop else 30
		day_label.text = "DIA %02d / %d" % [GameManager.current_day, current_max]

func _update_history_ui():
	_set_record_ui(ph_prev_val, ph_prev_led, GameManager.last_ph_record)
	_set_record_ui(ph_curr_val, ph_curr_led, GameManager.current_ph_record)
	_set_record_ui(ec_prev_val, ec_prev_led, GameManager.last_ec_record)
	_set_record_ui(ec_curr_val, ec_curr_led, GameManager.current_ec_record)
	_set_record_ui(temp_prev_val, temp_prev_led, GameManager.last_temp_record)
	_set_record_ui(temp_curr_val, temp_curr_led, GameManager.current_temp_record)

func _set_record_ui(val_label, led_rect, record):
	if val_label == null or led_rect == null: return
	
	var new_text = "--"
	if record["value"] >= 0:
		new_text = "%.1f" % record["value"]
	
	if val_label.text != new_text:
		val_label.text = new_text
		led_rect.color = record["status"]
		
		# Juice: Pequena animação de escala
		val_label.pivot_offset = val_label.size / 2.0
		var tween = create_tween()
		tween.tween_property(val_label, "scale", Vector2(1.2, 1.2), 0.1)
		tween.tween_property(val_label, "scale", Vector2(1.0, 1.0), 0.1)


func _on_collect_sample_pressed():
	if not measurement_visible:
		# Fase 1: Usuário preencheu os campos — exibir prévia para confirmação
		var ph_val = ph_input.value
		var ec_val = ec_input.value
		var temp_val = temp_input.value
		
		measurement_visible = true
		collect_button.text = "Confirmar Registro"
		
		# Guardar os valores que o usuário digitou
		captured_ph = ph_val
		captured_ec = ec_val
		captured_temp = temp_val
		captured_water = GameManager.water_level
		
		var status_tank = "OK" if captured_water > 80.0 else "BAIXO"
		suggestions_label.text = (
			"[center][b]VALORES PREENCHIDOS:[/b]\n" +
			"pH: %.1f | CE: %.0f µS/cm | Temperatura: %.1f°C | Tanque: %.0f%% (%s)\n\n" +
			"[i]Confirma os valores acima?[/i][/center]"
		) % [captured_ph, captured_ec, captured_temp, captured_water, status_tank]
		
		AudioManager.play_sfx("collect")
		var tween = create_tween()
		tween.tween_property(suggestions_label, "modulate", Color.CYAN, 0.1)
		tween.tween_property(suggestions_label, "modulate", Color.WHITE, 0.2)
		return

	var crop = GameManager.current_crop
	if not crop:
		_on_next_day_pressed() # Tentar avançar se falhar
		return
	
	# Salvar dados capturados
	GameManager.last_registered_date = date_input.text if date_input else ""
	
	# O Atual vira Anterior
	GameManager.last_ph_record = GameManager.current_ph_record.duplicate()
	GameManager.last_ec_record = GameManager.current_ec_record.duplicate()
	GameManager.last_temp_record = GameManager.current_temp_record.duplicate()
	
	# Os valores digitados pelo usuário viram o novo Atual
	GameManager.current_ph_record = {
		"value": captured_ph,
		"status": _get_ph_status_color(captured_ph, crop.name)
	}
	GameManager.current_ec_record = {
		"value": captured_ec,
		"status": _get_ec_status_color(captured_ec, crop.name)
	}
	GameManager.current_temp_record = {
		"value": captured_temp,
		"status": _get_temp_status_color(captured_temp, crop)
	}
	
	# --- APLICAÇÃO TÉCNICA (Ação Corretiva do Aluno) ---
	# O que o aluno registrou passa a ser o valor real no tanque da simulação
	GameManager.current_ph = captured_ph
	GameManager.current_ec = captured_ec
	GameManager.current_temp = captured_temp
	
	# --- CONTABILIZAÇÃO PARA O RELATÓRIO ---
	GameManager.total_registries += 1
	var is_ph_ok = _get_ph_status_color(captured_ph, crop.name) == Color.GREEN
	var is_ec_ok = _get_ec_status_color(captured_ec, crop.name) == Color.GREEN
	var is_temp_ok = _get_temp_status_color(captured_temp, crop) == Color.GREEN
	
	if is_ph_ok and is_ec_ok and is_temp_ok:
		GameManager.accurate_registries += 1
	
	_update_history_ui()
	_update_feedback_pedagogico()
	
	measurement_visible = false
	collect_button.text = "Registrar Medição"

func _get_ph_status_color(val, crop_name):
	# Grupo Frutos/Cebolinha
	if crop_name in ["Tomate", "Morango", "Cebolinha"]:
		if val >= 7.0 and val <= 8.0: return Color.GREEN
		elif val >= 6.0 and val < 7.0: return Color.YELLOW
		else: return Color.RED
	# Grupo Verduras
	else:
		if val >= 6.0 and val <= 7.0: return Color.GREEN
		elif (val >= 5.5 and val < 6.0) or (val > 7.0 and val <= 8.0): return Color.YELLOW
		else: return Color.RED

func _get_ec_status_color(val, crop_name):
	# Grupo Frutos/Cebolinha
	if crop_name in ["Tomate", "Morango", "Cebolinha"]:
		if val >= 1500.0 and val <= 1800.0: return Color.GREEN
		elif (val >= 1300.0 and val < 1500.0) or (val > 1800.0 and val <= 1900.0): return Color.YELLOW
		else: return Color.RED
	# Grupo Verduras
	else:
		if val >= 1300.0 and val <= 1600.0: return Color.GREEN
		elif (val >= 1000.0 and val < 1300.0) or (val > 1600.0 and val <= 1700.0): return Color.YELLOW
		else: return Color.RED

func _get_temp_status_color(val, crop):
	if not crop: return Color.GREEN
	var min_t = crop.ideal_temp_min
	var max_t = crop.ideal_temp_max
	if val >= min_t and val <= max_t: return Color.GREEN
	elif (val >= min_t - 3.0 and val < min_t) or (val > max_t and val <= max_t + 3.0): return Color.YELLOW
	else: return Color.RED

func _update_feedback_pedagogico():
	var local_crop = GameManager.current_crop
	var local_ph = captured_ph
	var local_ec = captured_ec
	var local_temp = captured_temp
	var local_tank = "OK" if captured_water > 80.0 else "BAIXO"
	
	var final_text = (
		"[center][b]REGISTRO CONFIRMADO:[/b]\n" +
		"pH: %.1f | CE: %.0f uS/cm | Temp: %.1f C | Tanque: %.0f%% (%s)\n\n" +
		"[b]DIAGNOSTICO E ACOES:[/b]\n"
	) % [local_ph, local_ec, local_temp, captured_water, local_tank]
	
	# Feedback de pH
	if _get_ph_status_color(local_ph, local_crop.name) == Color.GREEN:
		final_text += "OK - pH: Estavel e ideal.\n"
	elif _get_ph_status_color(local_ph, local_crop.name) == Color.YELLOW:
		final_text += "- [color=yellow]pH em Alerta (%.1f).[/color] Monitore a correcao.\n" % local_ph
	else:
		final_text += "- [color=red]pH Critico (%.1f).[/color] Aplique correcao URGENTE.\n" % local_ph

	# Feedback de CE
	if _get_ec_status_color(local_ec, local_crop.name) == Color.GREEN:
		final_text += "OK - Nutrientes (CE): Adequados.\n"
	elif _get_ec_status_color(local_ec, local_crop.name) == Color.YELLOW:
		final_text += "- [color=yellow]CE em Alerta (%.0f uS/cm).[/color] Ajuste a solucao.\n" % local_ec
	else:
		final_text += "- [color=red][b]CE Critico (%.0f uS/cm).[/b][/color] Corrija IMEDIATAMENTE!\n" % local_ec
		
	# Feedback de Temperatura
	if _get_temp_status_color(local_temp, local_crop) == Color.GREEN:
		final_text += "OK - Temperatura: Ideal.\n"
	elif _get_temp_status_color(local_temp, local_crop) == Color.YELLOW:
		final_text += "- [color=yellow]Temperatura em Alerta (%.1f C).[/color]\n" % local_temp
	else:
		final_text += "- [color=red]Temperatura Critica (%.1f C).[/color]\n" % local_temp
		
	final_text += "[/center]"
	suggestions_label.text = final_text


func _on_next_day_pressed():
	var current_max = GameManager.current_crop.growth_time_days if GameManager.current_crop else 30
	if GameManager.current_day < current_max:
		GameManager.advance_day()
		_update_day_ui()
		_update_history_ui()
		_update_water_ui()
		_update_health_ui()
		_update_crop_visuals()
		
		# Limpar estado para o novo dia
		measurement_visible = false
		collect_button.text = "Registrar Medição"
		suggestions_label.text = "[center]Novo dia iniciado. Preencha os valores de medição do Dia %02d.[/center]" % GameManager.current_day
		
		# Juice: Animação de transição de dia
		var tween = create_tween()
		tween.tween_property(day_label, "modulate", Color.YELLOW, 0.2)
		tween.tween_property(day_label, "modulate", Color.WHITE, 0.3)
		AudioManager.play_sfx("next_day")

func _on_pause_simulation_pressed():
	# Salvar o estado completo antes de voltar ao menu
	GameManager.save_game()
	
	# Feedback visual breve antes de sair
	if pause_button:
		pause_button.text = "Salvando..."
		pause_button.disabled = true
	
	# Aguardar 1 frame para garantir que o save foi concluido
	await get_tree().process_frame
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")

# Ações de Ajuste (Manual)
func _on_add_nutrients_pressed():
	GameManager.current_ec += 200.0
	AudioManager.play_sfx("input")

func _on_add_water_pressed():
	GameManager.current_ec = max(0.0, GameManager.current_ec - 200.0)
	GameManager.water_level = min(100.0, GameManager.water_level + 20.0)
	_update_water_ui()
	AudioManager.play_sfx("input")

func _on_add_ph_up_pressed():
	GameManager.current_ph += 0.2
	AudioManager.play_sfx("input")

func _on_add_ph_down_pressed():
	GameManager.current_ph = max(0.0, GameManager.current_ph - 0.2)
	AudioManager.play_sfx("input")

func _on_finish_simulation_pressed():
	print("=== COLHER PRESSIONADO ===")
	var path = "res://scenes/Results.tscn"
	
	# Verificar se o arquivo existe antes de tentar carregar
	if not ResourceLoader.exists(path):
		push_error("ERRO: Results.tscn não encontrado em: " + path)
		return
	
	print("Results.tscn encontrado, carregando...")
	var err = get_tree().change_scene_to_file(path)
	if err != OK:
		push_error("ERRO ao mudar para Results.tscn: código %d" % err)
	else:
		print("Cena alterada com sucesso!")

func _update_water_ui():
	if not water_label: return
	
	var level = GameManager.water_level
	water_label.text = "Nível do Tanque: %.0f%%" % level
	
	if level > 85.0:
		water_label.modulate = Color.WHITE
	else:
		water_label.modulate = Color.ORANGE_RED

func _update_health_ui():
	if not health_label: return
	
	var health = GameManager.current_health
	health_label.text = "Saúde: %.0f%%" % health
	
	if health > 70.0:
		health_label.modulate = Color.GREEN
	elif health > 35.0:
		health_label.modulate = Color.YELLOW
	elif health > 15.0:
		health_label.modulate = Color.ORANGE
	else:
		health_label.modulate = Color.RED

func _on_refill_pressed():
	GameManager.refill_tank()
	_update_water_ui()
	AudioManager.play_sfx("success") # Som de água sendo completada
	
	if measurement_visible:
		# Atualizar mensagem se estiver aberta
		captured_water = 100.0
		suggestions_label.text = "[center][b]AMOSTRA ATUALIZADA:[/b]\nRegistrar pH: %.1f | Registrar CE: %.0f µS/cm | Temperatura: %.1f°C | Tanque: 100%% (OK)\n[i]Tanque completado com sucesso.[/i][/center]" % [captured_ph, captured_ec, captured_temp]

# --- Visualização da Horta Dinâmica ---

func _render_preview_field():
	if not crop_preview_container: return
	
	# Limpar a horta anterior
	for child in crop_preview_container.get_children():
		child.queue_free()
		
	# Configurar o Grid conforme o Setup do aluno
	crop_preview_container.columns = GameManager.plants_per_row
	
	var total_plants = GameManager.rows * GameManager.plants_per_row
	var progress = GameManager.growth_progress
	
	var health = GameManager.current_health
	var crop = GameManager.current_crop
	if not crop: return
	
	var active_tex: Texture2D
	
	if health <= 15.0:
		active_tex = crop.texture_dead if crop.texture_dead else FALLBACK_MORTA
	elif health <= 35.0:
		active_tex = crop.texture_wilted if crop.texture_wilted else FALLBACK_MURCHA
	else:
		if progress > 75.0:
			active_tex = crop.texture_mature if crop.texture_mature else FALLBACK_PRONTA
		elif progress > 35.0: # Dia 15-16
			active_tex = crop.texture_growing if crop.texture_growing else FALLBACK_MEDIA
		else:
			active_tex = crop.texture_seedling if crop.texture_seedling else FALLBACK_MUDA
	
	# Criar as plantas no Grid
	for i in range(total_plants):
		var plant
		var p_size = 48 # Tamanho fixo e seguro para o grid
		
		if active_tex:
			plant = TextureRect.new()
			plant.texture = active_tex
			plant.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			plant.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			
			# Modulate removido para restaurar a arte original
			plant.modulate = Color(1.0, 1.0, 1.0)
		else:
			plant = ColorRect.new()
			plant.color = Color(0.2, 0.8, 0.2)
			
		plant.custom_minimum_size = Vector2(p_size, p_size)
		crop_preview_container.add_child(plant)
	
	# Ajustar escala visual Juice (Mais dramática: começa em 50% e vai até 130%)
	var growth_factor = 0.5 + (progress / 100.0) * 0.8
	crop_preview_container.scale = Vector2(growth_factor, growth_factor)
	crop_preview_container.pivot_offset = crop_preview_container.size / 2.0

# Mantemos esta função para atualizações rápidas durante o avanço do dia
func _update_crop_visuals():
	_render_preview_field() # Re-renderizar é mais seguro para garantir escala e texturas
