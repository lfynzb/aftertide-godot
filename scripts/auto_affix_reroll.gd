extends RefCounted

const Catalog := preload("res://scripts/catalog.gd")
const INTERVAL := 0.18
const BATCH_SIZE := 8
const BATCH_TIME_US := 7000

var game: Node
var _job: Dictionary = {}
var _owner: Array = []
var _target_item: Array = []
var _approved: Array = []
var _remaining := INTERVAL

func busy() -> bool:
	return _job.get("status") in ["running", "confirm"]

func reset() -> void:
	_job.clear()
	_approved.clear()

func status(uid: String, chip_index: int) -> Dictionary:
	if _job.get("uid") != uid or _job.get("chip_index") != chip_index:
		return {}
	return _job.duplicate(true)

func start(uid: String, chip_index: int, targets: Dictionary) -> String:
	if busy():
		return "已有自动洗练正在进行。"
	if not _selected(uid, chip_index):
		return "请在工坊选中要洗练的装备或芯片。"
	var chip := chip_index >= 0
	var entry := _entry(uid, chip_index)
	var affixes := _affixes(entry, chip)
	if affixes.is_empty():
		return "目标还没有已解锁的词条。"
	var pool := Catalog.plugin_affix_pool(entry) if chip else Catalog.affix_pool(entry)
	var normalized := {}
	if targets.is_empty():
		return "请至少设置一个词条目标。"
	for index in targets:
		var goal = targets[index]
		if not index is int or index < 0 or index >= affixes.size() or not goal is Dictionary:
			return "有词条目标已失效，请重新选择。"
		var rarity = goal.get("rarity")
		var id := Catalog.canonical_affix_id(str(goal.get("id", "")))
		if id not in pool or not rarity is int or rarity < -1 or rarity >= Catalog.AFFIX_QUALITY_WEIGHTS.size():
			return "所选词条或品质不适用于当前目标。"
		normalized[index] = {"id":id, "rarity":rarity}
	var conflicts := _locked_conflicts(affixes, _locks(entry, chip), normalized)
	if not conflicts.is_empty():
		return conflicts
	game.stop_auto_enhancement("已切换自动洗练。", false)
	_owner = _context()
	_target_item = [entry.get("id"), entry.get("uid"), affixes.size()]
	_approved.clear()
	_remaining = INTERVAL
	_job = {"uid":uid, "chip_index":chip_index, "targets":normalized, "total":normalized.size(),
		"status":"running", "attempts":0, "spent":0, "matched":[], "next_cost":0,
		"message":"自动洗练进行中。", "protected":[]}
	_run_batch(0)
	return ""

func stop(message: String) -> bool:
	if not busy():
		return false
	_finish("stopped", message)
	return true

func resume(uid: String, chip_index: int) -> String:
	if _job.get("status") != "confirm" or _job.uid != uid or _job.chip_index != chip_index:
		return "当前没有待确认的自动洗练。"
	if not _context_valid():
		stop("洗练对象或页面已改变，自动洗练已停止。")
		return _job.message
	var entry := _entry(uid, chip_index)
	var losses: Array = game.affix_reroll_protected(entry, chip_index >= 0)
	# Locks may be added while paused. A different set of losses needs review.
	var new_losses := losses.filter(func(loss): return loss not in _job.protected)
	if not new_losses.is_empty():
		_job.protected = losses
		return "待覆盖的词条已变化，请重新确认。"
	_approved = losses.duplicate(true)
	_job.protected = []
	_job.status = "running"
	_job.message = "自动洗练进行中。"
	_remaining = 0.0
	return ""

func tick(delta: float) -> bool:
	if not busy():
		return false
	if not _context_valid():
		return stop("已离开工坊或切换目标，自动洗练已停止。")
	if _job.status != "running":
		return false
	_remaining -= delta
	if _remaining > 0.0:
		return false
	_remaining = INTERVAL
	_run_batch(BATCH_SIZE)
	return true

func _selected(uid: String, chip_index: int) -> bool:
	if uid.is_empty() or not game.uses_shelter_menu() or game.transitioning or game.state.health <= 0:
		return false
	if game.coop.phase not in ["offline", "lobby"] or game.hud.panel_name != "base":
		return false
	var ui = game.hud.base_ui
	if ui.tab != "workshop":
		return false
	if chip_index >= 0:
		return ui.workshop_page == "chips" and ui.chip_host_uid == uid and ui.chip_slot == chip_index
	return ui.workshop_page == "equipment" and ui.workshop_uid == uid and uid in game.state.equipped.values()

