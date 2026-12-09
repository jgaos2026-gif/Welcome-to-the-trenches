class_name GameData
extends RefCounted





const START_CASH: = 500
const GAME_START: = {"year": 2015, "month": 6, "day": 1, "hour": 8, "minute": 0}
const GAME_END: = {"year": 2016, "month": 1, "day": 1, "hour": 0, "minute": 0}
const CTA_FARE: = 2.25
const GAS_PRICE: = 2.62
const MIN_WAGE_CHICAGO: = 10.0
const MIN_WAGE_BEFORE_JULY: = 8.25
const RENT_ROOM_WEEKLY: = 100.0
const RENT_FLAT_WEEKLY: = 187.5


const PALETTE: = {
	"brick": Color(0.541, 0.353, 0.231), 
	"concrete": Color(0.553, 0.529, 0.482), 
	"asphalt": Color(0.137, 0.149, 0.18), 
	"neon_gold": Color(0.91, 0.769, 0.463), 
	"cta_pink": Color(0.886, 0.494, 0.651), 
}

const RANKS: = ["New Face", "Known", "Respected", "Name", "Legend"]

const RANK_THRESHOLDS: = [0, 25, 80, 200, 500]

const CHAPTERS: = [
	{"id": 1, "name": "The Payphone", "month": 6, "desc": "June — you arrive in Little Village with almost nothing."}, 
	{"id": 2, "name": "Heat", "month": 7, "desc": "July — heat wave, block party, police crackdown."}, 
	{"id": 3, "name": "The Offer", "month": 8, "desc": "August — every path gets its big offer."}, 
	{"id": 4, "name": "The Fall", "month": 10, "desc": "October — someone you trust is arrested, evicted, or hurt."}, 
	{"id": 5, "name": "New Year", "month": 12, "desc": "December — every debt, promise, record and reputation comes due."}, 
]





const BUSINESSES_LV: = [
	{"id": "panaderia", "name": "Panaderia Luz", "subtitle": "Bakery · Pan Dulce · Est. 1987", "type": "shop", "sign": Color(0.91, 0.769, 0.463), "awn": Color(0.85, 0.35, 0.25), "shop": true}, 
	{"id": "taqueria", "name": "Taqueria El Sol", "subtitle": "Rosa's · Tacos · Open Late", "type": "shop", "sign": Color(0.95, 0.55, 0.2), "awn": Color(0.2, 0.55, 0.25), "shop": true}, 
	{"id": "botas", "name": "Botas Norte", "subtitle": "Boots · Workwear · Repairs", "type": "shop", "sign": Color(0.55, 0.35, 0.15), "awn": Color(0.35, 0.25, 0.18), "shop": true}, 
	{"id": "discos", "name": "Discos 26", "subtitle": "Music · Mixtapes · Est. 1994", "type": "shop", "sign": Color(0.886, 0.494, 0.651), "awn": Color(0.25, 0.25, 0.45), "shop": true}, 
	{"id": "lavanderia", "name": "Lavanderia", "subtitle": "Wash & Fold · Open 7 Days", "type": "shop", "sign": Color(0.35, 0.65, 0.85), "awn": Color(0.85, 0.85, 0.85), "shop": true}, 
	{"id": "autoshop", "name": "Tony's Auto", "subtitle": "Brakes · Tires · Oil", "type": "auto", "sign": Color(0.75, 0.75, 0.75), "awn": Color(0.3, 0.3, 0.32), "shop": true}, 
	{"id": "gym", "name": "Ellis Boxing Club", "subtitle": "Gym · Est. 1988", "type": "shop", "sign": Color(0.8, 0.2, 0.2), "awn": Color(0.15, 0.15, 0.15), "shop": true}, 
	{"id": "cornerstore", "name": "La Tiendita", "subtitle": "Groceries · Lottery", "type": "shop", "sign": Color(0.2, 0.7, 0.35), "awn": Color(0.9, 0.8, 0.3), "shop": true}, 
	{"id": "community", "name": "Centro Youth", "subtitle": "Community Center · After School", "type": "shop", "sign": Color(0.3, 0.55, 0.85), "awn": Color(0.9, 0.9, 0.9), "shop": false}, 
	{"id": "church", "name": "St. Agnes Parish", "subtitle": "Mass Sun 9 AM", "type": "church", "sign": Color(0.9, 0.88, 0.8), "awn": Color(0.6, 0.55, 0.45), "shop": false}, 
	{"id": "pawn", "name": "Pulaski Pawn", "subtitle": "Buy · Sell · Trade", "type": "shop", "sign": Color(0.95, 0.85, 0.3), "awn": Color(0.45, 0.3, 0.1), "shop": true}, 
	{"id": "apartments", "name": "Pilsen Court", "subtitle": "Apartments · Est. 1962", "type": "apt", "sign": Color(0.7, 0.6, 0.45), "awn": Color(0.5, 0.4, 0.3), "shop": false}, 
]




const BUSINESSES_CITY: = [
	{"id": "donuts_n", "name": "Donuts & Coffee", "subtitle": "Fresh Daily · North Ave", "type": "shop", "sign": Color(0.95, 0.75, 0.3), "awn": Color(0.85, 0.35, 0.25), "shop": true}, 
	{"id": "checkcash_n", "name": "Check Cashing", "subtitle": "Cash · Money Orders", "type": "shop", "sign": Color(0.85, 0.85, 0.3), "awn": Color(0.25, 0.25, 0.25), "shop": true}, 
	{"id": "flowers_n", "name": "Marigold Flowers", "subtitle": "Bouquets · North Ave", "type": "shop", "sign": Color(0.85, 0.45, 0.65), "awn": Color(0.35, 0.55, 0.3), "shop": true}, 
	{"id": "phones_n", "name": "Phone Fix", "subtitle": "Repairs · Accessories", "type": "shop", "sign": Color(0.4, 0.7, 0.95), "awn": Color(0.2, 0.2, 0.2), "shop": true}, 
	{"id": "donuts_s", "name": "Southside Donuts", "subtitle": "Fresh Daily · South Ave", "type": "shop", "sign": Color(0.95, 0.75, 0.3), "awn": Color(0.85, 0.35, 0.25), "shop": true}, 
	{"id": "checkcash_s", "name": "Quick Cash", "subtitle": "Cash · Money Orders", "type": "shop", "sign": Color(0.85, 0.85, 0.3), "awn": Color(0.25, 0.25, 0.25), "shop": true}, 
	{"id": "flowers_s", "name": "La Floreria", "subtitle": "Bouquets · South Ave", "type": "shop", "sign": Color(0.85, 0.45, 0.65), "awn": Color(0.35, 0.55, 0.3), "shop": true}, 
	{"id": "phones_s", "name": "Cell World", "subtitle": "Phones · Accessories", "type": "shop", "sign": Color(0.4, 0.7, 0.95), "awn": Color(0.2, 0.2, 0.2), "shop": true}, 
	{"id": "boardwalk", "name": "Lakefront Snacks", "subtitle": "Boardwalk · Hot Dogs", "type": "shop", "sign": Color(0.85, 0.65, 0.3), "awn": Color(0.25, 0.45, 0.65), "shop": true}, 
]





