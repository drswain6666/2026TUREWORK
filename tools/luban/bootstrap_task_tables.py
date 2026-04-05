## 生成任务系统 Excel 表头（Luban 规范：第 1-4 行；数据从第 5 行起）。
## 使用：
##   tools/python/py312/python.exe tools/luban/bootstrap_task_tables.py
from __future__ import annotations

from pathlib import Path

from openpyxl import Workbook


def _write_header(
    ws,
    headers: list[str],
    types: list[str],
    comments: list[str],
    groups: list[str] | None = None,
) -> None:
    ws.cell(row=1, column=1, value="##var")
    ws.cell(row=2, column=1, value="##type")
    ws.cell(row=3, column=1, value="##group")
    ws.cell(row=4, column=1, value="##comment")
    if groups is None:
        groups = ["base"] * len(headers)
    for i, field_name in enumerate(headers, start=2):
        ws.cell(row=1, column=i, value=field_name)
        ws.cell(row=2, column=i, value=types[i - 2])
        ws.cell(row=3, column=i, value=groups[i - 2])
        ws.cell(row=4, column=i, value=comments[i - 2])


def _write_task_base(path: Path) -> None:
    wb = Workbook()
    ws = wb.active
    ws.title = "task_base"
    _write_header(
        ws,
        headers=[
            "task_id",
            "task_type",
            "task_desc",
            "reward_grant_mode",
            "reward_type",
            "reward_value_1",
            "reward_value_2",
            "complete_param_1",
            "complete_param_2",
            "is_enabled",
        ],
        types=[
            "int",
            "int",
            "string",
            "int",
            "string",
            "string",
            "int",
            "string",
            "string",
            "bool",
        ],
        comments=[
            "任务ID（唯一）",
            "任务类型：1=击杀配置怪物，2=到达配置地点",
            "任务描述（战斗界面提示文案）",
            "奖励发放类型：1=每个小点发一次，2=任务全部完成发一次",
            "奖励类型（英文）：EXP / ITEM / PROGRESS / NONE",
            "奖励参数1（示例：ITEM时填物品ID）",
            "奖励参数2（示例：EXP时填经验值，ITEM时填数量）",
            "完成参数1（冗余扩展字段，按任务类型自定义）",
            "完成参数2（冗余扩展字段，按任务类型自定义）",
            "是否启用（true/false）",
        ],
    )
    path.parent.mkdir(parents=True, exist_ok=True)
    wb.save(path)


def _write_task_objective(path: Path) -> None:
    wb = Workbook()
    ws = wb.active
    ws.title = "task_objective"
    _write_header(
        ws,
        headers=[
            "task_id",
            "objective_id",
            "objective_order",
            "param_1_x",
            "param_1_y",
            "param_2_monster_id",
            "param_2_monster_level",
        ],
        types=["int", "int", "int", "float", "float", "int", "int"],
        comments=[
            "所属任务ID",
            "任务小点ID（同任务内唯一）",
            "任务小点顺序（用于排序展示）",
            "参数1坐标X（击杀/到达都可用）",
            "参数1坐标Y（击杀/到达都可用）",
            "参数2怪物ID（仅击杀任务必填）",
            "参数2怪物等级（仅击杀任务可填，默认1）",
        ],
    )
    path.parent.mkdir(parents=True, exist_ok=True)
    wb.save(path)


def _write_level_task_chain(path: Path) -> None:
    wb = Workbook()
    ws = wb.active
    ws.title = "level_task_chain"
    _write_header(
        ws,
        headers=[
            "level_id",
            "chain_id",
            "task_order",
            "task_id",
            "time_limit_seconds",
            "progress_on_start",
            "progress_on_success",
            "progress_on_fail",
        ],
        types=["int", "int", "int", "int", "float", "float", "float", "float"],
        comments=[
            "关卡ID（关联 level_base）",
            "任务链ID（同关卡可多链）",
            "任务顺序（从小到大依次执行）",
            "任务ID（关联 task_base）",
            "任务时限（<=0 表示无限时）",
            "任务开始时推进值（可为0）",
            "任务成功时推进值（可为0）",
            "任务失败时推进值（可为0）",
        ],
    )
    path.parent.mkdir(parents=True, exist_ok=True)
    wb.save(path)


def main() -> int:
    repo = Path(__file__).resolve().parents[2]
    tasks_dir = repo / "tables" / "tasks"
    _write_task_base(tasks_dir / "task_base.xlsx")
    _write_task_objective(tasks_dir / "task_objective.xlsx")
    _write_level_task_chain(tasks_dir / "level_task_chain.xlsx")
    print("[DONE] bootstrap task tables")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
