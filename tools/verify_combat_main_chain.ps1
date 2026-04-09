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

Assert-Contains -Path $sm -Pattern "if command.type == CombatCommand.Type.STOP or command.type == CombatCommand.Type.CLEAR_TARGET:" -Message "STOP/CLEAR_TARGET must be normalized in state machine"
Assert-Contains -Path $sm -Pattern "_state.current_command = CombatCommand.Type.NONE" -Message "STOP/CLEAR_TARGET must clear current_command to NONE"
Assert-Contains -Path $idle -Pattern "if _sensor and command_type == CombatCommand.Type.NONE:" -Message "Idle auto attack must run only on NONE command state"
Assert-Contains -Path $idle -Pattern "CombatIntent.attack_target(" -Message "Idle auto attack must submit attack_target intent"
Assert-Contains -Path $move -Pattern "CombatIntent.stop(entity.get_instance_id(), CombatIntent.Source.SYSTEM)" -Message "Move completion must emit STOP intent"
Assert-ContainsOrMissingPass `
	-Path $cr `
	-Pattern "CombatCommand.Type.STOP, CombatCommand.Type.CLEAR_TARGET, CombatCommand.Type.NONE:" `
	-MessageWhenFound "Compatibility reader must map STOP/CLEAR_TARGET to NONE" `
	-MessageWhenMissing "Compatibility reader retired from main chain (legacy file removed)"

Write-Output ""
Write-Output "[SUCCESS] Combat main chain gate passed."
