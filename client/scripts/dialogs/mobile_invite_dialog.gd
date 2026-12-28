class_name MobileInviteDialog
extends RefCounted
## Modal with offline QR Code and optional Cloudflare quick-tunnel controls for mobile players.
## The QR Code only changes to the internet link when the link really opens. See TunnelWatch.

## What the host is told about the wait. Measured on 28/12/2026: from 3 to 11 minutes.
const USUAL_WAIT := "de 3 a 15 minutos"
## From here on it is taking longer than it should.
const LONG_WAIT_SECONDS := 20 * 60


static func open(on: Node, client: GameClient, room: Dictionary) -> Modal:
	var modal := Modal.open(on, "Convite para celular (beta)", &"network", Vector2(780, 620), true)
	var columns := modal.columns(20)

	var qr_card := CardBox.create(14.0)
	qr_card.size_flags_stretch_ratio = 0.9
	qr_card.head("QR Code", Palette.CLOCK, "network")
	var qr := QrCode.create(224.0)
	qr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	qr_card.body.add_child(qr)
	var qr_caption := qr_card.write("", &"Strong")
	qr_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	qr_card.write("No iPhone, abra no Safari e toque em Compartilhar -> Adicionar à Tela de Início.", &"Small")
	columns.add_child(qr_card)

	var right := CardBox.create(14.0)
	right.size_flags_stretch_ratio = 1.15
	right.head("Endereço e internet", Palette.TRANSIT, "megaphone")
	var note_holder := VBoxContainer.new()
	right.body.add_child(note_holder)
	var status := right.write("", &"Strong")
	var warning := right.write("", &"Small")
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.visible = false
	right.body.add_child(bar)

	var copy_btn := SolidKey.create("Copiar link", "layers", func() -> void: pass, SolidKey.Tone.PAPER)
	copy_btn.custom_minimum_size.y = 48.0
	var tunnel_btn := SolidKey.create("Gerar link da internet", "network", func() -> void: pass, SolidKey.Tone.GOLD)
	tunnel_btn.custom_minimum_size.y = 52.0
	right.body.add_child(copy_btn)
	right.body.add_child(tunnel_btn)
	var hint := right.write("", &"Small")
	columns.add_child(right)

	var watch := TunnelWatch.of(client)
	var state := {"active_url": "", "downloading": false, "tool": null}

	var tell_wait := func() -> void:
		var waited := watch.waited_seconds()
		status.text = "Abrindo o link da internet: %d:%02d" % [waited / 60, waited % 60]
		warning.text = "Pode levar %s. Ainda não mande nada: o QR Code e o link mudam sozinhos quando ele abrir." % USUAL_WAIT
		if waited >= LONG_WAIT_SECONDS:
			warning.text = "Está demorando mais que o normal. Dá para continuar esperando, ou cancelar e gerar outro link."

	var refresh := func() -> void:
		for child: Node in note_holder.get_children():
			note_holder.remove_child(child)
			child.queue_free()
		var lan_url := client.mobile_lan_url()
		var pub_url := client.mobile_public_url()
		var is_running := client.is_tunnel_running()
		var has_password: bool = room.get("has_password", false)

		if lan_url.is_empty():
			qr.visible = false
			qr_caption.text = "Indisponível no modo dev"
			copy_btn.disabled = true
			tunnel_btn.disabled = true
			status.text = "O convite para celular fica ativo ao abrir uma sala comum."
			warning.text = ""
			hint.text = ""
			return

		var is_waiting := not pub_url.is_empty() and not watch.is_open
		if is_waiting:
			pub_url = ""
		var active_url := pub_url if not pub_url.is_empty() else lan_url
		state["active_url"] = active_url
		qr.visible = true
		qr.show_text(active_url)
		qr_caption.text = "Internet (outras casas)" if not pub_url.is_empty() else "Mesma rede Wi-Fi"
		note_holder.add_child(NoteBox.create(qr_caption.text, active_url, "network"))
		copy_btn.disabled = false

		if not pub_url.is_empty():
			status.text = "Link da internet pronto. O QR Code já é o dele."
			warning.text = "" if has_password else "Sala sem senha: prefira usar senha ao abrir link na internet."
			tunnel_btn.word = "Desligar link da internet"
			tunnel_btn.tone = SolidKey.Tone.RED
			tunnel_btn.disabled = false
			hint.text = "Enquanto a sala estiver aberta, amigos no 4G/5G entram por este endereço."
		elif is_waiting:
			tell_wait.call()
			tunnel_btn.word = "Cancelar"
			tunnel_btn.tone = SolidKey.Tone.PAPER
			tunnel_btn.disabled = false
			hint.text = "Enquanto isso, este QR Code vale para quem está na sua Wi-Fi. Pode fechar esta janela: a espera continua."
		elif state["downloading"]:
			status.text = "Baixando cloudflared (única vez)..."
			warning.text = ""
			tunnel_btn.disabled = true
			hint.text = "Conferindo SHA-256 antes de iniciar o túnel."
		elif is_running:
			status.text = "Pedindo o link da internet..."
			warning.text = ""
			tunnel_btn.word = "Cancelar"
			tunnel_btn.tone = SolidKey.Tone.PAPER
			tunnel_btn.disabled = false
			hint.text = "Aguardando resposta da Cloudflare (até 20 s)."
		else:
			status.text = "Na mesma Wi-Fi já funciona. Para amigos em outras casas, gere o link:"
			warning.text = "" if has_password else "Recomendado usar senha na sala antes de gerar link público."
			tunnel_btn.word = "Gerar link da internet"
			tunnel_btn.tone = SolidKey.Tone.GOLD
			tunnel_btn.disabled = false
			var found := TunnelTool.find()
			hint.text = "Usa o cloudflared gratuito da Cloudflare (sem abrir porta no roteador)." if not found.is_empty() else "Na primeira vez, baixa o cloudflared oficial (~35 MB, conferido por SHA-256)."

	copy_btn.pressed.connect(func() -> void:
		var url: String = state["active_url"]
		if not url.is_empty():
			DisplayServer.clipboard_set(url)
			status.text = "Link copiado. Mande para a turma."
	)

	tunnel_btn.pressed.connect(func() -> void:
		if client.is_tunnel_running():
			client.stop_mobile_tunnel()
			refresh.call()
			return
		var existing := TunnelTool.find()
		if not existing.is_empty():
			client.start_mobile_tunnel(existing)
			refresh.call()
			return
		state["downloading"] = true
		bar.value = 0.0
		bar.visible = true
		var tool := TunnelTool.new()
		state["tool"] = tool
		modal.add_child(tool)
		tool.progressed.connect(func(share: float) -> void: bar.value = share * 100.0)
		tool.finished.connect(func(path: String) -> void:
			state["downloading"] = false
			bar.visible = false
			tool.queue_free()
			state["tool"] = null
			client.start_mobile_tunnel(path)
			refresh.call()
		)
		tool.failed.connect(func(code: String) -> void:
			state["downloading"] = false
			bar.visible = false
			tool.queue_free()
			state["tool"] = null
			status.text = Messages.of(code)
			tunnel_btn.disabled = false
		)
		tool.download()
		refresh.call()
	)

	var on_ready := func(_url: String) -> void: refresh.call()
	var on_failed := func(code: String) -> void:
		refresh.call()
		status.text = Messages.of(code)
	var on_changed := func() -> void: refresh.call()

	client.tunnel_ready.connect(on_ready)
	client.tunnel_failed.connect(on_failed)
	client.tunnel_stopped.connect(on_changed)
	watch.opened.connect(on_changed)
	var clock := Timer.new()
	clock.timeout.connect(func() -> void:
		if not watch.url.is_empty() and not watch.is_open:
			tell_wait.call())
	modal.add_child(clock)
	clock.start(1.0)
	modal.tree_exiting.connect(func() -> void:
		if client.tunnel_ready.is_connected(on_ready):
			client.tunnel_ready.disconnect(on_ready)
		if client.tunnel_failed.is_connected(on_failed):
			client.tunnel_failed.disconnect(on_failed)
		if client.tunnel_stopped.is_connected(on_changed):
			client.tunnel_stopped.disconnect(on_changed)
		if watch.opened.is_connected(on_changed):
			watch.opened.disconnect(on_changed)
	)

	refresh.call()
	return modal
