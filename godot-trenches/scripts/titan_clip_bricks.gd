# Decoded from the John-supplied v1.2.3 'titan' APK (Godot 4.3 tokenized .gdc) and ported to v1.3.
class_name TitanClipBricks
extends RefCounted
const BRICKS_DIR : = 'res://data/clip_bricks'
const FALLBACK_BRICKS : = [
	{
		'id' : 'core_play' , 'name' : 'Core Play' , 'version' : 1 ,
		'permits' : [ 'MONEY_PAY' , 'MONEY_SPEND' , 'ITEM_BUY' , 'ITEM_USE' ,
			'JOB_TAKE' , 'JOB_SHIFT' , 'HUSTLE' , 'MONEY_BANKED' , 'MONEY_WITHDRAWN' ] ,
		'prohibits' : [ 'LEDGER_REWRITE' , 'SAVE_EDIT' ] ,
		'caps' : { 'max_single_spend' : 25000.0 , 'max_single_pay' : 25000.0 } ,
		'owner_gates' : [ ] ,
	} ,
	{
		'id' : 'commerce' , 'name' : 'Commerce' , 'version' : 1 ,
		'permits' : [ 'SHOP_BUY' , 'STOCK_BUY' , 'STOCK_SELL' , 'GAMBLE' ,
			'LOOT_FENCED' , 'BUSINESS_BUY' , 'CAR_BOUGHT' ] ,
		'prohibits' : [ 'LEDGER_REWRITE' , 'SAVE_EDIT' ] ,
		'caps' : { 'max_single_spend' : 25000.0 , 'max_single_pay' : 25000.0 } ,
		'owner_gates' : [ ] ,
	} ,
	{
		'id' : 'street' , 'name' : 'Street' , 'version' : 1 ,
		'permits' : [ 'ROB_SHOP' , 'TURF_WAR' , 'GANG_JOIN' , 'CRIME' ] ,
		'prohibits' : [ 'LEDGER_REWRITE' , 'SAVE_EDIT' ] ,
		'caps' : { 'max_single_spend' : 25000.0 , 'max_single_pay' : 25000.0 } ,
		'owner_gates' : [ ] ,
	} ,
]
const HUMAN_GATES : = [ 'PUBLISH' , 'FIRST_CONTACT' , 'CHARGE' , 'CONSEQUENTIAL_ACT' ]
var bricks : Array = [ ]
var load_errors : Array = [ ]
func load_from_dir ( dir_path : String = BRICKS_DIR ) -> Dictionary :
	bricks = [ ]
	load_errors = [ ]
	var dir : = DirAccess . open ( dir_path )
	if dir == null :
		load_errors . append ( 'no brick directory at %s — using compiled-in fallback' % dir_path )
		bricks = FALLBACK_BRICKS . duplicate ( true )
		return { 'ok' : true , 'loaded' : bricks . size ( ) , 'errors' : load_errors , 'fallback' : true }
	var files : Array = [ ]
	dir . list_dir_begin ( )
	var fname : = dir . get_next ( )
	while fname != '' :
		if not dir . current_is_dir ( ) and fname . ends_with ( '.json' ) :
			files . append ( fname )
		fname = dir . get_next ( )
	dir . list_dir_end ( )
	files . sort ( )
	for f in files :
		var err : = _load_one ( dir_path . path_join ( f ) )
		if err != '' :
			load_errors . append ( '%s: %s' % [ f , err ] )
	if bricks . is_empty ( ) :
		load_errors . append ( 'no valid bricks in %s — using compiled-in fallback' % dir_path )
		bricks = FALLBACK_BRICKS . duplicate ( true )
		return { 'ok' : true , 'loaded' : 0 , 'errors' : load_errors , 'fallback' : true }
	return { 'ok' : true , 'loaded' : bricks . size ( ) , 'errors' : load_errors , 'fallback' : false }
func _load_one ( path : String ) -> String :
	var text : = FileAccess . get_file_as_string ( path )
	if text == '' :
		return 'empty or unreadable file'
	var parsed = JSON . parse_string ( text )
	if not ( parsed is Dictionary ) :
		return 'not a JSON object'
	var d : Dictionary = parsed
	var reason : = validate_declaration ( d )
	if reason != '' :
		return reason
	bricks . append ( d )
	return ''
static func validate_declaration ( d : Dictionary ) -> String :
	for k in [ 'id' , 'name' , 'version' , 'permits' , 'prohibits' , 'caps' , 'owner_gates' ] :
		if not d . has ( k ) :
			return 'missing field: ' + k
	if String ( d [ 'id' ] ) == '' :
		return 'empty brick id'
	if int ( d [ 'version' ] ) < 1 :
		return 'version must be >= 1'
	if not ( d [ 'permits' ] is Array ) or ( d [ 'permits' ] as Array ) . is_empty ( ) :
		return 'permits must be a non-empty array'
	for kind in d [ 'permits' ] :
		if not ( kind is String ) or String ( kind ) == '' :
			return 'permits contains a non-string kind'
		if String ( kind ) in HUMAN_GATES :
			return 'brick must not permit human-gated kind: ' + String ( kind )
	if not ( d [ 'prohibits' ] is Array ) :
		return 'prohibits must be an array'
	for kind in d [ 'prohibits' ] :
		if not ( kind is String ) or String ( kind ) == '' :
			return 'prohibits contains a non-string kind'
	if not ( d [ 'caps' ] is Dictionary ) :
		return 'caps must be an object'
	for cap_key in [ 'max_single_spend' , 'max_single_pay' ] :
		if d [ 'caps' ] . has ( cap_key ) :
			var v : = float ( d [ 'caps' ] [ cap_key ] )
			if not is_finite ( v ) or v <= 0.0 :
				return 'cap %s must be a positive number' % cap_key
	if not ( d [ 'owner_gates' ] is Array ) :
		return 'owner_gates must be an array'
	return ''
func permits ( kind : String ) -> Dictionary :
	for b in bricks :
		if String ( kind ) in ( b [ 'prohibits' ] as Array ) :
			return { 'ok' : false , 'reason' : 'prohibited by brick ' + String ( b [ 'id' ] ) }
	var found : = ''
	for b in bricks :
		if String ( kind ) in ( b [ 'permits' ] as Array ) :
			found = String ( b [ 'id' ] )
			break
	if found == '' :
		return { 'ok' : false , 'reason' : 'no active brick permits ' + kind }
	return { 'ok' : true , 'brick' : found }
func cap_for ( kind : String , cap_key : String ) -> float :
	var best : = -1.0
	for b in bricks :
		if String ( kind ) in ( b [ 'permits' ] as Array ) :
			var caps : Dictionary = b [ 'caps' ]
			if caps . has ( cap_key ) :
				var v : = float ( caps [ cap_key ] )
				if best < 0.0 or v < best :
					best = v
	return best
func brick_ids ( ) -> Array :
	var ids : Array = [ ]
	for b in bricks :
		ids . append ( String ( b [ 'id' ] ) )
	return ids
