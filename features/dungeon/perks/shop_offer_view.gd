class_name ShopOfferView
extends VBoxContainer
## One card on the bone shop's shelf: the card and a Buy button with its price. Presents only;
## the shop listens to [signal buy_pressed].

signal buy_pressed

@onready var _card_view: CardView = %CardView
@onready var _buy_button: Button = %BuyButton


func _ready() -> void:
	_buy_button.pressed.connect(func() -> void: buy_pressed.emit())


func setup(card: CardData, price: int, affordable: bool) -> void:
	_card_view.card = card
	_card_view.dimmed = not affordable
	_buy_button.text = "Buy: %d bones" % price
	_buy_button.disabled = not affordable
