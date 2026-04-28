extends Node

# Simulation State
var current_crop: CropType
var current_ph: float = 7.0
var current_ec: float = 500.0
var current_temp: float = 25.0
var water_level: float = 100.0 # Porcentagem

# Persistent Player Stats
var player_name: String = ""
var current_health: float = 100.0 # Saúde da cultura
var mastery_points: float = 0.0
var level: int = 1
var xp_to_next_level: float = 1000.0

# Cycle State
var current_day: int = 1
# Removido MAX_DAYS fixo para usar o tempo da cultura

# System Setup
var rows: int = 2
var tilt: float = 3.0 # Ideal 2% to 4%
var plants_per_row: int = 10
var distance: float = 25.0 # cm

# Growth & Measurement State
var growth_progress: float = 0.0

# Flag para restaurar simulação salva
var restoring_simulation: bool = false

# Medições Históricas (armazenam dicionários com valor e cor)
var last_ph_record: Dictionary = {"value": -1.0, "status": Color.GRAY}
var current_ph_record: Dictionary = {"value": -1.0, "status": Color.GRAY}
var last_ec_record: Dictionary = {"value": -1.0, "status": Color.GRAY}
var current_ec_record: Dictionary = {"value": -1.0, "status": Color.GRAY}
var last_temp_record: Dictionary = {"value": -1.0, "status": Color.GRAY}
var current_temp_record: Dictionary = {"value": -1.0, "status": Color.GRAY}

# Acúmulo de Performance (para o relatório final)
var ph_health_accum: float = 0.0
var ec_health_accum: float = 0.0
var temp_health_accum: float = 0.0
var water_health_accum: float = 0.0
var ticks_count: int = 0 
var total_registries: int = 0
var accurate_registries: int = 0
var accurate_climate_registries: int = 0
var last_registered_date: String = "" # Armazena a data digitada pelo aluno

# Results
var overall_productivity: float = 0.0

func _ready():
	load_game()
	_ensure_default_crop()

func _ensure_default_crop():
	if current_crop == null:
		var alface_path = "res://resources/Alface.tres"
		if ResourceLoader.exists(alface_path):
			current_crop = load(alface_path)
			print("GameManager: Default crop (Alface) loaded.")
		else:
			push_warning("GameManager: Alface resource not found!")

func reset_simulation():
	_ensure_default_crop()
	current_ph = 6.5
	current_ec = 1400.0
	current_temp = 25.0
	current_day = 1
	water_level = 100.0
	growth_progress = 0.0
	current_health = 100.0
	ph_health_accum = 0.0
	ec_health_accum = 0.0
	temp_health_accum = 0.0
	water_health_accum = 0.0
	ticks_count = 0
	total_registries = 0
	accurate_registries = 0
	
	last_ph_record = {"value": -1.0, "status": Color.GRAY}
	current_ph_record = {"value": -1.0, "status": Color.GRAY}
	last_ec_record = {"value": -1.0, "status": Color.GRAY}
	current_ec_record = {"value": -1.0, "status": Color.GRAY}
	last_temp_record = {"value": -1.0, "status": Color.GRAY}
	current_temp_record = {"value": -1.0, "status": Color.GRAY}
	
	overall_productivity = 0.0
	last_registered_date = ""

func reset_all_progress():
	mastery_points = 0.0
	level = 1
	xp_to_next_level = 1000.0
	save_game()

func calculate_detailed_productivity() -> Dictionary:
	_ensure_default_crop()
	if not current_crop:
		return {
			"overall": 0.0,
			"ph": 0.0,
			"ec": 0.0,
			"temp": 0.0,
			"water": 0.0,
			"structure": 0.0,
			"accuracy": 0.0,
			"earned_xp": 0.0
		}
	
	# 1. PH Score (Média histórica)
	var ph_score = 100.0
	if ticks_count > 0:
		ph_score = (ph_health_accum / ticks_count)
		
	# 2. EC Score (Média histórica)
	var ec_score = 100.0
	if ticks_count > 0:
		ec_score = (ec_health_accum / ticks_count)
		
	# 3. Temp Score (Média histórica)
	var temp_score = 100.0
	if ticks_count > 0:
		temp_score = (temp_health_accum / ticks_count)
		
	# 6. Water Score (Manutenção do Tanque)
	var water_score = 100.0
	if ticks_count > 0:
		water_score = (water_health_accum / ticks_count)
		
	# 4. Structure Score (Tilt)
	var tilt_score = 100.0
	if tilt < 2.0 or tilt > 4.0:
		tilt_score = 60.0 # Penalidade por erro de projeto
		
	# 5. Accuracy Score (Precisão do registro)
	var accuracy_score = 100.0
	if total_registries > 0:
		accuracy_score = (float(accurate_registries) / total_registries) * 100.0
		
	var overall = (ph_score * 0.25) + (ec_score * 0.25) + (temp_score * 0.2) + (water_score * 0.15) + (tilt_score * 0.15)
	
	# Impacto da Saúde na Nota Final (Sugestão 1)
	# Se a saúde for baixa, a produtividade cai drasticamente
	overall = overall * (current_health / 100.0)
	
	overall_productivity = overall
	
	# Cálculo de Pontos de Maestria Ganhos
	# Bonus base: Score * 10
	# Bonus de precisão técnica: Score * Accuracy
	var earned_xp = (overall * 10.0) * (accuracy_score / 100.0)
	mastery_points += earned_xp
	
	_check_level_up()
	save_game()
	
	return {
		"overall": overall,
		"ph": ph_score,
		"ec": ec_score,
		"temp": temp_score,
		"water": water_score,
		"structure": tilt_score,
		"accuracy": accuracy_score,
		"earned_xp": earned_xp
	}

