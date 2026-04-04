from __future__ import annotations

import re
import sys
from pathlib import Path

## 仅校验「职业/怪物按 ID 命名的数值 .tres」，跳过 catalog 等非 LevelEntry 资源
_STAT_TRES_NAME_RE = re.compile(r"^\d+\.tres$")


def _repo_root() -> Path:
    return Path(__file__).resolve().parents[2]


def _iter_level_entry_blocks(text: str) -> list[str]:
    pat = re.compile(r"\[sub_resource type=\"Resource\" id=\"LevelEntry_\d+\"\]")
    matches = list(pat.finditer(text))
    res = text.find("\n[resource]\n")
    blocks: list[str] = []
    for i, m in enumerate(matches):
        start = m.start()
        end = matches[i + 1].start() if i + 1 < len(matches) else (res if res >= 0 else len(text))
        blocks.append(text[start:end])
    return blocks


def _block_has_assignment(block: str, key: str) -> bool:
    return re.search(rf"^{re.escape(key)}\s*=", block, flags=re.MULTILINE) is not None


## 须与 [sync_stats_json_to_tres.py] 中 LEVEL_ENTRY_FLOAT_KEYS / LEVEL_ENTRY_INT_KEYS 保持一致；
## 子资源缺任一行即依赖脚本默认（如 speed=300），导表须显式写出。
LEVEL_ENTRY_FLOAT_KEYS: list[str] = [
    "max_health",
    "speed",
    "attack_power",
    "attack_speed",
    "defense",
    "crit_rate",
    "crit_damage",
    "shield_max",
    "shield_current",
    "shield_regen_per_second",
    "shield_unbroken_recovery_delay",
    "shield_broken_recovery_delay",
    "energy_max",
    "energy_current",
    "energy_regen_per_second",
    "health_regen_per_second",
    "attack_range_points",
]
LEVEL_ENTRY_INT_KEYS: list[str] = ["shield_type", "shield_priority"]
## 与 [sync_stats_json_to_tres._build_level_entry_block] 中 level / required_exp 行一致。
LEVEL_ENTRY_META_INT_KEYS: list[str] = ["level", "required_exp"]


def _validate_tres(path: Path) -> list[str]:
    errs: list[str] = []
    text = path.read_text(encoding="utf-8", errors="ignore")
    blocks = _iter_level_entry_blocks(text)
    if not blocks:
        errs.append(f"[ERROR] {path.as_posix()}: no LevelEntry_* sub_resources found")
        return errs
    for bi, block in enumerate(blocks, start=1):
        for key in LEVEL_ENTRY_META_INT_KEYS:
            if not _block_has_assignment(block, key):
                errs.append(
                    f"[ERROR] {path.as_posix()}: LevelEntry block #{bi} missing `{key} =` "
                    f"(avoid relying on level_base_stats_entry.gd defaults)"
                )
        for key in LEVEL_ENTRY_FLOAT_KEYS:
            if not _block_has_assignment(block, key):
                errs.append(
                    f"[ERROR] {path.as_posix()}: LevelEntry block #{bi} missing `{key} =` "
                    f"(avoid relying on level_base_stats_entry.gd defaults)"
                )
        for key in LEVEL_ENTRY_INT_KEYS:
            if not _block_has_assignment(block, key):
                errs.append(
                    f"[ERROR] {path.as_posix()}: LevelEntry block #{bi} missing `{key} =` "
                    f"(avoid relying on level_base_stats_entry.gd defaults)"
                )
    return errs


def main() -> int:
    root = _repo_root()
    all_errs: list[str] = []
    char_dir = root / "resources" / "stats" / "characters"
    enemy_dir = root / "resources" / "stats" / "enemies"
    for d in (char_dir, enemy_dir):
        if not d.is_dir():
            continue
        for path in sorted(d.glob("*.tres")):
            if not _STAT_TRES_NAME_RE.match(path.name):
                continue
            all_errs.extend(_validate_tres(path))
    if all_errs:
        for line in all_errs:
            print(line)
        print(f"[ERROR] stats .tres level entry validation failed ({len(all_errs)} issue(s))")
        return 1
    print("[INFO] stats .tres level entry validation passed.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