const PLACES: = [
	{"id": "safehouse_west", "name": "Safe House — West Blocks", "subtitle": "Sleep · Save · Change", "type": "safehouse", "sign": Color(0.7, 0.85, 0.7), "awn": Color(0.3, 0.4, 0.3), "shop": false}, 
	{"id": "safehouse_north", "name": "Safe House — North Ave", "subtitle": "Sleep · Save · Change", "type": "safehouse", "sign": Color(0.7, 0.85, 0.7), "awn": Color(0.3, 0.4, 0.3), "shop": false}, 
	{"id": "safehouse_canal", "name": "Safe House — Canal", "subtitle": "Sleep · Save · Change", "type": "safehouse", "sign": Color(0.7, 0.85, 0.7), "awn": Color(0.3, 0.4, 0.3), "shop": false}, 
	{"id": "police_station", "name": "CPD — 10th District", "subtitle": "Front Desk · Holding Cells", "type": "police", "sign": Color(0.2, 0.3, 0.7), "awn": Color(0.1, 0.15, 0.45), "shop": false}, 
	{"id": "garage_home", "name": "Garage — Home", "subtitle": "Store · Retrieve · Customize", "type": "garage", "sign": Color(0.6, 0.6, 0.65), "awn": Color(0.35, 0.35, 0.38), "shop": false}, 
	{"id": "garage_east", "name": "Garage — East Industrial", "subtitle": "Store · Retrieve · Customize", "type": "garage", "sign": Color(0.6, 0.6, 0.65), "awn": Color(0.35, 0.35, 0.38), "shop": false}, 
	{"id": "gunshop", "name": "Iron & Lead", "subtitle": "Guns · Ammo · Silencers", "type": "shop", "sign": Color(0.8, 0.25, 0.15), "awn": Color(0.15, 0.15, 0.15), "shop": true}, 
	{"id": "clothing", "name": "Fresh Fit", "subtitle": "Street · Sharp · Colors", "type": "shop", "sign": Color(0.9, 0.6, 0.85), "awn": Color(0.4, 0.2, 0.45), "shop": true}, 
	{"id": "carshop", "name": "Lowrider Customs", "subtitle": "Cars · Paint · Rims · Hydraulics", "type": "shop", "sign": Color(0.95, 0.75, 0.3), "awn": Color(0.2, 0.55, 0.25), "shop": true}, 
	{"id": "terminal", "name": "Midway Terminal", "subtitle": "Tickets · Waiting Area", "type": "terminal", "sign": Color(0.3, 0.6, 0.9), "awn": Color(0.2, 0.35, 0.6), "shop": true}, 
	{"id": "warehouse7", "name": "Warehouse 7", "subtitle": "Loading · Storage", "type": "warehouse", "sign": Color(0.65, 0.65, 0.66), "awn": Color(0.35, 0.38, 0.42), "shop": false}, 
	{"id": "midway_freight", "name": "Midway Freight", "subtitle": "Loading · Storage", "type": "warehouse", "sign": Color(0.45, 0.3, 0.22), "awn": Color(0.3, 0.32, 0.36), "shop": false}, 




	{"id": "clinic", "name": "St. Anthony Clinic", "subtitle": "Injuries · Treatment", "type": "clinic", "sign": Color(0.85, 0.85, 0.9), "awn": Color(0.6, 0.65, 0.7), "shop": false}, 
	{"id": "library", "name": "Little Village Library", "subtitle": "Read · Research · Hide", "type": "library", "sign": Color(0.4, 0.55, 0.35), "awn": Color(0.25, 0.35, 0.22), "shop": false}, 
	{"id": "barbershop", "name": "Fresh Cuts", "subtitle": "Cuts · Gossip · Neutral Ground", "type": "barbershop", "sign": Color(0.2, 0.45, 0.7), "awn": Color(0.15, 0.3, 0.5), "shop": false}, 
	{"id": "tattoo", "name": "Ink & Soul", "subtitle": "Ink · Stories", "type": "tattoo", "sign": Color(0.15, 0.15, 0.15), "awn": Color(0.35, 0.1, 0.1), "shop": false}, 
	{"id": "black_market", "name": "Black-Market Dealer", "subtitle": "Better Stock · Watched", "type": "shop", "sign": Color(0.1, 0.1, 0.1), "awn": Color(0.25, 0.05, 0.05), "shop": true}, 
]




const GANGS: = [
	{"id": "kings", "name": "26th Kings", "color": Color(0.75, 0.15, 0.15), "home": "little_village", "boss": "boss_kings", "boss_name": "Big Ray", "boss_title": "King of 26th"}, 
	{"id": "vipers", "name": "Canal Vipers", "color": Color(0.15, 0.55, 0.25), "home": "north_avenue", "boss": "boss_vipers", "boss_name": "Snake", "boss_title": "Viper boss"}, 
	{"id": "saints", "name": "North Ave Saints", "color": Color(0.25, 0.35, 0.85), "home": "south_avenue", "boss": "boss_saints", "boss_name": "Saint", "boss_title": "Saint boss"}, 
]

const TURF_DEFAULT: = {
	"little_village": "kings", "north_avenue": "vipers", "south_avenue": "saints", 
	"east_industrial": "kings", "west_blocks": "saints", "waterfront": "vipers", 
	"highway": "", "airport": "", "downtown": "", "lakefront": "", 
}



const OUTFITS: = [
	{"id": "street", "name": "Street", "price": 40.0, "color": Color(0.2, 0.35, 0.6), "tags": ["casual"]}, 
	{"id": "sharp", "name": "Sharp", "price": 120.0, "color": Color(0.12, 0.12, 0.14), "tags": ["formal"]}, 
	{"id": "gang", "name": "Gang Colors", "price": 60.0, "color": Color(0.75, 0.15, 0.15), "tags": ["banger"]}, 
	{"id": "worker", "name": "Work Clothes", "price": 40.0, "color": Color(0.35, 0.45, 0.3), "tags": ["worker"]}, 
]







const CAR_PAINTS: = [
	{"id": "red", "name": "Cherry Red", "price": 200.0, "color": Color(0.65, 0.1, 0.1)}, 
	{"id": "blue", "name": "Deep Blue", "price": 200.0, "color": Color(0.1, 0.2, 0.55)}, 
	{"id": "black", "name": "Midnight Black", "price": 200.0, "color": Color(0.08, 0.08, 0.09)}, 
	{"id": "gold", "name": "Gold Flake", "price": 350.0, "color": Color(0.85, 0.65, 0.2)}, 
	{"id": "green", "name": "Emerald", "price": 200.0, "color": Color(0.1, 0.45, 0.2)}, 
	{"id": "purple", "name": "Royal Purple", "price": 300.0, "color": Color(0.4, 0.15, 0.6)}, 
]
const CAR_RIMS: = [
	{"id": "stock", "name": "Stock", "price": 0.0}, 
	{"id": "sport", "name": "Sport", "price": 250.0}, 
	{"id": "chrome", "name": "Chrome", "price": 400.0}, 
]
const CAR_UPGRADES: = [
	{"id": "engine", "name": "Engine", "price": 500.0, "max": 3}, 
	{"id": "brakes", "name": "Brakes", "price": 300.0, "max": 3}, 
	{"id": "handling", "name": "Handling", "price": 300.0, "max": 3}, 
]
const HYDRAULICS_PRICE: = 300.0



