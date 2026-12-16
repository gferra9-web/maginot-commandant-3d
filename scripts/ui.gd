extends CanvasLayer
## Interface tactile : barres, boutons de construction, fiches, carnet, joystick.

const D = preload("res://scripts/data.gd")
const N = preload("res://scripts/niveaux.gd")

signal area_input(ev: InputEvent)
signal action(name: String, arg: String)

var theme_ui := Theme.new()
var touch_area: Control
var top_label: Label
var credits_label: Label
var leaks_label: Label
var right_col: VBoxContainer
var bottom: HFlowContainer
var bottom_scroll: ScrollContainer
var place_bar: HBoxContainer
var sel_panel: PanelContainer
var sel_title: Label
var sel_info: Label
var sel_camo: Button
var popup: PanelContainer
var popup_center: CenterContainer
var popup_title: Label
var popup_text: RichTextLabel
var popup_btn: Button
var popup_action := ""
var carnet_panel: PanelContainer
var carnet_list: VBoxContainer
var toast: Label
var toast_t := 0.0
var joy: Control
var joy_origin := Vector2.ZERO
var joy_knob := Vector2.ZERO
var crosshair: Label
var legend: PanelContainer
var title_screen: Control
var cam_buttons := {}
var overlay_btn: Button
var view_btn: Button
var speed_btn: Button
var pause_btn: Button
var view_frame: Control
var view_info: Label
var pause_label: Label
var bino_vignette: Control
var build_buttons := {}
var top_bar: PanelContainer
var top_row1: HBoxContainer
var top_row2: HBoxContainer
var portrait := false
var fs_btn: Button
var carnet_btn: Button
var place_buttons: Array = []
var guide_box: HBoxContainer
var guide_label: Label
var guide_arrow_ui: Control
var joy_hint: Control
var camp_panel: PanelContainer
var camp_title: Label
var camp_list: VBoxContainer
var camp_root: Control