func _check_level_up():
	while mastery_points >= xp_to_next_level:
		mastery_points -= xp_to_next_level
		level += 1
		xp_to_next_level *= 1.2 # Dificuldade progressiva

# --- Turn-Based Simulation Logic ---

func advance_day():
	var max_days = current_crop.growth_time_days if current_crop else 30
	if current_day >= max_days: return
	
	# --- 1. CÁLCULO DE SAÚDE (Baseado no estado deixado pelo aluno HOJE) ---
	if current_crop:
		# --- Fórmulas de Saúde (Baseadas em Faixas Ideais) ---
		
		# 1. pH (Ideal 6.0 - 7.0)
		var ph_dist = 0.0
		if current_ph < current_crop.ideal_ph_min:
			ph_dist = current_crop.ideal_ph_min - current_ph
		elif current_ph > current_crop.ideal_ph_max:
			ph_dist = current_ph - current_crop.ideal_ph_max
		var ph_h = max(0.0, 100.0 - (ph_dist * 100.0))
		
		# 2. CE (Ideal 1300 - 1700)
		var ec_dist = 0.0
		if current_ec < current_crop.ideal_ec_min:
			ec_dist = current_crop.ideal_ec_min - current_ec
		elif current_ec > current_crop.ideal_ec_max:
			ec_dist = current_ec - current_crop.ideal_ec_max
		var ec_h = max(0.0, 100.0 - (ec_dist * 0.2))
		
		# 3. Temperatura
		var temp_dist = 0.0
		if current_temp < current_crop.ideal_temp_min:
			temp_dist = current_crop.ideal_temp_min - current_temp
		elif current_temp > current_crop.ideal_temp_max:
			temp_dist = current_temp - current_crop.ideal_temp_max
		var temp_h = max(0.0, 100.0 - (temp_dist * 20.0))
		
		ph_health_accum += ph_h
		ec_health_accum += ec_h
		temp_health_accum += temp_h
		
		# Evolução Diária da Saúde
		var day_penalty = 0.0
		if ph_h < 60.0: day_penalty += 5.0
		if ec_h < 60.0: day_penalty += 5.0
		if temp_h < 60.0: day_penalty += 5.0
		
		if water_level <= 0.0: day_penalty += 20.0
		elif water_level < 20.0: day_penalty += 10.0
		
		if day_penalty > 0:
			current_health = max(0.0, current_health - day_penalty)
		else:
			if ph_h >= 95.0 and ec_h >= 95.0 and temp_h >= 95.0 and water_level > 50.0:
				current_health = min(100.0, current_health + 2.0)
				
		# Acúmulo de saúde hídrica para o score final
		if water_level >= 80.0:
			water_health_accum += 100.0
		elif water_level >= 50.0:
			water_health_accum += 60.0
		else:
			water_health_accum += 20.0

	# --- 2. VARIAÇÃO E CONSUMO (Preparando para AMANHÃ) ---
	var consumption_mult = 1.0 + (growth_progress / 100.0)
	current_ec = max(200.0, current_ec - (50.0 * consumption_mult))
	current_ph += randf_range(-0.1, 0.15)
	current_temp = 25.0 + randf_range(-4.0, 6.0)
	
	var base_consumption = randf_range(3.0, 7.0)
	var size_bonus = (growth_progress / 100.0) * 3.0
	water_level = clamp(water_level - (base_consumption + size_bonus), 0.0, 100.0)

	# --- 3. ATUALIZAÇÃO DE DIA ---
	current_day += 1
	max_days = current_crop.growth_time_days if current_crop else 30
	growth_progress = (float(current_day) / float(max_days)) * 100.0
	ticks_count += 1
	
	# Resetar registros atuais para o novo dia (mostra '--' na UI até medir de novo)
	current_ph_record = {"value": -1.0, "status": Color.GRAY}
	current_ec_record = {"value": -1.0, "status": Color.GRAY}
	current_temp_record = {"value": -1.0, "status": Color.GRAY}

	save_game()

