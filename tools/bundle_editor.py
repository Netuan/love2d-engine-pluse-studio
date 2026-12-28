#!/usr/bin/env python3
"""Đóng gói editor/index.html + src/editor-bridge.js thành 1 file HTML tự chứa.

Dùng: python3 tools/bundle_editor.py
Xuất: editor/pluse-studio-preview.html
"""
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
EDITOR = ROOT / "editor"


def main() -> None:
    html = (EDITOR / "index.html").read_text(encoding="utf-8")
    bridge = (EDITOR / "src" / "editor-bridge.js").read_text(encoding="utf-8")
    cm6 = (EDITOR / "vendor" / "pluse-codemirror.js").read_text(encoding="utf-8")

    cm_marker = '<script src="vendor/pluse-codemirror.js"></script>'
    if cm_marker not in html:
        raise SystemExit(f"Không tìm thấy {cm_marker} trong editor/index.html")
    html = html.replace(cm_marker, f"<script>\n{cm6}\n  </script>")

    marker = '<script src="src/editor-bridge.js"></script>'
    if marker not in html:
        raise SystemExit(f"Không tìm thấy {marker} trong editor/index.html")
    inlined = f"<script>\n{bridge}\n  </script>"
    out_html = html.replace(marker, inlined)
    out = EDITOR / "pluse-studio-preview.html"
    out.write_text(out_html, encoding="utf-8")

    # Đồng bộ bản tự chứa vào Flutter assets để WebView nạp được từ APK.
    # Bản asset bật cờ __PLUSE_EMBED__ để HTML ẩn chrome trùng với Flutter shell.
    embed_flag = "<script>window.__PLUSE_EMBED__ = true;</script>\n  "
    if "<body>" not in out_html:
        raise SystemExit("Không tìm thấy <body> trong editor/index.html")
    asset_html = out_html.replace("<body>", "<body>\n  " + embed_flag, 1)
    asset_out = ROOT / "app" / "assets" / "editor" / "index.html"
    asset_out.parent.mkdir(parents=True, exist_ok=True)
    asset_out.write_text(asset_html, encoding="utf-8")

    # Kiểm tra nhanh: không còn tham chiếu file ngoài
    leftovers = [
        line.strip()
        for line in out_html.splitlines()
        if ('src="' in line or "href=\"" in line)
        and "<script" in line or ('src="' in line and '.js' in line)
    ]
    print(
        f"OK -> {out} ({out.stat().st_size} bytes); "
        f"external script còn lại: {len(leftovers)}"
    )


if __name__ == "__main__":
    main()
