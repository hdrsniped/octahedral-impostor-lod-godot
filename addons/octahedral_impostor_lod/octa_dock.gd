@tool
extends VBoxContainer

var _plugin
var _selection: Label
var _info: Label
var _atlas_summary: Label
var _quality: OptionButton
var _lod: SpinBox
var _lod_mode: OptionButton
var _fade: OptionButton
var _fade_margin: SpinBox
var _fade_mesh: CheckBox
var _depth: CheckBox
var _precise: CheckBox
var _shadow_views: SpinBox
var _wind: SpinBox
var _debug: OptionButton
var _group_info: Label
var _group_summary: Label
var _group_buttons: Array[Button] = []
var _batch: Array[Control] = []
var _joins: Array[Button] = []
var _refresh_pending := false
var _group_key := 0
var _group_text := ""
var _group_summary_line := ""
var _group_counts := {}
var _settings_links: Array[OctaBakeSettings] = []


# --- Layout ---
func _init(plugin: EditorPlugin) -> void:
	_plugin = plugin
	name = "Impostors"
	add_theme_constant_override("separation", 6)
	var title := Label.new()
	title.text = "Octahedral Impostor LOD"
	title.add_theme_font_override("font", EditorInterface.get_editor_theme().get_font("bold", "EditorFonts"))
	add_child(title)
	_selection = _label()
	add_child(_selection)

	var actions := HFlowContainer.new()
	actions.add_child(_button("Bake Selected...", "Bake the selected objects into impostors.", _plugin.open_bake_dialog))
	actions.add_child(_button("Check Quality", "Compare the impostors with the real meshes from 8 angles.", _plugin._check))
	actions.add_child(_button("Bake Scene...", "Pick objects from the whole scene to bake with a checklist.", _plugin.open_scene_picker))
	actions.add_child(_button("Remove", "Remove the impostors of the selected objects (undoable).", _plugin._remove))
	var join := _button("Join", "Merge the selected impostors that are close together into one draw call per group (undoable). Join Cell, Adaptive Join and the region limits are in the bake dialog. Their real meshes are hidden.", _join)
	actions.add_child(join)
	var rebake := _button("Re-bake", "Bake the selected impostors again with their saved settings.", _rebake)
	actions.add_child(rebake)
	actions.add_child(_button("Pack Atlases", "Merge the atlases of the selected impostors into shared ones without re-baking, so their cards share one material and can be joined (undoable). Atlases must agree on grid size, view size, padding and atlas options.", _pack))
	_joins = [join, rebake]
	actions.add_child(_button("Select Impostors", "Select the impostor cards of the selected objects.", _select_cards))
	actions.add_child(_button("Select Sources", "Select the real objects of the selected cards.", _select_sources))
	actions.add_child(_button("Re-bake All", "Bake every impostor of the open scene again with the settings saved in its atlas or group (undoable). Properties you changed on a card are kept.", _plugin.rebake_scene))
	actions.add_child(_button("Select All", "Select every impostor card of the open scene.", _plugin.select_scene_cards))
	add_child(actions)

	add_child(HSeparator.new())
	add_child(_heading("Group"))
	_group_info = _label()
	add_child(_group_info)
	var group_row := HFlowContainer.new()
	group_row.add_child(_button("Bake Group", "Bake the objects of the selected group with the group's own settings (undoable).", _plugin.bake_selected_groups.bind(false)))
	group_row.add_child(_button("Re-bake Group", "Bake the selected group again with its settings; properties you changed on its cards are kept (undoable).", _plugin.bake_selected_groups.bind(true)))
	_group_buttons.assign(group_row.get_children())
	add_child(group_row)
	_group_summary = _label()
	add_child(_group_summary)

	add_child(HSeparator.new())
	add_child(_heading("Selected impostors"))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_child(_label("Quality"))
	_quality = OptionButton.new()
	for q in OctaAtlas.Quality.keys():
		_quality.add_item(q.capitalize())
	_quality.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(_quality)
	grid.add_child(_button("Apply", "Set this quality on every selected card (undoable).", _apply_quality))
	grid.add_child(_label("LOD"))
	var lod_row := HBoxContainer.new()
	_lod_mode = OptionButton.new()
	_lod_mode.add_item("Distance")
	_lod_mode.add_item("Screen size")
	_lod_mode.tooltip_text = "Distance: fixed meters. Screen size: the card takes over below this share of the screen height (converted with the reference field of view)."
	_lod_mode.item_selected.connect(_on_lod_mode)
	lod_row.add_child(_lod_mode)
	_lod = SpinBox.new()
	_lod.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lod_row.add_child(_lod)
	grid.add_child(lod_row)
	_setup_lod_spin(OctaLOD.LodMode.DISTANCE)
	grid.add_child(_button("Apply", "Set where the selected cards replace the real mesh (undoable).", _apply_lod))
	grid.add_child(_label("Fade"))
	var fade_row := HBoxContainer.new()
	_fade = OptionButton.new()
	_fade.add_item("None")
	_fade.add_item("Crossfade")
	_fade.tooltip_text = "Crossfade dithers the card in over the real mesh instead of popping. Works on every renderer (Godot's own fade on Forward+, a screen-space dither on Mobile and Compatibility). Not used by Replace mode."
	fade_row.add_child(_fade)
	_fade_margin = SpinBox.new()
	_fade_margin.max_value = 100.0
	_fade_margin.step = 0.5
	_fade_margin.suffix = "m"
	_fade_margin.tooltip_text = "The crossfade runs from the LOD distance minus this margin to the LOD distance plus this margin."
	_fade_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fade_row.add_child(_fade_margin)
	grid.add_child(fade_row)
	grid.add_child(_button("Apply", "Set the fade of the selected cards (undoable).", _apply_fade))
	grid.add_child(_label("Fade real mesh"))
	_fade_mesh = CheckBox.new()
	_fade_mesh.text = "On"
	_fade_mesh.tooltip_text = "Mobile and Compatibility with Crossfade: also dither the real mesh out over the same band (material copies, your materials stay untouched). Off, or for shader materials, the card fades in and the mesh switches off behind it."
	grid.add_child(_fade_mesh)
	grid.add_child(_button("Apply", "Set the real mesh fade of the selected cards (undoable).", _apply_fade_mesh))
	grid.add_child(_label("Write depth"))
	_depth = CheckBox.new()
	_depth.text = "On"
	_depth.tooltip_text = "Off = flat card depth, cheaper on mobile. Applies to every card that shares the atlas."
	grid.add_child(_depth)
	grid.add_child(_button("Apply", "Set depth writing for the atlases of the selected cards (undoable).", _apply_depth))
	grid.add_child(_label("Precise search"))
	_precise = CheckBox.new()
	_precise.text = "On"
	_precise.tooltip_text = "Ultra only. Finds thin features (rings, wire, branches) much more reliably at the same step count. About 2-3x slower on the GPU, so use it for hero objects. Applies to every card that shares the atlas."
	grid.add_child(_precise)
	grid.add_child(_button("Apply", "Set the precise ray search for the atlases of the selected cards (undoable).", _apply_precise))
	grid.add_child(_label("Shadow views"))
	_shadow_views = SpinBox.new()
	_shadow_views.min_value = 1
	_shadow_views.max_value = 3
	_shadow_views.tooltip_text = "Views blended in the shadow pass. 1 is fastest; 3 avoids shadow popping when the light moves. Applies to every card that shares the atlas."
	_shadow_views.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(_shadow_views)
	grid.add_child(_button("Apply", "Set the shadow views for the atlases of the selected cards (undoable).", _apply_shadow_views))
	grid.add_child(_label("Wind"))
	_wind = SpinBox.new()
	_wind.min_value = 0.0
	_wind.max_value = 1.0
	_wind.step = 0.01
	_wind.tooltip_text = "Far-field sway for foliage, per card. 0 = off (the atlas keeps the normal shader). At 1 the top leans downwind by 20% of the object's radius while the base stays fixed. Direction and speed: OctaWind.set_wind()."
	_wind.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(_wind)
	grid.add_child(_button("Apply", "Set the wind strength of the selected cards (undoable).", _apply_wind))
	add_child(grid)
	var shared := _button("Edit Shared Look", "Open the material shared by every card of this atlas and quality.", _edit_shared)
	add_child(shared)
	_batch.append_array([_quality, _lod, _lod_mode, _fade, _fade_margin, _fade_mesh, _depth, _precise, _shadow_views, _wind, shared])
	_batch.append_array(grid.get_children().filter(func(c: Node) -> bool: return c is Button))

	add_child(HSeparator.new())
	add_child(_heading("Debug view"))
	_debug = OptionButton.new()
	for n in OctaDebug.mode_names():
		_debug.add_item(n)
	_debug.tooltip_text = "Show how impostors are drawn, in the editor and in running scenes. Off costs nothing. Reset to Off when the plugin unloads."
	_debug.item_selected.connect(func(i: int) -> void: OctaDebug.set_mode(i as OctaDebug.Mode))
	add_child(_debug)

	add_child(HSeparator.new())
	add_child(_heading("Atlas"))
	_atlas_summary = _label()
	add_child(_atlas_summary)
	_info = _label()
	add_child(_info)
	EditorInterface.get_selection().selection_changed.connect(_queue_refresh)
	refresh.call_deferred()


