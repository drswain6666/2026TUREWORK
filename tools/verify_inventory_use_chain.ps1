param(
	[string]$ProjectPath = "H:\GodotGame\test-1"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Assert-Contains {
	param(
		[string]$Path,
		[string]$Pattern,
		[string]$Message
	)
	$hit = Select-String -Path $Path -Pattern $Pattern -SimpleMatch
	if (-not $hit) {
		throw "[FAIL] $Message`n  file=$Path`n  expected pattern: $Pattern"
	}
	Write-Output "[PASS] $Message"
}

function Assert-NotContains {
	param(
		[string]$Path,
		[string]$Pattern,
		[string]$Message
	)
	$hit = Select-String -Path $Path -Pattern $Pattern -SimpleMatch
	if ($hit) {
		throw "[FAIL] $Message`n  file=$Path`n  forbidden pattern: $Pattern"
	}
	Write-Output "[PASS] $Message"
}

function Assert-NoUnapprovedInventoryAddItemCall {
	param(
		[string]$RootPath,
		[string[]]$AllowedPaths,
		[string]$Message
	)
	$hits = Get-ChildItem -Path $RootPath -Recurse -File | Select-String -Pattern "InventoryRuntimeScript.add_item(" -SimpleMatch
	$violations = @()
	foreach ($hit in $hits) {
		$path = $hit.Path
		$allowed = $false
		foreach ($allow in $AllowedPaths) {
			if ($path -eq $allow) {
				$allowed = $true
				break
			}
		}
		if (-not $allowed) {
			$violations += "${path}:$($hit.LineNumber): $($hit.Line.Trim())"
		}
	}
	if ($violations.Count -gt 0) {
		$detail = ($violations -join "`n")
		throw "[FAIL] $Message`n$detail"
	}
	Write-Output "[PASS] $Message"
}

Write-Output "== Inventory Use Chain Gate =="
Write-Output "Project: $ProjectPath"

$project = Join-Path $ProjectPath "project.godot"
$eventBus = Join-Path $ProjectPath "src/core/autoload/inventory_event_bus.gd"
$gateway = Join-Path $ProjectPath "src/core/inventory/inventory_gateway.gd"
$intent = Join-Path $ProjectPath "src/core/inventory/inventory_intent.gd"
$arbiter = Join-Path $ProjectPath "src/core/inventory/inventory_arbiter.gd"
$command = Join-Path $ProjectPath "src/core/inventory/inventory_command.gd"
$executor = Join-Path $ProjectPath "src/core/inventory/inventory_command_executor.gd"
$reject = Join-Path $ProjectPath "src/core/inventory/inventory_reject_reason.gd"
$runtime = Join-Path $ProjectPath "src/core/runtime/inventory_runtime.gd"
$ui = Join-Path $ProjectPath "src/ui/battle_hud/components/inventory/inventory_ui.gd"
$battleHudRoot = Join-Path $ProjectPath "src/ui/battle_hud/battle_hud.gd"
$playScene = Join-Path $ProjectPath "src/content/scenes/play_scene/play_scene.gd"
$pickupPort = Join-Path $ProjectPath "src/framework/items/standard_world_item_pickup_port.gd"
$taskMgr = Join-Path $ProjectPath "src/content/scenes/play_scene/levels/level_task_manager.gd"
$checklist = Join-Path $ProjectPath "tools/inventory_use_chain_gate_checklist.md"

Assert-Contains -Path $project -Pattern "InventoryGateway=" -Message "InventoryGateway autoload is registered"
Assert-Contains -Path $eventBus -Pattern "signal player_item_use_requested(slot_index: int)" -Message "InventoryEventBus defines item use request signal"
Assert-Contains -Path $eventBus -Pattern "signal player_item_move_requested(from_slot: int, to_slot: int)" -Message "InventoryEventBus defines item move request signal"
Assert-Contains -Path $eventBus -Pattern "signal player_item_discard_requested(slot_index: int, world_position: Vector2)" -Message "InventoryEventBus defines item discard request signal"
Assert-Contains -Path $eventBus -Pattern "signal inventory_request_rejected(reason: int, request_kind: int, slot_index: int)" -Message "InventoryEventBus defines inventory reject signal"
Assert-Contains -Path $eventBus -Pattern "func emit_player_item_use_requested(slot_index: int) -> void:" -Message "InventoryEventBus has use request emitter"
Assert-Contains -Path $eventBus -Pattern "func emit_player_item_move_requested(from_slot: int, to_slot: int) -> void:" -Message "InventoryEventBus has move request emitter"
Assert-Contains -Path $eventBus -Pattern "func emit_player_item_discard_requested(slot_index: int, world_position: Vector2) -> void:" -Message "InventoryEventBus has discard request emitter"
Assert-Contains -Path $eventBus -Pattern "func emit_inventory_request_rejected(reason: int, request_kind: int, slot_index: int) -> void:" -Message "InventoryEventBus has reject emitter"

Assert-Contains -Path $intent -Pattern "class_name InventoryIntent" -Message "InventoryIntent exists"
Assert-Contains -Path $command -Pattern "class_name InventoryCommand" -Message "InventoryCommand exists"
Assert-Contains -Path $arbiter -Pattern "class_name InventoryArbiter" -Message "InventoryArbiter exists"
Assert-Contains -Path $arbiter -Pattern "Kind.CLEAR_ALL_DEBUG" -Message "InventoryArbiter handles debug clear intent"
Assert-Contains -Path $executor -Pattern "class_name InventoryCommandExecutor" -Message "InventoryCommandExecutor exists"
Assert-Contains -Path $executor -Pattern "Type.CLEAR_ALL_DEBUG" -Message "InventoryCommandExecutor handles debug clear command"
Assert-Contains -Path $reject -Pattern "class_name InventoryRejectReason" -Message "InventoryRejectReason exists"

Assert-Contains -Path $gateway -Pattern "InventoryEventBus.player_item_use_requested.connect(_on_player_item_use_requested)" -Message "InventoryGateway subscribes use request"
Assert-Contains -Path $gateway -Pattern "InventoryEventBus.player_item_move_requested.connect(_on_player_item_move_requested)" -Message "InventoryGateway subscribes move request"
Assert-Contains -Path $gateway -Pattern "InventoryEventBus.player_item_discard_requested.connect(_on_player_item_discard_requested)" -Message "InventoryGateway subscribes discard request"
Assert-Contains -Path $gateway -Pattern "_submit_intent(InventoryIntentScript.use_slot(slot_index))" -Message "InventoryGateway maps request to intent"
Assert-Contains -Path $gateway -Pattern "_submit_intent(InventoryIntentScript.move_slot(from_slot, to_slot))" -Message "InventoryGateway maps move request to intent"
Assert-Contains -Path $gateway -Pattern "_submit_intent(InventoryIntentScript.discard_slot(slot_index, world_position))" -Message "InventoryGateway maps discard request to intent"
Assert-Contains -Path $gateway -Pattern "func request_add_item(item_id: StringName, count: int) -> int:" -Message "InventoryGateway exposes add-item request boundary"
Assert-Contains -Path $gateway -Pattern "func request_clear_all_debug() -> bool:" -Message "InventoryGateway exposes debug-only clear boundary"
Assert-Contains -Path $gateway -Pattern "InventoryIntentScript.add_item(item_id, count)" -Message "InventoryGateway maps add-item request to intent"
Assert-Contains -Path $gateway -Pattern "InventoryIntentScript.clear_all_debug()" -Message "InventoryGateway maps debug clear request to intent"
Assert-Contains -Path $gateway -Pattern "InventoryArbiterScript.arbitrate(intent)" -Message "InventoryGateway calls arbiter"
Assert-Contains -Path $gateway -Pattern "InventoryCommandExecutorScript.execute_with_result(command)" -Message "InventoryGateway uses executor result for add-item flow"

Assert-Contains -Path $runtime -Pattern "static func try_use_slot(slot_index: int) -> bool:" -Message "InventoryRuntime exposes bool use boundary"
Assert-Contains -Path $runtime -Pattern "static func try_merge_or_move(from_slot: int, to_slot: int) -> bool:" -Message "InventoryRuntime exposes bool move boundary"
Assert-Contains -Path $runtime -Pattern "static func discard_slot(slot_index: int, world_position: Vector2) -> bool:" -Message "InventoryRuntime exposes bool discard boundary"
Assert-Contains -Path $runtime -Pattern "static func add_item(item_id: StringName, count: int) -> int:" -Message "InventoryRuntime exposes add-item boundary"
Assert-Contains -Path $runtime -Pattern "static func get_total_slots() -> int:" -Message "InventoryRuntime exposes total slot count boundary"
Assert-Contains -Path $ui -Pattern "InventoryEventBus.emit_player_item_use_requested(_pending_drag_slot)" -Message "InventoryUI click use flows via request"
Assert-Contains -Path $ui -Pattern "InventoryEventBus.emit_player_item_use_requested(i)" -Message "InventoryUI hotkey use flows via request"
Assert-Contains -Path $ui -Pattern "InventoryEventBus.emit_player_item_move_requested(_drag_from_slot, target)" -Message "InventoryUI drag move flows via request"
Assert-Contains -Path $ui -Pattern "InventoryEventBus.emit_player_item_discard_requested(_drag_from_slot, _viewport_to_world(global_mouse))" -Message "InventoryUI discard flows via request"
Assert-NotContains -Path $ui -Pattern "InventoryRuntimeScript.try_merge_or_move(" -Message "InventoryUI no longer calls runtime move directly"
Assert-NotContains -Path $ui -Pattern "InventoryRuntimeScript.discard_slot(" -Message "InventoryUI no longer calls runtime discard directly"
Assert-NotContains -Path $battleHudRoot -Pattern "InventoryRuntimeScript.set_owner_entity(" -Message "BattleHUD no longer binds inventory owner; PlayScene owns binding"
Assert-Contains -Path $playScene -Pattern "InventoryRuntimeScript.set_owner_entity(character)" -Message "PlayScene binds inventory owner when current character is set"
Assert-Contains -Path $pickupPort -Pattern "InventoryGateway.request_add_item(item_id, count)" -Message "World pickup port routes add-item through InventoryGateway"
Assert-Contains -Path $taskMgr -Pattern "InventoryGateway.request_add_item(StringName(reward_value_1), maxi(1, reward_value_2))" -Message "Task reward item grant routes through InventoryGateway"
Assert-NoUnapprovedInventoryAddItemCall -RootPath (Join-Path $ProjectPath "src") -AllowedPaths @($executor) -Message "Inventory add-item writes are routed through gateway/command path"

Assert-Contains -Path $checklist -Pattern "Scenario A: Click Use Request Path" -Message "Inventory use checklist exists"

Write-Output ""
Write-Output "[SUCCESS] Inventory use chain gate passed."