func _ready() -> void:
	_make_theme()
	var root := Control.new()
	root.theme = theme_ui
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	touch_area = Control.new()
	touch_area.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	touch_area.mouse_filter = Control.MOUSE_FILTER_STOP
	touch_area.gui_input.connect(func(ev): area_input.emit(ev))
	root.add_child(touch_area)

	bino_vignette = _Vignette.new()
	bino_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bino_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bino_vignette.visible = false
	root.add_child(bino_vignette)

	view_frame = _ViewFrame.new()
	view_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view_frame.visible = false
	root.add_child(view_frame)
	view_info = Label.new()
	view_info.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	view_info.grow_horizontal = Control.GROW_DIRECTION_BOTH
	view_info.grow_vertical = Control.GROW_DIRECTION_BEGIN
	view_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	view_info.add_theme_font_size_override("font_size", 20)
	view_info.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	view_info.add_theme_constant_override("outline_size", 8)
	view_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view_info.visible = false
	root.add_child(view_info)

	joy_hint = _JoyHint.new()
	joy_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	joy_hint.offset_left = 30
	joy_hint.offset_right = 230
	joy_hint.offset_top = -310
	joy_hint.offset_bottom = -110
	joy_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_hint.visible = false
	root.add_child(joy_hint)

	joy = _Joystick.new()
	joy.ui = self
	joy.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	joy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy.visible = false
	root.add_child(joy)

	crosshair = Label.new()
	crosshair.text = "+"
	crosshair.add_theme_font_size_override("font_size", 44)
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair.visible = false
	root.add_child(crosshair)

	# --- barre du haut
	var top := PanelContainer.new()
	top_bar = top
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.add_theme_stylebox_override("panel", _sb(Color(0.08, 0.09, 0.07, 0.72), 0))
	root.add_child(top)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 2)
	top.add_child(tv)
	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 14)
	tv.add_child(th)
	top_row1 = th
	top_row2 = HBoxContainer.new()
	tv.add_child(top_row2)
	top_label = Label.new()
	top_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_label.clip_text = true
	th.add_child(top_label)
	credits_label = Label.new()
	credits_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.4))
	th.add_child(credits_label)
	leaks_label = Label.new()
	leaks_label.add_theme_color_override("font_color", Color(1.0, 0.55, 0.45))
	th.add_child(leaks_label)
	if OS.has_feature("web"):
		fs_btn = _btn("Plein écran", func(): action.emit("fullscreen", ""), Vector2(140, 48))
		th.add_child(fs_btn)
	carnet_btn = _btn("Carnet", func(): action.emit("carnet", ""), Vector2(110, 48))
	th.add_child(carnet_btn)

	guide_box = HBoxContainer.new()
	guide_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	guide_box.offset_top = 58
	guide_box.offset_left = -300
	guide_box.offset_right = 300
	guide_box.alignment = BoxContainer.ALIGNMENT_CENTER
	guide_box.add_theme_constant_override("separation", 10)
	guide_box.visible = false
	root.add_child(guide_box)
	var gp := PanelContainer.new()
	gp.add_theme_stylebox_override("panel", _sb(Color(0.08, 0.09, 0.07, 0.75), 12))
	gp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	guide_box.add_child(gp)
	var gh := HBoxContainer.new()
	gh.add_theme_constant_override("separation", 10)
	gh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gp.add_child(gh)
	guide_arrow_ui = _GuideArrow.new()
	guide_arrow_ui.custom_minimum_size = Vector2(44, 44)
	guide_arrow_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gh.add_child(guide_arrow_ui)
	guide_label = Label.new()
	guide_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.4))
	guide_label.add_theme_font_size_override("font_size", 18)
	guide_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gh.add_child(guide_label)
	var go := _btn("Y aller", func(): action.emit("goto", ""), Vector2(120, 52))
	go.add_theme_stylebox_override("normal", _sb(Color(0.45, 0.38, 0.12, 0.92), 12))
	guide_box.add_child(go)

	toast = Label.new()
	toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.offset_top = 70
	toast.offset_left = -360
	toast.offset_right = 360
	toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast.add_theme_color_override("font_outline_color", Color.BLACK)
	toast.add_theme_constant_override("outline_size", 8)
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toast)

	# --- colonne droite : caméras
	right_col = VBoxContainer.new()
	right_col.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	right_col.offset_left = -170
	right_col.offset_right = -10
	right_col.offset_top = -170
	right_col.offset_bottom = 150
	right_col.add_theme_constant_override("separation", 8)
	root.add_child(right_col)
	for pair in [["cmd", "Commandant"], ["jum", "Jumelles"], ["carte", "Carte"]]:
		var b := _btn(pair[1], func(): action.emit("cam", pair[0]), Vector2(160, 56))
		b.toggle_mode = true
		cam_buttons[pair[0]] = b
		right_col.add_child(b)
	overlay_btn = _btn("Champs de tir", func(): action.emit("overlay", ""), Vector2(160, 56))
	overlay_btn.toggle_mode = true
	right_col.add_child(overlay_btn)
	view_btn = _btn("Tous les\nouvrages", func(): action.emit("view", ""), Vector2(160, 64))
	view_btn.add_theme_font_size_override("font_size", 17)
	right_col.add_child(view_btn)

	legend = PanelContainer.new()
	legend.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	legend.offset_top = 64
	legend.offset_left = 8
	legend.add_theme_stylebox_override("panel", _sb(Color(0.08, 0.09, 0.07, 0.72), 10))
	legend.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lg := RichTextLabel.new()
	lg.bbcode_enabled = true
	lg.fit_content = true
	lg.custom_minimum_size = Vector2(250, 0)
	lg.add_theme_font_size_override("normal_font_size", 17)
	lg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lg.text = "[color=#5fd36a]■[/color] vu par 1 casemate\n[color=#ffcc22]■[/color] tirs croisés (2 directions)\n[color=#ff4433]■[/color] angle mort (caché)\n[color=#5aa0ff]■[/color] observé (artillerie)"
	legend.add_child(lg)
	legend.visible = false
	root.add_child(legend)

	# --- barre du bas
	bottom_scroll = ScrollContainer.new()
	bottom_scroll.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom_scroll.offset_top = -92
	bottom_scroll.offset_bottom = -6
	bottom_scroll.offset_left = 8
	bottom_scroll.offset_right = -8
	bottom_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bottom_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	root.add_child(bottom_scroll)
	bottom_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bottom = HFlowContainer.new()
	bottom.add_theme_constant_override("h_separation", 8)
	bottom.add_theme_constant_override("v_separation", 8)
	bottom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.alignment = FlowContainer.ALIGNMENT_CENTER
	bottom_scroll.add_child(bottom)

	place_bar = HBoxContainer.new()
	place_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	place_bar.offset_top = -190
	place_bar.offset_bottom = -102
	place_bar.offset_left = -330
	place_bar.offset_right = 330
	place_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	place_bar.add_theme_constant_override("separation", 10)
	place_bar.visible = false
	root.add_child(place_bar)
	place_bar.add_child(_btn("< Pivoter", func(): action.emit("rotate", "-1"), Vector2(130, 80)))
	place_bar.add_child(_btn("Pivoter >", func(): action.emit("rotate", "1"), Vector2(130, 80)))
	place_buttons.append(place_bar.get_child(0))
	place_buttons.append(place_bar.get_child(1))
	var ok := _btn("Valider", func(): action.emit("validate", ""), Vector2(150, 80))
	ok.add_theme_stylebox_override("normal", _sb(Color(0.18, 0.45, 0.2, 0.92), 12))
	place_bar.add_child(ok)
	var ko := _btn("Annuler", func(): action.emit("cancel", ""), Vector2(130, 80))
	ko.add_theme_stylebox_override("normal", _sb(Color(0.5, 0.15, 0.12, 0.92), 12))
	place_bar.add_child(ko)
	place_buttons.append(ok)
	place_buttons.append(ko)

	# --- panneau de sélection
	sel_panel = PanelContainer.new()
	sel_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	sel_panel.offset_left = 10
	sel_panel.offset_right = 300
	sel_panel.offset_top = -120
	sel_panel.offset_bottom = 120
	sel_panel.add_theme_stylebox_override("panel", _sb(Color(0.1, 0.11, 0.09, 0.9), 14))
	sel_panel.visible = false
	root.add_child(sel_panel)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 8)
	sel_panel.add_child(sv)
	sel_title = Label.new()
	sel_title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.4))
	sv.add_child(sel_title)
	sel_info = Label.new()
	sel_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sel_info.custom_minimum_size = Vector2(260, 0)
	sel_info.add_theme_font_size_override("font_size", 17)
	sv.add_child(sel_info)
	sel_camo = _btn("Camoufler (5)", func(): action.emit("camo", ""), Vector2(260, 52))
	sv.add_child(sel_camo)
	sv.add_child(_btn("Démolir (remb. 50 %)", func(): action.emit("demolish", ""), Vector2(260, 52)))
	sv.add_child(_btn("Fermer", func(): action.emit("deselect", ""), Vector2(260, 52)))

	# --- popup fiche / bilan
	popup_center = CenterContainer.new()
	popup_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	popup_center.mouse_filter = Control.MOUSE_FILTER_STOP
	popup_center.visible = false
	root.add_child(popup_center)
	popup = PanelContainer.new()
	popup.add_theme_stylebox_override("panel", _sb(Color(0.93, 0.89, 0.78, 0.97), 18, Color(0.35, 0.28, 0.18)))
	popup_center.add_child(popup)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 10)
	popup.add_child(pv)
	popup_title = Label.new()
	popup_title.add_theme_color_override("font_color", Color(0.25, 0.18, 0.1))
	popup_title.add_theme_font_size_override("font_size", 28)
	popup_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pv.add_child(popup_title)
	popup_text = RichTextLabel.new()
	popup_text.bbcode_enabled = true
	popup_text.scroll_active = true
	popup_text.custom_minimum_size = Vector2(560, 60)
	popup_text.add_theme_color_override("default_color", Color(0.15, 0.12, 0.08))
	popup_text.add_theme_font_size_override("normal_font_size", 20)
	popup_text.add_theme_font_size_override("bold_font_size", 20)
	pv.add_child(popup_text)
	popup_btn = _btn("Compris", func(): _popup_close(), Vector2(220, 60))
	popup_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pv.add_child(popup_btn)

	# --- carnet
	carnet_panel = PanelContainer.new()
	carnet_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	carnet_panel.offset_left = 40
	carnet_panel.offset_right = -40
	carnet_panel.offset_top = 40
	carnet_panel.offset_bottom = -40
	carnet_panel.add_theme_stylebox_override("panel", _sb(Color(0.93, 0.89, 0.78, 0.98), 18, Color(0.35, 0.28, 0.18)))
	carnet_panel.visible = false
	root.add_child(carnet_panel)
	var cv := VBoxContainer.new()
	carnet_panel.add_child(cv)
	var ct := Label.new()
	ct.text = "Carnet du commandant"
	ct.add_theme_color_override("font_color", Color(0.25, 0.18, 0.1))
	ct.add_theme_font_size_override("font_size", 28)
	cv.add_child(ct)
	var cs := ScrollContainer.new()
	cs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cv.add_child(cs)
	carnet_list = VBoxContainer.new()
	carnet_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	carnet_list.add_theme_constant_override("separation", 12)
	cs.add_child(carnet_list)
	var close := _btn("Fermer le carnet", func(): carnet_panel.visible = false, Vector2(260, 60))
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cv.add_child(close)

	_build_title(root)
	_build_campagne(root)


