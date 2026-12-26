class_name HexesStage
extends VBoxContainer
## The spell book's stage for the Hexes section (PRD hexed-cards): the picked copy shown as it is and as it would be
## hexed, side by side over the cauldron, the Hex button with its price and the reason when it cannot be pressed.
## Presentation only: Hex emits [signal hex_requested] (the panel confirms, spends and hexes through [CardHexes]);
## [method play_flare] is the cauldron's flare after a hex.

## The Hex button was pressed for copy [param deck_index] at [param price] Obols.
signal hex_requested(deck_index: int, price: int)

const CARD_VIEW_SCENE: PackedScene = preload("res://core/ui/card_view.tscn")
const GLOW_SCENE: PackedScene = preload("res://core/ui/juice/glow_fx.tscn")

## Size of the two cards, as a fraction of [constant CardView.SIZE].
@export_range(0.3, 1.2, 0.01) var card_scale: float = 0.85
## Hex button text; %d is the price.
@export var hex_format: String = "Hex for %d Obols"
@export var already_hexed_text: String = "This copy is already hexed."
@export var nothing_picked_text: String = "Pick a card from the book."
@export_group("Flare")
@export_range(0.1, 3.0, 0.05) var flare_time: float = 1.1
@export var flare_color: Color = Color(0.78, 0.5, 1.0, 1.0)
@export var flare_gold: Color = Color(1.0, 0.85, 0.4, 1.0)
@export_group("")

var _index: int = -1
var _flare_tween: Tween = null
var _glow: GlowFx = null

@onready var _plain_holder: Control = %PlainHolder
@onready var _hexed_holder: Control = %HexedHolder
@onready var _arrow: Label = %Arrow
@onready var _cauldron: Cauldron = %HexCauldron
@onready var _status: Label = %StatusLabel
@onready var _hex_button: Button = %HexButton
@onready var _done_label: Label = %DoneLabel


func _ready() -> void:
	_hex_button.pressed.connect(_on_hex_pressed)
	EventBus.obols_changed.connect(func(_obols: int) -> void: refresh())
	EventBus.deck_changed.connect(refresh)
	# A card built while the stage is hidden has no layout yet: build again when it shows.
	visibility_changed.connect(func() -> void:
		if visible:
			refresh())
	_cauldron.pivot_offset = _cauldron.custom_minimum_size * 0.5
	refresh()


## Shows deck copy [param deck_index] (-1: none).
func show_copy(deck_index: int) -> void:
	_index = deck_index
	_done_label.text = ""
	refresh()


## The line under the Hex button (a hex was just made).
func set_done_text(text: String) -> void:
	_done_label.text = text


func hex_button() -> Button:
	return _hex_button


## The card drawn on the left (the copy as it is) and on the right (as it would be hexed); null when not shown.
func plain_card() -> CardData:
	return _card_of(_plain_holder)


func hexed_card() -> CardData:
	return _card_of(_hexed_holder)


func refresh() -> void:
	if not is_node_ready():
		return
	for holder: Control in [_plain_holder, _hexed_holder]:
		for child: Node in holder.get_children():
			holder.remove_child(child)
			child.queue_free()
	var deck: Array[CardData] = GameState.deck
	if _index < 0 or _index >= deck.size() or deck[_index] == null:
		_index = -1
		_arrow.visible = false
		_hex_button.disabled = true
		_hex_button.text = hex_format % CardHexes.next_price(deck)
		_status.text = nothing_picked_text
		return
	var card: CardData = deck[_index]
	var plain: CardData = CardHexes.base_of(card) if card.hexed else card
	var hexed: CardData = card if card.hexed else CardHexes.hexed_version(card)
	_put_card(_plain_holder, plain)
	_put_card(_hexed_holder, hexed)
	_arrow.visible = hexed != null
	var reason: String = CardHexes.block_reason(deck, _index, GameState.obols)
	_hex_button.disabled = not reason.is_empty()
	_hex_button.text = hex_format % CardHexes.next_price(deck)
	_hex_button.tooltip_text = reason
	_status.text = already_hexed_text if card.hexed else reason


## The cauldron flares purple and gold (the witch's magic through its green brew), with a glow around the hexed card, then settles.
func play_flare() -> void:
	if _flare_tween != null and _flare_tween.is_valid():
		_flare_tween.kill()
	if _glow != null and is_instance_valid(_glow):
		_glow.queue_free()
	_cauldron.pivot_offset = _cauldron.size * 0.5
	_glow = GLOW_SCENE.instantiate() as GlowFx
	_hexed_holder.add_child(_glow)
	_glow.fit_around(CardView.SIZE * card_scale)
	_glow.set_look(flare_gold, 1.0, 5.0)
	_glow.modulate.a = 0.0
	_flare_tween = create_tween().set_parallel(true)
	_flare_tween.tween_property(_cauldron, "modulate", flare_color * 1.8, flare_time * 0.3)
	_flare_tween.tween_property(_cauldron, "magic_mix", 1.0, flare_time * 0.3)
	_flare_tween.tween_property(_cauldron, "scale", Vector2.ONE * 1.18, flare_time * 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_flare_tween.tween_property(_glow, "modulate:a", 1.0, flare_time * 0.3)
	# chain() holds only for the next tweener; calling set_parallel after it would run the way back with the way up.
	_flare_tween.chain().tween_property(_cauldron, "modulate", Color.WHITE, flare_time * 0.7)
	_flare_tween.tween_property(_cauldron, "magic_mix", 0.0, flare_time * 0.7)
	_flare_tween.tween_property(_cauldron, "scale", Vector2.ONE, flare_time * 0.7)
	_flare_tween.tween_property(_glow, "modulate:a", 0.0, flare_time * 0.7)
	_flare_tween.chain().tween_callback(func() -> void:
		if _glow != null and is_instance_valid(_glow):
			_glow.queue_free())


func _on_hex_pressed() -> void:
	if _index >= 0:
		hex_requested.emit(_index, CardHexes.next_price(GameState.deck))


func _put_card(holder: Control, card: CardData) -> void:
	holder.custom_minimum_size = CardView.SIZE * card_scale
	if card == null:
		return
	var view: CardView = CARD_VIEW_SCENE.instantiate() as CardView
	view.card = card
	holder.add_child(DeckPicker.wrap_scaled(view, card_scale))
	_settle(view)


## A card built while the stage was hidden keeps a stale minimum height (its text wrapped at no width): once the
## layout has run, ask for the card's size again.
func _settle(view: CardView) -> void:
	await get_tree().process_frame
	if is_instance_valid(view):
		view.size = CardView.SIZE


func _card_of(holder: Control) -> CardData:
	for child: Node in holder.find_children("*", "CardView", true, false):
		return (child as CardView).card
	return null
