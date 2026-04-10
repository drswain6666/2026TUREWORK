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
$attrUi = Join-Path $ProjectPath "src/ui/attribute_select/attribute_select_ui.gd"
$battleHud = Join-Path $ProjectPath "src/ui/battle_hud/battle_hud.gd"
$gateway = Join-Path $ProjectPath "src/core/progression/progression_gateway.gd"
$intent = Join-Path $ProjectPath "src/core/progression/progression_intent.gd"
$command = Join-Path $ProjectPath "src/core/progression/progression_command.gd"
$arbiter = Join-Path $ProjectPath "src/core/progression/progression_arbiter.gd"
$executor = Join-Path $ProjectPath "src/core/progression/progression_command_executor.gd"
$projectConfig = Join-Path $ProjectPath "project.godot"
$abilityProg = Join-Path $ProjectPath "src/framework/abilities/base/ability_progression_runtime.gd"
$attrProg = Join-Path $ProjectPath "src/framework/stats/attribute/attribute_progression_runtime.gd"
$rejectReason = Join-Path $ProjectPath "src/core/progression/progression_reject_reason.gd"
$entity = Join-Path $ProjectPath "src/framework/entities/entity.gd"
$character = Join-Path $ProjectPath "src/content/entities/character/character.gd"
$garen = Join-Path $ProjectPath "src/content/heroes/garen/entity/garen.gd"
$vayne = Join-Path $ProjectPath "src/content/heroes/vayne/entity/vayne.gd"
$xiaopao = Join-Path $ProjectPath "src/content/heroes/xiaopao/entity/xiaopao.gd"
$checklist = Join-Path $ProjectPath "tools/progression_chain_gate_checklist.md"
$killReward = Join-Path $ProjectPath "src/framework/entities/entity_kill_reward.gd"
$taskMgr = Join-Path $ProjectPath "src/content/scenes/play_scene/levels/level_task_manager.gd"

