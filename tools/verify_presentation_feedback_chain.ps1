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

function Assert-NoForbiddenPlayUiCallOutsideAllowlist {
	param(
		[string]$RootPath,
		[string[]]$AllowPaths,
		[string]$Message
	)
	$hits = Get-ChildItem -Path $RootPath -Recurse -File | Select-String -Pattern "AudioController.play_ui(" -SimpleMatch
	$violations = @()
	foreach ($hit in $hits) {
		$fullPath = $hit.Path
		$allowed = $false
		foreach ($allow in $AllowPaths) {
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
		throw "[FAIL] $Message`n$($violations -join "`n")"
	}
	Write-Output "[PASS] $Message"
}

Write-Output "== Presentation Feedback Chain Gate =="
Write-Output "Project: $ProjectPath"

$audioBus = Join-Path $ProjectPath "src/core/autoload/audio_event_bus.gd"
$audioController = Join-Path $ProjectPath "src/core/autoload/audio_controller.gd"
$floatText = Join-Path $ProjectPath "src/core/autoload/float_text.gd"
$entityVisual = Join-Path $ProjectPath "src/framework/entities/entity_visual.gd"
$overheadVitalsBarComp = Join-Path $ProjectPath "src/framework/components/overhead_vitals_bar_component.gd"
$followCamera = Join-Path $ProjectPath "src/framework/components/follow_camera.gd"
$profileScript = Join-Path $ProjectPath "src/framework/data_types/character_hit_feedback_profile.gd"
$hitEffectData = Join-Path $ProjectPath "src/framework/data_types/hit_effect_data.gd"
$hitReactionProfile = Join-Path $ProjectPath "src/framework/data_types/hit_reaction_visual_profile.gd"
$shakeBridge = Join-Path $ProjectPath "src/content/scenes/play_scene/play_scene_camera_shake_bridge.gd"
$garenScene = Join-Path $ProjectPath "src/content/heroes/garen/entity/garen.tscn"
$vayneScene = Join-Path $ProjectPath "src/content/heroes/vayne/entity/vayne.tscn"
$xiaopaoScene = Join-Path $ProjectPath "src/content/heroes/xiaopao/entity/xiaopao.tscn"
$homeMenu = Join-Path $ProjectPath "src/ui/screens/home_menu/home_menu.gd"
$heroSelect = Join-Path $ProjectPath "src/ui/screens/hero_select/hero_select.gd"
$battleHud = Join-Path $ProjectPath "src/ui/battle_hud/battle_hud.gd"
$battleHudScene = Join-Path $ProjectPath "src/ui/battle_hud/battle_hud.tscn"
$combatBus = Join-Path $ProjectPath "src/core/autoload/combat_event_bus.gd"
$entityDamageApplier = Join-Path $ProjectPath "src/framework/entities/entity_damage_applier.gd"
$hitVignetteOverlay = Join-Path $ProjectPath "src/ui/battle_hud/components/hit_vignette/hit_vignette_overlay.gd"
$spellButton = Join-Path $ProjectPath "src/ui/battle_hud/components/spell_button/spell_button.gd"
$checklist = Join-Path $ProjectPath "tools/presentation_feedback_gate_checklist.md"

Assert-Contains -Path $audioBus -Pattern "signal request_play_sound(audio_config: AudioConfig, category: StringName, world_position: Vector2)" -Message "AudioEventBus keeps request_play_sound contract"
Assert-Contains -Path $audioBus -Pattern "func emit_request_play_ui_sound(audio_config: AudioConfig) -> void:" -Message "AudioEventBus provides UI sound helper"
Assert-Contains -Path $audioBus -Pattern "func emit_request_play_sfx_sound(audio_config: AudioConfig, world_position: Vector2 = Vector2.ZERO) -> void:" -Message "AudioEventBus provides SFX sound helper"
Assert-Contains -Path $audioController -Pattern "if _event_bus.has_signal(""request_play_sound""):" -Message "AudioController consumes AudioEventBus sound requests"
Assert-Contains -Path $audioController -Pattern "func _on_request_play_sound(audio_config: AudioConfig, category: StringName, world_position: Vector2) -> void:" -Message "AudioController keeps sound request dispatcher"

Assert-Contains -Path $floatText -Pattern "func _play_style_sound(style_id: FloatTextStyleTypes.Id) -> void:" -Message "FloatText defines style-sound bridge"
Assert-Contains -Path $floatText -Pattern "func _resolve_style_sound_config(style_id: FloatTextStyleTypes.Id) -> AudioConfig:" -Message "FloatText maps style to audio config"
Assert-Contains -Path $floatText -Pattern "func _can_play_style_sound(style_id: FloatTextStyleTypes.Id) -> bool:" -Message "FloatText applies style-sound cooldown"
Assert-Contains -Path $floatText -Pattern "_play_style_sound(style_id)" -Message "FloatText triggers style-sound after showing style text"

Assert-Contains -Path $profileScript -Pattern "class_name CharacterHitFeedbackProfile" -Message "Character hit feedback profile resource exists"
Assert-Contains -Path $hitReactionProfile -Pattern "class_name HitReactionVisualProfile" -Message "Hit reaction visual profile resource exists"
Assert-Contains -Path $hitEffectData -Pattern "@export_storage var shake_intensity: float = 4.0" -Message "HitEffectData keeps hidden legacy shake intensity"
Assert-Contains -Path $hitEffectData -Pattern "@export_storage var shake_duration: float = 0.12" -Message "HitEffectData keeps hidden legacy shake duration"
Assert-Contains -Path $hitEffectData -Pattern "@export_storage var hit_flash_duration: float = 0.12" -Message "HitEffectData keeps hidden legacy flash duration"
Assert-Contains -Path $hitEffectData -Pattern "func resolve_effective_reaction_tier() -> int:" -Message "HitEffectData provides effective reaction tier resolver"
Assert-NotContains -Path $entityVisual -Pattern "@export var character_hit_feedback_profile: CharacterHitFeedbackProfile" -Message "EntityVisual retires legacy english inspector key for character hit feedback profile"
Assert-Contains -Path $entityVisual -Pattern "@export_storage var character_hit_feedback_profile: CharacterHitFeedbackProfile" -Message "EntityVisual keeps serialized compatibility key for character hit feedback profile"
Assert-NotContains -Path $entityVisual -Pattern "@export var hit_reaction_visual_profile: Resource = preload(""res://resources/system/hit_feedback/entity_hit_reaction_default.tres"")" -Message "EntityVisual retires legacy english inspector key for hit reaction visual profile"
Assert-Contains -Path $entityVisual -Pattern "@export_storage var hit_reaction_visual_profile: Resource:" -Message "EntityVisual keeps serialized compatibility key for hit reaction visual profile"
Assert-Contains -Path $entityVisual -Pattern "func _play_character_hit_feedback(damage_data: DamageData) -> void:" -Message "EntityVisual keeps player-only hit feedback bridge"
Assert-Contains -Path $entityVisual -Pattern "var reaction_tier: int = _resolve_effect_reaction_tier(effect)" -Message "EntityVisual derives local feedback from reaction tier"
Assert-Contains -Path $entityVisual -Pattern "CombatEventBus.emit_screen_shake(final_strength, duration)" -Message "EntityVisual emits player screen shake fact"
Assert-Contains -Path $overheadVitalsBarComp -Pattern "call_deferred(""_try_bootstrap_runtime"")" -Message "Overhead vitals bar defers runtime bootstrap after entity setup"
Assert-Contains -Path $overheadVitalsBarComp -Pattern "func _try_bootstrap_runtime() -> void:" -Message "Overhead vitals bar supports late component bootstrap"
Assert-Contains -Path $overheadVitalsBarComp -Pattern "_health_comp = _entity.get_component(HealthComponent)" -Message "Overhead vitals bar resolves runtime-injected health component"
Assert-Contains -Path $followCamera -Pattern "func start_screen_shake(strength: float, duration: float) -> void:" -Message "FollowCamera provides screen shake entry"
Assert-Contains -Path $shakeBridge -Pattern "CombatEventBus.screen_shake.connect(_on_screen_shake)" -Message "PlayScene camera shake bridge subscribes to screen shake"
Assert-Contains -Path $shakeBridge -Pattern ".start_screen_shake(strength, duration)" -Message "PlayScene camera shake bridge forwards to FollowCamera"
Assert-Contains -Path $garenScene -Pattern "character_hit_feedback_profile = ExtResource(" -Message "Garen visual references shared character hit feedback profile"
Assert-Contains -Path $vayneScene -Pattern "character_hit_feedback_profile = ExtResource(" -Message "Vayne visual references shared character hit feedback profile"
Assert-Contains -Path $xiaopaoScene -Pattern "character_hit_feedback_profile = ExtResource(" -Message "Xiaopao visual references shared character hit feedback profile"

Assert-Contains -Path $homeMenu -Pattern "AudioEventBus.emit_request_play_ui_sound(UI_CLICK_CONFIG)" -Message "HomeMenu routes UI click through AudioEventBus"
Assert-Contains -Path $homeMenu -Pattern "AudioEventBus.emit_request_play_ui_sound(UI_HOVER_CONFIG)" -Message "HomeMenu routes UI hover through AudioEventBus"
Assert-Contains -Path $heroSelect -Pattern "AudioEventBus.emit_request_play_ui_sound(UI_CLICK_CONFIG)" -Message "HeroSelect routes UI click through AudioEventBus"
Assert-Contains -Path $heroSelect -Pattern "AudioEventBus.emit_request_play_ui_sound(UI_HOVER_CONFIG)" -Message "HeroSelect routes UI hover through AudioEventBus"
Assert-Contains -Path $battleHud -Pattern "AudioEventBus.emit_request_play_ui_sound(UI_CLICK_CONFIG)" -Message "BattleHUD routes UI click through AudioEventBus"
Assert-Contains -Path $battleHud -Pattern "AudioEventBus.emit_request_play_ui_sound(RESULT_VICTORY_CONFIG)" -Message "BattleHUD routes result victory through AudioEventBus"
Assert-Contains -Path $spellButton -Pattern "AudioEventBus.emit_request_play_ui_sound(UI_HOVER_CONFIG)" -Message "SpellButton routes UI hover through AudioEventBus"

Assert-Contains -Path $combatBus -Pattern "signal character_received_damage(entity: Node, amount: float)" -Message "CombatEventBus exposes player damage vignette fact signal"
Assert-Contains -Path $combatBus -Pattern "func emit_character_received_damage(entity: Node, amount: float) -> void:" -Message "CombatEventBus provides character_received_damage emitter"
Assert-Contains -Path $entityDamageApplier -Pattern "CombatEventBus.emit_character_received_damage(entity, final_damage)" -Message "EntityDamageApplier emits player received-damage fact for presentation"
Assert-Contains -Path $hitVignetteOverlay -Pattern "CombatEventBus.character_received_damage.connect(_on_character_received_damage)" -Message "Hit vignette overlay subscribes to received-damage fact"
Assert-Contains -Path $battleHudScene -Pattern "hit_vignette/hit_vignette_overlay.tscn" -Message "BattleHUD scene instances hit vignette overlay"

Assert-NoForbiddenPlayUiCallOutsideAllowlist `
	-RootPath (Join-Path $ProjectPath "src") `
	-AllowPaths @($floatText) `
	-Message "No direct AudioController.play_ui call outside FloatText fallback"

Assert-Contains -Path $checklist -Pattern "Scenario E: Player Hit Feedback Path" -Message "Presentation feedback checklist includes player hit feedback scenario"

Write-Output ""
Write-Output "[SUCCESS] Presentation feedback chain gate passed."
