class_name Economy32
extends RefCounted
## Currency denomination only; never rescales item quantity, affix value or combat stats.
const VERSION:int=32
const DIVISOR:int=10
const MONEY_FIELDS:Array[String]=["credits","pending_coins","legacy_value","paid","credits_spent","banked","earned","lost","carried_value","loot_value","lost_value","entry_fee","net_value","raid_entry_fee","raid_entry_value","entry_value","brought_in_value","carried_out_value","extracted_value","net_extracted_value","sale_balance","total_earned","total_spent","coins_earned","coins_spent","coins","starting_coins"]

static func amount(old_amount:int)->int:
	# Signed integer division truncates toward zero. At most nine old coins are discarded.
	@warning_ignore("integer_division")
	var result:int=old_amount/DIVISOR
	return result

static func migrate_save(data:Dictionary)->bool:
	if int(data.get("currency_version",0))>=VERSION:return false
	_migrate_node(data)
	data.currency_version=VERSION
	if data.get("expedition") is Dictionary:data.expedition.currency_version=VERSION
	return true

static func _migrate_node(node)->void:
	if node is Dictionary:
		if int(node.get("currency_version",0))>=VERSION:return
		for key in node.keys():
			var value=node[key]
			if str(key) in MONEY_FIELDS and (value is int or value is float):node[key]=amount(int(value))
			elif value is Dictionary or value is Array:_migrate_node(value)
	elif node is Array:
		for value in node:
			if value is Dictionary or value is Array:_migrate_node(value)
