param(
	[string]$ProjectPath = "H:\GodotGame\test-1",
	[string]$GodotExe = "H:\Godot_v4.6-stable_win64.exe"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Invoke-Gate {
	param(
		[string]$Name,
		[string]$ScriptPath,
		[hashtable]$Arguments = @{}
	)
	Write-Output ""
	Write-Output "== Running gate: $Name =="
	$params = @{}
	foreach ($k in $Arguments.Keys) {
		$params[$k] = $Arguments[$k]
	}
	& $ScriptPath @params
}

$toolsPath = Join-Path $ProjectPath "tools"

$combatGate = Join-Path $toolsPath "verify_combat_main_chain.ps1"
$inventoryGate = Join-Path $toolsPath "verify_inventory_use_chain.ps1"
$pickupGate = Join-Path $toolsPath "verify_item_pickup_chain.ps1"
$progressionGate = Join-Path $toolsPath "verify_progression_chain.ps1"
$progressionBehaviorGate = Join-Path $toolsPath "verify_progression_behavior_gate.ps1"
$buffGate = Join-Path $toolsPath "verify_buff_chain.ps1"
$levelGate = Join-Path $toolsPath "verify_level_chain.ps1"
$levelBehaviorGate = Join-Path $toolsPath "verify_level_behavior_gate.ps1"
$presentationFeedbackGate = Join-Path $toolsPath "verify_presentation_feedback_chain.ps1"
$skillDbTresGate = Join-Path $toolsPath "verify_skill_db_parameters_in_tres.ps1"

Invoke-Gate -Name "Combat Main Chain" -ScriptPath $combatGate -Arguments @{
	ProjectPath = $ProjectPath
	GodotExe = $GodotExe
}
Invoke-Gate -Name "Inventory Use Chain" -ScriptPath $inventoryGate -Arguments @{
	ProjectPath = $ProjectPath
}
Invoke-Gate -Name "Item Pickup Chain" -ScriptPath $pickupGate -Arguments @{
	ProjectPath = $ProjectPath
}
Invoke-Gate -Name "Progression Chain" -ScriptPath $progressionGate -Arguments @{
	ProjectPath = $ProjectPath
}
Invoke-Gate -Name "Progression Behavior" -ScriptPath $progressionBehaviorGate -Arguments @{
	ProjectPath = $ProjectPath
}
Invoke-Gate -Name "Buff Chain" -ScriptPath $buffGate -Arguments @{
	ProjectPath = $ProjectPath
}
Invoke-Gate -Name "Level Chain" -ScriptPath $levelGate -Arguments @{
	ProjectPath = $ProjectPath
}
Invoke-Gate -Name "Level Behavior" -ScriptPath $levelBehaviorGate -Arguments @{
	ProjectPath = $ProjectPath
}
Invoke-Gate -Name "Presentation Feedback Chain" -ScriptPath $presentationFeedbackGate -Arguments @{
	ProjectPath = $ProjectPath
}
Invoke-Gate -Name "Skill DB parameters vs AbilityStats .tres" -ScriptPath $skillDbTresGate -Arguments @{
	ProjectPath = $ProjectPath
}

Write-Output ""
Write-Output "[SUCCESS] Unified architecture gate passed."
