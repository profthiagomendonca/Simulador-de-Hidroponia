extends Control

# --- Referências UI (buscadas dinamicamente) ---
@onready var score_label       = find_child("ScoreLabel", true)
@onready var medal_label       = find_child("MedalLabel", true)
@onready var medal_icon        = find_child("MedalIcon", true)

# Cards de categoria
@onready var ph_card           = find_child("PHCard", true)
@onready var ec_card           = find_child("ECCard", true)
@onready var temp_card         = find_child("TempCard", true)
@onready var water_card        = find_child("WaterCard", true)
@onready var structure_card    = find_child("StructureCard", true)
@onready var registries_card   = find_child("RegistriesCard", true)

# Diagnóstico e Maestria
@onready var diagnosis_label   = find_child("DiagnosisLabel", true)
@onready var earned_label      = find_child("EarnedMaestria", true)
@onready var level_bar         = find_child("LevelProgress", true)
@onready var progression_label = find_child("ProgressionLabel", true)
@onready var registries_label  = find_child("RegistriesLabel", true)
@onready var registries_sub    = find_child("RegistriesSubLabel", true)

# Cache dos stats para reutilizar no relatório (evita calcular XP duas vezes)
var _cached_stats: Dictionary = {}

func _ready():
	_cached_stats = GameManager.calculate_detailed_productivity()
	_display_results(_cached_stats)