Assert-Contains -Path $progressionBus -Pattern "signal request_upgrade_skill(entity: Node, skill_id: StringName)" -Message "ProgressionEventBus defines skill upgrade request signal"
Assert-Contains -Path $progressionBus -Pattern "signal request_attribute_select(entity: Node)" -Message "ProgressionEventBus defines attribute select request signal"
Assert-Contains -Path $progressionBus -Pattern "signal request_attribute_apply(entity: Node, option: Variant)" -Message "ProgressionEventBus defines attribute apply request signal"
Assert-Contains -Path $progressionBus -Pattern "signal request_grant_experience(entity: Node, amount: int)" -Message "ProgressionEventBus defines grant experience request signal"
Assert-Contains -Path $progressionBus -Pattern "signal progression_request_rejected(entity_instance_id: int, reason: int, request_kind: int, payload_key: StringName)" -Message "ProgressionEventBus defines structured reject signal"
Assert-Contains -Path $progressionBus -Pattern "func emit_request_upgrade_skill(entity: Node, skill_id: StringName) -> void:" -Message "ProgressionEventBus has skill upgrade request emitter"
Assert-Contains -Path $progressionBus -Pattern "func emit_request_attribute_select(entity: Node) -> void:" -Message "ProgressionEventBus has attribute request emitter"
Assert-Contains -Path $progressionBus -Pattern "func emit_request_attribute_apply(entity: Node, option: Variant) -> void:" -Message "ProgressionEventBus has attribute apply emitter"
Assert-Contains -Path $progressionBus -Pattern "func emit_request_grant_experience(entity: Node, amount: int) -> void:" -Message "ProgressionEventBus has grant experience emitter"
Assert-Contains -Path $progressionBus -Pattern "func emit_progression_request_rejected(" -Message "ProgressionEventBus has reject emitter"
Assert-Contains -Path $projectConfig -Pattern "ProgressionGateway=" -Message "ProgressionGateway is registered as autoload"
Assert-Contains -Path $intent -Pattern "class_name ProgressionIntent" -Message "ProgressionIntent exists"
Assert-Contains -Path $command -Pattern "class_name ProgressionCommand" -Message "ProgressionCommand exists"
Assert-Contains -Path $arbiter -Pattern "class_name ProgressionArbiter" -Message "ProgressionArbiter exists"
Assert-Contains -Path $executor -Pattern "class_name ProgressionCommandExecutor" -Message "ProgressionCommandExecutor exists"
Assert-Contains -Path $gateway -Pattern "_submit_intent(ProgressionIntentScript.upgrade_skill(" -Message "Gateway routes upgrade request to progression intent"
Assert-Contains -Path $gateway -Pattern "_submit_intent(ProgressionIntentScript.open_attribute_select(" -Message "Gateway routes attribute open request to progression intent"
Assert-Contains -Path $gateway -Pattern "_submit_intent(ProgressionIntentScript.apply_attribute_option(" -Message "Gateway routes attribute apply request to progression intent"
Assert-Contains -Path $gateway -Pattern "ProgressionArbiterScript.arbitrate(intent)" -Message "Gateway arbitrates progression intents"
Assert-Contains -Path $gateway -Pattern "ProgressionCommandExecutorScript.execute(ent, command)" -Message "Gateway executes progression commands"
Assert-Contains -Path $gateway -Pattern "ProgressionEventBus.request_upgrade_skill.connect(_on_request_upgrade_skill)" -Message "ProgressionGateway subscribes skill upgrade requests"
Assert-Contains -Path $gateway -Pattern "ProgressionEventBus.request_attribute_select.connect(_on_request_attribute_select)" -Message "ProgressionGateway subscribes attribute requests"
Assert-Contains -Path $gateway -Pattern "ProgressionEventBus.request_attribute_apply.connect(_on_request_attribute_apply)" -Message "ProgressionGateway subscribes attribute apply requests"
Assert-Contains -Path $gateway -Pattern "ProgressionEventBus.request_grant_experience.connect(_on_request_grant_experience)" -Message "ProgressionGateway subscribes grant experience requests"
Assert-Contains -Path $gateway -Pattern "func request_grant_experience(target_entity: Node, amount: int) -> bool:" -Message "ProgressionGateway exposes grant experience API"
Assert-Contains -Path $gateway -Pattern "ProgressionIntentScript.grant_experience(" -Message "Gateway maps grant experience to progression intent"

Assert-Contains -Path $spellBar -Pattern "ProgressionEventBus.emit_request_upgrade_skill(_last_character, skill_id)" -Message "Spell bar upgrade action routes through ProgressionEventBus"
Assert-Contains -Path $attrBtn -Pattern "ProgressionEventBus.emit_request_attribute_select(character as Entity)" -Message "Attribute button routes through ProgressionEventBus"
Assert-Contains -Path $attrUi -Pattern "ProgressionEventBus.emit_request_attribute_apply(_pending_entity, option)" -Message "AttributeSelectUI routes apply through ProgressionEventBus"
Assert-NotContains -Path $attrUi -Pattern "apply_attribute_option(" -Message "AttributeSelectUI no longer calls runtime directly"

