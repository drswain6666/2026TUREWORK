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

Write-Output "== Level Chain Gate =="
Write-Output "Project: $ProjectPath"

$projectConfig = Join-Path $ProjectPath "project.godot"
$eventBus = Join-Path $ProjectPath "src/core/autoload/level_event_bus.gd"
$gateway = Join-Path $ProjectPath "src/core/level/level_gateway.gd"
$intent = Join-Path $ProjectPath "src/core/level/level_intent.gd"
$command = Join-Path $ProjectPath "src/core/level/level_command.gd"
$arbiter = Join-Path $ProjectPath "src/core/level/level_arbiter.gd"
$executor = Join-Path $ProjectPath "src/core/level/level_command_executor.gd"
$runtime = Join-Path $ProjectPath "src/core/level/level_runtime_state.gd"
$rejectReason = Join-Path $ProjectPath "src/core/level/level_reject_reason.gd"
$levelSession = Join-Path $ProjectPath "src/content/scenes/play_scene/play_scene_level_session.gd"
$taskMgr = Join-Path $ProjectPath "src/content/scenes/play_scene/levels/level_task_manager.gd"
$enemyMgr = Join-Path $ProjectPath "src/content/scenes/play_scene/levels/enemy_level_manager.gd"
$bootstrap = Join-Path $ProjectPath "src/content/scenes/play_scene/play_scene_bootstrap.gd"
$corruptionPanel = Join-Path $ProjectPath "src/ui/battle_hud/components/corruption_panel/corruption_panel.gd"
$checklist = Join-Path $ProjectPath "tools/level_chain_gate_checklist.md"

Assert-Contains -Path $projectConfig -Pattern "LevelEventBus=" -Message "LevelEventBus is registered as autoload"
Assert-Contains -Path $projectConfig -Pattern "LevelGateway=" -Message "LevelGateway is registered as autoload"
Assert-Contains -Path $projectConfig -Pattern "EnemyRepository=" -Message "EnemyRepository is registered as autoload"
Assert-Contains -Path $eventBus -Pattern "signal request_add_level_progress(session_id: int, delta: float)" -Message "LevelEventBus exposes add-progress request signal"
Assert-Contains -Path $eventBus -Pattern "signal map_corruption_changed(new_total: float)" -Message "LevelEventBus exposes map corruption fact signal"
Assert-Contains -Path $eventBus -Pattern "signal task_hint_updated(title: String, detail: String)" -Message "LevelEventBus exposes task hint fact signal"
Assert-Contains -Path $eventBus -Pattern "signal task_guide_markers_changed(markers: Array, edge_padding: float)" -Message "LevelEventBus exposes task guide fact signal"
Assert-Contains -Path $eventBus -Pattern "signal reach_zone_visuals_updated(zones: Array)" -Message "LevelEventBus exposes reach zone fact signal"
Assert-Contains -Path $eventBus -Pattern "signal request_start_level_enemy_runtime(level_manager_id: int, level_config_path: String)" -Message "LevelEventBus exposes enemy runtime start request signal"
Assert-Contains -Path $eventBus -Pattern "signal level_enemy_runtime_started(level_manager_id: int)" -Message "LevelEventBus exposes enemy runtime started fact signal"
Assert-Contains -Path $eventBus -Pattern "signal level_enemy_died(level_manager_id: int, enemy_node_id: int)" -Message "LevelEventBus exposes enemy died fact signal"
Assert-Contains -Path $gateway -Pattern "Input -> Intent -> Arbiter -> Command -> Executor" -Message "Level gateway documents main chain"
Assert-Contains -Path $intent -Pattern "class_name LevelIntent" -Message "LevelIntent exists"
Assert-Contains -Path $command -Pattern "class_name LevelCommand" -Message "LevelCommand exists"
Assert-Contains -Path $arbiter -Pattern "class_name LevelArbiter" -Message "LevelArbiter exists"
Assert-Contains -Path $executor -Pattern "class_name LevelCommandExecutor" -Message "LevelCommandExecutor exists"
Assert-Contains -Path $runtime -Pattern "class_name LevelRuntimeState" -Message "LevelRuntimeState exists"
Assert-Contains -Path $rejectReason -Pattern "class_name LevelRejectReason" -Message "LevelRejectReason exists"

