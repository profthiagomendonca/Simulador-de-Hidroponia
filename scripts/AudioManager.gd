extends Node

# AudioManager: Centraliza todos os efeitos sonoros do jogo
# Basta adicionar os arquivos .wav na pasta res://assets/sounds/

func play_sfx(sfx_name: String):
	var player = AudioStreamPlayer.new()
	add_child(player)
	
	var path = "res://assets/sounds/" + sfx_name + ".wav"
	if FileAccess.file_exists(path):
		player.stream = load(path)
		player.play()
		player.finished.connect(player.queue_free)
	else:
		# Fallback silencioso ou print para debug
		print("SFX não encontrado: ", sfx_name)
		player.queue_free()

func play_button_click():
	play_sfx("click")

func play_success():
	play_sfx("success")

func play_alert():
	play_sfx("alert")
