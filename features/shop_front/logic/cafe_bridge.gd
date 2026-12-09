class_name CafeBridge
extends RefCounted
## Connects a [CafeSession] to GameState (ADR live-cafe-session-replaces-the-pre-resolved-shop-opening), so the
## session itself stays node-free and autoload-free: [method start] builds today's session from GameState and marks
## the day's session as held; [method apply] records each event's Obols, popularity and stock change through
## [method DayCycle.record_shop_entry] (the shop log the morning summary reads).


## Opens today's shop session with [param seat_count] chairs in the room (the placed cafe tables' seats; ignored
## without Open Cafe): today's stock, the orders not collected yet, the current popularity and settings, the drinks
## unlocked by owned upgrades ([method DayCycle.unlocked_drinks], stage 5 drink bubbles), seeded by the world seed and
## the day. Returns null (and changes nothing) when the shop is not available today
## ([method DayCycle.shop_available]).
static func start(seat_count: int) -> CafeSession:
	if not DayCycle.begin_shop_session():
		return null
	var cafe: bool = BakeryModifiers.current().cafe_tables
	var session := CafeSession.new(DayCycle.bakery_settings(), DayCycle.book(), GameState.popularity,
			GameState.crafted_goods.duplicate(), DayCycle.uncollected_orders(), cafe, seat_count if cafe else 0,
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
