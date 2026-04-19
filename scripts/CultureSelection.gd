extends Control

@onready var grid_container: GridContainer = find_child("GridContainer", true)
@onready var level_label: Label      = find_child("LevelLabel", true)
@onready var mastery_label: Label    = find_child("MasteryLabel", true)
@onready var level_bar: ProgressBar   = find_child("LevelBar", true)
@onready var unlock_hint: Label      = find_child("UnlockHint", true)

var crops = []

# Dicionário de definição das culturas (Paridade com o Jogo Original)
var DEFAULT_CROPS_DATA = {
	"Alface": {
		"level": 1, "ph_min": 6.0, "ph_max": 7.0, "ec_min": 1300.0, "ec_max": 1600.0, "days": 45,
		"img": "res://assets/plants/draw_alface.png", "prefix": "alface",
		"desc": "O alface e a cultura mais comum na hidroponia, ideal para iniciantes."
	},
	"Rucula": {
		"level": 1, "ph_min": 6.0, "ph_max": 7.0, "ec_min": 1300.0, "ec_max": 1600.0, "days": 45,
		"img": "res://assets/plants/draw_rucula.png", "prefix": "rucula",
		"desc": "A rucula tem um ciclo curto e cresce rapidamente em sistemas NFT."
	},
	"Cebolinha": {
		"level": 2, "ph_min": 7.0, "ph_max": 8.0, "ec_min": 1500.0, "ec_max": 1800.0, "days": 45,
		"img": "res://assets/plants/draw_cebolinha.png", "prefix": "cebolinha",
		"desc": "A cebolinha requer niveis moderados de condutividade eletrica."
	},
	"Agriao": {
		"level": 3, "ph_min": 6.0, "ph_max": 7.0, "ec_min": 1300.0, "ec_max": 1600.0, "days": 45,
		"img": "res://assets/plants/draw_agriao.png", "prefix": "agriao",
		"desc": "O agriao se adapta muito bem ao fluxo constante de agua."
	},
	"Espinafre": {
		"level": 4, "ph_min": 6.0, "ph_max": 7.0, "ec_min": 1300.0, "ec_max": 1600.0, "days": 45,
		"img": "res://assets/plants/draw_espinafre.png", "prefix": "espinafre",
		"desc": "O espinafre prefere temperaturas mais amenas na solucao nutritiva."
	},
	"Salvia": {
		"level": 6, "ph_min": 6.0, "ph_max": 7.0, "ec_min": 1300.0, "ec_max": 1600.0, "days": 45,
		"img": "res://assets/plants/draw_salvia.png", "prefix": "salvia",
		"desc": "A salvia e uma erva aromatica com ciclo de crescimento mais longo."
	},
	"Tomate": {
		"level": 8, "ph_min": 7.0, "ph_max": 8.0, "ec_min": 1500.0, "ec_max": 1800.0, "days": 90,
		"img": "res://assets/plants/draw_tomate.png", "prefix": "tomate",
		"desc": "O tomateiro e exigente e requer altos niveis de nutrientes (CE)."
	},
	"Morango": {
		"level": 10, "ph_min": 7.0, "ph_max": 8.0, "ec_min": 1500.0, "ec_max": 1800.0, "days": 90,
		"img": "res://assets/plants/draw_morango.png", "prefix": "morango",
		"desc": "O morango e uma cultura de alto valor agregado e sensivel ao pH."
	}
}

func _ready():
	_update_player_status()
	_load_crops_manual()
	
	# Se vier do menu com flag de continuação, restaurar e ir direto para a simulação
	if GameManager.restoring_simulation:
		GameManager.restore_simulation_from_save(crops)
		GameManager.restoring_simulation = false
		get_tree().change_scene_to_file("res://scenes/SolutionManagement.tscn")
		return
	
	_setup_culture_list()