func refill_tank():
	water_level = 100.0
	save_game()

# --- Persistence ---
const SAVE_PATH = "user://hydro_save.cfg"

func has_active_simulation() -> bool:
	var config = ConfigFile.new()
	if config.load(SAVE_PATH) != OK: return false
	return config.has_section_key("Simulation", "crop_name") and \
		config.get_value("Simulation", "crop_name", "") != "" and \
		config.get_value("Simulation", "current_day", 0) > 0

func save_game():
	var config = ConfigFile.new()
	# Dados do jogador
	config.set_value("Player", "name", player_name)
	config.set_value("Player", "mastery_points", mastery_points)
	config.set_value("Player", "level", level)
	config.set_value("Player", "xp_to_next_level", xp_to_next_level)
	# Estado completo da simulação ativa
	config.set_value("Simulation", "crop_name", current_crop.name if current_crop else "")
	config.set_value("Simulation", "current_day", current_day)
	config.set_value("Simulation", "current_health", current_health)
	config.set_value("Simulation", "current_ph", current_ph)
	config.set_value("Simulation", "current_ec", current_ec)
	config.set_value("Simulation", "current_temp", current_temp)
	config.set_value("Simulation", "water_level", water_level)
	config.set_value("Simulation", "growth_progress", growth_progress)
	config.set_value("Simulation", "rows", rows)
	config.set_value("Simulation", "plants_per_row", plants_per_row)
	config.set_value("Simulation", "tilt", tilt)
	config.set_value("Simulation", "distance", distance)
	config.set_value("Simulation", "ph_health_accum", ph_health_accum)
	config.set_value("Simulation", "ec_health_accum", ec_health_accum)
	config.set_value("Simulation", "temp_health_accum", temp_health_accum)
	config.set_value("Simulation", "water_health_accum", water_health_accum)
	config.set_value("Simulation", "ticks_count", ticks_count)
	config.set_value("Simulation", "total_registries", total_registries)
	config.set_value("Simulation", "accurate_registries", accurate_registries)
	config.set_value("Simulation", "last_registered_date", last_registered_date)
	config.save(SAVE_PATH)

func load_game():
	var config = ConfigFile.new()
	var err = config.load(SAVE_PATH)
	if err == OK:
		player_name = config.get_value("Player", "name", "")
		mastery_points = config.get_value("Player", "mastery_points", 0.0)
		level = config.get_value("Player", "level", 1)
		xp_to_next_level = config.get_value("Player", "xp_to_next_level", 1000.0)

func restore_simulation_from_save(crops_list: Array):
	"""Restaura o estado completo da simulação a partir do arquivo salvo."""
	var config = ConfigFile.new()
	if config.load(SAVE_PATH) != OK: return

	var saved_crop_name = config.get_value("Simulation", "crop_name", "")
	if saved_crop_name == "": return

	# Encontrar a cultura salva na lista disponível
	for crop in crops_list:
		if crop.name == saved_crop_name:
			current_crop = crop
			break

	if not current_crop: return

	current_day = config.get_value("Simulation", "current_day", 1)
	current_health = config.get_value("Simulation", "current_health", 100.0)
	current_ph = config.get_value("Simulation", "current_ph", 6.5)
	current_ec = config.get_value("Simulation", "current_ec", 1400.0)
	current_temp = config.get_value("Simulation", "current_temp", 25.0)
	water_level = config.get_value("Simulation", "water_level", 100.0)
	growth_progress = config.get_value("Simulation", "growth_progress", 0.0)
	rows = config.get_value("Simulation", "rows", 2)
	plants_per_row = config.get_value("Simulation", "plants_per_row", 10)
	tilt = config.get_value("Simulation", "tilt", 3.0)
	distance = config.get_value("Simulation", "distance", 25.0)
	ph_health_accum = config.get_value("Simulation", "ph_health_accum", 0.0)
	ec_health_accum = config.get_value("Simulation", "ec_health_accum", 0.0)
	temp_health_accum = config.get_value("Simulation", "temp_health_accum", 0.0)
	water_health_accum = config.get_value("Simulation", "water_health_accum", 0.0)
	ticks_count = config.get_value("Simulation", "ticks_count", 0)
	total_registries = config.get_value("Simulation", "total_registries", 0)
	accurate_registries = config.get_value("Simulation", "accurate_registries", 0)
	last_registered_date = config.get_value("Simulation", "last_registered_date", "")
	print("Simulacao restaurada: %s, Dia %d" % [saved_crop_name, current_day])
