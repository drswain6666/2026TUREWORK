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
$checklist = Join-Path $ProjectPath "tools/inventory_use_chain_gate_checklist.md"

Assert-Contains -Path $project -Pattern "InventoryGateway=" -Message "InventoryGateway autoload is registered"
Assert-Contains -Path $eventBus -Pattern "signal player_item_use_requested(slot_index: int)" -Message "InventoryEventBus defines item use request signal"
Assert-Contains -Path $eventBus -Pattern "signal inventory_request_rejected(reason: int, request_kind: int, slot_index: int)" -Message "InventoryEventBus defines inventory reject signal"
Assert-Contains -Path $eventBus -Pattern "func emit_player_item_use_requested(slot_index: int) -> void:" -Message "InventoryEventBus has use request emitter"
Assert-Contains -Path $eventBus -Pattern "func emit_inventory_request_rejected(reason: int, request_kind: int, slot_index: int) -> void:" -Message "InventoryEventBus has reject emitter"

Assert-Contains -Path $intent -Pattern "class_name InventoryIntent" -Message "InventoryIntent exists"
Assert-Contains -Path $command -Pattern "class_name InventoryCommand" -Message "InventoryCommand exists"
Assert-Contains -Path $arbiter -Pattern "class_name InventoryArbiter" -Message "InventoryArbiter exists"
Assert-Contains -Path $executor -Pattern "class_name InventoryCommandExecutor" -Message "InventoryCommandExecutor exists"
Assert-Contains -Path $reject -Pattern "class_name InventoryRejectReason" -Message "InventoryRejectReason exists"

Assert-Contains -Path $gateway -Pattern "InventoryEventBus.player_item_use_requested.connect(_on_player_item_use_requested)" -Message "InventoryGateway subscribes use request"
Assert-Contains -Path $gateway -Pattern "_submit_intent(InventoryIntentScript.use_slot(slot_index))" -Message "InventoryGateway maps request to intent"
Assert-Contains -Path $gateway -Pattern "InventoryArbiterScript.arbitrate(intent)" -Message "InventoryGateway calls arbiter"
Assert-Contains -Path $gateway -Pattern "InventoryCommandExecutorScript.execute(command)" -Message "InventoryGateway calls executor"

Assert-Contains -Path $runtime -Pattern "static func try_use_slot(slot_index: int) -> bool:" -Message "InventoryRuntime exposes bool use boundary"
Assert-Contains -Path $runtime -Pattern "static func get_total_slots() -> int:" -Message "InventoryRuntime exposes total slot count boundary"
Assert-Contains -Path $ui -Pattern "InventoryEventBus.emit_player_item_use_requested(_pending_drag_slot)" -Message "InventoryUI click use flows via request"
Assert-Contains -Path $ui -Pattern "InventoryEventBus.emit_player_item_use_requested(i)" -Message "InventoryUI hotkey use flows via request"

Assert-Contains -Path $checklist -Pattern "Scenario A: Click Use Request Path" -Message "Inventory use checklist exists"

Write-Output ""
Write-Output "[SUCCESS] Inventory use chain gate passed."