const DATEABLE: = ["marta", "lupe", "carmen", "ramon"]
const DATE_OPTIONS: = [
	{"id": "dinner", "name": "Dinner at Rosa's", "price": 30.0, "minutes": 120.0, "romance": 20, "friend": 10}, 
	{"id": "club", "name": "Night at Discos 26", "price": 50.0, "minutes": 180.0, "romance": 30, "friend": 15}, 
]


const DISTRICTS: = {
	"little_village": {"name": "Little Village", "sub": "South Lawndale · 26th St", "palette": "brick", "businesses": "lv"}, 
	"pilsen": {"name": "Pilsen", "sub": "Lower West Side · 18th St", "palette": "mural", "businesses": "gen"}, 
	"north_lawndale": {"name": "North Lawndale", "sub": "Douglas corridor · Pink Line", "palette": "brick", "businesses": "gen"}, 
	"loop": {"name": "Downtown / The Loop", "sub": "Suits, offices, big money", "palette": "glass", "businesses": "gen"}, 
	"south_side": {"name": "South Side", "sub": "Bronzeville to Englewood · 63rd & King", "palette": "brick", "businesses": "gen"}, 
	"west_side": {"name": "West Side", "sub": "Austin · Garfield Park · Madison St", "palette": "brick", "businesses": "gen"}, 
	"hyde_park": {"name": "Hyde Park", "sub": "University ground · Lakefront", "palette": "stone", "businesses": "gen"}, 
	"cicero": {"name": "Cicero", "sub": "Near suburbs · Cheaper rent, longer drives", "palette": "brick", "businesses": "gen"}, 
}

const DISTRICT_BUSINESSES_GEN: = [
	{"id": "grocery", "name": "Corner Grocery", "subtitle": "Groceries · Open Late", "type": "shop", "sign": Color(0.2, 0.7, 0.35), "awn": Color(0.9, 0.8, 0.3), "shop": true}, 
	{"id": "diner", "name": "Corner Diner", "subtitle": "Breakfast All Day", "type": "shop", "sign": Color(0.9, 0.6, 0.2), "awn": Color(0.2, 0.4, 0.6), "shop": true}, 
	{"id": "barber", "name": "Barbershop", "subtitle": "Cuts · Fades · Est. 1990", "type": "shop", "sign": Color(0.3, 0.5, 0.8), "awn": Color(0.8, 0.2, 0.2), "shop": true}, 
	{"id": "liquor", "name": "Liquor Store", "subtitle": "Beer · Wine · Spirits", "type": "shop", "sign": Color(0.7, 0.3, 0.6), "awn": Color(0.25, 0.25, 0.25), "shop": true}, 
	{"id": "laundry2", "name": "Wash & Fold", "subtitle": "Laundromat", "type": "shop", "sign": Color(0.35, 0.65, 0.85), "awn": Color(0.85, 0.85, 0.85), "shop": true}, 
	{"id": "church2", "name": "Neighborhood Church", "subtitle": "Sundays 10 AM", "type": "church", "sign": Color(0.9, 0.88, 0.8), "awn": Color(0.6, 0.55, 0.45), "shop": false}, 
	{"id": "apartments2", "name": "Court Apartments", "subtitle": "Est. 1974", "type": "apt", "sign": Color(0.7, 0.6, 0.45), "awn": Color(0.5, 0.4, 0.3), "shop": false}, 
	{"id": "autoshop2", "name": "Neighborhood Auto", "subtitle": "Repairs · Tires", "type": "auto", "sign": Color(0.75, 0.75, 0.75), "awn": Color(0.3, 0.3, 0.32), "shop": true}, 
]


