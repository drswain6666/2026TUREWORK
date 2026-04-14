## 死亡演出专用 UI 层：黑幕 + 延后出现的死亡文案（上浮后保持显示，直至 [method hide_overlay]）。
class_name PlayerDeathSequenceOverlay
extends Node

@export var blackout_layer: CanvasLayer
@export var blackout_rect: ColorRect
@export var text_layer: CanvasLayer
@export var death_text_label: Label
@export_range(0.1, 3.0, 0.05) var death_text_anim_duration: float = 1.05
@export var death_text_rise_pixels: float = 120.0

var _death_text_base_position: Vector2 = Vector2.ZERO
var _death_text_base_modulate: Color = Color.WHITE
var _death_text_tween: Tween = null


func _ready() -> void:
	if death_text_label:
		_death_text_base_position = death_text_label.position
		_death_text_base_modulate = death_text_label.modulate
	hide_overlay()


func show_overlay(text: String = "死亡") -> void:
	if blackout_layer:
		blackout_layer.visible = true
	if blackout_rect:
		blackout_rect.visible = true
	if text_layer:
		text_layer.visible = true
	if death_text_label:
		_stop_death_text_tween()
		death_text_label.text = text
		death_text_label.position = _death_text_base_position
		death_text_label.modulate = Color(
			_death_text_base_modulate.r,
			_death_text_base_modulate.g,
			_death_text_base_modulate.b,
			1.0
		)
		death_text_label.visible = false


func set_death_text_visible(show_text: bool) -> void:
	if death_text_label == null:
		return
	if not show_text:
		_stop_death_text_tween()
		death_text_label.visible = false
		return
	_play_death_text_anim()


func hide_overlay() -> void:
	_stop_death_text_tween()
	if blackout_layer:
		blackout_layer.visible = false
	if blackout_rect:
		blackout_rect.visible = false
	if text_layer:
		text_layer.visible = false
	if death_text_label:
		death_text_label.visible = false


func _play_death_text_anim() -> void:
	_stop_death_text_tween()
	if death_text_label == null:
		return
	death_text_label.visible = true
	death_text_label.position = _death_text_base_position
	death_text_label.modulate = Color(
		_death_text_base_modulate.r,
		_death_text_base_modulate.g,
		_death_text_base_modulate.b,
		1.0
	)
	_death_text_tween = create_tween()
	## 死亡演出期间 [member Engine.time_scale] 会拉慢全局时间；此处用真实时间驱动上浮，避免与其它定时竞态。
	_death_text_tween.set_ignore_time_scale(true)
	_death_text_tween.tween_property(
		death_text_label,
		"position:y",
		_death_text_base_position.y - death_text_rise_pixels,
		death_text_anim_duration
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_death_text_tween.finished.connect(_on_death_text_anim_finished, CONNECT_ONE_SHOT)


func _on_death_text_anim_finished() -> void:
	## 定格在终点：保持可见与不透明，由 [method hide_overlay] / 下一段演出统一收起。
	if death_text_label:
		death_text_label.modulate = Color(
			_death_text_base_modulate.r,
			_death_text_base_modulate.g,
			_death_text_base_modulate.b,
			1.0
		)
	_death_text_tween = null


func _stop_death_text_tween() -> void:
	if _death_text_tween and is_instance_valid(_death_text_tween):
		_death_text_tween.kill()
	_death_text_tween = null