func _display_results(stats: Dictionary):
	# --- Pontuação Geral ---
	var overall = stats.get("overall", 0.0)
	if score_label:
		score_label.text = "%.1f%%" % overall
		# Animar a cor da nota conforme pontuação
		if overall >= 90:
			score_label.modulate = Color(0.3, 1.0, 0.5)
		elif overall >= 70:
			score_label.modulate = Color(1.0, 0.9, 0.2)
		else:
			score_label.modulate = Color(1.0, 0.35, 0.35)

	# --- Lógica de Medalhas e Veredito ---
	if medal_label and medal_icon:
		var medal_tex: Texture2D
		var medal_color: Color
		var medal_text: String
		
		if overall >= 90:
			medal_text = "🥇 OURO — Produção Excelente!"
			medal_color = Color(1.0, 0.85, 0.1)
			medal_tex = load("res://assets/medals/gold.png")
		elif overall >= 75:
			medal_text = "🥈 PRATA — Boa Produção"
			medal_color = Color(0.75, 0.85, 1.0)
			medal_tex = load("res://assets/medals/silver.png")
		elif overall >= 55:
			medal_text = "🥉 BRONZE — Produção Satisfatória"
			medal_color = Color(0.9, 0.6, 0.3)
			medal_tex = load("res://assets/medals/bronze.png")
		else:
			medal_text = "⚠️ LATÃO — Precisa Melhorar"
			medal_color = Color(0.7, 0.4, 0.3)
			medal_tex = load("res://assets/medals/brass.png")
			
		medal_label.text = medal_text
		medal_label.modulate = medal_color
		
		if medal_tex:
			medal_icon.texture = medal_tex
			
		# Efeito de surgimento (Juice)
		medal_icon.scale = Vector2.ZERO
		medal_icon.pivot_offset = Vector2(medal_icon.size.x / 2, 80) # Centralizar no custom_min_height
		var mtween = create_tween()
		mtween.tween_property(medal_icon, "scale", Vector2(1.1, 1.1), 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		mtween.tween_property(medal_icon, "scale", Vector2(1.0, 1.0), 0.2)

	# --- Cards de Categoria (com animação) ---
	_animate_card(ph_card,        stats.get("ph", 0.0),        "pH")
	_animate_card(ec_card,        stats.get("ec", 0.0),        "CE")
	_animate_card(temp_card,      stats.get("temp", 0.0),      "Temperatura")
	_animate_card(water_card,     stats.get("water", 0.0),     "Hídrico")
	_animate_card(structure_card, stats.get("structure", 0.0), "Estrutura")

	# --- Card de Registros ---
	if registries_label:
		registries_label.text = "%d" % GameManager.total_registries
	if registries_sub:
		var acc = GameManager.accurate_registries
		var tot = GameManager.total_registries
		if tot > 0:
			registries_sub.text = "(%d confirmadas de %d)" % [acc, tot]
		else:
			registries_sub.text = "Nenhuma medição registrada"

	# --- Diagnóstico Pedagógico ---
	_build_diagnosis(stats)

	# --- Maestria ---
	if earned_label:
		earned_label.text = "+ %.0f Pontos de Maestria" % stats.get("earned_xp", 0.0)

	if level_bar:
		level_bar.max_value = GameManager.xp_to_next_level
		# Animar a barra de nível
		var tween = create_tween()
		tween.tween_property(level_bar, "value", GameManager.mastery_points, 1.2)\
			.set_ease(Tween.EASE_OUT)

	if progression_label:
		progression_label.text = "Nível %d  →  Nível %d" % [GameManager.level, GameManager.level + 1]

func _animate_card(card: Node, value: float, _label_name: String):
	if card == null: return
	# Busca Bar e ValueLabel dentro do card (PanelContainer -> VBox ->...)
	var bar       = card.find_child("Bar",        true)
	var val_label = card.find_child("ValueLabel", true)
	if bar:
		bar.value = 0.0
		var tween = create_tween()
		tween.tween_property(bar, "value", value, 1.0).set_ease(Tween.EASE_OUT)
		if value >= 85:
			bar.modulate = Color(0.3, 1.0, 0.5)
		elif value >= 60:
			bar.modulate = Color(1.0, 0.85, 0.2)
		else:
			bar.modulate = Color(1.0, 0.35, 0.35)
	if val_label:
		val_label.text = "%.1f / 100" % value
		if value >= 85:
			val_label.modulate = Color(0.3, 1.0, 0.5)
		elif value >= 60:
			val_label.modulate = Color(1.0, 0.85, 0.2)
		else:
			val_label.modulate = Color(1.0, 0.35, 0.35)

func _build_diagnosis(stats: Dictionary):
	if not diagnosis_label: return

	var overall = stats.get("overall", 0.0)
	var text = "[center]"
	
	# Nome do Aluno
	if GameManager.player_name != "":
		text += "[b]RELATÓRIO DE: %s[/b]\n" % GameManager.player_name.to_upper()
	
	text += "\n"

	# Veredicto geral
	if overall >= 90:
		text += "[color=lime][b]🏆 EXCELENTE![/b] Você dominou todas as variáveis da Trindade Técnica.\nSua cultura terá produtividade máxima e qualidade superior.[/color]\n\n"
	elif overall >= 75:
		text += "[color=yellow][b]✔ BOM TRABALHO![/b] Houve pequenos desvios, mas a produção será lucrativa.\nCom mais atenção aos parâmetros, você pode alcançar a excelência.[/color]\n\n"
	elif overall >= 55:
		text += "[color=orange][b]⚠ RESULTADO REGULAR.[/b] As plantas sofreram estresse moderado durante o ciclo.\nRevise as práticas de monitoramento para a próxima simulação.[/color]\n\n"
	else:
		text += "[color=red][b]✗ ATENÇÃO TÉCNICA NECESSÁRIA.[/b] As plantas sofreram estresse severo.\nReleia o material sobre Trindade Técnica antes de tentar novamente.[/color]\n\n"

	# Alertas específicos
	var alertas = []
	if stats.get("ph", 100.0) < 70:
		alertas.append("- [b]pH instável:[/b] Oscilação excessiva do pH impede a absorção de nutrientes pelas raízes.")
	if stats.get("ec", 100.0) < 70:
		alertas.append("- [b]CE desequilibrada:[/b] A concentração de nutrientes ficou fora da faixa ideal por muito tempo.")
	if stats.get("temp", 100.0) < 70:
		alertas.append("- [b]Temperatura crítica:[/b] A temperatura oscilou demais, afetando o metabolismo radicular.")
	if stats.get("water", 100.0) < 70:
		alertas.append("- [b]Nível hídrico baixo:[/b] O reservatório ficou seco por muitos dias, estressando o sistema.")
	if stats.get("structure", 100.0) < 80:
		alertas.append("- [b]Erro de projeto:[/b] A inclinação do canal NFT estava fora da faixa ideal (2% a 4%).")
	if GameManager.total_registries == 0:
		alertas.append("- [b]Sem registros:[/b] Você não realizou nenhuma medição durante o ciclo!")

	if alertas.size() > 0:
		text += "[b]PONTOS DE MELHORIA:[/b]\n"
		text += "\n".join(alertas) + "\n"

	text += "[/center]"
	diagnosis_label.text = text

func _on_restart_pressed():
	GameManager.reset_simulation()
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")

func _on_print_pressed():
	var report = _generate_report_text()
	var crop_name = GameManager.current_crop.name if GameManager.current_crop else "Cultura"
	var filename = "user://relatorio_%s_dia%02d.txt" % [crop_name, GameManager.current_day]
	
	var file = FileAccess.open(filename, FileAccess.WRITE)
	if file:
		file.store_string(report)
		file.close()
		_show_saved_popup(filename)
	else:
		_show_saved_popup("ERRO: Não foi possível salvar o arquivo.")

func _show_saved_popup(path: String):
	# Popup simples de confirmação
	var dialog = AcceptDialog.new()
	dialog.title = "Relatório Salvo"
	var real_path = ProjectSettings.globalize_path(path)
	dialog.dialog_text = "✅ Relatório salvo com sucesso!\n\n%s\n\nVocê pode abrir este arquivo em qualquer editor de texto para imprimir." % real_path
	dialog.size = Vector2(500, 200)
	add_child(dialog)
	dialog.popup_centered()

func _generate_report_text() -> String:
	var stats = _cached_stats  # Reutiliza os stats já calculados
	var crop_name = GameManager.current_crop.name if GameManager.current_crop else "—"
	var date = Time.get_datetime_string_from_system()
	
	var lines = []
	lines.append("=" .repeat(60))
	lines.append("    🏆   RELATÓRIO DE SIMULAÇÃO — HIDROPONIA NFT   🏆")
	lines.append("=" .repeat(60))
	lines.append("Data/Hora (Sist): %s" % date)
	lines.append("👤 Aluno:           %s" % (GameManager.player_name if GameManager.player_name != "" else "Nao identificado"))
	lines.append("🗓️ Data da Medicao: %s" % (GameManager.last_registered_date if GameManager.last_registered_date != "" else "Nao informada"))
	lines.append("🌿 Cultura:        %s" % crop_name)
	lines.append("⏳ Dias simulados: %d de %d" % [GameManager.current_day, GameManager.MAX_DAYS])
	lines.append("🏅 Nível do aluno: %d" % GameManager.level)
	lines.append("")
	lines.append("-" .repeat(60))
	lines.append("⭐ PONTUAÇÃO GERAL: %.1f%%" % stats.get("overall", 0.0))
	lines.append("-" .repeat(60))
	lines.append("")
	lines.append("DESEMPENHO POR CATEGORIA:")
	lines.append("  ⚗️ pH (Estabilidade):     %.1f / 100" % stats.get("ph",        0.0))
	lines.append("  🔌 CE (Nutrientes):       %.1f / 100" % stats.get("ec",        0.0))
	lines.append("  🌡️ Temperatura:           %.1f / 100" % stats.get("temp",      0.0))
	lines.append("  💧 Hídrico (Reservatório):%.1f / 100" % stats.get("water",     0.0))
	lines.append("  🏗️ Estrutura (Inclinação):%.1f / 100" % stats.get("structure", 0.0))
	lines.append("")
	lines.append("📋 REGISTROS DE MEDIÇÃO:")
	lines.append("  Total realizados: %d" % GameManager.total_registries)
	lines.append("  ✅ Confirmados:   %d" % GameManager.accurate_registries)
	lines.append("")
	lines.append("-" .repeat(60))
	lines.append("⚙️ PARÂMETROS DO SISTEMA (Configuração):")
	lines.append("  Linhas:            %d" % GameManager.rows)
	lines.append("  Plantas por linha: %d" % GameManager.plants_per_row)
	lines.append("  Espaçamento:       %.0f cm" % GameManager.distance)
	lines.append("  Inclinação canal:  %.1f%%" % GameManager.tilt)
	lines.append("")
	lines.append("-" .repeat(60))
	lines.append("📢 DIAGNÓSTICO:")
	var overall = stats.get("overall", 0.0)
	if overall >= 90:
		lines.append("  🏆 EXCELENTE — Domínio completo da Trindade Técnica.")
	elif overall >= 75:
		lines.append("  ✅ BOM — Produção lucrativa com pequenos desvios.")
	elif overall >= 55:
		lines.append("  ⚠️ REGULAR — Houve estresse moderado nas plantas.")
	else:
		lines.append("  ❌ ABAIXO DO ESPERADO — Revise os conceitos de monitoramento.")
	
	if stats.get("ph",    100.0) < 70: lines.append("  [!] ⚗️ pH instável — Oscilação excessiva.")
	if stats.get("ec",    100.0) < 70: lines.append("  [!] 🔌 CE fora da faixa — Nutrição comprometida.")
	if stats.get("temp",  100.0) < 70: lines.append("  [!] 🌡️ Temperatura crítica — Metabolismo afetado.")
	if stats.get("water", 100.0) < 70: lines.append("  [!] 💧 Reservatório baixo — Estresse hídrico.")
	if GameManager.tilt < 2.0 or GameManager.tilt > 4.0:
		lines.append("  [!] 🏗️ Inclinação fora do ideal (2-4%).")
	lines.append("")
	lines.append("=" .repeat(60))
	lines.append("✨ Maestria acumulada nesta sessão: +%.0f PM" % stats.get("earned_xp", 0.0))
	lines.append("🏅 Nível atual: %d" % GameManager.level)
	lines.append("=" .repeat(60))
	
	return "\n".join(lines) + "\n"
