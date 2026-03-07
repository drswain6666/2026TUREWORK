from __future__ import annotations

import subprocess
from pathlib import Path


SYSTEM_RULES = [
    {
        "name": "buff",
        "excel_prefixes": ["config/buffs/"],
        "command": ["cmd", "/c", "tools\\luban\\gen.bat"],
    },
    {
        "name": "skill",
        "excel_prefixes": ["config/abilities/"],
        "command": ["cmd", "/c", "tools\\luban\\gen_skill.bat"],
    },
    {
        "name": "levels",
        "excel_prefixes": ["config/levels/"],
        "command": ["cmd", "/c", "tools\\luban\\gen_stats.bat"],
    },
    {
        "name": "characters",
        "excel_prefixes": ["config/characters/"],
        "command": ["cmd", "/c", "tools\\luban\\gen_stats.bat"],
    },
    {
        "name": "enemies",
        "excel_prefixes": ["config/enemies/"],
        "command": ["cmd", "/c", "tools\\luban\\gen_stats.bat"],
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
        print(proc.stdout.strip())
    if proc.stderr:
        print(proc.stderr.strip())
    if proc.returncode == 0:
        print(f"[DONE] export success: {rule['name']}")
    else:
        print(f"[ERROR] export failed: {rule['name']} (exit={proc.returncode})")
    return proc.returncode


def main() -> int:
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
        return 0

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
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
