from __future__ import annotations

from pathlib import Path
from typing import Sequence

from openpyxl import load_workbook


def rewrite_sheet_with_luban_header(file_path: Path, field_types: Sequence[str]) -> None:
    wb = load_workbook(file_path)
    ws = wb.active

    max_col = ws.max_column
    max_row = ws.max_row

    headers = [ws.cell(row=1, column=col).value for col in range(1, max_col + 1)]
    data_rows = [
        [ws.cell(row=row, column=col).value for col in range(1, max_col + 1)]
        for row in range(2, max_row + 1)
    ]

    if len(headers) != len(field_types):
        raise ValueError(
            f"{file_path} 列数不匹配: headers={len(headers)} expected_types={len(field_types)}"
        )

    ws.delete_rows(1, ws.max_row)

    ws.cell(row=1, column=1, value="##var")
    ws.cell(row=2, column=1, value="##type")
    ws.cell(row=3, column=1, value="##group")

    for idx, header in enumerate(headers, start=2):
        ws.cell(row=1, column=idx, value=header)
        ws.cell(row=2, column=idx, value=field_types[idx - 2])

    out_row = 4
    for row_values in data_rows:
        for idx, value in enumerate(row_values, start=2):
            ws.cell(row=out_row, column=idx, value=value)
        out_row += 1

    wb.save(file_path)


def main() -> None:
    repo_root = Path(__file__).resolve().parents[2]
    buffs_dir = repo_root / "config" / "buffs"

    rewrite_sheet_with_luban_header(
        buffs_dir / "buff_base.xlsx",
        [
            "string",
            "string",
            "string",
            "string",
            "BuffType",
            "float",
            "int",
            "StackBehavior",
            "bool",
            "bool",
            "string",
            "string",
            "string",
            "string",
            "float",
            "float",
            "float",
            "float",
            "string",
            "string",
        ],
    )

    rewrite_sheet_with_luban_header(
        buffs_dir / "buff_effects.xlsx",
        ["string", "int", "string", "bool", "string", "string", "string"],
    )

    print("转换完成: Buff 两表已写入 Luban 表头格式")


if __name__ == "__main__":
    main()
