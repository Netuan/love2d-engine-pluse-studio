#!/usr/bin/env python3
"""Cài/cập nhật MCP server pluse-studio vào cấu hình Antigravity.

Mặc định ghi workspace config: <project>/.agents/mcp_config.json
Tuỳ chọn --global: ghi thêm ~/.gemini/config/mcp_config.json (áp dụng mọi project).

Dùng:
  python3 tools/install_mcp.py
  python3 tools/install_mcp.py --global
"""
from __future__ import annotations

import argparse
import json
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SERVER_JS = ROOT / "tools" / "mcp" / "pluse_mcp.mjs"
SERVER_ID = "pluse-studio"


def server_entry() -> dict:
    node = shutil.which("node") or "node"
    return {
        "command": node,
        "args": [str(SERVER_JS)],
        "cwd": str(ROOT),
        "timeoutSeconds": 180,
        "tools": {
            "pluse_status": {"eager": True},
            "pluse_append_evidence": {"eager": True},
            "pluse_tick_plan": {"eager": True},
            "pluse_run_checks": {"eager": True},
            "pluse_get_doc": {"eager": True},
        },
    }


def merge_config(path: Path) -> None:
    data: dict = {}
    if path.exists():
        try:
            data = json.loads(path.read_text(encoding="utf-8"))
        except Exception as exc:  # noqa: BLE001
            print(f"! Không đọc được {path}: {exc} — sẽ ghi đè bằng config mới", file=sys.stderr)
            data = {}
    if not isinstance(data, dict):
        data = {}
    servers = data.get("mcpServers")
    if not isinstance(servers, dict):
        servers = {}
    servers[SERVER_ID] = server_entry()
    data["mcpServers"] = servers
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"✓ Đã cập nhật {path}")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--global", dest="global_cfg", action="store_true", help="ghi thêm ~/.gemini/config/mcp_config.json")
    args = parser.parse_args()

    if not SERVER_JS.exists():
        sys.exit(f"Không tìm thấy {SERVER_JS}")

    workspace_cfg = ROOT / ".agents" / "mcp_config.json"
    merge_config(workspace_cfg)
    if args.global_cfg:
        merge_config(Path.home() / ".gemini" / "config" / "mcp_config.json")

    print(json.dumps(server_entry(), indent=2, ensure_ascii=False))
    print(
        "\nLưu ý: nếu mở dự án trên máy khác (Antigravity chạy ở đó), chạy lại "
        "`python3 tools/install_mcp.py` trên máy đó để đường dẫn tuyệt đối đúng. "
        "Workspace config cần bật Workspace Trust trong Antigravity."
    )


if __name__ == "__main__":
    main()
