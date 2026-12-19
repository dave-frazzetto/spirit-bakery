class_name ShopScene
extends PerkScene
## The bone shop (PRD `bone-shop`): the giant blind spirit, hanging in chains, sells cards and removes
## cards for bones. Unlike the other perks it is never used up: the witch may buy and remove as long as her
## bones last, and talk to the spirit again before leaving. Opening announces [constant StoryTriggers.SHOP_OPENED]:
## the spirit's greeting is a story beat (once per shop node per run).
## Rules live in [ShopSession]; prices in [ShopSettings].

const OFFER_VIEW_SCENE: PackedScene = preload("res://features/dungeon/perks/shop_offer_view.tscn")

@export var settings: ShopSettings
## Lines the spirit says after a sale or a removal (the plural is deliberate: the spirit is "we").
@export var sale_lines: Array[String] = [
	"We hear the bones clatter. Good. Take it.",
	"A fair trade. We are always fair.",
	"It is yours now. Use it well, or do not. We will not see.",
]
@export var removal_lines: Array[String] = [
	"We take it. It will not trouble you again.",
	"Gone. We keep it with the others.",
]

@onready var _stock_row: HBoxContainer = %StockRow
@onready var _picker: DeckPicker = %DeckPicker
@onready var _bones_label: Label = %BonesLabel
@onready var _message_label: Label = %MessageLabel
@onready var _confirm_panel: Control = %ConfirmPanel
@onready var _confirm_label: Label = %ConfirmLabel
@onready var _confirm_button: Button = %ConfirmButton
@onready var _cancel_button: Button = %CancelButton
@onready var _leave_button: Button = %LeaveButton
@onready var _reroll_button: Button = %RerollButton

var session: ShopSession
## Deck index waiting for the removal confirmation, -1 when none.
var pending_removal: int = -1
var _line: int = 0


func _setup() -> void:
	var pool: RewardPool = run.map.reward_pool if run.map != null else null
	var node: MapNodeData = run.get_current_node()
	session = ShopSession.new(run, settings, pool, run.current_node_id, node.level if node != null else 1)
	_picker.card_picked.connect(func(index: int, _card: CardData) -> void: select_removal(index))
	_confirm_button.pressed.connect(confirm_removal)
	_cancel_button.pressed.connect(cancel_removal)
	_leave_button.pressed.connect(leave)
	_reroll_button.pressed.connect(reroll)
	_message_label.text = "\"Bones for cards. Bones to forget a card. We are not a threat... unless we need to be.\""
	_refresh()
	if StoryDirector.select(StoryTriggers.SHOP_OPENED, story_context).is_empty():
		return
	_busy = true
	_leave_button.disabled = true
	await StoryDirector.fire(StoryTriggers.SHOP_OPENED, story_context)
	if not is_inside_tree():
		return
	_busy = false
	_refresh()


func _prepare_standalone_run() -> void:
	run.add_bones(80)
	run.map = MapBuilder.build(load(MapGenerationSettings.DEFAULT_PATH) as MapGenerationSettings, 1).map
	run.current_node_id = &"standalone_shop"


## Buys the card at [param index] of the shelf. Returns the card, or null when it was not bought.
func buy(index: int) -> CardData:
	var card: CardData = session.buy(index)
	if card != null:
		_say(sale_lines, "%s joins your deck." % card.display_name)
		# The bones left may no longer pay for a removal waiting to be confirmed.
		if not session.can_remove():
			pending_removal = -1
		# Deferred: the Buy button that called this is part of the shelf being rebuilt.
		_refresh.call_deferred()
	return card


## Spends a free reroll (Keen Eye) on a new stock. False when the run has none left.
func reroll() -> bool:
	if _busy or not session.reroll():
		return false
	_message_label.text = "\"New wares, then. Try again.\""
	SaveGame.save_soon(&"reroll")
	_refresh()
	return true


## Asks for confirmation to remove the deck card at [param index].
func select_removal(index: int) -> void:
	if not session.can_remove() or index < 0 or index >= run.deck.size():
		return
	pending_removal = index
	_refresh()


func cancel_removal() -> void:
	pending_removal = -1
	_refresh()


func confirm_removal() -> bool:
	if pending_removal < 0:
		return false
	var card: CardData = run.deck[pending_removal]
	if not session.remove(pending_removal):
		return false
	pending_removal = -1
	_say(removal_lines, "%s is gone from your deck." % card.display_name)
	_refresh()
	return true


func get_stock() -> Array[CardData]:
	return session.get_stock()


func _say(lines: Array[String], fact: String) -> void:
	var line: String = lines[_line % lines.size()] if not lines.is_empty() else ""
	_line += 1
	_message_label.text = "%s  \"%s\"" % [fact, line]


func _refresh() -> void:
	_bones_label.text = "Bones: %d" % run.bones
	for child: Node in _stock_row.get_children():
		_stock_row.remove_child(child)
		child.queue_free()
	var stock: Array[CardData] = session.get_stock()
	for i: int in stock.size():
		var view: ShopOfferView = OFFER_VIEW_SCENE.instantiate()
		_stock_row.add_child(view)
		view.setup(stock[i], session.price_at(i), session.can_buy(i))
		view.buy_pressed.connect(buy.bind(i))
	if stock.is_empty():
		var sold_out := Label.new()
		sold_out.text = "Sold out. \"We have nothing more for you.\""
		sold_out.theme_type_variation = TextStyle.label_type(TextStyle.Role.BUTTON)
		_stock_row.add_child(sold_out)
	var disabled: Array[int] = []
	if not session.can_remove():
		for i: int in run.deck.size():
			disabled.append(i)
	_picker.set_cards(run.deck, disabled)
	if pending_removal >= 0:
		_picker.set_selected([pending_removal])
	if not run.can_remove_card():
		_picker.title = "Remove a card: you must keep at least %d" % run.min_deck_size
	else:
		_picker.title = "Remove a card: %d bones" % session.removal_price()
	_confirm_panel.visible = pending_removal >= 0
	if pending_removal >= 0:
		_confirm_label.text = "Give %s to the spirit for %d bones?" % [run.deck[pending_removal].display_name, session.removal_price()]
	_leave_button.disabled = _busy
	_reroll_button.visible = run.has_rerolls()
	_reroll_button.disabled = _busy or not session.can_reroll()
	_reroll_button.text = "Reroll stock (%d left)" % run.rerolls_left()
