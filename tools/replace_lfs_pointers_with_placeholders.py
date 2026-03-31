#!/usr/bin/env python3
## 将 assets 下 Git LFS 指针文件替换为最小合法占位资源，便于无原始素材时仍能跑工程。
## 用法（在项目根目录）:  python tools/replace_lfs_pointers_with_placeholders.py
## 仅处理扩展名在 ALLOWED 内的文件；非指针文件不修改。

from __future__ import annotations

import base64
import os
import sys
import wave
from pathlib import Path

LFS_PREFIX: bytes = b"version https://git-lfs.github.com/spec/v1"

# 1x1 灰像素 PNG（标准合法文件）
_PNG_B64: str = (
    "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk"
    "+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg=="
)
PLACEHOLDER_PNG: bytes = base64.b64decode(_PNG_B64)


def _is_lfs_pointer(path: Path) -> bool:
    try:
        with path.open("rb") as f:
            head: bytes = f.read(len(LFS_PREFIX) + 8)
        return head.startswith(LFS_PREFIX)
    except OSError:
        return False


def _write_minimal_wav(path: Path) -> None:
    """约 0.05 秒静音 16bit mono 44100Hz。"""
    frames: int = 2205
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(44100)
        w.writeframes(b"\x00\x00" * frames)


def main() -> int:
    root: Path = Path(__file__).resolve().parents[1]
    assets: Path = root / "assets"
    if not assets.is_dir():
        print(f"未找到目录: {assets}", file=sys.stderr)
        return 1

    exts_png: set[str] = {".png", ".webp"}
    exts_wav: set[str] = {".wav"}
    exts_skip_log: list[str] = []

    replaced_png: int = 0
    replaced_wav: int = 0
    skipped_other: int = 0

    for dirpath, _, filenames in os.walk(assets):
        for name in filenames:
            path: Path = Path(dirpath) / name
            suf: str = path.suffix.lower()
            if suf not in exts_png and suf not in exts_wav:
                continue
            if not _is_lfs_pointer(path):
                continue
            if suf in exts_png:
                path.write_bytes(PLACEHOLDER_PNG)
                replaced_png += 1
            elif suf in exts_wav:
                _write_minimal_wav(path)
                replaced_wav += 1
            else:
                skipped_other += 1

    print(
        f"完成：替换 LFS 指针 → 占位 PNG {replaced_png} 个，占位 WAV {replaced_wav} 个。"
    )
    print("说明：画面为小灰块/透明点，音效为短静音；之后请用真实素材覆盖对应路径。")
    print("建议在 Godot 中删除 .godot/imported 并重新打开工程以刷新导入缓存。")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