func _update_player_status():
	if level_label:
		level_label.text = "🏅 Nível %d" % GameManager.level
	if mastery_label:
		mastery_label.text = "%.0f / %.0f PM" % [GameManager.mastery_points, GameManager.xp_to_next_level]
	if level_bar:
		level_bar.max_value = GameManager.xp_to_next_level
		level_bar.value = GameManager.mastery_points
	if unlock_hint:
		var next_unlock = _get_next_unlock_level()
		if next_unlock > GameManager.level:
			unlock_hint.text = "Chegue ao Nível %d para desbloquear a próxima cultura!" % next_unlock
			unlock_hint.modulate = Color(1, 0.85, 0.3)
		else:
			unlock_hint.text = "✓ Todas as culturas disponíveis!"
			unlock_hint.modulate = Color(0.3, 1.0, 0.5)

func _get_next_unlock_level() -> int:
	var next = 999
	for crop_name in DEFAULT_CROPS_DATA:
		var req = DEFAULT_CROPS_DATA[crop_name]["level"]
		if req > GameManager.level and req < next:
			next = req
	return next

func _load_crops_manual():
	crops.clear()
	
	for crop_key in DEFAULT_CROPS_DATA.keys():
		var res_path = "res://resources/%s.tres" % crop_key
		var res = null
		
		# TENTATIVA 1: Carregar recurso oficial (.tres)
		if ResourceLoader.exists(res_path):
			res = load(res_path)
			print("DEBUG: Carregando ", crop_key, " via Recurso .tres")
		
		# TENTATIVA 2: Plano B - Criar manualmente caso o .tres falhe
		if not res or not (res is CropType):
			print("⚠️ AVISO: Falha ao carregar .tres de ", crop_key, ". Criando manualmente (Plano B).")
			res = CropType.new()
			res.name = crop_key
		
		# SINCRONIZAÇÃO OBRIGATÓRIA (Garante que os dados e imagens estejam sempre certos)
		var data = DEFAULT_CROPS_DATA[crop_key]
		res.ideal_ph_min = data["ph_min"]
		res.ideal_ph_max = data["ph_max"]
		res.ideal_ec_min = data["ec_min"]
		res.ideal_ec_max = data["ec_max"]
		res.growth_time_days = data["days"]
		res.description = data["desc"]
		
		# Carrega a imagem com filtro de transparência (Mágica)
		res.image = _load_tex(data["img"])
		res.texture_mature = res.image 
		
		if res.image:
			crops.append(res)
		else:
			print("🚨 ERRO FATAL: Imagem nao encontrada para ", crop_key)

# Helper que vasculha a pasta para encontrar o arquivo certo
func _find_file_smart(target_name: String) -> String:
	var dir = DirAccess.open("res://assets/culturas_v2/")
	if dir:
		dir.list_dir_begin()
		var file_name = dir.get_next()
		while file_name != "":
			if not dir.current_is_dir():
				if target_name.to_lower() in file_name.to_lower():
					return "res://assets/culturas_v2/" + file_name
			file_name = dir.get_next()
	return ""

# Helper de carregamento UNIVERSAL (Editor + Build Exportada)
func _load_tex(path: String, fallback: String = "ALGO") -> Texture2D:
	var img: Image = null
	
	# Tentativa 1: Sistema de Recursos do Godot (Ideal para Builds Exportadas)
	if ResourceLoader.exists(path):
		var res = load(path)
		if res is Texture2D:
			img = res.get_image() # Pega a imagem raw para processar o fundo
	
	# Tentativa 2: Força Bruta via Buffer (Caso o arquivo esteja 'solto' no disco)
	if not img and FileAccess.file_exists(ProjectSettings.globalize_path(path)):
		var bytes = FileAccess.get_file_as_bytes(path)
		if not bytes.is_empty():
			img = Image.new()
			var err = img.load_png_from_buffer(bytes)
			if err != OK: img = null
	
	# --- PROCESSAMENTO SE A IMAGEM FOI ENCONTRADA ---
	if img:
		# Garantir que a imagem está em formato manipulável
		if img.is_compressed(): img.decompress()
		
		# --- MÁGICA: REMOÇÃO DE FUNDO BRANCO ---
		for y in range(img.get_height()):
			for x in range(img.get_width()):
				var c = img.get_pixel(x, y)
				if c.r > 0.95 and c.g > 0.95 and c.b > 0.95:
					img.set_pixel(x, y, Color(0, 0, 0, 0))
		
		return ImageTexture.create_from_image(img)
		
	# Tentativa 3: Fallback de Segurança
	if fallback != "" and ResourceLoader.exists(fallback):
		var fb_res = load(fallback)
		if fb_res is Texture2D: return fb_res
	
	return null


