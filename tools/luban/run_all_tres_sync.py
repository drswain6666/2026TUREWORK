from __future__ import annotations

import os
import subprocess
import sys
from pathlib import Path


def _configure_stdio_utf8() -> None:
    ## Windows 默认控制台常为 GBK，直接 print 含生僻 Unicode 的子进程日志会 UnicodeEncodeError。
    for stream in (sys.stdout, sys.stderr):
        reconf = getattr(stream, "reconfigure", None)
        if callable(reconf):
            try:
                reconf(encoding="utf-8", errors="replace")
            except Exception:
                pass


def _print_subprocess_chunk(text: str) -> None:
    if not text:
        return
    chunk: str = text.strip()
    if not chunk:
        return
    try:
        print(chunk)
    except UnicodeEncodeError:
        try:
            sys.stdout.buffer.write((chunk + "\n").encode("utf-8", errors="replace"))
            sys.stdout.buffer.flush()
        except Exception:
            print(chunk.encode("ascii", errors="replace").decode("ascii"))


SYSTEM_RULES = [
    {
        "name": "buff",
        "tres_prefixes": ["resources/stats/buffs/"],
        "command_type": "python",
        "script": "tools/luban/sync_tres_to_excel.py",
    },
    {
        "name": "skill",
        "tres_prefixes": ["resources/stats/abilities/"],
        "command_type": "python",
        "script": "tools/luban/sync_skill_tres_to_excel.py",
    },
    {
        "name": "characters",
        "tres_prefixes": ["resources/stats/characters/"],
        "command_type": "python",
        "script": "tools/luban/sync_stats_tres_to_excel.py",
    },
    {
        "name": "enemies",
        "tres_prefixes": ["resources/stats/enemies/"],
        "command_type": "python",
        "script": "tools/luban/sync_stats_tres_to_excel.py",
    },
    {
        "name": "levels",
        "tres_prefixes": ["resources/stats/levels/"],
        "command_type": "python",
        "script": "tools/luban/sync_stats_tres_to_excel.py",
    },
    {
        "name": "items",
        "tres_prefixes": ["resources/stats/items/"],
        "command_type": "python",
        "script": "tools/luban/sync_item_tres_to_excel.py",
    },
]
SKILL_TRES_SYNC_SCRIPT = "tools/luban/sync_skill_tres_to_excel.py"
SKILL_GROWTH_CHECK_SCRIPT = "tools/luban/check_skill_growth_structure.py"


def _repo_root() -> Path:
    return Path(__file__).resolve().parents[2]


def _python_exe(repo_root: Path) -> Path:
    local_python = repo_root / "tools" / "python" / "py312" / "python.exe"
    if local_python.exists():
        return local_python
    return Path(sys.executable)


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
            if any(path.startswith(prefix) and path.endswith(".tres") for prefix in rule["tres_prefixes"]):
                matched.append(rule)
                break
    return matched


def _run_one(repo_root: Path, python_exe: Path, rule: dict) -> int:
    if rule["command_type"] == "python":
        command = [str(python_exe), str(repo_root / rule["script"])]
    else:
        raise RuntimeError(f"unsupported command_type: {rule['command_type']}")

    print(f"[INFO] run .tres sync for system: {rule['name']}")
    proc = subprocess.run(
        command,
        cwd=repo_root,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="ignore",
        check=False,
    )
    if proc.stdout:
        _print_subprocess_chunk(proc.stdout)
    if proc.stderr:
        _print_subprocess_chunk(proc.stderr)
    if proc.returncode == 0:
        print(f"[DONE] .tres sync success: {rule['name']}")
    else:
        print(f"[ERROR] .tres sync failed: {rule['name']} (exit={proc.returncode})")
    return proc.returncode


def main() -> int:
    _configure_stdio_utf8()
    repo_root = _repo_root()
    python_exe = _python_exe(repo_root)

    if os.environ.get("LUBAN_NO_TRES_TO_EXCEL_SYNC", "").strip().lower() in ("1", "true", "yes", "on"):
        print(
            "[INFO] 跳过 .tres→Excel 回写：已设置 LUBAN_NO_TRES_TO_EXCEL_SYNC。"
            " 若要恢复，请从 tools/luban/run_all_tres_sync.bat 移除该环境变量或设为 0。"
        )
        return 0

    try:
        changed_paths = _git_changed_paths(repo_root)
    except Exception as exc:
        print("[ERROR] cannot detect changed files from git")
        print(f"        {exc}")
        return 1

    matched = _match_changed_systems(changed_paths)
    if not matched:
        print("[INFO] no changed .tres file detected in supported systems.")
        print("[INFO] skip .tres sync.")
        return 0

    print("[INFO] changed systems: %s" % ", ".join(rule["name"] for rule in matched))
    executed_commands: set[tuple[str, str]] = set()
    skill_sync_executed: bool = False
    for rule in matched:
        command_key = (rule["command_type"], rule["script"])
        if command_key in executed_commands:
            continue
        code = _run_one(repo_root, python_exe, rule)
        if code != 0:
            return code
        executed_commands.add(command_key)
        if rule["script"] == SKILL_TRES_SYNC_SCRIPT:
            skill_sync_executed = True
    if skill_sync_executed:
        code = _run_one(
            repo_root,
            python_exe,
            {
                "name": "skill-growth-check",
                "command_type": "python",
                "script": SKILL_GROWTH_CHECK_SCRIPT,
            },
        )
        if code != 0:
            return code
    print("[DONE] unified .tres sync completed.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
