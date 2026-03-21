## 音频设置服务
##
## 统一管理总线音量/静音，并持久化到 user://audio_settings.cfg。
## Autoload 注册名为 `AudioSettings`（见 project.godot）。
extends Node

const SETTINGS_PATH: String = "user://audio_settings.cfg"
const SETTINGS_SECTION: String = "audio"

const BUS_MASTER: StringName = &"Master"
const BUS_MUSIC: StringName = &"music"
const BUS_SFX: StringName = &"sfx"
const BUS_UI: StringName = &"ui"

const KEY_MASTER_VOLUME_DB: String = "master_volume_db"
const KEY_MUSIC_VOLUME_DB: String = "music_volume_db"
const KEY_SFX_VOLUME_DB: String = "sfx_volume_db"
const KEY_UI_VOLUME_DB: String = "ui_volume_db"
const KEY_MASTER_MUTE: String = "master_mute"
const KEY_MUSIC_MUTE: String = "music_mute"
const KEY_SFX_MUTE: String = "sfx_mute"
const KEY_UI_MUTE: String = "ui_mute"

const DEFAULT_VOLUME_DB: float = 0.0
const DEFAULT_MUTE: bool = false

var _config: ConfigFile = ConfigFile.new()


func _ready() -> void:
	load_settings()


func load_settings() -> void:
	var err: Error = _config.load(SETTINGS_PATH)
	if err != OK:
		_config.clear()

	_apply_volume(BUS_MASTER, _read_float(KEY_MASTER_VOLUME_DB, DEFAULT_VOLUME_DB))
	_apply_volume(BUS_MUSIC, _read_float(KEY_MUSIC_VOLUME_DB, DEFAULT_VOLUME_DB))
	_apply_volume(BUS_SFX, _read_float(KEY_SFX_VOLUME_DB, DEFAULT_VOLUME_DB))
	_apply_volume(BUS_UI, _read_float(KEY_UI_VOLUME_DB, DEFAULT_VOLUME_DB))

	_apply_mute(BUS_MASTER, _read_bool(KEY_MASTER_MUTE, DEFAULT_MUTE))
	_apply_mute(BUS_MUSIC, _read_bool(KEY_MUSIC_MUTE, DEFAULT_MUTE))
	_apply_mute(BUS_SFX, _read_bool(KEY_SFX_MUTE, DEFAULT_MUTE))
	_apply_mute(BUS_UI, _read_bool(KEY_UI_MUTE, DEFAULT_MUTE))


func set_master_volume_db(volume_db: float) -> void:
	_set_volume(BUS_MASTER, KEY_MASTER_VOLUME_DB, volume_db)


func set_music_volume_db(volume_db: float) -> void:
	_set_volume(BUS_MUSIC, KEY_MUSIC_VOLUME_DB, volume_db)


func set_sfx_volume_db(volume_db: float) -> void:
	_set_volume(BUS_SFX, KEY_SFX_VOLUME_DB, volume_db)


func set_ui_volume_db(volume_db: float) -> void:
	_set_volume(BUS_UI, KEY_UI_VOLUME_DB, volume_db)


func set_master_mute(muted: bool) -> void:
	_set_mute(BUS_MASTER, KEY_MASTER_MUTE, muted)


func set_music_mute(muted: bool) -> void:
	_set_mute(BUS_MUSIC, KEY_MUSIC_MUTE, muted)


func set_sfx_mute(muted: bool) -> void:
	_set_mute(BUS_SFX, KEY_SFX_MUTE, muted)


func set_ui_mute(muted: bool) -> void:
	_set_mute(BUS_UI, KEY_UI_MUTE, muted)


func get_master_volume_db() -> float:
	return _get_volume(BUS_MASTER)


func get_music_volume_db() -> float:
	return _get_volume(BUS_MUSIC)


func get_sfx_volume_db() -> float:
	return _get_volume(BUS_SFX)


func get_ui_volume_db() -> float:
	return _get_volume(BUS_UI)


func is_master_muted() -> bool:
	return _is_muted(BUS_MASTER)


func is_music_muted() -> bool:
	return _is_muted(BUS_MUSIC)


func is_sfx_muted() -> bool:
	return _is_muted(BUS_SFX)


func is_ui_muted() -> bool:
	return _is_muted(BUS_UI)


func _set_volume(bus_name: StringName, key: String, volume_db: float) -> void:
	_apply_volume(bus_name, volume_db)
	_config.set_value(SETTINGS_SECTION, key, volume_db)
	_save_settings()


func _set_mute(bus_name: StringName, key: String, muted: bool) -> void:
	_apply_mute(bus_name, muted)
	_config.set_value(SETTINGS_SECTION, key, muted)
	_save_settings()


func _apply_volume(bus_name: StringName, volume_db: float) -> void:
	var bus_idx: int = AudioServer.get_bus_index(bus_name)
	if bus_idx == -1:
		push_warning("AudioSettings: 音频总线不存在，跳过设置: %s" % bus_name)
		return
	AudioServer.set_bus_volume_db(bus_idx, volume_db)


func _apply_mute(bus_name: StringName, muted: bool) -> void:
	var bus_idx: int = AudioServer.get_bus_index(bus_name)
	if bus_idx == -1:
		push_warning("AudioSettings: 音频总线不存在，跳过设置: %s" % bus_name)
		return
	AudioServer.set_bus_mute(bus_idx, muted)


func _get_volume(bus_name: StringName) -> float:
	var bus_idx: int = AudioServer.get_bus_index(bus_name)
	if bus_idx == -1:
		return DEFAULT_VOLUME_DB
	return AudioServer.get_bus_volume_db(bus_idx)


func _is_muted(bus_name: StringName) -> bool:
	var bus_idx: int = AudioServer.get_bus_index(bus_name)
	if bus_idx == -1:
		return DEFAULT_MUTE
	return AudioServer.is_bus_mute(bus_idx)


func _save_settings() -> void:
	var err: Error = _config.save(SETTINGS_PATH)
	if err != OK:
		push_warning("AudioSettings: 保存音频设置失败，错误码=%d" % int(err))


func _read_float(key: String, default_value: float) -> float:
	var value: Variant = _config.get_value(SETTINGS_SECTION, key, default_value)
	if typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT:
		return float(value)
	return default_value


func _read_bool(key: String, default_value: bool) -> bool:
	var value: Variant = _config.get_value(SETTINGS_SECTION, key, default_value)
	if typeof(value) == TYPE_BOOL:
		return bool(value)
	return default_value
