"""将 skill_bindings 中出现的、skill_base 上仍为 passive_ability 的技能改为 hero_passive_skill。"""
from __future__ import annotations

import sys
from pathlib import Path

from openpyxl import load_workbook

_REPO = Path(__file__).resolve().parents[2]


def _col_map(ws) -> dict[str, int]:
    headers = [ws.cell(row=1, column=c).value for c in range(2, ws.max_column + 1)]
    return {str(n).strip(): i + 2 for i, n in enumerate(headers) if n}


def _passive_skill_ids() -> set[str]:
    p = _REPO / "tables" / "abilities" / "skill_bindings.xlsx"
    wb = load_workbook(p, read_only=True, data_only=True)
    ws = wb.active
    cm = _col_map(ws)
    if "skill_id" not in cm:
        wb.close()
        return set()
    skill_ids: set[str] = set()
    for r in range(5, ws.max_row + 1):
        sid = str(ws.cell(r, cm["skill_id"]).value or "").strip()
        if sid:
            skill_ids.add(sid)
    wb.close()

    base = _REPO / "tables" / "abilities" / "skill_base.xlsx"
    wb2 = load_workbook(base, read_only=True, data_only=True)
    ws2 = wb2.active
    cm2 = _col_map(ws2)
    passive: set[str] = set()
    for r in range(5, ws2.max_row + 1):
        sid = str(ws2.cell(r, cm2["skill_id"]).value or "").strip()
        if sid not in skill_ids:
            continue
        st = str(ws2.cell(r, cm2["skill_type"]).value or "").strip()
        try:
            lv = int(float(ws2.cell(r, cm2["level"]).value or 1))
        except (TypeError, ValueError):
            lv = 1
        if lv != 1:
            continue
        if st == "passive_ability":
            passive.add(sid)
    wb2.close()
    return passive


def main() -> int:
    base = _REPO / "tables" / "abilities" / "skill_base.xlsx"
    wb = load_workbook(base)
    ws = wb.active
    cm = _col_map(ws)
    need = _passive_skill_ids()
    st_c = cm["skill_type"]
    id_c = cm["skill_id"]
    changed = 0
    for r in range(5, ws.max_row + 1):
        sid = str(ws.cell(r, id_c).value or "").strip()
        if sid not in need:
            continue
        cur = str(ws.cell(r, st_c).value or "").strip()
        if cur == "passive_ability":
            ws.cell(r, st_c, "hero_passive_skill")
            changed += 1
    wb.save(base)
    print(f"[DONE] hero_passive_skill rows updated: {changed} (passive ids in bindings: {sorted(need)})")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
