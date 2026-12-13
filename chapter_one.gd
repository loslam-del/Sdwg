extends Node
## San Vero Chapter One: a self-contained phone, rent contract and settings UI.
## Runs inside the existing Godot 4.3 scene. The original game's assets are untouched.

const SAVE_PATH := "user://chapter_one.json"
const RENT_PRICE := 1000
const DAY_LENGTH := 360.0
const TOTAL_DAYS := 3

var game
var time_left := DAY_LENGTH * TOTAL_DAYS
var rent_paid := false
var overdue := false
var sound_enabled := true
var camera_sensitivity := 1.0
var phone_visible := false
var settings_visible := false
var phone: Control
var settings: Control
var phone_button: Button
var rent_status: Label
var clock_status: Label
var wallet_status: Label
var mission_status: Label
var map_status: Label
var toast: Label
var toast_timer := 0.0
var save_timer := 0.0

func setup(world) -> void:
    game = world
    _read_save()
    _build_ui()
    _update_display()

func _process(delta: float) -> void:
    if game == null:
        return
    if toast_timer > 0.0:
        toast_timer -= delta
        if toast_timer <= 0.0:
            toast.text = ""
    if not game.playing or phone_visible or settings_visible:
        return
    if not rent_paid and time_left > 0.0:
        time_left = maxf(0.0, time_left - delta)
        if time_left <= 0.0:
            overdue = true
            _announce("Срок оплаты истёк! Открой телефон и погаси долг.")
            _write_save()
    save_timer += delta
    if save_timer >= 20.0:
        save_timer = 0.0
        _write_save()
    _update_display()

func _style(bg: Color, outline: Color, radius: int = 12) -> StyleBoxFlat:
    var s := StyleBoxFlat.new()
    s.bg_color = bg
    s.border_color = outline
    s.set_border_width_all(2)
    s.set_corner_radius_all(radius)
    s.content_margin_left = 10.0
    s.content_margin_right = 10.0
    return s

func _panel(parent: Control, pos: Vector2, dimensions: Vector2, color: Color) -> Panel:
    var panel := Panel.new()
    parent.add_child(panel)
    panel.position = pos
    panel.size = dimensions
    panel.add_theme_stylebox_override("panel", _style(color, Color("#455954")))
    return panel

func _label(parent: Control, caption: String, pos: Vector2, font_size: int, color: Color = Color("#d6e9dc")) -> Label:
    var label := Label.new()
    parent.add_child(label)
    label.text = caption
    label.position = pos
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", color)
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return label

func _button(parent: Control, caption: String, pos: Vector2, dimensions: Vector2, callback: Callable) -> Button:
    var b := Button.new()
    parent.add_child(b)
    b.text = caption
    b.position = pos
    b.size = dimensions
    b.focus_mode = Control.FOCUS_NONE
    b.add_theme_font_size_override("font_size", 20)
    b.add_theme_color_override("font_color", Color("#e0f9e6"))
    b.add_theme_stylebox_override("normal", _style(Color("#172923"), Color("#547c69")))
    b.add_theme_stylebox_override("hover", _style(Color("#254a3a"), Color("#9fc9a9")))
    b.add_theme_stylebox_override("pressed", _style(Color("#366a4b"), Color("#b5f2c3")))
    b.pressed.connect(callback)
    return b

func _build_ui() -> void:
    var canvas: CanvasLayer = game.hud.get_parent()
    phone_button = _button(game.hud, "ТЕЛЕФОН", Vector2(845, 20), Vector2(165, 60), Callable(self, "open_phone"))
    _button(game.menu, "НАСТРОЙКИ", Vector2(535, 490), Vector2(280, 75), Callable(self, "open_settings"))
    var root := Control.new()
    canvas.add_child(root)
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    clock_status = _label(root, "", Vector2(440, 16), 19, Color("#e2f5c2"))
    toast = _label(root, "", Vector2(290, 90), 22, Color("#f9d79b"))
    phone = Control.new()
    canvas.add_child(phone)
    phone.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var shade := ColorRect.new()
    phone.add_child(shade)
    shade.color = Color(0.005, 0.015, 0.015, 0.82)
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _panel(phone, Vector2(248, 32), Vector2(783, 650), Color("#101b1a"))
    _label(phone, "S A N  V E R O    /    MOBILE OS", Vector2(284, 59), 30, Color("#b0edc0"))
    _label(phone, "SV / 01     ГОРОДСКАЯ СЕТЬ", Vector2(287, 107), 18, Color("#719f8f"))
    _button(phone, "ЗАКРЫТЬ  X", Vector2(833, 64), Vector2(166, 51), Callable(self, "close_phone"))
    _panel(phone, Vector2(284, 152), Vector2(711, 156), Color("#182b28"))
    _label(phone, "СЧЁТ ЗА ЖИЛЬЁ", Vector2(304, 171), 25)
    rent_status = _label(phone, "", Vector2(304, 213), 21, Color("#f3d9a8"))
    _button(phone, "ОПЛАТИТЬ $1000", Vector2(734, 231), Vector2(235, 57), Callable(self, "pay_rent"))
    _panel(phone, Vector2(284, 325), Vector2(711, 224), Color("#152522"))
    _label(phone, "ЗАДАНИЯ  /  РАЙОН 01", Vector2(305, 344), 24)
    mission_status = _label(phone, "", Vector2(305, 392), 20)
    map_status = _label(phone, "", Vector2(305, 471), 18, Color("#91c3ac"))
    wallet_status = _label(phone, "", Vector2(303, 567), 24, Color("#f2da9a"))
    _button(phone, "СОХРАНИТЬ", Vector2(779, 566), Vector2(210, 57), Callable(self, "save_now"))
    _label(phone, "Оффлайн • звонки и внешние сайты недоступны", Vector2(302, 636), 16, Color("#6a9084"))
    phone.hide()

    settings = Control.new()
    canvas.add_child(settings)
    settings.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var settings_bg := ColorRect.new()
    settings.add_child(settings_bg)
    settings_bg.color = Color(0.01, 0.025, 0.027, 0.92)
    settings_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _panel(settings, Vector2(300, 103), Vector2(675, 500), Color("#162521"))
    _label(settings, "СИСТЕМА  /  НАСТРОЙКИ", Vector2(343, 143), 32, Color("#c1ebc3"))
    _button(settings, "НАЗАД", Vector2(754, 147), Vector2(175, 56), Callable(self, "close_settings"))
    _label(settings, "Чувствительность камеры", Vector2(343, 255), 23)
    var sens := HSlider.new()
    settings.add_child(sens)
    sens.position = Vector2(350, 301)
    sens.size = Vector2(550, 45)
    sens.min_value = 0.4
    sens.max_value = 2.0
    sens.step = 0.1
    sens.value = camera_sensitivity
    sens.value_changed.connect(_change_sensitivity)
    _label(settings, "Звук", Vector2(343, 383), 23)
    var mute := CheckButton.new()
    settings.add_child(mute)
    mute.text = "ВКЛЮЧЕН"
    mute.position = Vector2(525, 379)
    mute.size = Vector2(220, 54)
    mute.button_pressed = sound_enabled
    mute.toggled.connect(_toggle_sound)
    _label(settings, "Управление: WASD / мышь или сенсорный экран", Vector2(343, 495), 18)
    settings.hide()

