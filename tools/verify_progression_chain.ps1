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

Write-Output "== Progression Chain Gate =="
Write-Output "Project: $ProjectPath"

$progressionBus = Join-Path $ProjectPath "src/core/autoload/progression_event_bus.gd"
$combatBus = Join-Path $ProjectPath "src/core/autoload/combat_event_bus.gd"
$spellBar = Join-Path $ProjectPath "src/ui/battle_hud/components/spell_bar/spell_bar.gd"
$attrBtn = Join-Path $ProjectPath "src/ui/battle_hud/components/attribute_upgrade_button/attribute_upgrade_button.gd"
$character = Join-Path $ProjectPath "src/content/entities/character/character.gd"
$garen = Join-Path $ProjectPath "src/content/heroes/garen/entity/garen.gd"
$vayne = Join-Path $ProjectPath "src/content/heroes/vayne/entity/vayne.gd"
$xiaopao = Join-Path $ProjectPath "src/content/heroes/xiaopao/entity/xiaopao.gd"
$checklist = Join-Path $ProjectPath "tools/progression_chain_gate_checklist.md"

Assert-Contains -Path $progressionBus -Pattern "signal request_upgrade_skill(entity: Node, skill_id: StringName)" -Message "ProgressionEventBus defines skill upgrade request signal"
Assert-Contains -Path $progressionBus -Pattern "signal request_attribute_select(entity: Node)" -Message "ProgressionEventBus defines attribute select request signal"
Assert-Contains -Path $progressionBus -Pattern "func emit_request_upgrade_skill(entity: Node, skill_id: StringName) -> void:" -Message "ProgressionEventBus has skill upgrade request emitter"
Assert-Contains -Path $progressionBus -Pattern "func emit_request_attribute_select(entity: Node) -> void:" -Message "ProgressionEventBus has attribute request emitter"

Assert-Contains -Path $spellBar -Pattern "ProgressionEventBus.emit_request_upgrade_skill(_last_character, skill_id)" -Message "Spell bar upgrade action routes through ProgressionEventBus"
Assert-Contains -Path $attrBtn -Pattern "ProgressionEventBus.emit_request_attribute_select(character as Entity)" -Message "Attribute button routes through ProgressionEventBus"

Assert-Contains -Path $character -Pattern "ProgressionEventBus.request_upgrade_skill.connect(_handle_upgrade_skill)" -Message "Character subscribes to progression upgrade requests"
Assert-Contains -Path $character -Pattern "ProgressionEventBus.request_attribute_select.connect(_handle_request_attribute_select)" -Message "Character subscribes to progression attribute requests"
Assert-Contains -Path $garen -Pattern "ProgressionEventBus.request_upgrade_skill.connect(_handle_upgrade_skill)" -Message "Garen subscribes to progression upgrade requests"
Assert-Contains -Path $vayne -Pattern "ProgressionEventBus.request_upgrade_skill.connect(_handle_upgrade_skill)" -Message "Vayne subscribes to progression upgrade requests"
Assert-Contains -Path $xiaopao -Pattern "ProgressionEventBus.request_upgrade_skill.connect(_handle_upgrade_skill)" -Message "Xiaopao subscribes to progression upgrade requests"

Assert-NotContains -Path $combatBus -Pattern "request_upgrade_skill" -Message "CombatEventBus no longer owns progression request signal"
Assert-NotContains -Path $combatBus -Pattern "request_attribute_select" -Message "CombatEventBus no longer owns progression attribute signal"
Assert-NotContains -Path $spellBar -Pattern "CombatEventBus.emit_request_upgrade_skill" -Message "Spell bar no longer emits upgrade requests to CombatEventBus"
Assert-NotContains -Path $attrBtn -Pattern "CombatEventBus.emit_request_attribute_select" -Message "Attribute button no longer emits requests to CombatEventBus"

Assert-Contains -Path $checklist -Pattern "Scenario A: Spell Upgrade Request Path" -Message "Progression behavior checklist exists"

Write-Output ""
Write-Output "[SUCCESS] Progression chain gate passed."