const JOBS: = [
	{"id": "rosa_store", "business": "taqueria", "title": "Store Help — Rosa's", "wage": 10.25, "shift_hours": 4, "req": {}, "tasks": ["Sweep the floor", "Stock the shelves", "Run the register", "Wipe the counter"]}, 
	{"id": "bakery", "business": "panaderia", "title": "Bakery Counter", "wage": 10.5, "shift_hours": 4, "req": {}, "tasks": ["Serve customers", "Box the pan dulce", "Clean the display", "Take the morning order"], "tips": true}, 
	{"id": "dishwasher", "business": "cornerstore", "title": "Dishwasher / Kitchen", "wage": 10.0, "shift_hours": 5, "req": {}, "tasks": ["Wash the dishes", "Mop the kitchen", "Take out the trash", "Scrub the grill"]}, 
	{"id": "warehouse", "business": "community", "title": "Warehouse / Loading", "wage": 12.0, "shift_hours": 6, "req": {"strength": 3}, "tasks": ["Load the truck", "Stack the pallets", "Scan the boxes", "Sweep the dock"]}, 
	{"id": "delivery", "business": "taqueria", "title": "Delivery Driver", "wage": 11.0, "shift_hours": 4, "req": {"car": true}, "tasks": ["Pick up the orders", "Drive the route", "Drop the food", "Collect the cash"], "mileage": true}, 
	{"id": "mechanic", "business": "autoshop", "title": "Mechanic's Helper", "wage": 11.0, "shift_hours": 5, "req": {}, "tasks": ["Sweep the bays", "Hold the light", "Change the oil", "Rotate the tires"], "grows_to": 20.0}, 
	{"id": "office_temp", "business": "community", "title": "Downtown Office Temp", "wage": 15.0, "shift_hours": 6, "req": {"record_clean": true, "reference": true, "clothes": true}, "tasks": ["File the papers", "Answer the phones", "Run the copies", "Sort the mail"]}, 
	{"id": "gym_front", "business": "gym", "title": "Gym Front Desk", "wage": 10.5, "shift_hours": 4, "req": {}, "tasks": ["Check members in", "Wipe the bags", "Fold the towels", "Lock up the lockers"]}, 
	{"id": "botas_clerk", "business": "botas", "title": "Stock Clerk — Botas Norte", "wage": 10.0, "shift_hours": 4, "req": {}, "tasks": ["Stock the shelves", "Size the boots", "Sweep the floor", "Run the register"]}, 
	{"id": "discos_counter", "business": "discos", "title": "Counter — Discos 26", "wage": 10.0, "shift_hours": 4, "req": {}, "tasks": ["Serve customers", "File the mixtapes", "Dust the shelves", "Run the register"]}, 
	{"id": "laundry_fold", "business": "lavanderia", "title": "Wash & Fold", "wage": 10.5, "shift_hours": 4, "req": {}, "tasks": ["Load the washers", "Fold the laundry", "Bag the orders", "Wipe the machines"]}, 
	{"id": "pawn_counter", "business": "pawn", "title": "Pawn Counter", "wage": 10.5, "shift_hours": 4, "req": {}, "tasks": ["Log the items", "Tag the shelves", "Serve customers", "Lock the case"]}, 

	{"id": "donuts_n_clerk", "business": "donuts_n", "title": "Counter — Donuts & Coffee", "wage": 10.0, "shift_hours": 4, "req": {}, "tasks": ["Serve customers", "Fry the donuts", "Pour the coffee", "Wipe the counter"]}, 
	{"id": "checkcash_n_clerk", "business": "checkcash_n", "title": "Teller — Check Cashing", "wage": 11.0, "shift_hours": 4, "req": {}, "tasks": ["Cash the checks", "Count the drawer", "File the forms", "Lock the safe"]}, 
	{"id": "flowers_n_clerk", "business": "flowers_n", "title": "Florist — Marigold", "wage": 10.5, "shift_hours": 4, "req": {}, "tasks": ["Wrap the bouquets", "Water the flowers", "Serve customers", "Sweep the shop"]}, 
	{"id": "phones_n_clerk", "business": "phones_n", "title": "Repair — Phone Fix", "wage": 12.0, "shift_hours": 4, "req": {}, "tasks": ["Swap the screens", "Test the phones", "Sell the cases", "Log the repairs"]}, 
	{"id": "donuts_s_clerk", "business": "donuts_s", "title": "Counter — Southside Donuts", "wage": 10.0, "shift_hours": 4, "req": {}, "tasks": ["Serve customers", "Fry the donuts", "Pour the coffee", "Wipe the counter"]}, 
	{"id": "checkcash_s_clerk", "business": "checkcash_s", "title": "Teller — Quick Cash", "wage": 11.0, "shift_hours": 4, "req": {}, "tasks": ["Cash the checks", "Count the drawer", "File the forms", "Lock the safe"]}, 
	{"id": "flowers_s_clerk", "business": "flowers_s", "title": "Florist — La Floreria", "wage": 10.5, "shift_hours": 4, "req": {}, "tasks": ["Wrap the bouquets", "Water the flowers", "Serve customers", "Sweep the shop"]}, 
	{"id": "phones_s_clerk", "business": "phones_s", "title": "Sales — Cell World", "wage": 11.0, "shift_hours": 4, "req": {}, "tasks": ["Sell the phones", "Set up the plans", "Stock the cases", "Run the register"]}, 
	{"id": "warehouse7_loader", "business": "warehouse7", "title": "Loader — Warehouse 7", "wage": 12.0, "shift_hours": 6, "req": {"strength": 3}, "tasks": ["Load the truck", "Stack the pallets", "Scan the boxes", "Sweep the dock"]}, 
	{"id": "freight_loader", "business": "midway_freight", "title": "Loader — Midway Freight", "wage": 12.0, "shift_hours": 6, "req": {"strength": 3}, "tasks": ["Load the truck", "Stack the pallets", "Scan the boxes", "Sweep the dock"]}, 
	{"id": "airport_baggage", "business": "terminal", "title": "Baggage Handler", "wage": 12.0, "shift_hours": 6, "req": {"strength": 3}, "tasks": ["Load the bags", "Tag the luggage", "Drive the cart", "Sweep the ramp"]}, 
	{"id": "airport_ticket", "business": "terminal", "title": "Ticket Agent", "wage": 13.0, "shift_hours": 5, "req": {"clothes": true}, "tasks": ["Check passengers in", "Print the passes", "Answer the phones", "Close the counter"]}, 
	{"id": "gunshop_clerk", "business": "gunshop", "title": "Counter — Iron & Lead", "wage": 11.0, "shift_hours": 4, "req": {}, "tasks": ["Log the sales", "Stock the shelves", "Serve customers", "Lock the case"]}, 
	{"id": "clothing_clerk", "business": "clothing", "title": "Sales — Fresh Fit", "wage": 10.5, "shift_hours": 4, "req": {}, "tasks": ["Fold the clothes", "Serve customers", "Stock the racks", "Run the register"]}, 
	{"id": "carshop_mechanic", "business": "carshop", "title": "Mechanic — Lowrider Customs", "wage": 13.0, "shift_hours": 5, "req": {"strength": 2}, "tasks": ["Change the oil", "Swap the rims", "Spray the paint", "Test the hydraulics"]}, 
	{"id": "chopshop_mechanic", "business": "carshop", "title": "Chop Shop — Night Work", "wage": 14.0, "shift_hours": 5, "req": {"strength": 2}, "tasks": ["Strip the parts", "Cut the frame", "Sort the metal", "Keep watch"]}, 


	{"id": "taxi_driver", "business": "carshop", "title": "Taxi Driver", "wage": 14.0, "shift_hours": 5, "req": {"car": true}, "tasks": ["Pick up the fares", "Drive the route", "Drop the passengers", "Count the tips"], "tips": true}, 
	{"id": "patrol", "business": "police_station", "title": "Community Patrol", "wage": 12.0, "shift_hours": 6, "req": {"record_clean": true}, "tasks": ["Walk the beat", "Check the shops", "Log the calls", "File the report"]}, 
	{"id": "lifeguard", "business": "boardwalk", "title": "Lifeguard — Lakefront", "wage": 12.0, "shift_hours": 5, "req": {"strength": 2}, "tasks": ["Watch the water", "Rake the sand", "Stock the stand", "Close the beach"]}, 



	{"id": "line_cook", "business": "cornerstore", "title": "Line Cook", "wage": 13.0, "shift_hours": 6, "req": {}, "tasks": ["Run the line", "Plate the orders", "Prep the ingredients", "Clean the station"]}, 
	{"id": "kitchen_manager", "business": "cornerstore", "title": "Kitchen Manager", "wage": 18.0, "shift_hours": 8, "req": {}, "tasks": ["Run the kitchen", "Order the supplies", "Train the cooks", "Close the books"]}, 

	{"id": "bondsman_work", "business": "pawn", "title": "Bondsman Work", "wage": 12.0, "shift_hours": 6, "req": {}, "tasks": ["Collect the debts", "Run the errands", "Watch the door", "File the papers"]}, 


	{"id": "library_clerk", "business": "library", "title": "Clerk — Library", "wage": 10.5, "shift_hours": 4, "req": {}, "tasks": ["Shelve the books", "Check the books out", "Help the readers", "Lock the doors"]}, 
	{"id": "barber_apprentice", "business": "barbershop", "title": "Barber Apprentice", "wage": 11.0, "shift_hours": 5, "req": {}, "tasks": ["Sweep the hair", "Hold the mirror", "Wipe the chairs", "Book the cuts"]}, 
	{"id": "clinic_aide", "business": "clinic", "title": "Clinic Aide", "wage": 11.0, "shift_hours": 5, "req": {}, "tasks": ["Check patients in", "Stock the supplies", "Clean the rooms", "File the charts"]}, 
	{"id": "tattoo_apprentice", "business": "tattoo", "title": "Tattoo Apprentice", "wage": 12.0, "shift_hours": 5, "req": {}, "tasks": ["Set up the station", "Clean the needles", "Book the clients", "Sweep the shop"]}, 
	{"id": "dealer_runner", "business": "black_market", "title": "Runner — Dealer", "wage": 14.0, "shift_hours": 4, "req": {}, "tasks": ["Run the packages", "Watch the street", "Collect the cash", "Stay quiet"]}, 


	{"id": "evidence_clerk", "business": "police_station", "title": "Evidence Clerk", "wage": 12.0, "shift_hours": 5, "req": {"record_clean": true}, "tasks": ["Log the evidence", "File the bags", "Check the lockers", "Sweep the room"]}, 
]


