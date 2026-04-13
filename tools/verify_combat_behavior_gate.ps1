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

Write-Output "== Combat Behavior Gate (Lightweight) =="
Write-Output "Project: $ProjectPath"

$idle = Join-Path $ProjectPath "src/content/entities/character/states/character_idle.gd"
$spellButton = Join-Path $ProjectPath "src/ui/battle_hud/components/spell_button/spell_button.gd"
$enemyAi = Join-Path $ProjectPath "src/framework/entities/enemy_ai/enemy_skill_ai_runtime.gd"
$sm = Join-Path $ProjectPath "src/core/combat/combat_actor_state_machine.gd"
$entity = Join-Path $ProjectPath "src/framework/entities/entity.gd"
$checklist = Join-Path $ProjectPath "tools/combat_behavior_gate_checklist.md"

Assert-Contains -Path $idle -Pattern "CombatIntent.attack_target(" -Message "Auto attack scene hook: idle can emit attack_target intent"
Assert-Contains -Path $spellButton -Pattern "CombatIntent.cast_ability_by_instance(" -Message "Active cast scene hook: UI emits cast intent"
Assert-Contains -Path $enemyAi -Pattern "CombatIntent.cast_ability_by_instance(" -Message "Enemy chase cast scene hook: AI emits cast intent"
Assert-Contains -Path $sm -Pattern "if _state.current_command == CombatCommand.Type.CAST_ABILITY and not _is_command_casting(ac):" -Message "Command residue recovery: CAST command can recover to NONE"
Assert-Contains -Path $entity -Pattern "CombatEventBus.emit_combat_intent_rejected(" -Message "Reject reason remains observable on event bus"
Assert-Contains -Path $checklist -Pattern "Scenario A: Auto Attack" -Message "Manual behavior checklist exists"
Assert-Contains -Path $checklist -Pattern "Scenario F: Stun Payload Ownership" -Message "Manual checklist covers new stun payload ownership"

Write-Output ""
Write-Output "[SUCCESS] Combat behavior gate passed."
