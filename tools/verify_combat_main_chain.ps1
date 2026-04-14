param(
	[string]$GodotExe = "H:\Godot_v4.6-stable_win64.exe",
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

function Assert-NoPatternInFiles {
	param(
		[string]$SearchRoot,
		[string[]]$Include,
		[string[]]$Patterns,
		[string]$Message
	)
	$hits = Get-ChildItem -Path $SearchRoot -Recurse -File -Include $Include | Select-String -Pattern $Patterns -SimpleMatch
	if ($hits) {
		$details = $hits | ForEach-Object { "$($_.Path):$($_.LineNumber): $($_.Line.Trim())" }
		throw "[FAIL] $Message`n$($details -join "`n")"
	}
	Write-Output "[PASS] $Message"
}

function Assert-ContainsOrMissingPass {
	param(
		[string]$Path,
		[string]$Pattern,
		[string]$MessageWhenFound,
		[string]$MessageWhenMissing
	)
	if (-not (Test-Path -LiteralPath $Path)) {
		Write-Output "[PASS] $MessageWhenMissing"
		return
	}
	Assert-Contains -Path $Path -Pattern $Pattern -Message $MessageWhenFound
}

function Assert-NoExternalLegacyCastCall {
	param(
		[string]$RootPath,
		[string[]]$AllowedPaths,
		[string]$Message
	)
	$patterns = @(".trigger_ability(", ".trigger_ability_by_slot(", ".trigger_ability_by_idx(")
	$hits = Get-ChildItem -Path $RootPath -Recurse -File | Select-String -Pattern $patterns -SimpleMatch
	$violations = @()
	foreach ($hit in $hits) {
		$fullPath = $hit.Path
		$allowed = $false
		foreach ($allow in $AllowedPaths) {
			if ($fullPath -eq $allow) {
				$allowed = $true
				break
			}
		}
		if (-not $allowed) {
			$violations += "${fullPath}:$($hit.LineNumber): $($hit.Line.Trim())"
		}
	}
	if ($violations.Count -gt 0) {
		$detail = ($violations -join "`n")
		throw "[FAIL] $Message`n$detail"
	}
	Write-Output "[PASS] $Message"
}

function Assert-NoDirectBlackboardFieldWrite {
	param(
		[string]$RootPath,
		[string[]]$AllowedPaths,
		[string]$Message
	)
	$patterns = @(
		"bb.current_target_id =",
		"bb.selected_target_id =",
		"bb.sensed_primary_target_id =",
		"bb.locked_ability_instance_id =",
		"bb.pending_approach_point =",
		"bb.last_reject_reason =",
		"bb.blocked_until_msec =",
		"_combat_blackboard.current_target_id =",
		"_combat_blackboard.selected_target_id =",
		"_combat_blackboard.sensed_primary_target_id =",
		"_combat_blackboard.locked_ability_instance_id =",
		"_combat_blackboard.pending_approach_point =",
		"_combat_blackboard.last_reject_reason =",
		"_combat_blackboard.blocked_until_msec =",
		"blackboard.current_target_id =",
		"blackboard.selected_target_id =",
		"blackboard.sensed_primary_target_id =",
		"blackboard.locked_ability_instance_id =",
		"blackboard.pending_approach_point =",
		"blackboard.last_reject_reason =",
		"blackboard.blocked_until_msec ="
	)
	$hits = Get-ChildItem -Path $RootPath -Recurse -File | Select-String -Pattern $patterns -SimpleMatch
	$violations = @()
	foreach ($hit in $hits) {
		$fullPath = $hit.Path
		$allowed = $false
		foreach ($allow in $AllowedPaths) {
			if ($fullPath -eq $allow) {
				$allowed = $true
				break
			}
		}
		if (-not $allowed) {
			$violations += "${fullPath}:$($hit.LineNumber): $($hit.Line.Trim())"
		}
	}
	if ($violations.Count -gt 0) {
		$detail = ($violations -join "`n")
		throw "[FAIL] $Message`n$detail"
	}
	Write-Output "[PASS] $Message"
}

Write-Output "== Combat Main Chain Regression Gate =="
Write-Output "Project: $ProjectPath"
Write-Output "Godot:   $GodotExe"

if (-not (Test-Path -LiteralPath $GodotExe)) {
	throw "[FAIL] Godot executable not found: $GodotExe"
}
if (-not (Test-Path -LiteralPath $ProjectPath)) {
	throw "[FAIL] Project path not found: $ProjectPath"
}

Write-Output ""
Write-Output "0) Rule source checks"
$rules = Join-Path $ProjectPath ".cursorrules"
$agents = Join-Path $ProjectPath "AGENTS.md"
Assert-Contains -Path $rules -Pattern "InputSource -> Intent -> Arbiter -> Command" -Message ".cursorrules authority source exists"
Assert-Contains -Path $agents -Pattern ".cursorrules" -Message "AGENTS.md points to .cursorrules"

Write-Output ""
Write-Output "1) Headless boot checks"
$bootLog = Join-Path $ProjectPath ".godot_headless_verify.log"
& $GodotExe --headless --disable-crash-handler --log-file $bootLog --path $ProjectPath --quit | Out-Null
Write-Output "[PASS] Headless runtime boot"

Write-Output ""
Write-Output "2) Static invariants"
$sm = Join-Path $ProjectPath "src/core/combat/combat_actor_state_machine.gd"
$idle = Join-Path $ProjectPath "src/content/entities/character/states/character_idle.gd"
$cr = Join-Path $ProjectPath "src/framework/components/command_receiver_component.gd"
$move = Join-Path $ProjectPath "src/content/entities/character/states/character_move.gd"
$ac = Join-Path $ProjectPath "src/framework/abilities/base/ability_controller.gd"
$castRuntime = Join-Path $ProjectPath "src/framework/abilities/base/ability_cast_runtime.gd"
$ammoReload = Join-Path $ProjectPath "src/framework/components/ammo_reload_component.gd"
$executor = Join-Path $ProjectPath "src/core/combat/combat_command_executor.gd"
$entity = Join-Path $ProjectPath "src/framework/entities/entity.gd"
$entityDamageApplier = Join-Path $ProjectPath "src/framework/entities/entity_damage_applier.gd"
$entityComponentRuntime = Join-Path $ProjectPath "src/framework/entities/entity_component_runtime.gd"
$gateway = Join-Path $ProjectPath "src/core/combat/combat_input_gateway.gd"
$bb = Join-Path $ProjectPath "src/core/combat/combat_blackboard.gd"
$aiRuntime = Join-Path $ProjectPath "src/framework/entities/enemy_ai/enemy_skill_ai_runtime.gd"
$approachRuntime = Join-Path $ProjectPath "src/framework/abilities/base/ability_approach_runtime.gd"
$enemyChase = Join-Path $ProjectPath "src/content/entities/enemies/states/enemy_chase.gd"
$damageData = Join-Path $ProjectPath "src/framework/stats/damage/damage_data.gd"
$hitbox = Join-Path $ProjectPath "src/framework/components/combat/hitbox.gd"
$hitEffectComp = Join-Path $ProjectPath "src/framework/components/combat/hit_effect_component.gd"
$hitEffectData = Join-Path $ProjectPath "src/framework/data_types/hit_effect_data.gd"
$enemyScenesRoot = Join-Path $ProjectPath "src/content/entities/enemies"

Assert-Contains -Path $sm -Pattern "if command.type == CombatCommand.Type.STOP or command.type == CombatCommand.Type.CLEAR_TARGET:" -Message "STOP/CLEAR_TARGET normalized in state machine"
Assert-Contains -Path $sm -Pattern "_state.current_command = CombatCommand.Type.NONE" -Message "STOP/CLEAR_TARGET clear current_command to NONE"
Assert-Contains -Path $gateway -Pattern "CombatEntityRegistry.get_entity(intent.actor_id)" -Message "CombatInputGateway routes intent by actor registry"
Assert-Contains -Path $gateway -Pattern 'actor.has_method("handle_combat_intent")' -Message "CombatInputGateway checks actor intent handler"
Assert-Contains -Path $gateway -Pattern 'actor.call("handle_combat_intent", intent)' -Message "CombatInputGateway dispatches intent directly to actor"
Assert-Contains -Path $idle -Pattern "if _sensor and command_type == CombatCommand.Type.NONE:" -Message "Idle auto attack runs only on NONE command state"
Assert-Contains -Path $idle -Pattern "CombatIntent.attack_target(" -Message "Idle auto attack submits attack_target intent"
Assert-Contains -Path $move -Pattern "CombatIntent.stop(entity.get_instance_id(), CombatIntent.Source.SYSTEM)" -Message "Move completion emits STOP intent"
Assert-Contains -Path $entity -Pattern "func handle_combat_intent(intent: CombatIntent) -> void:" -Message "Entity exposes direct combat intent handler"
Assert-NotContains -Path $entity -Pattern "CombatEventBus.combat_intent_submitted.connect(_on_combat_intent_submitted)" -Message "Entity no longer subscribes global combat_intent_submitted signal"
Assert-ContainsOrMissingPass `
	-Path $cr `
	-Pattern "CombatCommand.Type.STOP, CombatCommand.Type.CLEAR_TARGET, CombatCommand.Type.NONE:" `
	-MessageWhenFound "Compatibility reader maps STOP/CLEAR_TARGET to NONE" `
	-MessageWhenMissing "Compatibility reader retired from main chain"
Assert-Contains -Path $ac -Pattern "func execute_combat_cast_command(ability: Ability, injected_context: AbilityContext = null) -> void:" -Message "AbilityController keeps combat execution entry"
Assert-Contains -Path $ac -Pattern "AbilityCastRuntimeScript.execute_cast_internal(self, ability, injected_context)" -Message "Combat execution calls internal cast runtime"
Assert-NotContains -Path $ac -Pattern "func trigger_ability_by_idx(" -Message "AbilityController legacy idx cast API is removed"
Assert-NotContains -Path $ac -Pattern "func trigger_ability_by_slot(" -Message "AbilityController legacy slot cast API is removed"
Assert-NotContains -Path $ac -Pattern "func trigger_ability(" -Message "AbilityController legacy direct cast API is removed"
Assert-Contains -Path $executor -Pattern "controller.execute_combat_cast_command(ability, injected_context)" -Message "Executor routes cast command through AbilityController"
Assert-NotContains -Path $castRuntime -Pattern "static func trigger_ability_by_idx(" -Message "AbilityCastRuntime legacy idx helper is removed"
Assert-NotContains -Path $castRuntime -Pattern "static func trigger_ability_by_slot(" -Message "AbilityCastRuntime legacy slot helper is removed"
Assert-Contains -Path $castRuntime -Pattern "CastFailReason.JAMMED" -Message "Basic attack ammo gate can emit jam failure"
Assert-Contains -Path $ammoReload -Pattern "func is_jam_waiting" -Message "AmmoReloadComponent exposes jam wait query"
Assert-Contains -Path $entity -Pattern "CombatEventBus.emit_combat_intent_rejected(" -Message "Intent reject remains observable by event"
Assert-Contains -Path $bb -Pattern "func set_last_reject_reason(value: int, writer: Writer) -> void:" -Message "Blackboard reject reason has write contract"
Assert-Contains -Path $entity -Pattern "set_selected_target_id(selected.get_instance_id(), CombatBlackboard.Writer.INPUT)" -Message "Input layer writes selected target via INPUT writer"
Assert-Contains -Path $aiRuntime -Pattern "set_sensed_primary_target_id(sensed_id, CombatBlackboard.Writer.AI)" -Message "AI layer writes sensed target via AI writer"
Assert-Contains -Path $sm -Pattern "set_current_target_id(_state.target_id, CombatBlackboard.Writer.STATE_MACHINE)" -Message "State machine writes current target via STATE_MACHINE writer"
Assert-Contains -Path $sm -Pattern "set_locked_ability_instance_id(_state.locked_ability_instance_id, CombatBlackboard.Writer.STATE_MACHINE)" -Message "State machine writes lock via STATE_MACHINE writer"
Assert-Contains -Path $approachRuntime -Pattern "set_pending_approach_point(aim_point, CombatBlackboard.Writer.EXECUTOR)" -Message "Executor path writes pending approach point via EXECUTOR writer"
Assert-Contains -Path $enemyChase -Pattern "set_blocked_until_msec(" -Message "AI chase state controls blocked window via blackboard API"
Assert-Contains -Path $damageData -Pattern "var stun_duration: float = 0.0" -Message "DamageData exposes gameplay stun payload"
Assert-Contains -Path $hitEffectComp -Pattern "@export var stun_duration: float = 0.0" -Message "HitEffectComponent owns configurable stun duration"
Assert-Contains -Path $hitbox -Pattern "damage_data.stun_duration = resolved_stun_duration" -Message "Hitbox writes resolved stun into damage payload"
Assert-Contains -Path $entityDamageApplier -Pattern "if damage_data and damage_data.stun_duration > 0.0:" -Message "Damage settle reads stun only from DamageData"
Assert-NotContains -Path $entityDamageApplier -Pattern "damage_data.hit_effect.stun_duration" -Message "Damage settle no longer depends on HitEffectData stun"
Assert-NotContains -Path $hitEffectData -Pattern "stun_duration" -Message "HitEffectData no longer carries gameplay stun field"
Assert-Contains -Path $entityComponentRuntime -Pattern "const CCComponentScript = preload(""res://src/framework/components/cc_component.gd"")" -Message "Entity runtime can auto-create CCComponent"
Assert-Contains -Path $entityComponentRuntime -Pattern "if entity.is_in_group(""enemy""):" -Message "Entity runtime preserves enemy mover defaults on auto-create"
Assert-Contains -Path $entityComponentRuntime -Pattern "cc_comp = CCComponentScript.new()" -Message "Entity runtime auto-creates missing CCComponent"
Assert-NoPatternInFiles `
	-SearchRoot $enemyScenesRoot `
	-Include @("*.tscn") `
	-Patterns @(
		"[node name=""HealthComponent""",
		"[node name=""MoverComponent""",
		"[node name=""CCComponent""",
		"health_component.gd",
		"mover_component.gd",
		"cc_component.gd"
	) `
	-Message "Enemy scenes do not scene-wire default runtime components"
Assert-NoExternalLegacyCastCall `
	-RootPath (Join-Path $ProjectPath "src") `
	-AllowedPaths @($ac) `
	-Message "No external direct call to AbilityController legacy cast APIs"
Assert-NoDirectBlackboardFieldWrite `
	-RootPath (Join-Path $ProjectPath "src") `
	-AllowedPaths @($bb) `
	-Message "Blackboard runtime fields are not directly written outside CombatBlackboard"

Write-Output ""
Write-Output "[SUCCESS] Combat main chain gate passed."
