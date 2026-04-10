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
$homeMenu = Join-Path $ProjectPath "src/ui/screens/home_menu/home_menu.gd"
$heroSelect = Join-Path $ProjectPath "src/ui/screens/hero_select/hero_select.gd"
$battleHud = Join-Path $ProjectPath "src/ui/battle_hud/battle_hud.gd"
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

Assert-Contains -Path $homeMenu -Pattern "AudioEventBus.emit_request_play_ui_sound(UI_CLICK_CONFIG)" -Message "HomeMenu routes UI click through AudioEventBus"
Assert-Contains -Path $homeMenu -Pattern "AudioEventBus.emit_request_play_ui_sound(UI_HOVER_CONFIG)" -Message "HomeMenu routes UI hover through AudioEventBus"
Assert-Contains -Path $heroSelect -Pattern "AudioEventBus.emit_request_play_ui_sound(UI_CLICK_CONFIG)" -Message "HeroSelect routes UI click through AudioEventBus"
Assert-Contains -Path $heroSelect -Pattern "AudioEventBus.emit_request_play_ui_sound(UI_HOVER_CONFIG)" -Message "HeroSelect routes UI hover through AudioEventBus"
Assert-Contains -Path $battleHud -Pattern "AudioEventBus.emit_request_play_ui_sound(UI_CLICK_CONFIG)" -Message "BattleHUD routes UI click through AudioEventBus"
Assert-Contains -Path $battleHud -Pattern "AudioEventBus.emit_request_play_ui_sound(RESULT_VICTORY_CONFIG)" -Message "BattleHUD routes result victory through AudioEventBus"
Assert-Contains -Path $spellButton -Pattern "AudioEventBus.emit_request_play_ui_sound(UI_HOVER_CONFIG)" -Message "SpellButton routes UI hover through AudioEventBus"

Assert-NoForbiddenPlayUiCallOutsideAllowlist `
	-RootPath (Join-Path $ProjectPath "src") `
	-AllowPaths @($floatText) `
	-Message "No direct AudioController.play_ui call outside FloatText fallback"

Assert-Contains -Path $checklist -Pattern "Scenario A: Hero Select and Home UI Audio Path" -Message "Presentation feedback checklist exists"

Write-Output ""
Write-Output "[SUCCESS] Presentation feedback chain gate passed."