func _build_title(root: Control) -> void:
	title_screen = Control.new()
	title_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(title_screen)
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.06, 0.04, 0.45)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_screen.add_child(shade)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	title_screen.add_child(box)
	var t := Label.new()
	t.text = "LIGNE MAGINOT"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 64)
	t.add_theme_color_override("font_color", Color(0.95, 0.9, 0.75))
	t.add_theme_color_override("font_outline_color", Color(0.1, 0.1, 0.08))
	t.add_theme_constant_override("outline_size", 12)
	box.add_child(t)
	var s := Label.new()
	s.text = "Le commandant de secteur - mai 1940"
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s.add_theme_font_size_override("font_size", 26)
	s.add_theme_color_override("font_outline_color", Color(0.1, 0.1, 0.08))
	s.add_theme_constant_override("outline_size", 8)
	box.add_child(s)
	var p := Label.new()
	p.text = "Parcourez le terrain, lisez le relief, puis fortifiez.\nLe béton ne suffit pas : c'est le terrain qui défend."
	p.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_theme_font_size_override("font_size", 19)
	p.add_theme_color_override("font_outline_color", Color(0.1, 0.1, 0.08))
	p.add_theme_constant_override("outline_size", 6)
	box.add_child(p)
	var b := _btn("Prendre le commandement", func(): action.emit("start", ""), Vector2(380, 76))
	b.add_theme_font_size_override("font_size", 26)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(b)
	var h := Label.new()
	h.text = "Téléphone : touchez le sol pour y aller, ou pouce gauche pour marcher ; glisser à droite pour regarder, pincer pour zoomer.\nOrdinateur : ZQSD / flèches, souris pour regarder, molette pour zoomer."
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.custom_minimum_size = Vector2(520, 0)
	h.add_theme_font_size_override("font_size", 16)
	h.add_theme_color_override("font_outline_color", Color(0.1, 0.1, 0.08))
	h.add_theme_constant_override("outline_size", 6)
	box.add_child(h)