func _context() -> Array:
	return [game.active_profile_slot, game.save_path, game.state.get_instance_id(), game.expedition.get_instance_id()]

func _context_valid() -> bool:
	if not _selected(_job.uid, _job.chip_index) or _context() != _owner:
		return false
	var entry := _entry(_job.uid, _job.chip_index)
	return [entry.get("id"), entry.get("uid"), _affixes(entry, _job.chip_index >= 0).size()] == _target_item

func _entry(uid: String, chip_index: int) -> Dictionary:
	if chip_index >= 0:
		return game.expedition._installed_equipment_chip(game.state, uid, chip_index)
	return game.state.get_item(uid)

func _affixes(entry: Dictionary, chip: bool) -> Array:
	return entry.get("plugin_affixes" if chip else "affixes", [])

func _locks(entry: Dictionary, chip: bool) -> Array:
	return Catalog.valid_lock_indices(entry.get("plugin_locks" if chip else "affix_locks", []), _affixes(entry, chip).size())

func _matches(affix: Dictionary, goal: Dictionary) -> bool:
	return Catalog.canonical_affix_id(str(affix.get("id", ""))) == goal.id and (goal.rarity == -1 or Catalog.affix_quality(affix) == goal.rarity)

func _locked_conflicts(affixes: Array, locks: Array, targets: Dictionary) -> String:
	for index in targets:
		if index in locks and not _matches(affixes[index], targets[index]):
			return "第 %d 条已锁定且未符合目标，请先解除锁定。" % (index + 1)
	return ""

func _finish(state: String, message: String) -> void:
	_job.status = state
	_job.message = message
	_job.protected = []
	_job.next_cost = 0
	_approved.clear()

func _run_batch(limit: int) -> void:
	var state: SurvivalState = game.state
	var bank: ExpeditionState = game.expedition
	var uid: String = _job.uid
	var chip_index: int = _job.chip_index
	var chip := chip_index >= 0
	var previous := _job.duplicate(true)
	var original_state := state.serialize()
	var original_bank := bank.serialize()
	var revision := bank.revision
	var deadline := Time.get_ticks_usec() + BATCH_TIME_US
	for attempt in range(limit + 1):
		var entry := _entry(uid, chip_index)
		var affixes := _affixes(entry, chip)
		var locks := _locks(entry, chip)
		var conflicts := _locked_conflicts(affixes, locks, _job.targets)
		if not conflicts.is_empty():
			_finish("stopped", conflicts)
			break
		var matched := []
		var previous_lock_count := locks.size()
		for index in _job.targets:
			if not _matches(affixes[index], _job.targets[index]):
				continue
			matched.append(index)
			if index not in locks:
				locks.append(index)
		_job.matched = matched
		if locks.size() != previous_lock_count:
			if chip:
				bank.set_chip_locks(state, uid, chip_index, locks)
			else:
				bank.set_gear_locks(state, uid, locks)
			entry = _entry(uid, chip_index)
		if matched.size() == _job.total:
			_finish("complete", "所有目标词条已命中并锁定。")
			break
		var cost := bank._affix_group_quote(entry, locks, chip)
		_job.next_cost = int(cost.credits)
		if bank.credits < _job.next_cost or cost.max:
			_finish("stopped", "金币不足，自动洗练已停止。" if bank.credits < _job.next_cost else "当前没有可洗练的词条。")
			break
		var losses: Array = game.affix_reroll_protected(entry, chip)
		if not losses.is_empty() and losses != _approved:
			_job.status = "confirm"
			_job.message = "继续洗练会覆盖需要确认的词条。"
			_job.protected = losses
			break
		# Inspect and lock the result even when the last paid roll used the batch budget.
		if attempt == limit or (attempt > 0 and Time.get_ticks_usec() >= deadline):
			break
		var roll := bank._roll_counter
		var credits := bank.credits
		var message := bank.reroll_chip(state, uid, chip_index, locks) if chip else bank.reroll_item_all(state, uid, locks)
		_approved.clear()
		if bank._roll_counter == roll:
			_finish("stopped", message)
			break
		_job.attempts += 1
		_job.spent += credits - bank.credits
	if bank.revision != revision and not game.save_game(false):
		game._restore_enhancement_transaction(original_state, original_bank)
		_job = previous
		_finish("stopped", "存档写入失败，本批词条、锁定和金币已恢复。")
