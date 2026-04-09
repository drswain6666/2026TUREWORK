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

Write-Output "== Buff Chain Gate =="
Write-Output "Project: $ProjectPath"

$gateway = Join-Path $ProjectPath "src/framework/buffs/buff_runtime_gateway.gd"
$applyBuff = Join-Path $ProjectPath "src/framework/abilities/components/ability_apply_buff.gd"
$onHitBuff = Join-Path $ProjectPath "src/framework/abilities/components/ability_on_hit_apply_buff.gd"
$toggleBuff = Join-Path $ProjectPath "src/framework/abilities/components/ability_toggle_buff.gd"
$sustainedToggle = Join-Path $ProjectPath "src/framework/abilities/components/ability_sustained_toggle.gd"
$projectile = Join-Path $ProjectPath "src/framework/abilities/base/projectile_manifest.gd"
$consumable = Join-Path $ProjectPath "src/framework/items/consumable_effect_applier.gd"
$equipSync = Join-Path $ProjectPath "src/framework/items/inventory_equipment_sync.gd"
$checklist = Join-Path $ProjectPath "tools/buff_chain_gate_checklist.md"

Assert-Contains -Path $gateway -Pattern "class_name BuffRuntimeGateway" -Message "Buff runtime gateway exists"
Assert-Contains -Path $gateway -Pattern "static func try_apply(" -Message "Buff gateway has apply entry"
Assert-Contains -Path $gateway -Pattern "static func try_remove(" -Message "Buff gateway has remove entry"
Assert-Contains -Path $gateway -Pattern "static func remove_by_source(" -Message "Buff gateway has remove-by-source entry"

Assert-Contains -Path $applyBuff -Pattern "BuffRuntimeGatewayScript.try_apply(" -Message "AbilityApplyBuff routes through gateway"
Assert-Contains -Path $onHitBuff -Pattern "BuffRuntimeGatewayScript.try_apply(" -Message "AbilityOnHitApplyBuff routes through gateway"
Assert-Contains -Path $toggleBuff -Pattern "BuffRuntimeGatewayScript.try_apply(" -Message "AbilityToggleBuff routes apply through gateway"
Assert-Contains -Path $toggleBuff -Pattern "BuffRuntimeGatewayScript.try_remove(" -Message "AbilityToggleBuff routes remove through gateway"
Assert-Contains -Path $sustainedToggle -Pattern "BuffRuntimeGatewayScript.try_apply(" -Message "AbilitySustainedToggle routes apply through gateway"
Assert-Contains -Path $sustainedToggle -Pattern "BuffRuntimeGatewayScript.try_remove(" -Message "AbilitySustainedToggle routes remove through gateway"
Assert-Contains -Path $projectile -Pattern "BuffRuntimeGatewayScript.try_apply(" -Message "ProjectileManifest routes hit buff through gateway"
Assert-Contains -Path $consumable -Pattern "BuffRuntimeGatewayScript.try_apply(" -Message "ConsumableEffectApplier routes through gateway"
Assert-Contains -Path $equipSync -Pattern "BuffRuntimeGatewayScript.remove_by_source(" -Message "InventoryEquipmentSync remove path routes through gateway"
Assert-Contains -Path $equipSync -Pattern "BuffRuntimeGatewayScript.try_apply(" -Message "InventoryEquipmentSync apply path routes through gateway"

Assert-NotContains -Path $applyBuff -Pattern "get_component(BuffComponent)" -Message "AbilityApplyBuff no longer directly queries BuffComponent"
Assert-NotContains -Path $onHitBuff -Pattern "get_component(BuffComponent)" -Message "AbilityOnHitApplyBuff no longer directly queries BuffComponent"
Assert-NotContains -Path $toggleBuff -Pattern "get_component(BuffComponent)" -Message "AbilityToggleBuff no longer directly queries BuffComponent"
Assert-NotContains -Path $sustainedToggle -Pattern "get_component(BuffComponent)" -Message "AbilitySustainedToggle no longer directly queries BuffComponent"
Assert-NotContains -Path $projectile -Pattern "get_component(BuffComponent)" -Message "ProjectileManifest no longer directly queries BuffComponent"
Assert-NotContains -Path $consumable -Pattern "get_component(BuffComponent)" -Message "ConsumableEffectApplier no longer directly queries BuffComponent"
Assert-NotContains -Path $equipSync -Pattern "get_component(BuffComponent)" -Message "InventoryEquipmentSync no longer directly queries BuffComponent"

Assert-Contains -Path $checklist -Pattern "Scenario A: Apply Buff" -Message "Buff behavior checklist exists"

Write-Output ""
Write-Output "[SUCCESS] Buff chain gate passed."