func _label(text := "") -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 120
	return l


func _heading(text: String) -> Label:
	var l := _label(text)
	l.add_theme_color_override("font_color", EditorInterface.get_editor_theme().get_color("accent_color", "Editor"))
	return l


func _button(text: String, tip: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tip
	b.pressed.connect(action)
	return b


func _exit_tree() -> void:
	OctaDebug.set_mode(OctaDebug.Mode.OFF)


# --- Scrolling ---
func _ready() -> void:
	var scroll := get_parent() as ScrollContainer
	if scroll != null:
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
		scroll.follow_focus = true


# --- State ---
func _queue_refresh() -> void:
	if _refresh_pending:
		return
	_refresh_pending = true
	refresh.call_deferred()


func _cards() -> Array[Node3D]:
	var out: Array[Node3D] = []
	_group_counts.clear()
	for n in EditorInterface.get_selection().get_top_selected_nodes():
		if not n.is_inside_tree():
			continue
		var found: Array[Node3D] = []
		if n.has_meta(OctaAtlas.CARD_META):
			found.append(n)
		elif n is OctaImpostorGroup:
			found = n.cards()
			_group_counts[n.get_instance_id()] = found.size()
		elif n is Node3D:
			found = OctaLOD.find_cards_below(n)
		for c in found:
			if not out.has(c):
				out.append(c)
	return out


func refresh() -> void:
	_refresh_pending = false
	if not is_inside_tree():
		return
	var cards := _cards()
	var sel := EditorInterface.get_selection().get_top_selected_nodes().size()
	_selection.text = "Nothing selected." if sel == 0 else "%d node(s) selected, %d impostor card(s) found." % [sel, cards.size()]
	var groups: Array[OctaImpostorGroup] = _plugin._selected_groups()
	for b in _group_buttons:
		b.disabled = groups.is_empty()
	_group_info.text = _group_info_text(groups)
	for c in _batch:
		c.set("disabled", cards.is_empty())
	for b in _joins:
		b.disabled = cards.is_empty()
	_lod.editable = not cards.is_empty()
	_fade_margin.editable = not cards.is_empty()
	var card: OctaImpostor = null
	for c in cards:
		if c is OctaImpostor and c.atlas != null:
			card = c
			break
	var summary := _atlas_summary_text(_selected_atlases(cards))
	_atlas_summary.text = summary
	_atlas_summary.visible = not summary.is_empty()
	if card == null:
		_info.text = "Select a baked object or a card to see its atlas." if cards.is_empty() else "These cards were made with v1.0. Re-bake them to edit them here."
		return
	_quality.select(card.quality)
	_lod_mode.select(card.lod_mode)
	_setup_lod_spin(card.lod_mode)
	_lod.value = card.lod_distance if card.lod_mode == OctaLOD.LodMode.DISTANCE else card.screen_percent
	_fade.select(card.fade)
	_fade_margin.value = card.fade_margin
	_fade_mesh.button_pressed = card.fade_real_mesh
	_depth.button_pressed = card.atlas.write_depth
	_precise.button_pressed = card.atlas.precise_search
	_shadow_views.value = card.atlas.shadow_views
	_wind.value = card.wind_strength
	_info.text = _atlas_text(card.atlas)


func _group_info_text(groups: Array[OctaImpostorGroup]) -> String:
	_link_settings(groups)
	_group_summary.visible = not groups.is_empty()
	if groups.is_empty():
		_group_key = 0
		_group_text = ""
		_group_summary_line = ""
		_group_summary.text = ""
		return "No group selected. Add an OctaImpostorGroup node to bake objects with shared settings, then select it here."
	var key := _group_signature(groups)
	if key != _group_key:
		_group_key = key
		_group_text = "\n".join(groups.map(func(g: OctaImpostorGroup) -> String: return "Group %s: %d object(s), %d card(s) baked." % [g.name, g.target_nodes().size(), g.cards().size()]))
		_group_summary_line = _group_summary_text(groups)
	_group_summary.text = _group_summary_line
	return _group_text


func _group_summary_text(groups: Array[OctaImpostorGroup]) -> String:
	var lines := PackedStringArray()
	for i in mini(groups.size(), 2):
		var g := groups[i]
		var nodes := g.target_nodes()
		lines.append("%s: %s" % [g.name, g.effective_settings().describe(nodes.size(), nodes)])
	if groups.size() > 2:
		lines.append("and %d more selected group(s)" % (groups.size() - 2))
	return "\n".join(lines)


func _group_signature(groups: Array[OctaImpostorGroup]) -> int:
	var h := groups.size()
	for n in EditorInterface.get_selection().get_top_selected_nodes():
		h = hash([h, n.get_instance_id()])
	for g in groups:
		h = hash([h, g.get_instance_id(), g.settings.get_instance_id() if g.settings != null else 0, g.target_nodes().size(), _group_counts.get(g.get_instance_id(), -1)])
	return h


func _link_settings(groups: Array[OctaImpostorGroup]) -> void:
	var keep: Array[OctaBakeSettings] = []
	for g in groups:
		if g.settings != null:
			keep.append(g.settings)
			if not g.settings.changed.is_connected(_invalidate_group_info):
				g.settings.changed.connect(_invalidate_group_info)
	var old := _settings_links
	_settings_links = keep
	for s in old:
		if is_instance_valid(s) and not keep.has(s) and s.changed.is_connected(_invalidate_group_info):
			s.changed.disconnect(_invalidate_group_info)


func _invalidate_group_info() -> void:
	_group_key = 0
	_queue_refresh()


func _selected_atlases(cards: Array[Node3D]) -> Array[OctaAtlas]:
	var out: Array[OctaAtlas] = []
	for c in cards:
		if c is OctaImpostor and c.atlas != null and not out.has(c.atlas):
			out.append(c.atlas)
	return out


func _atlas_summary_text(atlases: Array[OctaAtlas]) -> String:
	if atlases.is_empty():
		return ""
	var total := 0
	var sides := {}
	var lo := 1 << 30
	var hi := 0
	for a in atlases:
		total += a.vram_bytes()
		var w := a.albedo.get_width() if a.albedo else 0
		var h := a.albedo.get_height() if a.albedo else 0
		sides["%dx%d" % [w, h]] = true
		lo = mini(lo, a.frame_resolution)
		hi = maxi(hi, a.frame_resolution)
	var px := "%d px per view" % lo if lo == hi else "%d-%d px per view" % [lo, hi]
	var mb := total / 1048576.0
	var amount := "%.1f MB" % mb if mb < 10.0 else "%.0f MB" % mb
	if atlases.size() == 1:
		return "1 atlas: %s, %s, about %s of video memory" % [sides.keys()[0], px, amount]
	return "%d atlases: %s, %s, about %s in total" % [atlases.size(), ", ".join(sides.keys()), px, amount]


func _atlas_text(a: OctaAtlas) -> String:
	var maps := PackedStringArray(["albedo", "normal+depth"])
	if a.orm:
		maps.append("ORM")
	elif a.format_version >= 4:
		maps.append("ORM skipped (constant materials)")
	if a.emission:
		maps.append("emission")
	if a.back_depth:
		maps.append("back layer")
	var w := a.albedo.get_width() if a.albedo else 0
	var h := a.albedo.get_height() if a.albedo else 0
	return "%s\nFormat version %d, %d object(s), %dx%d atlas, %d px per view, %d views each\nMaps: %s\nHalf-res material maps: %s\nWrite depth: %s, shadow views: %d, precise search: %s\nWind: %s\nAbout %.0f MB of video memory before compression" % [
		a.resource_path.get_file() if not a.resource_path.is_empty() else "(not saved)", a.format_version, a.object_count(), w, h, a.frame_resolution, a.grid_size * a.grid_size,
		", ".join(maps), "yes" if a.has_half_res_maps() else "no", "on" if a.write_depth else "off", a.shadow_views, "on" if a.precise_search else "off", _wind_text(a), a.vram_bytes() / 1048576.0]


func _wind_text(a: OctaAtlas) -> String:
	if not a.wind_active():
		return "off (normal shader)"
	var n := a.wind_counts()
	return "on (wind shader), %d card(s), %d joined group(s)" % [n.x, n.y]


# --- Batch edits ---
func _apply_quality() -> void:
	_set_all({quality = _quality.selected}, "Set Impostor Quality")


func _on_lod_mode(i: int) -> void:
	_setup_lod_spin(i)
	for c in _cards():
		if c is OctaImpostor:
			_lod.value = c.lod_distance if i == OctaLOD.LodMode.DISTANCE else c.screen_percent
			break


func _setup_lod_spin(mode: int) -> void:
	if mode == OctaLOD.LodMode.DISTANCE:
		_lod.min_value = 0.0
		_lod.max_value = 100000.0
		_lod.step = 0.5
		_lod.suffix = "m"
	else:
		_lod.min_value = 0.1
		_lod.max_value = 100.0
		_lod.step = 0.1
		_lod.suffix = "%"


func _apply_lod() -> void:
	var cards := _cards().filter(func(c: Node) -> bool: return c is OctaImpostor)
	if cards.is_empty():
		return
	var mode := _lod_mode.selected
	var ur: EditorUndoRedoManager = _plugin.get_undo_redo()
	ur.create_action("Set Impostor LOD")
	for c: OctaImpostor in cards:
		var dist: float = _lod.value if mode == OctaLOD.LodMode.DISTANCE else c.lod_distance
		var pct: float = _lod.value if mode == OctaLOD.LodMode.SCREEN_SIZE else c.screen_percent
		ur.add_do_method(c, "set_lod", mode, dist, pct)
		ur.add_undo_method(c, "set_lod", c.lod_mode, c.lod_distance, c.screen_percent)
	ur.commit_action()
	refresh()


func _apply_fade() -> void:
	_set_all({fade = _fade.selected, fade_margin = _fade_margin.value}, "Set Impostor Fade")


func _apply_fade_mesh() -> void:
	_set_all({fade_real_mesh = _fade_mesh.button_pressed}, "Set Impostor Real Mesh Fade")


func _apply_depth() -> void:
	_set_atlases("write_depth", _depth.button_pressed, "Set Impostor Depth Writing")


func _apply_precise() -> void:
	_set_atlases("precise_search", _precise.button_pressed, "Set Impostor Precise Search")


func _apply_shadow_views() -> void:
	_set_atlases("shadow_views", int(_shadow_views.value), "Set Impostor Shadow Views")


func _apply_wind() -> void:
	_set_all({wind_strength = _wind.value}, "Set Impostor Wind")


func _set_atlases(prop: String, value: Variant, action: String) -> void:
	var cards := _cards()
	var atlases: Array[OctaAtlas] = []
	for c in cards:
		if c is OctaImpostor and c.atlas != null and not atlases.has(c.atlas):
			atlases.append(c.atlas)
	if atlases.is_empty():
		return
	var ur: EditorUndoRedoManager = _plugin.get_undo_redo()
	ur.create_action(action, UndoRedo.MERGE_DISABLE, cards[0])
	for a in atlases:
		ur.add_do_property(a, prop, value)
		ur.add_do_method(self, "_save_atlas", a)
		ur.add_undo_property(a, prop, a.get(prop))
		ur.add_undo_method(self, "_save_atlas", a)
	ur.commit_action()
	refresh()


func _save_atlas(a: OctaAtlas) -> void:
	if a.resource_path.begins_with("res://") and not a.resource_path.contains("::"):
		ResourceSaver.save(a)


func _set_all(props: Dictionary, action: String) -> void:
	var cards := _cards().filter(func(c: Node) -> bool: return c is OctaImpostor)
	if cards.is_empty():
		return
	var ur: EditorUndoRedoManager = _plugin.get_undo_redo()
	ur.create_action(action)
	for c: OctaImpostor in cards:
		for prop: String in props:
			ur.add_do_property(c, prop, props[prop])
			ur.add_undo_property(c, prop, c.get(prop))
	ur.commit_action()
	refresh()


func _edit_shared() -> void:
	for c in _cards():
		if c is GeometryInstance3D and c.material_override != null:
			EditorInterface.edit_resource(c.material_override)
			return


func _join() -> void:
	_plugin.join_cards(_cards())


func _pack() -> void:
	_plugin.pack_atlases(_cards())


func _rebake() -> void:
	_plugin.rebake(_cards())


func _select_cards() -> void:
	_select(_cards())


func _select_sources() -> void:
	var out: Array[Node3D] = []
	for c in _cards():
		var src := c.get_node_or_null(c.get_meta(OctaLOD.SOURCE_META, NodePath(".."))) as Node3D
		if src != null and not out.has(src):
			out.append(src)
	_select(out)


func _select(nodes: Array[Node3D]) -> void:
	if nodes.is_empty():
		return
	var s := EditorInterface.get_selection()
	s.clear()
	for n in nodes:
		s.add_node(n)
