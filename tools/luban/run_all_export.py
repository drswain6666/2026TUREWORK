from __future__ import annotations

import os
import subprocess
import sys
from pathlib import Path


def _configure_stdio_for_windows() -> None:
    ## 避免 cmd 默认 GBK 下 print(Luban 日志) 触发 UnicodeEncodeError（exit_code 误判为失败）
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            try:
                stream.reconfigure(encoding="utf-8", errors="replace")
            except (OSError, ValueError, AttributeError):
                pass


def _safe_print(text: str) -> None:
    if not text:
        return
    t = text.strip()
    if not t:
        return
    try:
        print(t)
    except UnicodeEncodeError:
        enc: str = getattr(sys.stdout, "encoding", None) or "utf-8"
        sys.stdout.buffer.write((t + "\n").encode(enc, errors="replace"))


SYSTEM_RULES = [
    {
        "name": "buff",
        "excel_prefixes": ["tables/buffs/"],
        "command": ["cmd", "/c", "tools\\luban\\gen.bat"],
    },
    {
        "name": "skill",
        "excel_prefixes": ["tables/abilities/", "tables/attribute/"],
        "command": ["cmd", "/c", "tools\\luban\\gen_skill.bat"],
    },
    {
        "name": "levels",
        "excel_prefixes": ["tables/levels/"],
        "command": ["cmd", "/c", "tools\\luban\\gen_stats.bat"],
    },
    {
        "name": "tasks",
        "excel_prefixes": ["tables/tasks/"],
        "command": ["cmd", "/c", "tools\\luban\\gen_stats.bat"],
    },
    {
        "name": "characters",
        "excel_prefixes": ["tables/characters/"],
        "command": ["cmd", "/c", "tools\\luban\\gen_stats.bat"],
    },
    {
        "name": "enemies",
        "excel_prefixes": ["tables/enemies/"],
        "command": ["cmd", "/c", "tools\\luban\\gen_stats.bat"],
    },
    {
        "name": "items",
        "excel_prefixes": ["tables/items/"],
        "command": ["cmd", "/c", "tools\\luban\\gen_item.bat"],
    },
]


def _repo_root() -> Path:
    return Path(__file__).resolve().parents[2]


def _git_changed_paths(repo_root: Path) -> list[str]:
    result = subprocess.run(
        ["git", "status", "--porcelain"],
        cwd=repo_root,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="ignore",
        check=False,
    )
    if result.returncode != 0:
        raise RuntimeError(result.stderr.strip() or "git status failed")

    changed: list[str] = []

    def append_path_or_expand_dir(rel_path: str) -> None:
        normalized = rel_path.replace("\\", "/")
        abs_path = repo_root / normalized
        if normalized.endswith("/") and abs_path.exists() and abs_path.is_dir():
            for sub in abs_path.rglob("*"):
                if sub.is_file():
                    changed.append(sub.relative_to(repo_root).as_posix())
            return
        changed.append(normalized)

    for raw_line in result.stdout.splitlines():
        line = raw_line.rstrip()
        if not line:
            continue
        payload = line[3:].strip() if len(line) > 3 else ""
        if " -> " in payload:
            payload = payload.split(" -> ", 1)[1]
        if payload:
            append_path_or_expand_dir(payload)
    return changed


def _match_changed_systems(changed_paths: list[str]) -> list[dict]:
    matched: list[dict] = []
    for rule in SYSTEM_RULES:
        for path in changed_paths:
            if any(path.startswith(prefix) and path.endswith(".xlsx") for prefix in rule["excel_prefixes"]):
                matched.append(rule)
                break
    return matched


def _changed_excel_paths(changed_paths: list[str]) -> list[str]:
    return [path for path in changed_paths if path.endswith(".xlsx")]


def _run_one(repo_root: Path, rule: dict) -> int:
    print(f"[INFO] run export pipeline for system: {rule['name']}")
    proc = subprocess.run(
        rule["command"],
        cwd=repo_root,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="ignore",
        check=False,
    )
    if proc.stdout:
        _safe_print(proc.stdout)
    if proc.stderr:
        _safe_print(proc.stderr)
    if proc.returncode == 0:
        print(f"[DONE] export success: {rule['name']}")
    else:
        print(f"[ERROR] export failed: {rule['name']} (exit={proc.returncode})")
    return proc.returncode


def _python_exe(repo_root: Path) -> Path:
    bundled = repo_root / "tools" / "python" / "py312" / "python.exe"
    if bundled.is_file():
        return bundled
    return Path(sys.executable)


def _run_python_script(repo_root: Path, script_relative: str) -> int:
    script = repo_root / script_relative
    if not script.is_file():
        return 0
    proc = subprocess.run(
        [str(_python_exe(repo_root)), str(script)],
        cwd=repo_root,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="ignore",
        check=False,
    )
    if proc.stdout:
        _safe_print(proc.stdout)
    if proc.stderr:
        _safe_print(proc.stderr)
    return proc.returncode


def _stats_json_merge_exists(repo_root: Path) -> bool:
    d = repo_root / "resources" / "luban_json"
    return (d / "enemies_db.json").is_file() and (d / "characters_db.json").is_file() and (d / "levels_db.json").is_file()


