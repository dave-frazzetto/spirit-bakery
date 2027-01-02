@tool
class_name CoinIcon
extends Control
## An Obol: the coin of the UI set at its own size (36x36) in the middle of this control, never scaled.

const COIN: Texture2D = preload("res://data/ui/ui_set/icons/coin.tres")


func _get_minimum_size() -> Vector2:
	return COIN.get_size()


func _draw() -> void:
	draw_texture(COIN, ((size - COIN.get_size()) * 0.5).floor())