func _setup_culture_list():
	for crop in crops:
		if not crop or not ("name" in crop): continue
		
		# Obter nível necessário do dicionário (Paridade com o original)
		var req_level = 1
		if DEFAULT_CROPS_DATA.has(crop.name):
			req_level = DEFAULT_CROPS_DATA[crop.name]["level"]
			
		var unlocked  = GameManager.level >= req_level
		
		# Card container com estilo mais premium - Aumentado para caber a imagem centralizada
		var panel = PanelContainer.new()
		panel.custom_minimum_size = Vector2(300, 280)
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		
		# Margens internas
		var margin = MarginContainer.new()
		margin.add_theme_constant_override("margin_left", 15)
		margin.add_theme_constant_override("margin_top", 15)
		margin.add_theme_constant_override("margin_right", 15)
		margin.add_theme_constant_override("margin_bottom", 15)
		panel.add_child(margin)
		
		var hbox = HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 20)
		margin.add_child(hbox)
		
		# Detalhes (VBox)
		var vbox = VBoxContainer.new()
		vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		hbox.add_child(vbox)
		
		# Nome da cultura
		var name_lbl = Label.new()
		name_lbl.text = crop.name
		name_lbl.add_theme_font_size_override("font_size", 22)
		name_lbl.add_theme_color_override("font_color", Color(0, 0.9, 1, 1))
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		
		# Info de nível
		var lvl_lbl = Label.new()
		lvl_lbl.add_theme_font_size_override("font_size", 13)
		lvl_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		
		# Labels
		vbox.add_child(name_lbl)
		vbox.add_child(lvl_lbl)
		vbox.add_spacer(false)
		
		# Botão
		var btn = Button.new()
		btn.custom_minimum_size = Vector2(0, 40)
		
		if unlocked:
			lvl_lbl.text      = "✓ Nível %d" % req_level
			lvl_lbl.modulate  = Color(0.5, 1.0, 0.5)
			btn.text          = "SELECIONAR"
			btn.pressed.connect(_on_culture_selected.bind(crop))
		else:
			panel.modulate    = Color(0.7, 0.7, 0.75, 0.8)
			name_lbl.modulate = Color(0.6, 0.6, 0.6)
			lvl_lbl.text      = "🔒 Nível %d" % req_level
			lvl_lbl.modulate  = Color(1.0, 0.6, 0.3)
			btn.text          = "BLOQUEADO"
			btn.disabled      = true

		# Imagem da planta
		var tex_rect = TextureRect.new()
		tex_rect.custom_minimum_size = Vector2(160, 100)
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		vbox.add_child(tex_rect)
		
		if crop.texture_mature:
			tex_rect.texture = crop.texture_mature
		elif crop.image:
			tex_rect.texture = crop.image
		
		vbox.add_spacer(false)
		vbox.add_child(btn)
		
		if grid_container:
			grid_container.add_child(panel)
			print("DEBUG: Adicionado painel para ", crop.name)
		else:
			print("DEBUG: ERRO - grid_container é nulo!")

func _on_culture_selected(crop):
	GameManager.current_crop = crop
	GameManager.reset_simulation()
	get_tree().change_scene_to_file("res://scenes/SystemSetup.tscn")
