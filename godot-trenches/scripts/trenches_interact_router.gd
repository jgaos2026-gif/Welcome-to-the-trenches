extends Node
class_name TrenchesInteractRouter

@export var shop_doors: Array[ShopInteriorController] = []
@export var shopkeepers: Array[ShopkeeperNPC] = []
@export var vehicle_interactor: GtaVehicleInteractor
@export var player_body: CharacterBody3D
@export var talk_range: float = 2.6

func trigger_interact() -> void :
	for keeper in shopkeepers:
		if keeper and keeper.is_talking:
			keeper.try_talk()
			return

	for door in shop_doors:
		if door and door.try_interact():
			return

	if player_body:
		var best_keeper: ShopkeeperNPC = null
		var best_dist: = talk_range
		for keeper in shopkeepers:
			if keeper and keeper.is_visible_in_tree():
				var d: = player_body.global_position.distance_to(keeper.global_position)
				if d <= best_dist:
					best_dist = d
					best_keeper = keeper
		if best_keeper:
			best_keeper.open_dialogue()
			return

	if vehicle_interactor and vehicle_interactor.has_method("_unhandled_input"):
		var ev: = InputEventKey.new()
		ev.keycode = KEY_E
		ev.pressed = true
		vehicle_interactor._unhandled_input(ev)