func _build_campagne(root: Control) -> void:
	camp_root = root
	camp_panel = PanelContainer.new()
	camp_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	camp_panel.offset_left = 24
	camp_panel.offset_right = -24
	camp_panel.offset_top = 24
	camp_panel.offset_bottom = -24
	camp_panel.add_theme_stylebox_override("panel", _sb(Color(0.93, 0.89, 0.78, 0.98), 16, Color(0.35, 0.28, 0.18)))
	camp_panel.visible = false
	root.add_child(camp_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	camp_panel.add_child(v)
	camp_title = Label.new()
	camp_title.add_theme_color_override("font_color", Color(0.25, 0.18, 0.1))
	camp_title.add_theme_font_size_override("font_size", 26)
	camp_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(camp_title)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	camp_list = VBoxContainer.new()
	camp_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	camp_list.add_theme_constant_override("separation", 8)
	sc.add_child(camp_list)


func _camp_clear(title: String) -> void:
	for c in camp_list.get_children():
		c.queue_free()
	camp_title.text = title
	camp_panel.visible = true
	title_screen.visible = false


func _dark_label(text: String, size := 18) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", Color(0.2, 0.15, 0.1))
	l.add_theme_font_size_override("font_size", size)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


## Écran de campagne : les 11 secteurs, débloqués l'un après l'autre.
func show_campagne() -> void:
	var tot := 0
	for e in Campagne.etoiles:
		tot += int(e)
	_camp_clear("Campagne de 1940 - %d/%d étoiles - %d à dépenser" % [tot, N.NIVEAUX.size() * 3, Campagne.points])
	for i in N.NIVEAUX.size():
		var nv: Dictionary = N.NIVEAUX[i]
		var ok: bool = Campagne.debloque(i)
		var e: int = Campagne.etoiles[i]
		var t := "%d. %s\n%s   %s" % [i + 1, nv["nom"], nv["notion"], ("★".repeat(e) + "☆".repeat(3 - e)) if ok else "verrouillé"]
		var b := _btn(t, func(): action.emit("niveau", str(i)), Vector2(0, 72))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 19)
		b.disabled = not ok
		if ok and e == 0:
			b.add_theme_stylebox_override("normal", _sb(Color(0.45, 0.30, 0.10, 0.95), 12))
		camp_list.add_child(b)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 10)
	row.add_theme_constant_override("v_separation", 10)
	camp_list.add_child(row)
	row.add_child(_btn("Arsenal (%d ★)" % Campagne.points, func(): action.emit("arsenal", ""), Vector2(220, 60)))
	row.add_child(_btn("Carnet", func(): action.emit("carnet", ""), Vector2(160, 60)))


func show_arsenal() -> void:
	_camp_clear("Arsenal de modernisation - %d étoile(s) à dépenser" % Campagne.points)
	camp_list.add_child(_dark_label("Chaque étoile gagnée dans un secteur s'échange ici contre une amélioration définitive, valable pour toute la campagne."))
	for k in N.ARSENAL:
		var it: Dictionary = N.ARSENAL[k]
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		var l := _dark_label("%s\n%s" % [it["nom"], it["texte"]], 17)
		h.add_child(l)
		var b: Button
		if Campagne.a(k):
			b = _btn("Acquis", func(): pass, Vector2(130, 60))
			b.disabled = true
		else:
			b = _btn("%d ★" % it["cout"], func(): action.emit("acheter", k), Vector2(130, 60))
			b.disabled = Campagne.points < int(it["cout"])
		h.add_child(b)
		camp_list.add_child(h)
	var back := _btn("Retour à la campagne", func(): show_campagne(), Vector2(280, 60))
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	camp_list.add_child(back)


func hide_campagne() -> void:
	camp_panel.visible = false


func _make_theme() -> void:
	theme_ui.default_font_size = 20
	theme_ui.set_stylebox("normal", "Button", _sb(Color(0.20, 0.23, 0.16, 0.88), 12))
	theme_ui.set_stylebox("hover", "Button", _sb(Color(0.28, 0.32, 0.22, 0.92), 12))
	theme_ui.set_stylebox("pressed", "Button", _sb(Color(0.45, 0.40, 0.18, 0.95), 12))
	theme_ui.set_stylebox("hover_pressed", "Button", _sb(Color(0.50, 0.44, 0.20, 0.95), 12))
	theme_ui.set_stylebox("disabled", "Button", _sb(Color(0.15, 0.15, 0.14, 0.7), 12))
	theme_ui.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	theme_ui.set_color("font_color", "Button", Color(0.95, 0.93, 0.85))
	theme_ui.set_color("font_disabled_color", "Button", Color(0.55, 0.55, 0.5))
	theme_ui.set_color("font_color", "Label", Color(0.95, 0.93, 0.85))