func _change_sensitivity(value: float) -> void:
    camera_sensitivity = value
    _write_save()

func _toggle_sound(value: bool) -> void:
    sound_enabled = value
    AudioServer.set_bus_mute(0, not value)
    _write_save()

func open_phone() -> void:
    if not game.playing:
        return
    phone_visible = true
    game.playing = false
    game.firing = false
    game.move_axis = Vector2.ZERO
    _update_display()
    phone.show()

func close_phone() -> void:
    phone_visible = false
    phone.hide()
    if not game.menu.visible and not settings_visible:
        game.playing = true

func open_settings() -> void:
    game.playing = false
    game.firing = false
    settings_visible = true
    settings.show()

func close_settings() -> void:
    settings_visible = false
    settings.hide()
    if not game.menu.visible and not phone_visible:
        game.playing = true

func _announce(message: String) -> void:
    toast.text = message
    toast_timer = 5.0

func pay_rent() -> void:
    if rent_paid:
        _announce("Квитанция уже оплачена.")
        return
    if game.money < RENT_PRICE:
        _announce("Недостаточно денег. Нужно ещё $%d." % [RENT_PRICE - game.money])
        return
    game.money -= RENT_PRICE
    rent_paid = true
    overdue = false
    if game.mission_index >= 6:
        game.story_complete = true
    game._set_target()
    game._save_game()
    _write_save()
    _announce("Квитанция оплачена. Дом остаётся вашим!")
    _update_display()

func save_now() -> void:
    game._save_game()
    _write_save()
    _announce("Игра сохранена.")

func _remaining_text() -> String:
    if rent_paid:
        return "ОПЛАЧЕНО"
    if overdue:
        return "ПРОСРОЧЕНО"
    var d := int(ceil(time_left / DAY_LENGTH))
    var seconds := int(ceil(time_left))
    var minutes := (seconds % int(DAY_LENGTH)) / 60
    return "ОСТАЛОСЬ %d ДН. / %02d МИН." % [d, int(minutes)]

func _update_display() -> void:
    if game == null or rent_status == null:
        return
    rent_status.text = "$1000  •  " + _remaining_text()
    clock_status.text = "ЖИЛЬЁ / " + _remaining_text()
    wallet_status.text = "БАЛАНС: $%d" % game.money
    if game.story_complete:
        mission_status.text = "Пролог завершён. Свободная прогулка."
    elif game.mission_index >= 6:
        mission_status.text = "7 / 7  •  Оплати счёт за дом через телефон."
    else:
        mission_status.text = "%d / 7  •  %s" % [game.mission_index + 1, game.story_notes[game.mission_index]]
    var here: Vector3 = game.player.position
    map_status.text = "КАРТА: РАЙОН 01 / X %.0f   Z %.0f\nДОМ: X 21  Z 22  •  Цель отмечена в HUD" % [here.x, here.z]

func reset() -> void:
    time_left = DAY_LENGTH * TOTAL_DAYS
    rent_paid = false
    overdue = false
    save_timer = 0.0
    _write_save()
    _update_display()

func _write_save() -> void:
    var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
    if f:
        f.store_string(JSON.stringify({
            "seconds_left": time_left,
            "rent_paid": rent_paid,
            "overdue": overdue,
            "sound": sound_enabled,
            "sensitivity": camera_sensitivity
        }))

func _read_save() -> void:
    if not FileAccess.file_exists(SAVE_PATH):
        return
    var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
    if not (data is Dictionary):
        return
    time_left = clampf(float(data.get("seconds_left", DAY_LENGTH * TOTAL_DAYS)), 0.0, DAY_LENGTH * TOTAL_DAYS)
    rent_paid = bool(data.get("rent_paid", false))
    overdue = bool(data.get("overdue", false))
    sound_enabled = bool(data.get("sound", true))
    camera_sensitivity = clampf(float(data.get("sensitivity", 1.0)), 0.4, 2.0)
    AudioServer.set_bus_mute(0, not sound_enabled)