Assert-NotContains -Path $character -Pattern "ProgressionEventBus.request_upgrade_skill.connect(" -Message "Character no longer subscribes progression upgrade requests directly"
Assert-NotContains -Path $character -Pattern "ProgressionEventBus.request_attribute_select.connect(" -Message "Character no longer subscribes progression attribute requests directly"
Assert-Contains -Path $garen -Pattern "extends Character" -Message "Garen reuses Character progression wiring"
Assert-Contains -Path $vayne -Pattern "extends Character" -Message "Vayne reuses Character progression wiring"
Assert-Contains -Path $xiaopao -Pattern "extends Character" -Message "Xiaopao reuses Character progression wiring"
Assert-Contains -Path $rejectReason -Pattern "enum Type {" -Message "Progression reject reason enum exists"
Assert-Contains -Path $rejectReason -Pattern "SKILL_POINTS_NOT_ENOUGH" -Message "Reject reason includes skill points insufficient"
Assert-Contains -Path $rejectReason -Pattern "SKILL_MAX_LEVEL" -Message "Reject reason includes skill max level"
Assert-Contains -Path $rejectReason -Pattern "ATTRIBUTE_NOT_UNLOCKED" -Message "Reject reason includes attribute unlock gating"
Assert-Contains -Path $rejectReason -Pattern "GRANT_EXPERIENCE" -Message "Reject request kind includes grant experience"
Assert-Contains -Path $rejectReason -Pattern "INVALID_EXP_AMOUNT" -Message "Reject reason includes invalid exp amount"
Assert-Contains -Path $abilityProg -Pattern "ProgressionEventBus.emit_progression_request_rejected(" -Message "Skill upgrade runtime emits structured reject events"
Assert-Contains -Path $attrProg -Pattern "ProgressionEventBus.emit_progression_request_rejected(" -Message "Attribute progression runtime emits structured reject events"
Assert-Contains -Path $executor -Pattern "ProgressionRejectReasonScript.Type.MISSING_CONTROLLER" -Message "Executor emits missing controller reject for upgrade command"
Assert-NotContains -Path $entity -Pattern "emit_progression_request_rejected(" -Message "Entity layer no longer emits progression reject directly"
Assert-Contains -Path $battleHud -Pattern "ProgressionEventBus.progression_request_rejected.connect(_on_progression_request_rejected)" -Message "BattleHUD observes progression reject events"
Assert-Contains -Path $battleHud -Pattern "func _setup_progression_debug_overlay() -> void:" -Message "BattleHUD has debug overlay setup"
Assert-Contains -Path $battleHud -Pattern "func _refresh_progression_debug_overlay() -> void:" -Message "BattleHUD has debug overlay refresh"
Assert-Contains -Path $battleHud -Pattern "_progression_reject_total += 1" -Message "BattleHUD accumulates reject counters"
Assert-Contains -Path $battleHud -Pattern "ProgressionRejectReasonScript.Type.SKILL_POINTS_NOT_ENOUGH" -Message "HUD handles insufficient points reject"
Assert-Contains -Path $battleHud -Pattern "ProgressionRejectReasonScript.Type.SKILL_MAX_LEVEL" -Message "HUD handles skill max level reject"
Assert-Contains -Path $battleHud -Pattern "ProgressionRejectReasonScript.Type.ATTRIBUTE_NOT_UNLOCKED" -Message "HUD handles attribute unlock reject"

Assert-NotContains -Path $combatBus -Pattern "request_upgrade_skill" -Message "CombatEventBus no longer owns progression request signal"
Assert-NotContains -Path $combatBus -Pattern "request_attribute_select" -Message "CombatEventBus no longer owns progression attribute signal"
Assert-NotContains -Path $spellBar -Pattern "CombatEventBus.emit_request_upgrade_skill" -Message "Spell bar no longer emits upgrade requests to CombatEventBus"
Assert-NotContains -Path $attrBtn -Pattern "CombatEventBus.emit_request_attribute_select" -Message "Attribute button no longer emits requests to CombatEventBus"

Assert-Contains -Path $checklist -Pattern "Scenario A: Spell Upgrade Request Path" -Message "Progression behavior checklist exists"

Assert-Contains -Path $killReward -Pattern "ProgressionGateway.request_grant_experience(last_attacker, exp_reward)" -Message "Kill reward grants experience through ProgressionGateway"
Assert-Contains -Path $killReward -Pattern "EntityKillReward] ProgressionGateway unavailable" -Message "Kill reward warns when gateway is missing"
Assert-NotContains -Path $killReward -Pattern "add_experience(" -Message "Kill reward no longer calls add_experience directly"
Assert-NotContains -Path $entity -Pattern "func add_experience(" -Message "Entity no longer exposes add_experience bypass API"
Assert-Contains -Path $taskMgr -Pattern "ProgressionGateway.request_grant_experience(actor, exp_amount)" -Message "Task EXP reward routes through ProgressionGateway"
Assert-NotContains -Path $taskMgr -Pattern "add_experience" -Message "Task manager no longer calls add_experience"

Write-Output ""
Write-Output "[SUCCESS] Progression chain gate passed."