func _sb(c: Color, margin := 10, border := Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(10)
	s.content_margin_left = margin
	s.content_margin_right = margin
	s.content_margin_top = margin * 0.7
	s.content_margin_bottom = margin * 0.7
	if border.a > 0.0:
		s.border_color = border
		s.set_border_width_all(3)
	return s


func _btn(text: String, cb: Callable, min_size := Vector2(120, 56)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.pressed.connect(cb)
	b.focus_mode = Control.FOCUS_NONE
	return b


func _process(delta: float) -> void:
	if toast_t > 0.0:
		toast_t -= delta
		toast.modulate.a = clamp(toast_t, 0.0, 1.0)


# ---------------------------------------------------------------- API

func set_guide(text: String) -> void:
	guide_box.visible = text != "" and not place_bar.visible
	guide_label.text = text


func set_guide_angle(a: float) -> void:
	guide_arrow_ui.angle = a
	guide_arrow_ui.queue_redraw()


func show_joy_hint(v: bool) -> void:
	var touch := DisplayServer.is_touchscreen_available()
	joy_hint.visible = v and touch and not popup_visible() and not sel_panel.visible


func set_hud(v: bool) -> void:
	top_bar.visible = v
	right_col.visible = v
	bottom_scroll.visible = v


func hide_title() -> void:
	title_screen.visible = false


## Bascule de disposition portrait / paysage.
func set_portrait(p: bool) -> void:
	portrait = p
	if p:
		top_label.reparent(top_row2)
		top_label.add_theme_font_size_override("font_size", 17)
		top_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		top_label.clip_text = false
	else:
		top_label.reparent(top_row1)
		top_row1.move_child(top_label, 0)
		top_label.remove_theme_font_size_override("font_size")
		top_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		top_label.clip_text = true
	top_row2.visible = p
	top_row1.alignment = BoxContainer.ALIGNMENT_END if p else BoxContainer.ALIGNMENT_BEGIN
	var fsz := 17 if p else 20
	for l in [credits_label, leaks_label]:
		l.add_theme_font_size_override("font_size", fsz)
	if fs_btn:
		fs_btn.custom_minimum_size = Vector2(118, 46) if p else Vector2(140, 48)
		fs_btn.add_theme_font_size_override("font_size", fsz)
	carnet_btn.custom_minimum_size = Vector2(96, 46) if p else Vector2(110, 48)
	carnet_btn.add_theme_font_size_override("font_size", fsz)
	var top_h := 100.0 if p else 58.0
	guide_box.offset_top = top_h
	guide_box.offset_left = -310 if p else -300
	guide_box.offset_right = 310 if p else 300
	guide_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if p else TextServer.AUTOWRAP_OFF
	guide_label.custom_minimum_size = Vector2(330, 0) if p else Vector2.ZERO
	toast.offset_top = top_h + (78.0 if p else 12.0)
	toast.offset_left = -300 if p else -360
	toast.offset_right = 300 if p else 360
	# caméras : colonne plus étroite
	right_col.offset_left = -138 if p else -170
	right_col.offset_top = -190 if p else -170
	for b in right_col.get_children():
		b.custom_minimum_size = Vector2(128, 58) if p else Vector2(160, 58)
		b.add_theme_font_size_override("font_size", 17 if p else 20)
	# légende : en bas à gauche en portrait
	if p:
		legend.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		legend.offset_top = -330
		legend.offset_bottom = -200
	else:
		legend.set_anchors_preset(Control.PRESET_TOP_LEFT)
		legend.offset_top = 64
		legend.offset_bottom = 64
	legend.offset_left = 8
	# barre du bas : hauteur selon le nombre de lignes
	bottom_scroll.offset_top = -180 if p else -92
	_fit_bottom.call_deferred()
	# barre de placement
	place_bar.offset_left = -312 if p else -330
	place_bar.offset_right = 312 if p else 330
	place_bar.offset_top = -120 if p else -190
	place_bar.offset_bottom = -20 if p else -102
	for b in place_buttons:
		b.custom_minimum_size = Vector2(146, 88) if p else Vector2(130, 80)
	if p:
		sel_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		sel_panel.offset_left = 10
		sel_panel.offset_right = -10
		sel_panel.offset_top = -380
		sel_panel.offset_bottom = -10
	else:
		sel_panel.set_anchors_preset(Control.PRESET_CENTER_LEFT)
		sel_panel.offset_left = 10
		sel_panel.offset_right = 300
		sel_panel.offset_top = -120
		sel_panel.offset_bottom = 120


func set_top(text: String, credits: int, leaks: int, show_res: bool) -> void:
	top_label.text = text
	credits_label.text = "Crédits : %d" % credits if show_res else ""
	leaks_label.text = "Percées : %d/%d" % [leaks, D.FUITES_MAX] if show_res else ""


func show_toast(text: String, dur := 3.5) -> void:
	toast.text = text
	toast_t = dur
	toast.modulate.a = 1.0


func set_cam(mode: String) -> void:
	for k in cam_buttons:
		cam_buttons[k].button_pressed = (k == mode)
	bino_vignette.visible = mode == "jum"


func set_view_mode(seul: bool) -> void:
	view_btn.text = "Ouvrage\nen cours" if seul else "Tous les\nouvrages"


func set_overlay(v: bool) -> void:
	overlay_btn.button_pressed = v
	legend.visible = v and not sel_panel.visible


func clear_bottom() -> void:
	for c in bottom.get_children():
		c.queue_free()
	build_buttons.clear()
	speed_btn = null
	pause_btn = null


func bottom_recon(visited: int, total: int) -> void:
	clear_bottom()
	var b := _btn("Fortifier le secteur  (%d/%d points reconnus)" % [visited, total], func(): action.emit("to_fortify", ""), Vector2(420, 72))
	bottom.add_child(b)
	_fit_bottom()


func bottom_fortify(credits: int, liste: Array = [], extras: Array = []) -> void:
	clear_bottom()
	for k in D.ORDRE_OUVRAGES:
		if not liste.is_empty() and not liste.has(k):
			continue
		var spec: Dictionary = D.OUVRAGES[k]
		var b := _btn("%s\n%d cr." % [spec["court"], spec["cout"]], func(): action.emit("build", k), Vector2(128, 76))
		b.add_theme_font_size_override("font_size", 17)
		b.disabled = credits < int(spec["cout"])
		build_buttons[k] = b
		bottom.add_child(b)
	for ex in extras:
		var eb := _btn(ex[1], func(): action.emit("pont", ex[0]), Vector2(150, 76))
		eb.add_theme_font_size_override("font_size", 15)
		eb.add_theme_stylebox_override("normal", _sb(Color(0.45, 0.32, 0.12, 0.92), 12))
		bottom.add_child(eb)
	var go := _btn("Lancer\nl'assaut", func(): action.emit("assault", ""), Vector2(130, 76))
	go.add_theme_stylebox_override("normal", _sb(Color(0.55, 0.16, 0.12, 0.92), 12))
	go.add_theme_font_size_override("font_size", 18)
	bottom.add_child(go)
	_fit_bottom()


## Ajuste la hauteur de la barre du bas au nombre de lignes de boutons.
func _fit_bottom() -> void:
	var kids: Array = []
	for c in bottom.get_children():
		if is_instance_valid(c) and not c.is_queued_for_deletion():
			kids.append(c)
	var n := kids.size()
	if n == 0:
		return
	var many := n > 8
	var bw := 0.0
	var bh := 0.0
	for c in kids:
		if many:
			c.custom_minimum_size = Vector2(124.0 if c.text.begins_with("Faire") else 104.0, 66.0)
			c.add_theme_font_size_override("font_size", 15)
		bw = max(bw, c.custom_minimum_size.x)
		bh = max(bh, c.custom_minimum_size.y)
	var vs := get_viewport().get_visible_rect().size
	var per_row: int = max(1, int((vs.x - 16.0 + 8.0) / (bw + 8.0)))
	var rows: int = int(ceil(float(n) / per_row))
	var h: float = rows * (bh + 8.0) + 6.0
	bottom_scroll.offset_top = -h - 6.0
	if portrait:
		legend.offset_bottom = -h - 20.0
		legend.offset_top = legend.offset_bottom - 130.0


func set_view_frame(kind: String) -> void:
	view_frame.visible = kind != ""
	view_info.visible = kind != ""
	view_frame.set("mode", kind)
	view_frame.queue_redraw()


func set_view_info(o, target) -> void:
	var t: String = o.label_text()
	if target != null:
		t += "  -  cible : " + D.ENNEMIS[target.kind]["nom"]
	elif o.kind == "obs":
		t += "  -  guide le tir de la tourelle"
	else:
		t += "  -  aucune cible visible"
	t += "\n(touchez de nouveau « Vue de l'ouvrage » pour changer)"
	view_info.text = t
	view_info.offset_bottom = bottom_scroll.offset_top - 14.0
	view_info.offset_top = view_info.offset_bottom - 60.0


func set_pause(v: bool) -> void:
	if pause_label == null:
		pause_label = Label.new()
		pause_label.text = "PAUSE"
		pause_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pause_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		pause_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
		pause_label.grow_vertical = Control.GROW_DIRECTION_BOTH
		pause_label.add_theme_font_size_override("font_size", 52)
		pause_label.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.04))
		pause_label.add_theme_constant_override("outline_size", 12)
		pause_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_bar.get_parent().add_child(pause_label)
	pause_label.visible = v
	if pause_btn != null and is_instance_valid(pause_btn):
		pause_btn.text = "Reprendre" if v else "Pause"
		pause_btn.add_theme_stylebox_override("normal", _sb(Color(0.20, 0.45, 0.25, 0.95) if v else Color(0.20, 0.23, 0.16, 0.88), 12))


