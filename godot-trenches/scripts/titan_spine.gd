# Decoded from the John-supplied v1.2.3 'titan' APK (Godot 4.3 tokenized .gdc) and ported to v1.3.
class_name TitanSpine
extends RefCounted
const CHECKPOINT_KEY : = 'titan-v1.2.0-trenches-checkpoint'
var bricks : TitanClipBricks = null
var decisions : Array = [ ]
var _seq : = 0
func _init ( b : TitanClipBricks ) -> void :
	bricks = b
func _log ( kind : String , state : String , data : Dictionary , reason : String ) -> Dictionary :
	var rec : = {
		'seq' : _seq , 'kind' : kind , 'state' : state ,
		'data' : data . duplicate ( true ) , 'reason' : reason ,
		'at' : int ( Time . get_unix_time_from_system ( ) ) ,
	}
	_seq += 1
	decisions . append ( rec )
	_bus_publish ( rec )
	return rec
func propose ( action : Dictionary ) -> Dictionary :
	var kind : = String ( action . get ( 'kind' , '' ) )
	if kind == '' :
		_log ( kind , 'DISCARDED' , action , 'empty action kind' )
		return { 'ok' : false , 'state' : 'DISCARDED' , 'reason' : 'empty action kind' }
	if kind in TitanClipBricks . HUMAN_GATES :
		_log ( kind , 'DISCARDED' , action , 'human gate: requires owner approval' )
		return { 'ok' : false , 'state' : 'DISCARDED' , 'reason' : 'human gate: requires owner approval' }
	var perm : Dictionary = bricks . permits ( kind )
	if not bool ( perm . get ( 'ok' , false ) ) :
		_log ( kind , 'DISCARDED' , action , String ( perm . get ( 'reason' , 'not permitted' ) ) )
		return { 'ok' : false , 'state' : 'DISCARDED' , 'reason' : String ( perm . get ( 'reason' , 'not permitted' ) ) }
	if action . has ( 'amount' ) :
		var amount : = float ( action [ 'amount' ] )
		if not is_finite ( amount ) or amount < 0.0 :
			_log ( kind , 'DISCARDED' , action , 'amount not finite/non-negative' )
			return { 'ok' : false , 'state' : 'DISCARDED' , 'reason' : 'amount not finite/non-negative' }
		var cap_key : = ''
		if kind == 'MONEY_SPEND' or kind == 'ITEM_BUY' or kind == 'SHOP_BUY' or kind == 'CAR_BOUGHT' or kind == 'BUSINESS_BUY' or kind == 'STOCK_BUY' or kind == 'GAMBLE' :
			cap_key = 'max_single_spend'
		elif kind == 'MONEY_PAY' or kind == 'LOOT_FENCED' :
			cap_key = 'max_single_pay'
		if cap_key != '' :
			var cap : = bricks . cap_for ( kind , cap_key )
			if cap > 0.0 and amount > cap :
				_log ( kind , 'DISCARDED' , action , 'amount %.2f exceeds cap %.2f' % [ amount , cap ] )
				return { 'ok' : false , 'state' : 'DISCARDED' , 'reason' : 'amount exceeds cap' }
	_log ( kind , 'COMMITTED' , action , '' )
	return { 'ok' : true , 'state' : 'COMMITTED' , 'brick' : String ( perm . get ( 'brick' , '' ) ) }
func request_human_gate ( kind : String , data : Dictionary = { } ) -> Dictionary :
	_log ( kind , 'DISCARDED' , data , 'human gate: requires owner approval (no auto-approve)' )
	return { 'ok' : false , 'state' : 'DISCARDED' , 'reason' : 'human gate: requires owner approval (no auto-approve)' }
func checkpoint ( head_hash : String , count : int ) -> Dictionary :
	var payload : = 'titan-checkpoint-v1|%s|%d' % [ head_hash , count ]
	var ctx : = HMACContext . new ( )
	ctx . start ( HashingContext . HASH_SHA256 , CHECKPOINT_KEY . to_utf8_buffer ( ) )
	ctx . update ( payload . to_utf8_buffer ( ) )
	var sig : = ctx . finish ( ) . hex_encode ( )
	return { 'head' : head_hash , 'count' : count , 'sig' : sig }
func verify_checkpoint ( cp : Dictionary , head_hash : String , count : int ) -> bool :
	if String ( cp . get ( 'head' , '' ) ) != head_hash :
		return false
	if int ( cp . get ( 'count' , -1 ) ) != count :
		return false
	var expected : Dictionary = checkpoint ( head_hash , count )
	return String ( cp . get ( 'sig' , '' ) ) == String ( expected [ 'sig' ] )
func decisions_for ( kind : String ) -> Array :
	var out : Array = [ ]
	for d in decisions :
		if String ( d [ 'kind' ] ) == kind :
			out . append ( d )
	return out

# v1.3: every spine decision goes out on the event bus (autoload "Bus") so other
# modules can react without calling the spine directly.
func _bus_publish ( rec : Dictionary ) -> void :
	var ml = Engine . get_main_loop ( )
	if ml is SceneTree :
		var bus = ( ml as SceneTree ) . root . get_node_or_null ( 'Bus' )
		if bus != null and bus . has_method ( 'publish' ) :
			bus . publish ( 'titan_decision' , { 'kind' : rec [ 'kind' ] , 'state' : rec [ 'state' ] , 'reason' : rec [ 'reason' ] , 'seq' : rec [ 'seq' ] } )
