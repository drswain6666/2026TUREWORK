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

Write-Output "== Progression Behavior Gate =="
Write-Output "Project: $ProjectPath"

$abilityProg = Join-Path $ProjectPath "src/framework/abilities/base/ability_progression_runtime.gd"
$attrProg = Join-Path $ProjectPath "src/framework/stats/attribute/attribute_progression_runtime.gd"
$attrUi = Join-Path $ProjectPath "src/ui/attribute_select/attribute_select_ui.gd"
$battleHud = Join-Path $ProjectPath "src/ui/battle_hud/battle_hud.gd"
$checklist = Join-Path $ProjectPath "tools/progression_chain_gate_checklist.md"

Assert-Contains -Path $abilityProg -Pattern "ProgressionRejectReasonScript.Type.SKILL_POINTS_NOT_ENOUGH" -Message "Upgrade runtime rejects when points are insufficient"
Assert-Contains -Path $abilityProg -Pattern "ProgressionRejectReasonScript.Type.SKILL_MAX_LEVEL" -Message "Upgrade runtime rejects when skill is max level"
Assert-Contains -Path $attrProg -Pattern "ProgressionRejectReasonScript.Type.ATTRIBUTE_NOT_UNLOCKED" -Message "Attribute runtime rejects when unlock level not reached"

Assert-Contains -Path $battleHud -Pattern "ProgressionRejectReasonScript.Type.SKILL_POINTS_NOT_ENOUGH" -Message "HUD has message mapping for insufficient points"
Assert-Contains -Path $battleHud -Pattern "ProgressionRejectReasonScript.Type.SKILL_MAX_LEVEL" -Message "HUD has message mapping for max level"
Assert-Contains -Path $battleHud -Pattern "ProgressionRejectReasonScript.Type.ATTRIBUTE_NOT_UNLOCKED" -Message "HUD has message mapping for attribute unlock"
Assert-Contains -Path $battleHud -Pattern "ProgressionRejectReasonScript.RequestKind.GRANT_EXPERIENCE" -Message "HUD maps grant experience reject kind"
Assert-Contains -Path $attrUi -Pattern "ProgressionEventBus.emit_request_attribute_apply(_pending_entity, option)" -Message "Attribute UI emits apply intent request"
Assert-Contains -Path $attrUi -Pattern "ProgressionEventBus.attribute_selected.connect(_on_attribute_selected)" -Message "Attribute UI closes on selected event"

Assert-Contains -Path $checklist -Pattern "Scenario E: Structured Reject Observability" -Message "Checklist covers reject observability scenario"
Assert-Contains -Path $checklist -Pattern "Scenario B2: Attribute Apply Request Path" -Message "Checklist covers attribute apply request path"

Write-Output ""
Write-Output "[SUCCESS] Progression behavior gate passed."