func set_speed(v: int) -> void:
	if speed_btn != null and is_instance_valid(speed_btn):
		speed_btn.text = "Vitesse x%d" % v
		speed_btn.add_theme_stylebox_override("normal", _sb(Color(0.45, 0.40, 0.18, 0.95) if v > 1 else Color(0.20, 0.23, 0.16, 0.88), 12))


func refresh_build(credits: int) -> void:
	for k in build_buttons:
		build_buttons[k].disabled = credits < int(D.OUVRAGES[k]["cout"])


func bottom_assault(contre := false) -> void:
	clear_bottom()
	speed_btn = _btn("Vitesse x1", func(): action.emit("speed", ""), Vector2(180, 64))
	var vc := _btn("Voir le combat", func(): action.emit("combat", ""), Vector2(200, 64))
	vc.add_theme_stylebox_override("normal", _sb(Color(0.55, 0.16, 0.12, 0.92), 12))
	bottom.add_child(vc)
	bottom.add_child(_btn("Ennemi suivant", func(): action.emit("combat_next", ""), Vector2(190, 64)))
	var vo := _btn("Vue de l'ouvrage", func(): action.emit("vue_ouvrage", ""), Vector2(200, 64))
	vo.add_theme_stylebox_override("normal", _sb(Color(0.30, 0.30, 0.32, 0.92), 12))
	bottom.add_child(vo)
	if contre:
		var cb := _btn("Contre-attaque", func(): action.emit("contre", ""), Vector2(200, 64))
		cb.add_theme_stylebox_override("normal", _sb(Color(0.20, 0.30, 0.55, 0.92), 12))
		bottom.add_child(cb)
	bottom.add_child(speed_btn)
	pause_btn = _btn("Pause", func(): action.emit("pause", ""), Vector2(140, 64))
	bottom.add_child(pause_btn)
	_fit_bottom()


