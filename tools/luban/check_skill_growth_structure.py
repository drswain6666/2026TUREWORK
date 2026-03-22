from __future__ import annotations

import re
from pathlib import Path


def _repo_root() -> Path:
    return Path(__file__).resolve().parents[2]


def _read_text(path: Path) -> str:
    return path.read_text(encoding="utf-8", errors="ignore")


def _has_line_key(text: str, key: str) -> bool:
    return re.search(rf"^\s*{re.escape(key)}\s*=", text, flags=re.MULTILINE) is not None


def _check_level_stats_file(path: Path, text: str) -> list[str]:
    errs: list[str] = []
    for key in ("initial_level", "max_level"):
        if _has_line_key(text, key):
            errs.append(f"{path.as_posix()}: level file must not contain `{key}`")
    if _has_line_key(text, "level_stats"):
        errs.append(f"{path.as_posix()}: level file must not contain `level_stats`")
    if re.search(r'id="lvl_sync_\d+"', text):
        errs.append(f'{path.as_posix()}: level file must not contain `id="lvl_sync_*"` ext_resource')
    if re.search(r"^\s*inspector_growth_mode\s*=\s*true\s*$", text, flags=re.MULTILINE):
        errs.append(f"{path.as_posix()}: level file must not set `inspector_growth_mode = true`")
    return errs


def _check_base_stats_file(path: Path, text: str) -> list[str]:
    errs: list[str] = []
    if re.search(r'^\[gd_resource[^\n]*script_class="AbilityStats"', text, flags=re.MULTILINE) is None:
        return errs
    if re.search(r"^\s*inspector_growth_mode\s*=\s*true\s*$", text, flags=re.MULTILINE) is None:
        errs.append(f"{path.as_posix()}: base skill file must set `inspector_growth_mode = true`")
    if not _has_line_key(text, "max_level"):
        errs.append(f"{path.as_posix()}: base skill file missing `max_level`")
    if not _has_line_key(text, "level_stats"):
        errs.append(f"{path.as_posix()}: base skill file missing `level_stats`")
    return errs


def main() -> int:
    repo_root = _repo_root()
    ability_root = repo_root / "resources" / "stats" / "abilities"
    level_root = ability_root / "levels"
    if not ability_root.exists():
        print("[ERROR] ability root not found")
        return 1

    errors: list[str] = []
    for path in sorted(level_root.rglob("*.tres")):
        errors.extend(_check_level_stats_file(path, _read_text(path)))

    for path in sorted(ability_root.rglob("*.tres")):
        rel = path.relative_to(ability_root).as_posix()
        if rel.startswith("levels/"):
            continue
        errors.extend(_check_base_stats_file(path, _read_text(path)))

    if errors:
        print("[ERROR] skill growth structure check failed:")
        for err in errors:
            print(f"  - {err}")
        return 1

    print("[DONE] skill growth structure check passed.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
