class_name CafeBridge
extends RefCounted
## Connects the shop front's rules to GameState (ADRs live-cafe-session-replaces-the-pre-resolved-shop-opening,
## cafe-session-is-a-fixed-time-window), so [CafeSession] and [OrderPickup] stay node-free and autoload-free:
## [method order_pickup] decides today's order spirits on entry, [method start] builds today's cafe session from
## GameState and marks the day's session as held; [method apply] records each event's Obols, popularity and stock change through
## [method DayCycle.record_shop_entry] (the shop log the morning summary reads).


## The order spirits who come when the witch enters the shop front: once Pastry Time is done
## ([member GameState.shop_open]), every order not collected yet, resolved against today's stock
## ([method OrderPickup.resolve]). Empty before Pastry Time or once every order was collected. Nothing is recorded
## here: pass each outcome to [method apply_one] (the shop front does it when the spirit reaches the counter).
static func order_pickup() -> Array[CafeSession.Event]:
	if not GameState.shop_open:
		return [] as Array[CafeSession.Event]
	return OrderPickup.resolve(DayCycle.uncollected_orders(), GameState.crafted_goods, GameState.popularity,
			DayCycle.bakery_settings())


## True when the witch can open the cafe at the sign now: Open Cafe owned and today's session available
## ([method DayCycle.shop_available]: Pastry Time done, not held yet).
static func can_start() -> bool:
	return BakeryModifiers.current().cafe_tables and DayCycle.shop_available()


## Opens today's cafe session with [param seat_count] chairs in the room (the placed cafe tables' seats): today's
## stock, the current popularity and settings (its time window and pace), the drinks unlocked by owned upgrades
## ([method DayCycle.unlocked_drinks], stage 5 drink bubbles), seeded by the world seed and the day. Returns null (and
## changes nothing) when it cannot open ([method can_start]).
static func start(seat_count: int) -> CafeSession:
	if not can_start() or not DayCycle.begin_shop_session():
		return null
	var session := CafeSession.new(DayCycle.bakery_settings(), DayCycle.book(), GameState.popularity,
			GameState.crafted_goods.duplicate(), seat_count,
			hash([GameState.world_seed, GameState.day, "cafe", DayCycle.collected_order_indices().size()]),
			DayCycle.unlocked_drinks())
	var orders_cfg: OrdersConfig = DayCycle.orders_config()
	session.guest_names = orders_cfg.customer_names.duplicate()
	session.guest_colors = orders_cfg.customer_colors.duplicate()
	return session


## Records every event of [param events] that moves Obols, popularity or stock (orders collected or failed, bubbles
## served, failed or expired, pastries and drinks alike, the happy bonus) into GameState. Call it with what every session call returns.
static func apply(events: Array[CafeSession.Event]) -> void:
	for event: CafeSession.Event in events:
		apply_one(event)


## Records [param event] into GameState (see [method apply]); returns the shop log entry, null when it changes nothing.
static func apply_one(event: CafeSession.Event) -> ShopCustomer:
	if event == null:
		return null
	return DayCycle.record_shop_entry(event.to_shop_entry())
