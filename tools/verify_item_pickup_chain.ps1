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

Write-Output "== Item Pickup Chain Gate =="
Write-Output "Project: $ProjectPath"

$input = Join-Path $ProjectPath "src/content/entities/player/components/player_input_controller.gd"
$worldItems = Join-Path $ProjectPath "src/content/scenes/play_scene/play_scene_world_items.gd"
$eventBus = Join-Path $ProjectPath "src/core/autoload/inventory_event_bus.gd"
$pickupPort = Join-Path $ProjectPath "src/framework/items/world_item_pickup_port.gd"
$standardPort = Join-Path $ProjectPath "src/framework/items/standard_world_item_pickup_port.gd"
$inventoryRt = Join-Path $ProjectPath "src/core/runtime/player_inventory_runtime.gd"
$checklist = Join-Path $ProjectPath "tools/item_pickup_chain_gate_checklist.md"

Assert-Contains -Path $input -Pattern "InventoryEventBus.emit_player_item_pickup_requested(" -Message "Player input emits pickup request event"
Assert-Contains -Path $eventBus -Pattern "signal player_item_pickup_requested(" -Message "InventoryEventBus defines pickup request signal"
Assert-Contains -Path $worldItems -Pattern "InventoryEventBus.player_item_pickup_requested.connect(_on_player_item_pickup_requested)" -Message "World item runtime subscribes pickup request"
Assert-Contains -Path $worldItems -Pattern "_pickup_port.call(" -Message "World item runtime uses pickup port for inventory write"
Assert-Contains -Path $pickupPort -Pattern "func try_add_item(" -Message "Pickup port exposes add-item boundary"
Assert-Contains -Path $standardPort -Pattern "return InventoryGateway.request_add_item(item_id, count)" -Message "Standard pickup port routes through inventory gateway"
Assert-Contains -Path $inventoryRt -Pattern "InventoryEventBus.emit_player_item_dropped(" -Message "Inventory runtime emits drop event instead of direct spawn"
Assert-Contains -Path $checklist -Pattern "Scenario A: Right-Click Pickup Request" -Message "Pickup behavior checklist exists"

Write-Output ""
Write-Output "[SUCCESS] Item pickup chain gate passed."
