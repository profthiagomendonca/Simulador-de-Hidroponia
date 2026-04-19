extends Control

# UI References (Busca dinâmica para evitar erros de nó nulo)
@onready var lines_slider = find_child("LinesSlider", true)
@onready var lines_input = find_child("LinesInput", true)
@onready var plants_slider = find_child("PlantsSlider", true)
@onready var plants_input = find_child("PlantsInput", true)
@onready var spacing_slider = find_child("SpacingSlider", true)
@onready var spacing_input = find_child("SpacingInput", true)
@onready var tilt_slider = find_child("TiltSlider", true)
@onready var tilt_input = find_child("TiltInput", true)

@onready var warning_label = find_child("SetupWarningLabel", true)
@onready var plants_container = find_child("PlantsContainer", true)

func _ready():
	# Forçar conexões manuais via código para garantir robustez no build exportado
	if lines_slider: lines_slider.value_changed.connect(_on_slider_value_changed)
	if plants_slider: plants_slider.value_changed.connect(_on_slider_value_changed)
	if spacing_slider: spacing_slider.value_changed.connect(_on_slider_value_changed)
	if tilt_slider: tilt_slider.value_changed.connect(_on_slider_value_changed)
	
	if lines_input: lines_input.value_changed.connect(func(v): _on_input_value_changed(v, "lines"))
	if plants_input: plants_input.value_changed.connect(func(v): _on_input_value_changed(v, "plants"))
	if spacing_input: spacing_input.value_changed.connect(func(v): _on_input_value_changed(v, "spacing"))
	if tilt_input: tilt_input.value_changed.connect(func(v): _on_input_value_changed(v, "tilt"))
	
	_update_ui()
	_apply_values() # Primeira renderização

func _update_ui():
	if not lines_slider: return
	lines_slider.value = GameManager.rows
	lines_input.value = GameManager.rows
	plants_slider.value = GameManager.plants_per_row
	plants_input.value = GameManager.plants_per_row
	spacing_slider.value = GameManager.distance
	spacing_input.value = GameManager.distance
	tilt_slider.value = GameManager.tilt
	tilt_input.value = GameManager.tilt

func _on_slider_value_changed(_value):
	lines_input.value = lines_slider.value
	plants_input.value = plants_slider.value
	spacing_input.value = spacing_slider.value
	tilt_input.value = tilt_slider.value
	_apply_values()

func _on_input_value_changed(_value, parameter_name: String):
	match parameter_name:
		"lines": lines_slider.value = lines_input.value
		"plants": plants_slider.value = plants_input.value
		"spacing": spacing_slider.value = spacing_input.value
		"tilt": tilt_slider.value = tilt_input.value
	_apply_values()

func _apply_values():
	GameManager.rows = int(lines_slider.value)
	GameManager.plants_per_row = int(plants_slider.value)
	GameManager.distance = spacing_slider.value
	GameManager.tilt = tilt_slider.value
	
	_check_errors()
	_update_preview()

func _check_errors():
	if not warning_label: return
	var warnings = []
	var is_critical = false
	
	if GameManager.tilt < 2.0:
		warnings.append("- [CRÍTICO] Inclinação abaixo de 2%: Estagnação!")
		is_critical = true
	elif GameManager.tilt > 4.0:
		warnings.append("- [AVISO] Inclinação acima de 4%: Fluxo muito rápido.")
		
	if GameManager.distance < 20.0:
		warnings.append("- [AVISO] Espaçamento curto: Competição por luz.")
	
	# Feedback no rótulo
	warning_label.text = "✓ Configuração Técnica Adequada" if warnings.is_empty() else "\n".join(warnings)
	
	if warnings.is_empty(): warning_label.modulate = Color.GREEN
	elif is_critical: warning_label.modulate = Color.CORAL
	else: warning_label.modulate = Color.YELLOW

func _update_preview():
	if not plants_container: return
	
	# Limpar tudo
	for child in plants_container.get_children():
		child.queue_free()
	
	# Usar tamanho fixo seguro se o container estiver zerado (comum em setups iniciais)
	var c_size = plants_container.size
	if c_size.x < 10: c_size = Vector2(400, 400)
	
	var padding = 30.0
	var area = c_size - Vector2(padding*2, padding*2)
	
	var rows = GameManager.rows
	var cols = GameManager.plants_per_row
	var spacing_cm = GameManager.distance
	var line_spacing_cm = 40.0 # Espaço entre canos
	
	# Cálculo de escala para caber na área
	var total_w_cm = (cols - 1) * spacing_cm
	var total_h_cm = (rows - 1) * line_spacing_cm
	
	var scale_x = area.x / max(100.0, total_w_cm)
	var scale_y = area.y / max(100.0, total_h_cm)
	var f_scale = min(scale_x, scale_y)
	
	var x_step = spacing_cm * f_scale
	var y_step = line_spacing_cm * f_scale
	
	# Início centralizado
	var start_pos = (area / 2.0) - (Vector2(x_step * (cols-1), y_step * (rows-1)) / 2.0) + Vector2(padding, padding)
	
	# Desenhar as mudas
	var muda_tex = load("res://Imagens/Muda.png")
	for r in range(rows):
		for c in range(cols):
			var plant
			var p_size = clamp(45 * f_scale, 15, 60)
			
			if muda_tex:
				plant = TextureRect.new()
				plant.texture = muda_tex
				plant.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				plant.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			else:
				plant = ColorRect.new()
				plant.color = Color.GREEN
				
			plant.modulate = Color(1.0, 0.5, 0.3) if spacing_cm < 20.0 else Color.WHITE
			plant.size = Vector2(p_size, p_size)
			plant.position = start_pos + Vector2(c * x_step, r * y_step) - (Vector2(p_size, p_size) / 2.0)
			plants_container.add_child(plant)
	
	# 3. Aplicar Inclinação com Pivô Central
	plants_container.pivot_offset = c_size / 2.0
	plants_container.rotation = deg_to_rad(GameManager.tilt * 1.5)

func _on_confirm_pressed():
	get_tree().change_scene_to_file("res://scenes/SolutionManagement.tscn")

func _on_cancel_pressed():
	get_tree().change_scene_to_file("res://scenes/CultureSelection.tscn")