const ITEMS: = [
	{"id": "concha", "name": "Concha", "price": 2.0, "business": "panaderia", "kind": "food", "hunger": 15}, 
	{"id": "taco", "name": "Taco", "price": 3.0, "business": "taqueria", "kind": "food", "hunger": 20}, 
	{"id": "pastor_combo", "name": "Al Pastor Combo", "price": 9.0, "business": "taqueria", "kind": "food", "hunger": 45}, 
	{"id": "groceries", "name": "Groceries (week)", "price": 60.0, "business": "cornerstore", "kind": "food", "hunger": 100}, 
	{"id": "work_boots", "name": "Work Boots", "price": 45.0, "business": "botas", "kind": "clothes", "appearance": 5}, 
	{"id": "jacket", "name": "Work Jacket", "price": 60.0, "business": "botas", "kind": "clothes", "appearance": 8}, 
	{"id": "gold_chain", "name": "Gold Chain", "price": 120.0, "business": "pawn", "kind": "clothes", "appearance": 15}, 
	{"id": "mixtape", "name": "26th St Mixtape", "price": 12.0, "business": "discos", "kind": "misc"}, 
	{"id": "clean_drop", "name": "Clean Drop (wash & fold)", "price": 15.0, "business": "lavanderia", "kind": "service", "hygiene": 40}, 
	{"id": "gym_day", "name": "Gym Day Pass", "price": 5.0, "business": "gym", "kind": "service"}, 
	{"id": "gym_month", "name": "Gym Monthly", "price": 25.0, "business": "gym", "kind": "service"}, 
	{"id": "oil_change", "name": "Oil Change", "price": 35.0, "business": "autoshop", "kind": "service"}, 
	{"id": "pistol", "name": "Pistol", "price": 350.0, "business": "pawn", "kind": "weapon"}, 
	{"id": "knife", "name": "Knife", "price": 45.0, "business": "pawn", "kind": "weapon"}, 
	{"id": "ammo_box", "name": "Ammo Box (12 rds)", "price": 20.0, "business": "pawn", "kind": "ammo"}, 
	{"id": "phone_basic", "name": "Prepaid Smartphone", "price": 150.0, "business": "cornerstore", "kind": "phone"}, 
	{"id": "phone_plan", "name": "Phone Plan (month)", "price": 40.0, "business": "cornerstore", "kind": "phone"}, 

	{"id": "donut", "name": "Donut", "price": 2.0, "business": "donuts_n", "kind": "food", "hunger": 12}, 
	{"id": "coffee", "name": "Coffee", "price": 3.0, "business": "donuts_n", "kind": "food", "hunger": 5}, 
	{"id": "donut_s", "name": "Donut", "price": 2.0, "business": "donuts_s", "kind": "food", "hunger": 12}, 
	{"id": "coffee_s", "name": "Coffee", "price": 3.0, "business": "donuts_s", "kind": "food", "hunger": 5}, 
	{"id": "money_order", "name": "Money Order", "price": 5.0, "business": "checkcash_n", "kind": "service"}, 
	{"id": "money_order_s", "name": "Money Order", "price": 5.0, "business": "checkcash_s", "kind": "service"}, 
	{"id": "bouquet", "name": "Bouquet", "price": 15.0, "business": "flowers_n", "kind": "misc"}, 
	{"id": "bouquet_s", "name": "Bouquet", "price": 15.0, "business": "flowers_s", "kind": "misc"}, 
	{"id": "phone_case", "name": "Phone Case", "price": 10.0, "business": "phones_n", "kind": "misc"}, 
	{"id": "charger", "name": "Charger", "price": 12.0, "business": "phones_n", "kind": "misc"}, 
	{"id": "phone_case_s", "name": "Phone Case", "price": 10.0, "business": "phones_s", "kind": "misc"}, 
	{"id": "charger_s", "name": "Charger", "price": 12.0, "business": "phones_s", "kind": "misc"}, 

	{"id": "pistol_gun", "name": "Pistol", "price": 350.0, "business": "gunshop", "kind": "weapon"}, 
	{"id": "knife_gun", "name": "Knife", "price": 45.0, "business": "gunshop", "kind": "weapon"}, 
	{"id": "ammo_box_gun", "name": "Ammo Box (12 rds)", "price": 20.0, "business": "gunshop", "kind": "ammo"}, 
	{"id": "silencer", "name": "Silencer", "price": 150.0, "business": "gunshop", "kind": "attachment"}, 


	{"id": "outfit_street", "name": "Street Outfit", "price": 40.0, "business": "clothing", "kind": "outfit", "outfit": "street"}, 
	{"id": "outfit_sharp", "name": "Sharp Outfit", "price": 120.0, "business": "clothing", "kind": "outfit", "outfit": "sharp"}, 
	{"id": "outfit_gang", "name": "Gang Colors", "price": 60.0, "business": "clothing", "kind": "outfit", "outfit": "gang"}, 
	{"id": "outfit_worker", "name": "Work Clothes", "price": 40.0, "business": "clothing", "kind": "outfit", "outfit": "worker"}, 

	{"id": "flight_pass", "name": "Flight Pass", "price": 25.0, "business": "terminal", "kind": "misc"}, 

	{"id": "soda", "name": "Soda", "price": 2.0, "business": "boardwalk", "kind": "food", "hunger": 5}, 
	{"id": "chips", "name": "Chips", "price": 2.0, "business": "boardwalk", "kind": "food", "hunger": 8}, 
	{"id": "hotdog", "name": "Hot Dog", "price": 4.0, "business": "boardwalk", "kind": "food", "hunger": 25}, 

	{"id": "fishing_rod", "name": "Fishing Rod", "price": 30.0, "business": "pawn", "kind": "misc"}, 
	{"id": "fish", "name": "Fresh Fish", "price": 8.0, "business": "pawn", "kind": "misc"}, 


	{"id": "shotgun_gun", "name": "Shotgun", "price": 600.0, "business": "gunshop", "kind": "weapon"}, 
	{"id": "rifle_gun", "name": "Rifle", "price": 900.0, "business": "gunshop", "kind": "weapon"}, 
	{"id": "smg_gun", "name": "SMG", "price": 750.0, "business": "gunshop", "kind": "weapon"}, 
	{"id": "bat_gun", "name": "Baseball Bat", "price": 80.0, "business": "gunshop", "kind": "weapon"}, 
	{"id": "ammo_shotgun", "name": "Shells (6)", "price": 25.0, "business": "gunshop", "kind": "ammo", "weapon": "shotgun", "rounds": 6}, 
	{"id": "ammo_rifle", "name": "Rifle Rounds (10)", "price": 30.0, "business": "gunshop", "kind": "ammo", "weapon": "rifle", "rounds": 10}, 
	{"id": "ammo_smg", "name": "SMG Rounds (30)", "price": 25.0, "business": "gunshop", "kind": "ammo", "weapon": "smg", "rounds": 30}, 
	{"id": "ammo_ak47", "name": "AK-47 Rounds (30)", "price": 30.0, "business": "black_market", "kind": "ammo", "weapon": "ak47", "rounds": 30}, 
	{"id": "ammo_ak74", "name": "AK-74 Rounds (30)", "price": 30.0, "business": "black_market", "kind": "ammo", "weapon": "ak74", "rounds": 30}, 
	{"id": "ammo_sniper", "name": "Sniper Rounds (5)", "price": 40.0, "business": "black_market", "kind": "ammo", "weapon": "sniper", "rounds": 5}, 
	{"id": "ammo_uzi", "name": "Uzi Rounds (32)", "price": 25.0, "business": "black_market", "kind": "ammo", "weapon": "uzi", "rounds": 32}, 
	{"id": "ammo_rpg", "name": "RPG Round (1)", "price": 400.0, "business": "black_market", "kind": "ammo", "weapon": "bazooka", "rounds": 1}, 
	{"id": "grenade_item", "name": "Frag Grenade", "price": 150.0, "business": "black_market", "kind": "weapon", "weapon": "grenade"}, 
	{"id": "sticky_item", "name": "Sticky Bomb", "price": 250.0, "business": "black_market", "kind": "weapon", "weapon": "sticky_bomb"}, 
	{"id": "molotov_item", "name": "Molotov", "price": 80.0, "business": "black_market", "kind": "weapon", "weapon": "molotov"}, 
]



