"""生成/覆盖 tables/enemies/enemy_skill_priority.xlsx（Luban 表头约定）。"""
from __future__ import annotations

from pathlib import Path

from openpyxl import Workbook


def main() -> int:
    repo = Path(__file__).resolve().parents[2]
    out = repo / "tables" / "enemies" / "enemy_skill_priority.xlsx"
    out.parent.mkdir(parents=True, exist_ok=True)

    wb = Workbook()
    ws = wb.active
    ws.title = "enemy_skill_priority"

    ws.append(["##var", "monster_id", "skill_id", "priority", "enabled"])
    ws.append(["##type", "int", "string", "int", "bool"])
    ws.append(["##group", None, None, None, None])
    ws.append(
        [
            "##comment",
            "怪物ID（与 monster_base 一致）",
            "技能 skill_id（与 Ability.stats.skill_id 一致）",
            "越大越优先尝试",
            "false 时跳过该条",
        ]
    )

    rows: list[tuple[int, str, int, bool]] = [
        (40001, "20002", 100, True),
        (40002, "20001", 100, True),
        (40003, "20002", 100, True),
        (40004, "20001", 100, True),
        (40005, "20002", 100, True),
        (40006, "20990", 100, True),
        (40006, "20001", 80, True),
        (40007, "20991", 100, True),
        (40007, "20002", 80, True),
    ]

    for mid, sid, prio, en in rows:
        ws.append([None, mid, sid, prio, en])

    wb.save(out)
    print(f"[DONE] wrote {out.as_posix()}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