func show_placement(v: bool) -> void:
	place_bar.visible = v
	bottom_scroll.visible = not v


func show_crosshair(v: bool) -> void:
	crosshair.visible = v


func show_selection(o, can_rotate := false) -> void:
	if o == null:
		if sel_panel.visible and portrait and top_bar.visible:
			bottom_scroll.visible = not place_bar.visible
		sel_panel.visible = false
		legend.visible = overlay_btn.button_pressed
		return
	sel_panel.visible = true
	legend.visible = false
	if portrait:
		bottom_scroll.visible = false
	sel_title.text = o.label_text() if not o.is_obstacle() else o.spec["nom"]
	var t := ""
	if o.is_obstacle():
		t = o.spec["desc"]
	else:
		if o.is_support():
			t = "Intégrité : %d / %d\nRayon d'action : %d m\n%s" % [o.hp, o.hp_max, o.portee, "Camouflé" if o.camo else "Non camouflé"]
		else:
			t = "Intégrité : %d / %d\nPortée : %d m - champ de tir : %d°\n%s" % [o.hp, o.hp_max, o.portee, o.spec.get("arc", 360), "Camouflé" if o.camo else "Non camouflé"]
		if o.ammo_max > 0.0:
			t += "\nMunitions : %d / %d" % [o.ammo, o.ammo_max]
		var st: String = o.status_text()
		if st != "":
			t += "\nAttention : " + st
		if o.detruit:
			t = "Détruit."
	sel_info.text = t
	sel_camo.visible = not o.is_obstacle() and not o.camo and not o.detruit


func show_popup(title: String, bbcode: String, btn := "Compris", act := "") -> void:
	popup_title.text = title
	popup_text.text = bbcode
	popup_btn.text = btn
	popup_action = act
	popup_center.visible = true
	popup_center.move_to_front()
	_fit_popup()


func _fit_popup() -> void:
	var vs := get_viewport().get_visible_rect().size
	var w: float = min(660.0, vs.x - 30.0)
	popup_title.custom_minimum_size = Vector2(w - 40.0, 0)
	popup_text.fit_content = false
	popup_text.custom_minimum_size = Vector2(w - 40.0, 40)
	await get_tree().process_frame
	await get_tree().process_frame
	var h: float = popup_text.get_content_height()
	var title_h: float = popup_title.size.y
	popup_text.custom_minimum_size = Vector2(w - 40.0, min(h + 6.0, vs.y - title_h - 150.0))


func popup_visible() -> bool:
	return popup_center.visible or carnet_panel.visible


func _popup_close() -> void:
	popup_center.visible = false
	var a := popup_action
	popup_action = ""
	if a != "":
		action.emit(a, "")


func show_carnet(keys: Array) -> void:
	for c in carnet_list.get_children():
		c.queue_free()
	if keys.is_empty():
		var l := Label.new()
		l.text = "Vide pour l'instant. Approchez des fanions pour reconnaître le terrain."
		l.add_theme_color_override("font_color", Color(0.2, 0.15, 0.1))
		carnet_list.add_child(l)
	for k in keys:
		var f: Dictionary = D.fiche(k)
		var r := RichTextLabel.new()
		r.bbcode_enabled = true
		r.fit_content = true
		r.add_theme_color_override("default_color", Color(0.15, 0.12, 0.08))
		r.add_theme_font_size_override("normal_font_size", 18)
		r.add_theme_font_size_override("bold_font_size", 21)
		r.text = "[b]%s[/b]\n%s" % [f["titre"], f["texte"]]
		r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		carnet_list.add_child(r)
	carnet_panel.visible = true
	carnet_panel.move_to_front()


func show_joystick(origin: Vector2, knob: Vector2) -> void:
	joy_origin = origin
	joy_knob = knob
	joy.visible = true
	joy.queue_redraw()


func hide_joystick() -> void:
	joy.visible = false


class _Joystick extends Control:
	var ui
	func _draw() -> void:
		draw_circle(ui.joy_origin, 72.0, Color(1, 1, 1, 0.12))
		draw_arc(ui.joy_origin, 72.0, 0.0, TAU, 40, Color(1, 1, 1, 0.5), 3.0)
		draw_circle(ui.joy_origin + ui.joy_knob, 32.0, Color(1, 1, 1, 0.45))


class _GuideArrow extends Control:
	var angle := 0.0
	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, 21.0, Color(1.0, 0.82, 0.2, 0.18))
		var pts := PackedVector2Array([Vector2(0, -19), Vector2(12, -3), Vector2(4.5, -3), Vector2(4.5, 17), Vector2(-4.5, 17), Vector2(-4.5, -3), Vector2(-12, -3)])
		var out := PackedVector2Array()
		for p in pts:
			out.append(c + p.rotated(angle))
		draw_colored_polygon(out, Color(1.0, 0.82, 0.2))


