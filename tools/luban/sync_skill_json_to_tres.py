from __future__ import annotations

import json
import re
from pathlib import Path


def _replace_line(text: str, key: str, value: str) -> str:
    pattern = rf"^{re.escape(key)}\s*=.*$"
    replacement = f"{key} = {value}"
    if re.search(pattern, text, flags=re.MULTILINE):
        return re.sub(pattern, replacement, text, count=1, flags=re.MULTILINE)
    return text + f"\n{replacement}\n"


def _escape_gd_string(value: str) -> str:
    return value.replace("\\", "\\\\").replace('"', '\\"')


def _sync_one_stats_tres(stats_path: Path, skill: dict) -> bool:
    original = stats_path.read_text(encoding="utf-8", errors="ignore")
    if "script_class=\"AbilityStats\"" not in original:
        return False
    updated = original
    updated = _replace_line(updated, "skill_id", f"&\"{_escape_gd_string(str(skill.get('skill_id', '')))}\"")
    updated = _replace_line(updated, "ability_name", f"\"{_escape_gd_string(str(skill.get('skill_name', '')))}\"")
    updated = _replace_line(updated, "description", f"\"{_escape_gd_string(str(skill.get('description', '')))}\"")
    updated = _replace_line(updated, "is_passive", "true" if bool(skill.get("is_passive", False)) else "false")
    updated = _replace_line(updated, "cooldown", str(float(skill.get("cooldown", 0.0))))
    energy_cost: float = float(skill.get("energy_cost", 0.0))
    updated = _replace_line(updated, "energy_cost", str(energy_cost))
    updated = _replace_line(updated, "tracking_range", str(float(skill.get("tracking_range", 0.0))))
    updated = _replace_line(updated, "ability_range", str(float(skill.get("ability_range", 0.0))))
    if updated != original:
        stats_path.write_text(updated, encoding="utf-8")
        return True
    return False


def main() -> int:
    repo_root = Path(__file__).resolve().parents[2]
    db_path = repo_root / "resources" / "config" / "skill_db.json"
    if not db_path.exists():
        print(f"[ERROR] missing skill_db.json: {db_path.as_posix()}")
        return 1

    db = json.loads(db_path.read_text(encoding="utf-8"))
    skills: dict = db.get("skills", {})
    checked = 0
    updated = 0
    for skill in skills.values():
        stats_path_text = str(skill.get("stats_path", ""))
        if not stats_path_text.startswith("res://"):
            continue
        stats_path = repo_root / stats_path_text.replace("res://", "")
        if not stats_path.exists():
            continue
        checked += 1
        if _sync_one_stats_tres(stats_path, skill):
            updated += 1

    print(f"[DONE] synced skill stats .tres from excel/json. checked={checked}, updated={updated}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
