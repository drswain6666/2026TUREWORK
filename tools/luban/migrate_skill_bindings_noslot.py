# -*- coding: utf-8 -*-
"""一次性：将 skill_bindings.xlsx 从「槽位+路径」格式迁移为 owner_id+skill_id+成长列。"""
from __future__ import annotations

import json
from pathlib import Path

from openpyxl import Workbook, load_workbook

REPO = Path(__file__).resolve().parents[2]
BIND_PATH = REPO / "tables" / "abilities" / "skill_bindings.xlsx"
BASE_JSON = REPO / "tools" / "luban" / "generated_skill" / "tb_skill_base.json"

ENEMY_OWNERS = frozenset({"bomber", "skeleton", "skeleton_corruption"})

# 场景中有 UniversalStance(19001) / Reload(21120) 但未出现在旧绑定表中的 owner
EXTRA_BY_OWNER: dict[str, list[tuple[str, int]]] = {
    "garen": [("19001", 1), ("21120", 1)],
    "character": [("19001", 1), ("21120", 1)],
    "xiaopao": [("19001", 1), ("21120", 1)],
    "vayne": [("21120", 1)],
}


def _load_skill_meta() -> tuple[dict[str, str], dict[str, str]]:
    data = json.loads(BASE_JSON.read_text(encoding="utf-8"))
    name_by_id: dict[str, str] = {}
    type_by_id: dict[str, str] = {}
    by_skill: dict[str, list] = {}
    for row in data:
        sid = str(row.get("skill_id", "")).strip()
        if not sid:
            continue
        by_skill.setdefault(sid, []).append(row)
    for sid, rows in by_skill.items():
        rows_sorted = sorted(rows, key=lambda x: int(x.get("level", 1)))
        base = rows_sorted[0]
        name_by_id[sid] = str(base.get("skill_name", "")).strip()
        type_by_id[sid] = str(base.get("skill_type", "active_skill")).strip()
    return name_by_id, type_by_id


def _default_granted_for_skill(skill_id: str, skill_type: str) -> int:
    if skill_type in {"basic_attack", "passive_ability", "hero_passive_skill"}:
        return 1
    return 0


def _read_old_rows(ws) -> list[tuple[str, str, int]]:
    headers = {str(ws.cell(1, c).value): c for c in range(2, ws.max_column + 1) if ws.cell(1, c).value}
    if "slot_name" not in headers:
        return []
    c_owner = headers["owner_id"]
    c_skill = headers["skill_id"]
    c_min = headers.get("min_learn_level")
    out: list[tuple[str, str, int]] = []
    for r in range(5, ws.max_row + 1):
        o = ws.cell(r, c_owner).value
        s = ws.cell(r, c_skill).value
        if not o or not s:
            continue
        owner = str(o).strip()
        skill_id = str(s).strip()
        if owner in ENEMY_OWNERS:
            continue
        mln = 0
        if c_min:
            v = ws.cell(r, c_min).value
            try:
                mln = int(float(v)) if v is not None and str(v).strip() != "" else 0
            except (TypeError, ValueError):
                mln = 0
        out.append((owner, skill_id, max(0, mln)))
    return out


def migrate() -> int:
    name_by_id, type_by_id = _load_skill_meta()
    wb_old = load_workbook(BIND_PATH)
    ws_old = wb_old.active
    old_rows = _read_old_rows(ws_old)
    wb_old.close()
    if not old_rows:
        print("[SKIP] skill_bindings.xlsx already new format or empty")
        return 0

    merged: dict[tuple[str, str], int] = {}
    for owner, skill_id, mln in old_rows:
        key = (owner, skill_id)
        merged[key] = max(merged.get(key, 0), mln)

    for owner, extras in EXTRA_BY_OWNER.items():
        for skill_id, _ in extras:
            merged.setdefault((owner, skill_id), 0)

    rows_out: list[tuple[str, str, str, int, int]] = []
    for (owner, skill_id), mln in sorted(merged.items()):
        st = type_by_id.get(skill_id, "active_skill")
        dg = _default_granted_for_skill(skill_id, st)
        if skill_id in {"19001", "21120", "21116"}:
            dg = max(dg, 1)
        nm = name_by_id.get(skill_id, "")
        rows_out.append((owner, skill_id, nm, mln, dg))

    wb = Workbook()
    ws = wb.active
    ws.title = "Sheet1"
    hdr = [
        ("##var", "owner_id", "skill_id", "skill_name", "min_learn_level", "default_granted_level"),
        ("##type", "string", "string", "string", "int", "int"),
        ("##group", None, None, None, None, None),
        (
            "##comment",
            "profession_id（garen/vayne/xiaopao/character）",
            "技能 ID",
            "可读名称（与 skill_base 对齐）",
            "达到该角色等级后才可用技能点升级；0=不限制",
            "满足 min_learn 时自动授予的等级；0=需技能点解锁",
        ),
    ]
    for r, tup in enumerate(hdr, start=1):
        for c, val in enumerate(tup, start=1):
            ws.cell(r, c, val)
    for i, (owner, skill_id, nm, mln, dg) in enumerate(rows_out):
        r = 5 + i
        ws.cell(r, 1, None)
        ws.cell(r, 2, owner)
        ws.cell(r, 3, skill_id)
        ws.cell(r, 4, nm)
        ws.cell(r, 5, mln)
        ws.cell(r, 6, dg)
    wb.save(BIND_PATH)
    print(f"[OK] skill_bindings.xlsx migrated: {len(rows_out)} rows")
    return 0


if __name__ == "__main__":
    raise SystemExit(migrate())
