## stats LevelEntry 子资源：与 [level_base_stats_entry.gd] 对齐的字段契约。
## sync_stats_json_to_tres / validate_stats_tres_level_entries / 对账脚本须从此模块引用键列表，避免漂移。

from __future__ import annotations

import re

## 须逐字段写出，避免依赖脚本默认值（如 speed=300、energy_max=0）。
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
    "stamina_max",
    "stamina_current",
    "stamina_regen_per_second",
    "health_regen_per_second",
    "attack_range_points",
    "magazine_max",
    "reserve_ammo_max",
    "reload_time_seconds",
    "jam_chance",
    "jam_auto_reload_delay_seconds",
]
LEVEL_ENTRY_INT_KEYS: list[str] = ["shield_type", "shield_priority"]
## 与 _build_level_entry_block 中 level / required_exp 行一致。
LEVEL_ENTRY_META_INT_KEYS: list[str] = ["level", "required_exp"]

_LEVEL_ENTRY_HEADER_RE = re.compile(r'\[sub_resource type="Resource" id="LevelEntry_\d+"\]')


def iter_level_entry_blocks(text: str) -> list[str]:
    matches = list(_LEVEL_ENTRY_HEADER_RE.finditer(text))
    res = text.find("\n[resource]\n")
    blocks: list[str] = []
    for i, m in enumerate(matches):
        start = m.start()
        end = matches[i + 1].start() if i + 1 < len(matches) else (res if res >= 0 else len(text))
        blocks.append(text[start:end])
    return blocks


def block_has_assignment(block: str, key: str) -> bool:
    return re.search(rf"^{re.escape(key)}\s*=", block, flags=re.MULTILINE) is not None


def parse_block_float(block: str, key: str) -> float | None:
    m = re.search(rf"^{re.escape(key)}\s*=\s*([^\n]+)$", block, flags=re.MULTILINE)
    if not m:
        return None
    raw = m.group(1).strip()
    try:
        return float(raw)
    except ValueError:
        return None


def parse_block_int(block: str, key: str) -> int | None:
    m = re.search(rf"^{re.escape(key)}\s*=\s*([^\n]+)$", block, flags=re.MULTILINE)
    if not m:
        return None
    raw = m.group(1).strip()
    try:
        return int(float(raw))
    except ValueError:
        return None