class _JoyHint extends Control:
	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, 72.0, Color(1, 1, 1, 0.06))
		draw_arc(c, 72.0, 0.0, TAU, 40, Color(1, 1, 1, 0.28), 2.5)
		draw_circle(c, 30.0, Color(1, 1, 1, 0.16))
		var f := ThemeDB.fallback_font
		draw_string(f, Vector2(c.x - 60, c.y + 100), "Marcher", HORIZONTAL_ALIGNMENT_CENTER, 120, 18, Color(1, 1, 1, 0.55))


## Cadre de la vue intérieure : créneau, cloche à fentes ou périscope.
class _ViewFrame extends Control:
	var mode := ""

	func _draw() -> void:
		var s := size
		var dark := Color(0.06, 0.06, 0.05, 0.96)
		var edge := Color(0.25, 0.25, 0.22, 1.0)
		match mode:
			"mg", "ac":
				# créneau : fente horizontale évasée dans le béton
				var h: float = s.y * (0.30 if mode == "mg" else 0.36)
				var w: float = s.x * 0.92
				var r := Rect2((s.x - w) * 0.5, s.y * 0.40 - h * 0.5, w, h)
				draw_rect(Rect2(0, 0, s.x, r.position.y), dark)
				draw_rect(Rect2(0, r.end.y, s.x, s.y - r.end.y), dark)
				draw_rect(Rect2(0, r.position.y, r.position.x, h), dark)
				draw_rect(Rect2(r.end.x, r.position.y, s.x - r.end.x, h), dark)
				draw_rect(r, edge, false, 6.0)
				draw_line(Vector2(s.x * 0.5 - 18, s.y * 0.40), Vector2(s.x * 0.5 + 18, s.y * 0.40), Color(1, 0.9, 0.5, 0.7), 2.0)
				draw_line(Vector2(s.x * 0.5, s.y * 0.40 - 18), Vector2(s.x * 0.5, s.y * 0.40 + 18), Color(1, 0.9, 0.5, 0.7), 2.0)
			"obs", "dca":
				# cloche : fente étroite dans l'acier
				var h2: float = s.y * 0.18
				var y0: float = s.y * 0.40 - h2 * 0.5
				draw_rect(Rect2(0, 0, s.x, y0), dark)
				draw_rect(Rect2(0, y0 + h2, s.x, s.y - y0 - h2), dark)
				draw_rect(Rect2(0, y0, s.x * 0.04, h2), dark)
				draw_rect(Rect2(s.x * 0.96, y0, s.x * 0.04, h2), dark)
				draw_rect(Rect2(s.x * 0.04, y0, s.x * 0.92, h2), edge, false, 5.0)
			"art":
				# périscope de tourelle : deux oculaires
				var c := Vector2(s.x * 0.5, s.y * 0.42)
				var rr: float = min(s.x * 0.22, s.y * 0.34)
				var pts := PackedVector2Array()
				for k in 64:
					var a := TAU * k / 63.0
					pts.append(Vector2(c.x + cos(a) * rr * 1.8, c.y + sin(a) * rr))
				var outer := PackedVector2Array([Vector2(0, 0), Vector2(s.x, 0), Vector2(s.x, s.y), Vector2(0, s.y)])
				draw_rect(Rect2(0, 0, s.x, c.y - rr), dark)
				draw_rect(Rect2(0, c.y + rr, s.x, s.y - c.y - rr), dark)
				draw_rect(Rect2(0, c.y - rr, c.x - rr * 1.8, rr * 2.0), dark)
				draw_rect(Rect2(c.x + rr * 1.8, c.y - rr, s.x, rr * 2.0), dark)
				draw_polyline(pts, edge, 6.0)
				draw_line(Vector2(c.x - rr, c.y), Vector2(c.x + rr, c.y), Color(1, 0.9, 0.5, 0.7), 2.0)
				for k in range(-3, 4):
					draw_line(Vector2(c.x + k * rr * 0.3, c.y - 8), Vector2(c.x + k * rr * 0.3, c.y + 8), Color(1, 0.9, 0.5, 0.7), 2.0)


class _Vignette extends Control:
	func _draw() -> void:
		var s := size
		var r: float = min(s.x * 0.27, s.y * 0.45)
		var c1 := Vector2(s.x * 0.5 - r * 0.78, s.y * 0.5)
		var c2 := Vector2(s.x * 0.5 + r * 0.78, s.y * 0.5)
		# masque noir approximatif : bandes autour des deux oculaires
		var col := Color(0, 0, 0, 0.88)
		draw_rect(Rect2(0, 0, s.x, s.y * 0.5 - r), col)
		draw_rect(Rect2(0, s.y * 0.5 + r, s.x, s.y * 0.5 - r + 2), col)
		draw_rect(Rect2(0, 0, c1.x - r, s.y), col)
		draw_rect(Rect2(c2.x + r, 0, s.x - c2.x - r + 2, s.y), col)
		for c in [c1, c2]:
			draw_arc(c, r + 30.0, 0.0, TAU, 64, col, 60.0)
		draw_line(Vector2(s.x * 0.5 - 30, s.y * 0.5), Vector2(s.x * 0.5 + 30, s.y * 0.5), Color(0, 0, 0, 0.6), 2.0)
		draw_line(Vector2(s.x * 0.5, s.y * 0.5 - 30), Vector2(s.x * 0.5, s.y * 0.5 + 30), Color(0, 0, 0, 0.6), 2.0)
	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()