const WEAPONS: = {






	"pistol": {"name": "Pistol", "price": 350.0, "damage": 34, "range": 60.0, "mag": 12, "fire_interval": 0.25, "reload_time": 1.6, "accuracy": 0.75, "spread_deg": 2.0, "recoil": 0.3, "move_speed": 1.0, "loudness": 1, "heat_per_shot": 1, "kind": "gun"}, 
	"desert_eagle": {"name": "Desert Eagle", "price": 900.0, "damage": 55, "range": 70.0, "mag": 7, "fire_interval": 0.5, "reload_time": 2.0, "accuracy": 0.7, "spread_deg": 3.0, "recoil": 0.7, "move_speed": 0.95, "loudness": 2, "heat_per_shot": 1, "kind": "gun"}, 
	"knife": {"name": "Knife", "price": 45.0, "damage": 25, "range": 2.4, "arc_deg": 70.0, "swing_interval": 0.45, "accuracy": 1.0, "spread_deg": 0.0, "recoil": 0.0, "move_speed": 1.0, "loudness": 0, "heat_per_hit": 1, "kind": "melee"}, 
	"katana": {"name": "Katana", "price": 300.0, "damage": 55, "range": 3.2, "arc_deg": 90.0, "swing_interval": 0.6, "accuracy": 1.0, "spread_deg": 0.0, "recoil": 0.0, "move_speed": 1.0, "loudness": 0, "heat_per_hit": 1, "kind": "melee"}, 
	"machete": {"name": "Machete", "price": 120.0, "damage": 45, "range": 2.8, "arc_deg": 100.0, "swing_interval": 0.55, "accuracy": 1.0, "spread_deg": 0.0, "recoil": 0.0, "move_speed": 1.0, "loudness": 0, "heat_per_hit": 1, "kind": "melee"}, 
	"shotgun": {"name": "Shotgun", "price": 600.0, "damage": 60, "range": 25.0, "mag": 6, "fire_interval": 0.9, "reload_time": 2.2, "accuracy": 0.5, "spread_deg": 12.0, "recoil": 0.8, "move_speed": 0.9, "loudness": 2, "heat_per_shot": 1, "kind": "gun"}, 
	"sawn_shotgun": {"name": "Sawn-Off Shotgun", "price": 450.0, "damage": 70, "range": 12.0, "mag": 2, "fire_interval": 1.1, "reload_time": 2.4, "accuracy": 0.35, "spread_deg": 18.0, "recoil": 1.0, "move_speed": 1.0, "loudness": 3, "heat_per_shot": 2, "kind": "gun"}, 
	"rifle": {"name": "Rifle", "price": 900.0, "damage": 50, "range": 120.0, "mag": 10, "fire_interval": 0.5, "reload_time": 2.0, "accuracy": 0.85, "spread_deg": 1.5, "recoil": 0.5, "move_speed": 0.85, "loudness": 2, "heat_per_shot": 1, "kind": "gun"}, 
	"ak47": {"name": "AK-47", "price": 1400.0, "damage": 45, "range": 100.0, "mag": 30, "fire_interval": 0.12, "reload_time": 2.4, "accuracy": 0.65, "spread_deg": 4.0, "recoil": 0.6, "move_speed": 0.85, "loudness": 2, "heat_per_shot": 1, "kind": "gun"}, 
	"ak74": {"name": "AK-74", "price": 1600.0, "damage": 42, "range": 110.0, "mag": 30, "fire_interval": 0.11, "reload_time": 2.3, "accuracy": 0.72, "spread_deg": 3.0, "recoil": 0.5, "move_speed": 0.85, "loudness": 2, "heat_per_shot": 1, "kind": "gun"}, 
	"sniper": {"name": "Sniper Rifle", "price": 2200.0, "damage": 120, "range": 200.0, "mag": 5, "fire_interval": 1.4, "reload_time": 3.0, "accuracy": 0.95, "spread_deg": 0.5, "recoil": 0.9, "move_speed": 0.75, "loudness": 3, "heat_per_shot": 2, "kind": "gun"}, 
	"smg": {"name": "SMG", "price": 750.0, "damage": 20, "range": 45.0, "mag": 30, "fire_interval": 0.1, "reload_time": 1.8, "accuracy": 0.6, "spread_deg": 5.0, "recoil": 0.4, "move_speed": 0.95, "loudness": 2, "heat_per_shot": 1, "kind": "gun"}, 
	"uzi": {"name": "Uzi", "price": 1100.0, "damage": 18, "range": 40.0, "mag": 32, "fire_interval": 0.08, "reload_time": 1.6, "accuracy": 0.5, "spread_deg": 7.0, "recoil": 0.45, "move_speed": 0.95, "loudness": 2, "heat_per_shot": 1, "kind": "gun"}, 
	"bat": {"name": "Baseball Bat", "price": 80.0, "damage": 35, "range": 3.0, "arc_deg": 90.0, "swing_interval": 0.5, "accuracy": 1.0, "spread_deg": 0.0, "recoil": 0.0, "move_speed": 1.0, "loudness": 0, "heat_per_hit": 1, "kind": "melee"}, 
	"bazooka": {"name": "RPG / Bazooka", "price": 5000.0, "damage": 200, "range": 150.0, "mag": 1, "fire_interval": 2.5, "reload_time": 3.5, "accuracy": 0.7, "spread_deg": 1.0, "recoil": 1.0, "move_speed": 0.7, "loudness": 3, "heat_per_shot": 3, "kind": "launcher", "blast_radius": 8.0}, 
	"grenade": {"name": "Frag Grenade", "price": 150.0, "damage": 120, "range": 30.0, "mag": 1, "fire_interval": 1.0, "reload_time": 0.0, "accuracy": 1.0, "spread_deg": 0.0, "recoil": 0.0, "move_speed": 1.0, "loudness": 3, "heat_per_shot": 2, "kind": "throwable", "fuse_s": 2.5, "blast_radius": 6.0, "throw_range": 30.0}, 
	"sticky_bomb": {"name": "Sticky Bomb", "price": 250.0, "damage": 150, "range": 20.0, "mag": 1, "fire_interval": 1.0, "reload_time": 0.0, "accuracy": 1.0, "spread_deg": 0.0, "recoil": 0.0, "move_speed": 1.0, "loudness": 0, "heat_per_shot": 2, "kind": "throwable", "fuse_s": 0.0, "blast_radius": 7.0, "throw_range": 20.0, "sticky": true}, 
	"molotov": {"name": "Molotov", "price": 80.0, "damage": 40, "range": 25.0, "mag": 1, "fire_interval": 1.0, "reload_time": 0.0, "accuracy": 1.0, "spread_deg": 0.0, "recoil": 0.0, "move_speed": 1.0, "loudness": 1, "heat_per_shot": 1, "kind": "throwable", "fuse_s": 0.0, "blast_radius": 4.0, "throw_range": 25.0, "fire": true}, 
}