def _sync_stats_tres_from_merged_json(repo_root: Path) -> int:
    ## 运行时以 resources/stats/**/*.tres 为准；合并 JSON 是 Luban 管线中间产物。
    ## 统一导表末尾必须执行同步，避免「校验曾通过但 .tres 未写回」时仍落回 LevelBaseStatsEntry 危险默认（如 speed=300）。
    if os.environ.get("LUBAN_NO_STATS_TRES_SYNC", "").strip().lower() in ("1", "true", "yes", "on"):
        return 0
    sync = repo_root / "tools" / "luban" / "sync_stats_json_to_tres.py"
    if not sync.is_file():
        return 0
    if not _stats_json_merge_exists(repo_root):
        print("[WARN] 跳过 stats .tres 同步：resources/luban_json 下缺少 enemies_db/characters_db/levels_db 合并 JSON。")
        return 0
    print("[INFO] 同步 stats .tres（resources/luban_json → resources/stats/**，与 gen_stats.bat 行为对齐）…")
    code = _run_python_script(repo_root, "tools/luban/sync_stats_json_to_tres.py")
    if code != 0:
        print("[ERROR] sync_stats_json_to_tres 失败，请确认合并 JSON 完整且路径正确。")
    return code


def _validate_stats_tres_level_entries(repo_root: Path) -> int:
    validate = repo_root / "tools" / "luban" / "validate_stats_tres_level_entries.py"
    if not validate.is_file():
        return 0
    return _run_python_script(repo_root, "tools/luban/validate_stats_tres_level_entries.py")


def _validate_stats_tres_vs_merged_db(repo_root: Path) -> int:
    if not _stats_json_merge_exists(repo_root):
        return 0
    script = repo_root / "tools" / "luban" / "validate_stats_tres_vs_merged_db.py"
    if not script.is_file():
        return 0
    return _run_python_script(repo_root, "tools/luban/validate_stats_tres_vs_merged_db.py")


def _finalize_stats_tres(repo_root: Path, *, stats_pipeline_ran_gen_stats: bool = False) -> int:
    ## 先同步再校验；与仅「校验失败才同步」相比，保证导表即更新 .tres。
    ## [param stats_pipeline_ran_gen_stats] 为 True 时跳过同步（gen_stats.bat 内已执行 sync_stats_json_to_tres）。
    if not stats_pipeline_ran_gen_stats:
        code = _sync_stats_tres_from_merged_json(repo_root)
        if code != 0:
            return code
    code = _validate_stats_tres_level_entries(repo_root)
    if code != 0:
        print("[ERROR] stats .tres level_entries 校验失败（子资源缺 speed/max_health 等）；请检查表数据或 sync 脚本。")
        return code
    code = _validate_stats_tres_vs_merged_db(repo_root)
    if code != 0:
        print("[ERROR] stats .tres 与合并 JSON 对账失败（speed/max_health）；请重新导 stats 或运行 sync_stats_json_to_tres。")
    return code


def main() -> int:
    _configure_stdio_for_windows()
    repo_root = _repo_root()
    force_all = "--force" in sys.argv or os.environ.get("LUBAN_FORCE_EXPORT", "").strip().lower() in (
        "1",
        "true",
        "yes",
        "on",
    )

    try:
        changed_paths = _git_changed_paths(repo_root)
    except Exception as exc:
        if force_all:
            changed_paths = []
            print(f"[WARN] git 不可用（{exc}），已按 --force 导出全部已注册系统。")
        else:
            print("[ERROR] 无法通过 git 检测 Excel 变更（非 git 仓库、未安装 git 等）。")
            print("        可改用：python tools/luban/run_all_export.py --force")
            print("        或设置环境变量 LUBAN_FORCE_EXPORT=1")
            print(f"        详情：{exc}")
            return 1

    if force_all:
        matched = list(SYSTEM_RULES)
        print("[INFO] --force / LUBAN_FORCE_EXPORT：忽略 git 变更检测，依次执行全部导出管线。")
    else:
        matched = _match_changed_systems(changed_paths)
    changed_excels = _changed_excel_paths(changed_paths)
    if changed_excels:
        print("[INFO] changed excel files:")
        for path in changed_excels:
            print(f"  - {path}")

    if not matched:
        if changed_excels:
            print("[WARN] changed excel detected but no supported system rule matched.")
        print("[INFO] no changed excel file detected in supported systems.")
        print("[INFO] skip export.")
        print("[HINT] 若你刚改过表但 git 未暂存/未跟踪，可执行：python tools/luban/run_all_export.py --force")
        print("       物品表亦可直接运行：tools/luban/gen_item.bat")
        return _finalize_stats_tres(repo_root, stats_pipeline_ran_gen_stats=False)

    print("[INFO] changed systems: %s" % ", ".join(rule["name"] for rule in matched))
    executed_commands: set[tuple[str, ...]] = set()
    stats_gen_stats_key: tuple[str, ...] = ("cmd", "/c", "tools\\luban\\gen_stats.bat")
    ran_gen_stats: bool = False
    for rule in matched:
        command_key = tuple(rule["command"])
        if command_key in executed_commands:
            continue
        code = _run_one(repo_root, rule)
        if code != 0:
            return code
        executed_commands.add(command_key)
        if command_key == stats_gen_stats_key:
            ran_gen_stats = True
    print("[DONE] unified export completed.")
    return _finalize_stats_tres(repo_root, stats_pipeline_ran_gen_stats=ran_gen_stats)


if __name__ == "__main__":
    raise SystemExit(main())
