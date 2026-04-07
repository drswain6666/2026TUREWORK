"""技能表 parameters_json 与持续技专用键的共用解析（避免在 Excel 为全表增加 sustained_* 列）。"""
from __future__ import annotations

import json
from typing import Any

SUSTAINED_PARAM_KEYS: tuple[str, ...] = (
    "sustained_energy_drain_per_second",
    "sustained_energy_drain_per_basic_attack",
    "sustained_stamina_drain_per_second",
)

# 旧版 parameters_json 可能含此键；读取时剔除，不再写回。
_LEGACY_SUSTAINED_KEYS: tuple[str, ...] = ("sustained_open_min_energy",)


def parse_parameters_dict(raw: Any) -> dict:
    text = str(raw or "").strip()
    if not text or text == "{}":
        return {}
    try:
        obj = json.loads(text)
    except json.JSONDecodeError:
        return {}
    return dict(obj) if isinstance(obj, dict) else {}


def pop_sustained_from_params(pj: dict) -> tuple[float, float, float]:
    for k in _LEGACY_SUSTAINED_KEYS:
        pj.pop(k, None)
    out: list[float] = []
    for k in SUSTAINED_PARAM_KEYS:
        if k not in pj:
            out.append(0.0)
            continue
        try:
            out.append(float(pj.pop(k)))
        except (TypeError, ValueError):
            out.append(0.0)
    return (out[0], out[1], out[2])


def merge_sustained_into_params(pj: dict, s1: float, s2: float, s3: float = 0.0) -> None:
    pj["sustained_energy_drain_per_second"] = float(s1)
    pj["sustained_energy_drain_per_basic_attack"] = float(s2)
    pj["sustained_stamina_drain_per_second"] = float(s3)


def sustained_from_flat_row(row: dict) -> tuple[float, float, float]:
    """兼容旧 Luban 行内仍带 sustained_* 顶栏字段的导出。"""
    def f(key: str) -> float:
        try:
            return float(row.get(key, 0.0) or 0.0)
        except (TypeError, ValueError):
            return 0.0

    return (
        f("sustained_energy_drain_per_second"),
        f("sustained_energy_drain_per_basic_attack"),
        f("sustained_stamina_drain_per_second"),
    )


def dump_parameters_json(pj: dict) -> str:
    if not pj:
        return "{}"
    return json.dumps(pj, ensure_ascii=False, separators=(",", ":"))


def passive_skill_type_set() -> frozenset[str]:
    return frozenset({"passive_ability", "passive_skill", "hero_passive_skill"})


def is_passive_skill_type(skill_type: str) -> bool:
    return str(skill_type or "").strip() in passive_skill_type_set()


def innate_hero_passive_set() -> frozenset[str]:
    """与 AbilityController 中「开局满级、不参与加点」的被动一致。"""
    return frozenset({"passive_ability", "hero_passive_skill"})