const ATTACHMENTS: = {
	"scope": {"name": "Scope", "price": 200.0, "accuracy": 0.1, "zoom_deg": 12.0}, 
	"suppressor": {"name": "Suppressor", "price": 150.0, "loudness": -2}, 
	"extended_mag": {"name": "Extended Mag", "price": 120.0, "mag_mult": 1.5}, 
	"grip": {"name": "Grip", "price": 100.0, "recoil_mult": 0.7}, 
	"stock": {"name": "Stock", "price": 150.0, "recoil_mult": 0.8, "accuracy": 0.05}, 
	"laser": {"name": "Laser Sight", "price": 180.0, "assist": 0.2}, 
	"flashlight": {"name": "Flashlight", "price": 80.0, "night_accuracy": 0.05}, 
}




const WEAPON_STYLES: = {
	"black": {"name": "Black", "price": 0.0, "fear": 0, "rep": 0}, 
	"gold": {"name": "Gold", "price": 150.0, "fear": 1, "rep": 0}, 
	"camo": {"name": "Camo", "price": 100.0, "fear": 0, "rep": 0}, 
	"chrome": {"name": "Chrome", "price": 200.0, "fear": 0, "rep": 1}, 
}







const GUN_SHOPS: = {
	"gunshop": {"name": "26th St Gun Shop", "tier": "licensed", "markup": 1.0, "heat_risk": 0, "stock": ["pistol", "desert_eagle", "knife", "machete", "shotgun", "rifle", "smg", "bat"]}, 
	"black_market": {"name": "Black-Market Dealer", "tier": "black", "markup": 1.2, "heat_risk": 1, "stock": ["ak47", "ak74", "sniper", "uzi", "sawn_shotgun", "katana", "bazooka", "grenade", "sticky_bomb", "molotov"]}, 
}





const MIXTAPE_TRACKS: = [
	{"id": "rapcaviar", "name": "RapCaviar", "playlist": "37i9dQZF1DX0XUsuxWHRQd"}, 
	{"id": "vivalatino", "name": "Viva Latino", "playlist": "37i9dQZF1DX10zKzsJ2jva"}, 
	{"id": "allout80s", "name": "All Out 80s", "playlist": "37i9dQZF1DX4UtSsGT1Sbe"}, 
	{"id": "chillhits", "name": "Chill Hits", "playlist": "37i9dQZF1DX4WYpdgoIcn6"}, 
]



const STOCKS: = [
	{"symbol": "MWF", "name": "Midway Freight", "price": 42.0}, 
	{"symbol": "PPW", "name": "Pulaski Pawn", "price": 18.0}, 
	{"symbol": "DNT", "name": "26th St Donuts", "price": 12.0}, 
	{"symbol": "LKV", "name": "Lakefront Development", "price": 65.0}, 
	{"symbol": "CTA", "name": "Chicago Transit", "price": 30.0}, 
]

const CARS: = [
	{"id": "tired_sedan", "name": "Tired Sedan (1998)", "price": 2500.0, "top_speed": 28.0, "accel": 10.0, "fuel_cap": 12.0}, 
	{"id": "clean_sedan", "name": "Clean Sedan (2008)", "price": 7500.0, "top_speed": 36.0, "accel": 14.0, "fuel_cap": 14.0}, 
	{"id": "street_racer", "name": "Street Racer (2012)", "price": 12000.0, "top_speed": 44.0, "accel": 18.0, "fuel_cap": 14.0}, 
	{"id": "street_bike", "name": "Street Bike (2010)", "price": 4500.0, "top_speed": 38.0, "accel": 16.0, "fuel_cap": 8.0}, 
	{"id": "pickup", "name": "Pickup Truck (2005)", "price": 9000.0, "top_speed": 32.0, "accel": 12.0, "fuel_cap": 16.0}, 
	{"id": "bicycle", "name": "Bicycle", "price": 150.0, "top_speed": 14.0, "accel": 6.0, "fuel_cap": 0.0, "human": true}, 
]



const NPC_CAST: = [
	{"id": "rosa", "name": "Rosa", "role": "Taqueria owner", "place": "taqueria", "color": Color(0.85, 0.45, 0.25)}, 
	{"id": "don_mateo", "name": "Don Mateo", "role": "Corner elder", "place": "cornerstore", "color": Color(0.55, 0.5, 0.45)}, 
	{"id": "mr_johnson", "name": "Mr. Johnson", "role": "Warehouse foreman", "place": "community", "color": Color(0.3, 0.35, 0.55)}, 
	{"id": "marta", "name": "Marta", "role": "Bakery owner", "place": "panaderia", "color": Color(0.8, 0.6, 0.4)}, 
	{"id": "ellis", "name": "Ellis", "role": "Gym owner", "place": "gym", "color": Color(0.7, 0.2, 0.2)}, 
	{"id": "tony", "name": "Tony", "role": "Mechanic", "place": "autoshop", "color": Color(0.35, 0.35, 0.38)}, 
	{"id": "sal", "name": "Sal", "role": "Bondsman", "place": "pawn", "color": Color(0.4, 0.55, 0.3)}, 
	{"id": "aunt", "name": "Aunt Bea", "role": "Marcus's aunt", "place": "apartments", "color": Color(0.6, 0.45, 0.6)}, 
	{"id": "mother", "name": "Mama", "role": "Renee's mother", "place": "apartments", "color": Color(0.5, 0.55, 0.65)}, 
	{"id": "brother", "name": "Little Brother", "role": "Renee's brother", "place": "community", "color": Color(0.35, 0.6, 0.75)}, 
]

const PEDESTRIAN_NAMES: = ["Neighbor", "Shopper", "Worker", "Kid", "Elder", "Vendor", "Student", "Driver"]




const BUSINESS_DISTRICTS: = {
	"taqueria": "little_village", "panaderia": "little_village", "cornerstore": "little_village", 
	"botas": "little_village", "discos": "little_village", "lavanderia": "little_village", 
	"pawn": "little_village", "gym": "little_village", "autoshop": "little_village", 
	"community": "little_village", "church": "little_village", "apartments": "little_village", 
	"donuts_n": "north_avenue", "checkcash_n": "north_avenue", "flowers_n": "north_avenue", "phones_n": "north_avenue", 
	"donuts_s": "south_avenue", "checkcash_s": "south_avenue", "flowers_s": "south_avenue", "phones_s": "south_avenue", 
	"clothing": "south_avenue", "police_station": "south_avenue", 
	"warehouse7": "east_industrial", "midway_freight": "east_industrial", "gunshop": "east_industrial", 
	"carshop": "east_industrial", "chop": "east_industrial", 
	"boardwalk": "lakefront", "terminal": "airport", 
	"garage_home": "south_avenue", "garage_east": "east_industrial", 
}



