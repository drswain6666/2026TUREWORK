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
        "excel_prefixes": ["tables/abilities/"],
        "command": ["cmd", "/c", "tools\\luban\\gen_skill.bat"],
    },
    {
        "name": "levels",
        "excel_prefixes": ["tables/levels/"],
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


def _stats_tres_self_heal(repo_root: Path) -> int:
    ## 与 gen_stats.bat 末尾校验一致；run_all_export 在「无 Excel 变更」时会跳过 gen_stats，此处兜底避免 level_entries 缺字段落回 speed=300。
    if os.environ.get("LUBAN_NO_STATS_TRES_HEAL", "").strip().lower() in ("1", "true", "yes", "on"):
        return 0
    validate = repo_root / "tools" / "luban" / "validate_stats_tres_level_entries.py"
    sync = repo_root / "tools" / "luban" / "sync_stats_json_to_tres.py"
    if not validate.is_file() or not sync.is_file():
        return 0
    if _run_python_script(repo_root, "tools/luban/validate_stats_tres_level_entries.py") == 0:
        return 0
    print(
        "[WARN] stats .tres 的 level_entries 校验未通过（子资源缺 speed/max_health 等时会落回脚本默认移速 300）；"
        "正在自动执行 sync_stats_json_to_tres.py …"
    )
    if _run_python_script(repo_root, "tools/luban/sync_stats_json_to_tres.py") != 0:
        print("[ERROR] 自动同步 stats .tres 失败（请确认 resources/luban_json 下合并 JSON 存在且完整）。")
        return 1
    if _run_python_script(repo_root, "tools/luban/validate_stats_tres_level_entries.py") != 0:
        print("[ERROR] 自动同步后校验仍失败，请检查表数据或手工排查对应 .tres。")
        return 1
    print("[DONE] stats .tres 已通过 JSON 自动修复并通过校验。")
    return 0


def main() -> int:
    _configure_stdio_for_windows()
    repo_root = _repo_root()
    try:
        changed_paths = _git_changed_paths(repo_root)
    except Exception as exc:
        print("[ERROR] cannot detect changed files from git")
        print(f"        {exc}")
        return 1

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
        return _stats_tres_self_heal(repo_root)

    print("[INFO] changed systems: %s" % ", ".join(rule["name"] for rule in matched))
    executed_commands: set[tuple[str, ...]] = set()
    for rule in matched:
        command_key = tuple(rule["command"])
        if command_key in executed_commands:
            continue
        code = _run_one(repo_root, rule)
        if code != 0:
            return code
        executed_commands.add(command_key)
    print("[DONE] unified export completed.")
    return _stats_tres_self_heal(repo_root)


if __name__ == "__main__":
    raise SystemExit(main())