Assert-Contains -Path $levelSession -Pattern "LevelGateway.begin_level_session()" -Message "PlayScene level session starts via LevelGateway"
Assert-Contains -Path $levelSession -Pattern "LevelGateway.request_set_level_progress(1.0)" -Message "Level seed progress routes via LevelGateway"
Assert-Contains -Path $levelSession -Pattern "LevelGateway.request_start_level_enemy_runtime(" -Message "PlayScene level session starts enemy runtime via LevelGateway"
Assert-Contains -Path $levelSession -Pattern "LevelGateway.request_stop_level_enemy_runtime(" -Message "PlayScene level session stops enemy runtime via LevelGateway"
Assert-NotContains -Path $levelSession -Pattern "set_level_progression(" -Message "PlayScene level session no longer injects progression runtime into manager"
Assert-Contains -Path $taskMgr -Pattern "LevelGateway.request_add_level_progress(delta)" -Message "LevelTaskManager progress writes route through LevelGateway"
Assert-Contains -Path $taskMgr -Pattern "LevelEventBus.emit_task_hint_updated(title, detail)" -Message "LevelTaskManager task hint facts route through LevelEventBus"
Assert-Contains -Path $taskMgr -Pattern "LevelEventBus.emit_task_guide_markers_changed(markers, edge_padding)" -Message "LevelTaskManager task guide facts route through LevelEventBus"
Assert-Contains -Path $taskMgr -Pattern "LevelEventBus.emit_reach_zone_visuals_updated(zones)" -Message "LevelTaskManager reach zone facts route through LevelEventBus"
Assert-Contains -Path $taskMgr -Pattern "scripted spawn rejected by LevelGateway; objective left incomplete." -Message "Task manager does not complete objectives when spawn is rejected"
Assert-Contains -Path $taskMgr -Pattern "legacy cleanup: despawn without LevelGateway" -Message "Task cleanup warns when despawn cannot use gateway"
Assert-NotContains -Path $taskMgr -Pattern "_level_progression.add_progress(delta)" -Message "LevelTaskManager no longer directly mutates level progression runtime"
Assert-NotContains -Path $taskMgr -Pattern "level_progression: LevelProgressionRuntime" -Message "LevelTaskManager start_for_level no longer depends on progression runtime input"
Assert-Contains -Path $enemyMgr -Pattern "LevelGateway.get_level_progression()" -Message "EnemyLevelManager reads progression runtime from LevelGateway"
Assert-Contains -Path $enemyMgr -Pattern "LevelGateway.request_tick_level_enemy_runtime(self)" -Message "EnemyLevelManager tick routes through LevelGateway"
Assert-Contains -Path $enemyMgr -Pattern "LevelGateway.report_level_enemy_died(self, entity)" -Message "EnemyLevelManager death report routes through LevelGateway"
Assert-Contains -Path $enemyMgr -Pattern "EnemyRepository.get_enemy_scene(enemy_type_id, monster_level)" -Message "EnemyLevelManager resolves scenes via EnemyRepository"
Assert-NotContains -Path $enemyMgr -Pattern "DirAccess.open(" -Message "EnemyLevelManager no longer scans enemy stats directory directly"
Assert-NotContains -Path $enemyMgr -Pattern "select_matching_wave(" -Message "EnemyLevelManager no longer decides wave matching locally"
Assert-NotContains -Path $enemyMgr -Pattern "LevelProgressionRuntime.new()" -Message "EnemyLevelManager no longer creates progression runtime directly"
Assert-NotContains -Path $enemyMgr -Pattern "func set_level_progression(" -Message "EnemyLevelManager no longer exposes direct progression injection"
Assert-Contains -Path $enemyMgr -Pattern "emit_map_corruption_changed(_map_corruption)" -Message "EnemyLevelManager legacy map corruption emit uses LevelEventBus when Gateway absent"
Assert-Contains -Path $enemyMgr -Pattern "if is_instance_valid(LevelGateway):" -Message "EnemyLevelManager defers map corruption broadcast to Gateway when present"
Assert-Contains -Path $bootstrap -Pattern "LevelEventBus.task_hint_updated.connect(on_task_hint)" -Message "PlayScene bootstrap subscribes task hints from LevelEventBus"
Assert-Contains -Path $bootstrap -Pattern "LevelEventBus.task_guide_markers_changed.connect(on_task_guides)" -Message "PlayScene bootstrap subscribes task guides from LevelEventBus"
Assert-Contains -Path $bootstrap -Pattern "LevelEventBus.reach_zone_visuals_updated.connect(on_reach_zones)" -Message "PlayScene bootstrap subscribes reach zone visuals from LevelEventBus"
Assert-Contains -Path $corruptionPanel -Pattern "LevelEventBus.map_corruption_changed.connect(_on_map_corruption_changed)" -Message "Corruption panel subscribes map corruption from LevelEventBus"
Assert-Contains -Path $levelSession -Pattern "LevelGateway.request_start_task_runtime(" -Message "PlayScene level session starts task runtime via LevelGateway"
Assert-Contains -Path $levelSession -Pattern "LevelGateway.request_stop_task_runtime(" -Message "PlayScene level session stops task runtime via LevelGateway"
Assert-Contains -Path $levelSession -Pattern "LevelGateway.request_start_chest_runtime(" -Message "PlayScene level session starts chest runtime via LevelGateway"
Assert-Contains -Path $levelSession -Pattern "LevelGateway.request_stop_chest_runtime(" -Message "PlayScene level session stops chest runtime via LevelGateway"
Assert-Contains -Path $checklist -Pattern "Scenario A: Start Level Session" -Message "Level behavior checklist exists"

Write-Output ""
Write-Output "[SUCCESS] Level chain gate passed."