const PINK_LINE_STATIONS: = [
	{"id": "pink_kostner", "name": "Kostner", "district": "west_blocks"}, 
	{"id": "pink_california", "name": "California", "district": "little_village"}, 
	{"id": "pink_kedzie", "name": "Kedzie", "district": "east_industrial"}, 
]




const RIVAL: = {"id": "rico", "name": "Rico", "gang": "vipers", "role": "Rival"}

static func npc_display_name(npc_id: String) -> String:
	if WORD_CAST.has(npc_id):
		return String(WORD_CAST[npc_id])
	for def in NPC_CAST:
		if String(def.get("id", "")) == npc_id:
			return String(def.get("name", npc_id))
	if npc_id == String(RIVAL.get("id", "")):
		return String(RIVAL.get("name", npc_id))
	if npc_id in DATEABLE:
		return npc_id.capitalize()
	return npc_id


const CRIMES: = {
	"shoplift": {"name": "Shoplifting", "heat": 1, "bond": 500.0, "sentence_days": 2}, 
	"pickpocket": {"name": "Pickpocketing", "heat": 1, "bond": 750.0, "sentence_days": 3}, 
	"car_theft": {"name": "Car Theft", "heat": 2, "bond": 2500.0, "sentence_days": 14}, 
	"robbery": {"name": "Store Robbery", "heat": 3, "bond": 5000.0, "sentence_days": 30}, 
	"assault": {"name": "Assault with a Weapon", "heat": 2, "bond": 3000.0, "sentence_days": 21}, 
	"murder": {"name": "Homicide", "heat": 5, "bond": 25000.0, "sentence_days": 180}, 
}

const JAIL_DAILY_ROUTINE: = ["Count", "Breakfast", "Work assignment", "Yard", "Lunch", "Reading", "Dinner", "Lights out"]

static func business_by_id(bid: String) -> Dictionary:
	for b in BUSINESSES_LV:
		if b["id"] == bid:
			return b
	for b in BUSINESSES_CITY:
		if b["id"] == bid:
			return b
	for b in PLACES:
		if b["id"] == bid:
			return b
	for b in DISTRICT_BUSINESSES_GEN:
		if b["id"] == bid:
			return b
	return {}

static func gang_by_id(gid: String) -> Dictionary:
	for g in GANGS:
		if g["id"] == gid:
			return g
	return {}

static func outfit_by_id(oid: String) -> Dictionary:
	for o in OUTFITS:
		if o["id"] == oid:
			return o
	return {}

static func car_by_id(cid: String) -> Dictionary:
	for cd in CARS:
		if cd["id"] == cid:
			return cd
	return {}

static func job_by_id(jid: String) -> Dictionary:
	for j in JOBS:
		if j["id"] == jid:
			return j
	return {}

static func item_by_id(iid: String) -> Dictionary:
	for it in ITEMS:
		if it["id"] == iid:
			return it
	return {}

static func items_for_business(bid: String) -> Array:
	var out: = []
	for it in ITEMS:
		if it["business"] == bid:
			out.append(it)
	return out

static func jobs_for_business(bid: String) -> Array:
	var out: = []
	for j in JOBS:
		if j["business"] == bid:
			out.append(j)
	return out


# ---------------------------------------------------------------- v1.3 data
# Street Word: named neighbours who carry talk (no body needed; WARM simulation).
const WORD_CAST: = {
	"lupe": "Lupe", "carmen": "Carmen", "beto": "Beto", "dona_elena": "Dona Elena",
	"chuy": "Chuy", "padre_luis": "Padre Luis", "officer_ruiz": "Officer Ruiz",
	"memo": "Memo", "ms_ochoa": "Ms. Ochoa", "kiki": "Kiki",
}
# Adjacency over named NPCs (who talks to whom on the block).
const SOCIAL_GRAPH: = {
	"rosa": ["marta", "don_mateo", "lupe", "carmen", "dona_elena"],
	"marta": ["rosa", "carmen", "padre_luis", "mother"],
	"don_mateo": ["rosa", "tony", "beto", "chuy", "padre_luis"],
	"tony": ["don_mateo", "beto", "memo", "sal"],
	"sal": ["tony", "officer_ruiz", "memo"],
	"ellis": ["chuy", "memo", "kiki"],
	"mr_johnson": ["ms_ochoa", "beto"],
	"aunt": ["dona_elena", "mother", "lupe"],
	"mother": ["aunt", "marta", "brother", "ms_ochoa"],
	"brother": ["mother", "kiki"],
	"lupe": ["rosa", "aunt", "carmen"],
	"carmen": ["rosa", "marta", "lupe"],
	"beto": ["don_mateo", "tony", "mr_johnson", "chuy"],
	"dona_elena": ["rosa", "aunt", "padre_luis"],
	"chuy": ["don_mateo", "ellis", "beto", "kiki"],
	"padre_luis": ["marta", "don_mateo", "dona_elena", "officer_ruiz"],
	"officer_ruiz": ["sal", "padre_luis"],
	"memo": ["tony", "sal", "ellis"],
	"ms_ochoa": ["mr_johnson", "mother"],
	"kiki": ["ellis", "brother", "chuy"],
}
# Friend links (friend >= 50 between them): backers linked like this are NOT independent.
const SOCIAL_FRIENDS: = [["rosa", "marta"], ["rosa", "carmen"], ["marta", "carmen"], ["lupe", "carmen"], ["lupe", "rosa"],
	["aunt", "dona_elena"], ["mother", "aunt"], ["tony", "memo"], ["chuy", "kiki"]]
# Shared employer also breaks independence.
const SOCIAL_EMPLOYER: = {"beto": "warehouse", "ms_ochoa": "warehouse", "mr_johnson": "warehouse"}

# Outfit descriptions witnesses use (Street Word details / Outfit Heat).
const OUTFIT_LOOKS: = {"street": "grey hoodie", "sharp": "black suit", "gang": "red jacket", "worker": "work jacket"}

# District standing / territory (canon vocabulary). The 3D map uses older invented
# district ids; little_village is the 26th St build, pilsen is shown in the phone only.
const STANDING_DISTRICTS: = ["little_village", "pilsen"]
const TERRITORY_DEFAULT: = {"little_village": 35, "pilsen": 15}

# Economy (2015-true): payroll jobs pay on Friday 17:00; small-shop jobs pay cash at
# the end of the shift. Chicago minimum wage was $8.25 until July 1, 2015, then $10.00.
const PAYROLL_JOBS: = ["warehouse", "office_temp", "warehouse7_loader", "freight_loader", "airport_baggage", "airport_ticket", "patrol"]
const MIN_WAGE_JOBS: = ["dishwasher", "botas_clerk", "discos_counter", "donuts_n_clerk", "donuts_s_clerk"]
const MIN_WAGE_BEFORE: = 8.25
const MIN_WAGE_AFTER: = 10.0
const WAGE_RAISE_MINUTES: = 30 * 1440   # July 1, 2015 00:00 (game day 30)
const WAGE_RAISE_HOUR_CUT: = "dishwasher"  # the one boss who cuts an hour instead
const CICERO_JOBS: = []                    # none yet; Cicero stays at $8.25 when added
