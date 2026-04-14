param(
	[string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

## 核对 skill_db.json 中每个技能的 parameters 键是否出现在对应 AbilityStats .tres 文本中（根资源或任一等级子资源），
## 避免「表/JSON 有参数、磁盘 .tres 漏写」导致仅靠运行时 JSON 补全才生效的静默漂移。

$jsonPath = Join-Path $ProjectPath "resources\luban_json\skill_db.json"
if (-not (Test-Path -LiteralPath $jsonPath)) {
	throw "[FAIL] Missing skill_db.json: $jsonPath"
}

function Resolve-ResToAbsolute {
	param(
		[string]$ProjectRoot,
		[string]$ResPath
	)
	$rp = $ResPath.Trim()
	if (-not $rp.StartsWith("res://")) {
		throw "Expected res:// path, got: $ResPath"
	}
	$rel = $rp.Substring(6).TrimStart("/").Replace("/", [System.IO.Path]::DirectorySeparatorChar)
	return (Join-Path $ProjectRoot $rel)
}

$raw = Get-Content -LiteralPath $jsonPath -Raw -Encoding UTF8
$doc = $raw | ConvertFrom-Json
if ($null -eq $doc.skills) {
	Write-Output "[WARN] skill_db.json has no 'skills' object; nothing to verify."
	exit 0
}

$skillProps = @($doc.skills | Get-Member -MemberType NoteProperty | Sort-Object Name)
$failures = New-Object System.Collections.Generic.List[string]
$checked = 0

foreach ($sp in $skillProps) {
	$skillId = $sp.Name
	$entry = $doc.skills.$skillId
	if ($null -eq $entry) { continue }

	$paramObj = $entry.parameters
	if ($null -eq $paramObj) { continue }

	$paramNames = @($paramObj | Get-Member -MemberType NoteProperty | ForEach-Object { $_.Name })
	if ($paramNames.Count -eq 0) { continue }

	$statsPathRel = [string]$entry.stats_path
	if ([string]::IsNullOrWhiteSpace($statsPathRel)) {
		$failures.Add("skill=$skillId : missing stats_path but parameters is non-empty")
		continue
	}

	$tresPaths = New-Object System.Collections.Generic.List[string]
	try {
		$tresPaths.Add((Resolve-ResToAbsolute -ProjectRoot $ProjectPath -ResPath $statsPathRel))
	} catch {
		$failures.Add("skill=$skillId : invalid stats_path '$statsPathRel' — $($_.Exception.Message)")
		continue
	}

	$lvlMap = $entry.level_stats_paths
	if ($null -ne $lvlMap) {
		foreach ($lp in @($lvlMap | Get-Member -MemberType NoteProperty)) {
			$lvPath = [string]$lvlMap.($lp.Name)
			if ([string]::IsNullOrWhiteSpace($lvPath)) { continue }
			try {
				$tresPaths.Add((Resolve-ResToAbsolute -ProjectRoot $ProjectPath -ResPath $lvPath))
			} catch {
				$failures.Add("skill=$skillId : invalid level_stats_paths entry '$lvPath' — $($_.Exception.Message)")
			}
		}
	}

	$existingFiles = @($tresPaths | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -Unique)
	if ($existingFiles.Count -eq 0) {
		$failures.Add("skill=$skillId : no .tres files found for paths under stats_path / level_stats_paths")
		continue
	}

	foreach ($key in $paramNames) {
		$needle = '"' + $key + '"'
		$found = $false
		foreach ($tf in $existingFiles) {
			if (Select-String -LiteralPath $tf -Pattern $needle -SimpleMatch -Quiet) {
				$found = $true
				break
			}
		}
		if (-not $found) {
			$listed = ($existingFiles | ForEach-Object { "`n    - $_" }) -join ""
			$failures.Add(
				"skill=$skillId : parameter key '$key' from skill_db.json not found as $needle in any of:$listed"
			)
		}
	}

	$checked++
}

Write-Output ""
Write-Output "== verify_skill_db_parameters_in_tres =="
Write-Output "Checked $checked skill(s) with non-empty parameters."
if ($failures.Count -gt 0) {
	Write-Output ""
	Write-Output "[FAIL] Parameter / .tres consistency ($($failures.Count) issue(s)):"
	foreach ($f in $failures) {
		Write-Output "  • $f"
	}
	Write-Output ""
	Write-Output "Fix: sync tables then run tools/luban/run_all_export.bat (or gen_skill) so both skill_db.json and resources/stats/abilities/**/*.tres match."
	exit 1
}

Write-Output "[PASS] skill_db parameters are present in corresponding .tres file(s)."
exit 0
