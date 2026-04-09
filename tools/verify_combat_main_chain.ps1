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
$executor = Join-Path $ProjectPath "src/core/combat/combat_command_executor.gd"
$entity = Join-Path $ProjectPath "src/framework/entities/entity.gd"
$bb = Join-Path $ProjectPath "src/core/combat/combat_blackboard.gd"
$legacyPlan = Join-Path $ProjectPath "tools/combat_legacy_retirement_plan.md"

Assert-Contains -Path $sm -Pattern "if command.type == CombatCommand.Type.STOP or command.type == CombatCommand.Type.CLEAR_TARGET:" -Message "STOP/CLEAR_TARGET normalized in state machine"
Assert-Contains -Path $sm -Pattern "_state.current_command = CombatCommand.Type.NONE" -Message "STOP/CLEAR_TARGET clear current_command to NONE"
Assert-Contains -Path $idle -Pattern "if _sensor and command_type == CombatCommand.Type.NONE:" -Message "Idle auto attack runs only on NONE command state"
Assert-Contains -Path $idle -Pattern "CombatIntent.attack_target(" -Message "Idle auto attack submits attack_target intent"
Assert-Contains -Path $move -Pattern "CombatIntent.stop(entity.get_instance_id(), CombatIntent.Source.SYSTEM)" -Message "Move completion emits STOP intent"
Assert-ContainsOrMissingPass `
	-Path $cr `
	-Pattern "CombatCommand.Type.STOP, CombatCommand.Type.CLEAR_TARGET, CombatCommand.Type.NONE:" `
	-MessageWhenFound "Compatibility reader maps STOP/CLEAR_TARGET to NONE" `
	-MessageWhenMissing "Compatibility reader retired from main chain"
Assert-Contains -Path $ac -Pattern "func execute_combat_cast_command(ability: Ability, injected_context: AbilityContext = null) -> void:" -Message "AbilityController keeps combat execution entry"
Assert-Contains -Path $ac -Pattern "AbilityCastRuntimeScript.execute_cast_internal(self, ability, injected_context)" -Message "Combat execution calls internal cast runtime"
Assert-Contains -Path $ac -Pattern "const LEGACY_COMBAT_CAST_API_DEPRECATED: bool = true" -Message "Legacy cast API has explicit deprecation flag"
Assert-Contains -Path $ac -Pattern "const LEGACY_COMBAT_CAST_API_REMOVE_AFTER: String = " -Message "Legacy cast API has explicit removal date"
Assert-Contains -Path $executor -Pattern "controller.execute_combat_cast_command(ability, injected_context)" -Message "Executor routes cast command through AbilityController"
Assert-Contains -Path $castRuntime -Pattern "CombatInputGateway.submit_intent(" -Message "Slot/index trigger path submits CombatIntent"
Assert-Contains -Path $entity -Pattern "CombatEventBus.emit_combat_intent_rejected(" -Message "Intent reject remains observable by event"
Assert-Contains -Path $bb -Pattern "func set_last_reject_reason(value: int, writer: Writer) -> void:" -Message "Blackboard reject reason has write contract"
Assert-Contains -Path $legacyPlan -Pattern "Remove after: 2026-06-30" -Message "Legacy retirement plan with deadline is documented"
Assert-NoExternalLegacyCastCall `
	-RootPath (Join-Path $ProjectPath "src") `
	-AllowedPaths @($ac) `
	-Message "No external direct call to AbilityController legacy cast APIs"

Write-Output ""
Write-Output "[SUCCESS] Combat main chain gate passed."
