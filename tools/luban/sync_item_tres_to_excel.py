## 占位：物品 .tres → Excel 回写（与 buff/skill 同步脚本对齐后再实现）。
from __future__ import annotations


def main() -> int:
    ## 仅用 ASCII，避免经 Godot/GBK 管道打印子进程输出时乱码。
    print("[INFO] sync_item_tres_to_excel: stub; items under resources/stats/items/ are runtime source (no Excel writeback).")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
