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

Write-Output "== Level Behavior Gate =="
Write-Output "Project: $ProjectPath"

$gateway = Join-Path $ProjectPath "src/core/level/level_gateway.gd"
$intent = Join-Path $ProjectPath "src/core/level/level_intent.gd"
$command = Join-Path $ProjectPath "src/core/level/level_command.gd"
$arbiter = Join-Path $ProjectPath "src/core/level/level_arbiter.gd"
$executor = Join-Path $ProjectPath "src/core/level/level_command_executor.gd"
$session = Join-Path $ProjectPath "src/content/scenes/play_scene/play_scene_level_session.gd"
$enemyMgr = Join-Path $ProjectPath "src/content/scenes/play_scene/levels/enemy_level_manager.gd"
$taskMgr = Join-Path $ProjectPath "src/content/scenes/play_scene/levels/level_task_manager.gd"
$checklist = Join-Path $ProjectPath "tools/level_chain_gate_checklist.md"

Assert-Contains -Path $intent -Pattern "START_TASK_RUNTIME" -Message "Level intent includes task runtime start action"
Assert-Contains -Path $intent -Pattern "STOP_TASK_RUNTIME" -Message "Level intent includes task runtime stop action"
Assert-Contains -Path $intent -Pattern "START_CHEST_RUNTIME" -Message "Level intent includes chest runtime start action"
Assert-Contains -Path $intent -Pattern "STOP_CHEST_RUNTIME" -Message "Level intent includes chest runtime stop action"
Assert-Contains -Path $intent -Pattern "START_LEVEL_ENEMY_RUNTIME" -Message "Level intent includes enemy runtime start action"
Assert-Contains -Path $intent -Pattern "STOP_LEVEL_ENEMY_RUNTIME" -Message "Level intent includes enemy runtime stop action"
Assert-Contains -Path $intent -Pattern "TICK_LEVEL_ENEMY_RUNTIME" -Message "Level intent includes enemy runtime tick action"
Assert-Contains -Path $intent -Pattern "REPORT_LEVEL_ENEMY_DIED" -Message "Level intent includes enemy died report action"
Assert-Contains -Path $intent -Pattern "REQUEST_SCRIPTED_LEVEL_ENEMY_SPAWN" -Message "Level intent includes scripted spawn action"
Assert-Contains -Path $intent -Pattern "REQUEST_SCRIPTED_LEVEL_ENEMY_DESPAWN" -Message "Level intent includes scripted despawn action"
Assert-Contains -Path $command -Pattern "START_TASK_RUNTIME" -Message "Level command includes task runtime start action"
Assert-Contains -Path $command -Pattern "STOP_TASK_RUNTIME" -Message "Level command includes task runtime stop action"
Assert-Contains -Path $command -Pattern "START_CHEST_RUNTIME" -Message "Level command includes chest runtime start action"
Assert-Contains -Path $command -Pattern "STOP_CHEST_RUNTIME" -Message "Level command includes chest runtime stop action"
Assert-Contains -Path $command -Pattern "START_LEVEL_ENEMY_RUNTIME" -Message "Level command includes enemy runtime start action"
Assert-Contains -Path $command -Pattern "STOP_LEVEL_ENEMY_RUNTIME" -Message "Level command includes enemy runtime stop action"
Assert-Contains -Path $command -Pattern "TICK_LEVEL_ENEMY_RUNTIME" -Message "Level command includes enemy runtime tick action"
Assert-Contains -Path $command -Pattern "REPORT_LEVEL_ENEMY_DIED" -Message "Level command includes enemy died report action"
Assert-Contains -Path $command -Pattern "REQUEST_SCRIPTED_LEVEL_ENEMY_SPAWN" -Message "Level command includes scripted spawn action"
Assert-Contains -Path $command -Pattern "REQUEST_SCRIPTED_LEVEL_ENEMY_DESPAWN" -Message "Level command includes scripted despawn action"
Assert-Contains -Path $arbiter -Pattern "LevelIntentScript.Kind.START_TASK_RUNTIME" -Message "Arbiter validates task runtime start intent"
Assert-Contains -Path $arbiter -Pattern "LevelIntentScript.Kind.START_CHEST_RUNTIME" -Message "Arbiter validates chest runtime start intent"
Assert-Contains -Path $arbiter -Pattern "LevelIntentScript.Kind.START_LEVEL_ENEMY_RUNTIME" -Message "Arbiter validates enemy runtime start intent"
Assert-Contains -Path $arbiter -Pattern "LevelIntentScript.Kind.TICK_LEVEL_ENEMY_RUNTIME" -Message "Arbiter validates enemy runtime tick intent"
Assert-Contains -Path $arbiter -Pattern "LevelIntentScript.Kind.REPORT_LEVEL_ENEMY_DIED" -Message "Arbiter validates enemy died reports"
Assert-Contains -Path $arbiter -Pattern "select_matching_wave(" -Message "Arbiter performs enemy wave matching"
Assert-Contains -Path $executor -Pattern "LevelCommandScript.Type.START_TASK_RUNTIME" -Message "Executor executes task runtime start command"
Assert-Contains -Path $executor -Pattern 'task_mgr.call("start_for_level"' -Message "Task runtime start is executed through command executor"
Assert-Contains -Path $executor -Pattern "LevelCommandScript.Type.START_CHEST_RUNTIME" -Message "Executor executes chest runtime start command"
Assert-Contains -Path $executor -Pattern 'chest_mgr.call("start_for_level"' -Message "Chest runtime start is executed through command executor"
Assert-Contains -Path $executor -Pattern "LevelCommandScript.Type.START_LEVEL_ENEMY_RUNTIME" -Message "Executor executes enemy runtime start command"
Assert-Contains -Path $executor -Pattern 'level_mgr_start.call("start_level")' -Message "Enemy runtime start is executed through command executor"
Assert-Contains -Path $executor -Pattern "LevelCommandScript.Type.TICK_LEVEL_ENEMY_RUNTIME" -Message "Executor executes enemy runtime tick command"
Assert-Contains -Path $executor -Pattern 'execute_spawn_plan_from_gateway' -Message "Enemy runtime tick executes pre-arbitrated spawn plan"
Assert-Contains -Path $executor -Pattern "LevelCommandScript.Type.REPORT_LEVEL_ENEMY_DIED" -Message "Executor executes enemy died reports"
Assert-Contains -Path $gateway -Pattern "func request_start_task_runtime(" -Message "Gateway exposes task runtime start request"
Assert-Contains -Path $gateway -Pattern "func request_stop_task_runtime(" -Message "Gateway exposes task runtime stop request"
Assert-Contains -Path $gateway -Pattern "func request_start_chest_runtime(" -Message "Gateway exposes chest runtime start request"
Assert-Contains -Path $gateway -Pattern "func request_stop_chest_runtime(" -Message "Gateway exposes chest runtime stop request"
Assert-Contains -Path $gateway -Pattern "func request_start_level_enemy_runtime(" -Message "Gateway exposes enemy runtime start request"
Assert-Contains -Path $gateway -Pattern "func request_stop_level_enemy_runtime(" -Message "Gateway exposes enemy runtime stop request"
Assert-Contains -Path $gateway -Pattern "func request_tick_level_enemy_runtime(" -Message "Gateway exposes enemy runtime tick request"
Assert-Contains -Path $gateway -Pattern "func report_level_enemy_died(" -Message "Gateway exposes enemy died report request"
Assert-Contains -Path $gateway -Pattern "func request_scripted_level_enemy_spawn(" -Message "Gateway exposes scripted enemy spawn request"
Assert-Contains -Path $gateway -Pattern "func request_scripted_level_enemy_despawn(" -Message "Gateway exposes scripted enemy despawn request"
Assert-Contains -Path $session -Pattern "LevelGateway.request_start_task_runtime(" -Message "PlayScene session routes task startup through gateway"
Assert-Contains -Path $session -Pattern "LevelGateway.request_start_chest_runtime(" -Message "PlayScene session routes chest startup through gateway"
Assert-Contains -Path $session -Pattern "LevelGateway.request_stop_task_runtime(" -Message "PlayScene session routes task stop through gateway"
Assert-Contains -Path $session -Pattern "LevelGateway.request_stop_chest_runtime(" -Message "PlayScene session routes chest stop through gateway"
Assert-Contains -Path $session -Pattern "LevelGateway.request_start_level_enemy_runtime(" -Message "PlayScene session routes enemy runtime startup through gateway"
Assert-Contains -Path $session -Pattern "LevelGateway.request_stop_level_enemy_runtime(" -Message "PlayScene session routes enemy runtime stop through gateway"
Assert-Contains -Path $enemyMgr -Pattern "LevelGateway.request_tick_level_enemy_runtime(self)" -Message "EnemyLevelManager timer tick routes through LevelGateway"
Assert-Contains -Path $enemyMgr -Pattern "LevelGateway.report_level_enemy_died(self, entity)" -Message "EnemyLevelManager death callback routes through LevelGateway"
Assert-Contains -Path $enemyMgr -Pattern "LevelGateway rejected enemy death report" -Message "EnemyLevelManager does not apply local death when gateway rejects"
Assert-Contains -Path $enemyMgr -Pattern "LevelGateway.request_clear_level_enemies(self)" -Message "EnemyLevelManager timeout clear routes through LevelGateway when available"
Assert-Contains -Path $enemyMgr -Pattern "func confirm_start_next_wave(" -Message "EnemyLevelManager exposes next-wave confirm hook used by HUD"
Assert-Contains -Path $taskMgr -Pattern "LevelGateway.request_scripted_level_enemy_spawn(" -Message "Task scripted spawns route through LevelGateway"
Assert-Contains -Path $taskMgr -Pattern "LevelGateway.request_scripted_level_enemy_despawn(" -Message "Task scripted despawns route through LevelGateway"
Assert-Contains -Path $checklist -Pattern "Scenario D: Level Facts Event Bus" -Message "Level checklist includes event-bus scenarios"

Write-Output ""
Write-Output "[SUCCESS] Level behavior gate passed."
