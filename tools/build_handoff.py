#!/usr/bin/env python3
"""Đóng gói AGENTS.md + PLAN.md + NEXT_FOR_HELIUM.md thành 1 file HTML tự chứa.

Dùng: python3 tools/build_handoff.py
Xuất: handoff.html (cùng thư mục gốc dự án)
"""
from __future__ import annotations

import html
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FILES = [
    ("next", "NEXT_FOR_HELIUM.md", "Kế hoạch Phase 0 cho Helium"),
    ("plan", "PLAN.md", "Kế hoạch đầy đủ"),
    ("agents", "AGENTS.md", "AGENTS.md (luật làm việc)"),
]

_task_counter = 0


def strip_frontmatter(text: str) -> str:
    if text.startswith("---"):
        parts = text.split("---", 2)
        if len(parts) == 3 and parts[0].strip() == "":
            return parts[2].lstrip("\n")
    return text


def inline(text: str) -> str:
    s = html.escape(text, quote=False)
    codes: list[str] = []

    def stash(m: re.Match) -> str:
        codes.append(m.group(1))
        return f"\x00{len(codes) - 1}\x00"

    s = re.sub(r"`([^`]+)`", stash, s)
    s = re.sub(
        r"@\[([^\]]+)\]\(([^)]+)\)",
        lambda m: f'<span class="ref">{m.group(1)} → {m.group(2)}</span>',
        s,
    )
    s = re.sub(
        r"@([\w./-]+\.md)",
        lambda m: f'<span class="ref">{m.group(1)}</span>',
        s,
    )
    s = re.sub(
        r"\[([^\]]+)\]\(([^)]+)\)",
        r'<a href="\2" target="_blank" rel="noopener">\1</a>',
        s,
    )
    s = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", s)
    s = re.sub(
        r"\x00(\d+)\x00",
        lambda m: f"<code>{codes[int(m.group(1))]}</code>",
        s,
    )
    return s


def task_html(content: str) -> str:
    global _task_counter
    checked = False
    m = re.match(r"^\[([ xX])\]\s+(.*)$", content)
    if m:
        checked = m.group(1).lower() == "x"
        content = m.group(2)
    _task_counter += 1
    tid = f"t{_task_counter}"
    chk = " checked" if checked else ""
    return (
        f'<li class="task"><label>'
        f'<input type="checkbox" data-task="{tid}"{chk}>'
        f"<span>{inline(content)}</span></label></li>"
    )


def is_table_sep(line: str) -> bool:
    stripped = line.strip()
    if "|" not in stripped:
        return False
    return set(stripped.replace(" ", "")) <= set("|-:") and "---" in stripped.replace(" ", "")


def render_table(lines: list[str]) -> str:
    rows = []
    for line in lines:
        line = line.strip().strip("|")
        cells = [c.strip() for c in line.split("|")]
        rows.append(cells)
    header = rows[0]
    body = rows[2:]
    out = ['<div class="table-wrap"><table><thead><tr>']
    out += [f"<th>{inline(c)}</th>" for c in header]
    out.append("</tr></thead><tbody>")
    for row in body:
        out.append("<tr>" + "".join(f"<td>{inline(c)}</td>" for c in row) + "</tr>")
    out.append("</tbody></table></div>")
    return "".join(out)


def render_list(lines: list[str]) -> str:
    # (indent, tag) stack
    out: list[str] = []
    stack: list[tuple[int, str]] = []
    item_re = re.compile(r"^(\s*)([-*]|\d+\.)\s+(.*)$")

    def close_to(indent: int) -> None:
        while stack and stack[-1][0] > indent:
            _, tag = stack.pop()
            out.append(f"</{tag}>")

    for line in lines:
        m = item_re.match(line)
        if not m:
            continue
        indent = len(m.group(1).replace("\t", "  "))
        marker = m.group(2)
        content = m.group(3).strip()
        tag = "ol" if marker[0].isdigit() else "ul"
        close_to(indent)
        if not stack or stack[-1][0] < indent:
            stack.append((indent, tag))
            out.append(f'<{tag} class="md-list">')
        elif stack[-1][1] != tag:
            _, old_tag = stack.pop()
            out.append(f"</{old_tag}>")
            stack.append((indent, tag))
            out.append(f'<{tag} class="md-list">')
        if tag == "ul" and content.startswith("["):
            out.append(task_html(content))
        else:
            out.append(f"<li>{inline(content)}</li>")
    while stack:
        _, tag = stack.pop()
        out.append(f"</{tag}>")
    return "".join(out)


def md_to_html(md: str) -> str:
    lines = strip_frontmatter(md).splitlines()
    out: list[str] = []
    i = 0
    n = len(lines)
    special = re.compile(r"^(#{1,6})\s|^```|^>\s?|^\s*([-*]|\d+\.)\s+")
    while i < n:
        line = lines[i]
        stripped = line.strip()
        if not stripped:
            i += 1
            continue
        # code fence
        if stripped.startswith("```"):
            lang = stripped[3:].strip()
            j = i + 1
            buf: list[str] = []
            while j < n and not lines[j].strip().startswith("```"):
                buf.append(lines[j])
                j += 1
            cls = f' class="lang-{html.escape(lang)}"' if lang else ""
            out.append(
                f'<pre><code{cls}>{html.escape(chr(10).join(buf))}</code></pre>'
            )
            i = j + 1
            continue
        # table
        if stripped.startswith("|") and i + 1 < n and is_table_sep(lines[i + 1]):
            j = i + 1
            tbl: list[str] = []
            while j < n and lines[j].strip().startswith("|"):
                tbl.append(lines[j])
                j += 1
            out.append(render_table(tbl))
            i = j
            continue
        # heading
        m = re.match(r"^(#{1,6})\s+(.*)$", stripped)
        if m:
            level = min(len(m.group(1)) + 1, 6)
            out.append(f"<h{level}>{inline(m.group(2))}</h{level}>")
            i += 1
            continue
        # hr
        if re.match(r"^-{3,}\s*$", stripped):
            out.append("<hr>")
            i += 1
            continue
        # blockquote
        if stripped.startswith(">"):
            buf = []
            while i < n and lines[i].strip().startswith(">"):
                buf.append(re.sub(r"^\s*>\s?", "", lines[i]))
                i += 1
            out.append(f"<blockquote>{inline(' '.join(buf))}</blockquote>")
            continue
        # list
        if special.match(line):
            j = i
            block: list[str] = []
            while j < n:
                cur = lines[j]
                if not cur.strip():
                    # blank line inside list: look ahead
                    if j + 1 < n and re.match(r"^\s+([-*]|\d+\.)\s+", lines[j + 1]):
                        block.append(cur)
                        j += 1
                        continue
                    break
                if re.match(r"^\s*([-*]|\d+\.)\s+", cur):
                    block.append(cur)
                    j += 1
                    continue
                if block and (lines[j].startswith("  ") or lines[j].startswith("\t")):
                    block.append(cur)
                    j += 1
                    continue
                break
            out.append(render_list(block))
            i = j
            continue
        # paragraph
        buf = []
        while i < n:
            cur = lines[i]
            if not cur.strip():
                break
            if buf and (
                re.match(r"^#{1,6}\s", cur.strip())
                or cur.strip().startswith("```")
                or cur.strip().startswith("|")
                or cur.strip().startswith(">")
                or re.match(r"^\s*([-*]|\d+\.)\s+", cur)
            ):
                break
            buf.append(cur.strip())
            i += 1
        out.append(f"<p>{inline(' '.join(buf))}</p>")
    return "\n".join(out)


PROMPT = """Đọc AGENTS.md, PLAN.md và NEXT_FOR_HELIUM.md trong workspace.
Bạn dùng Gemini Helium để xây nền. Bắt đầu từ P0.0 → P0.1 → P0.2,
sau đó khởi động sớm P0.7 (Flutter + LÖVE native Android) song song với P0.3–P0.6.
Mỗi bước phải có bằng chứng thật ghi vào docs/phase0-results.md; tick PLAN.md khi xong.
Chưa được triển khai multi-agent (Phase 4)."""


def build() -> Path:
    docs_html = ""
    for key, filename, title in FILES:
        md = (ROOT / filename).read_text(encoding="utf-8")
        body = md_to_html(md)
        docs_html += (
            f'<section class="tab-panel" id="panel-{key}" data-title="{html.escape(title)}">'
            f'{body}</section>\n'
        )

    template = TEMPLATE.replace("@@DOCS@@", docs_html)
    template = template.replace("@@PROMPT@@", html.escape(PROMPT))
    out = ROOT / "handoff.html"
    out.write_text(template, encoding="utf-8")
    return out


TEMPLATE = r"""<!DOCTYPE html>
<html lang="vi">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Love2D Engine · Pluse Studio — Handoff cho Helium</title>
<style>
  :root{
    --bg:#0b1020; --bg2:#121a33; --card:#161f3d; --line:#2a3760;
    --txt:#e8edff; --muted:#9aa8d0; --acc:#6ea8ff; --acc2:#9b7bff;
    --ok:#4fd1a1; --warn:#ffc857; --code:#0a0f20;
  }
  *{box-sizing:border-box}
  html,body{margin:0;padding:0;background:var(--bg);color:var(--txt);
    font-family:-apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,Noto Sans,Arial,sans-serif;
    line-height:1.6;font-size:15px}
  a{color:var(--acc)}
  .wrap{max-width:980px;margin:0 auto;padding:18px 14px 60px}
  header.hero{
    background:radial-gradient(1200px 400px at 10% -20%,rgba(110,168,255,.28),transparent),
               radial-gradient(900px 380px at 95% 0%,rgba(155,123,255,.25),transparent),
               var(--bg2);
    border:1px solid var(--line);border-radius:18px;padding:20px 18px;margin-bottom:14px}
  .brand{display:flex;align-items:center;gap:10px;font-size:12px;letter-spacing:.14em;
    text-transform:uppercase;color:var(--acc);font-weight:700}
  .dot{width:9px;height:9px;border-radius:50%;background:linear-gradient(135deg,var(--acc),var(--acc2));
    box-shadow:0 0 12px var(--acc)}
  h1{font-size:24px;line-height:1.25;margin:10px 0 6px}
  .sub{color:var(--muted);margin:0 0 12px}
  .chips{display:flex;flex-wrap:wrap;gap:6px}
  .chip{font-size:12px;padding:4px 9px;border-radius:999px;background:rgba(110,168,255,.12);
    border:1px solid rgba(110,168,255,.35);color:#cfe0ff;white-space:nowrap}
  .toolbar{display:flex;flex-wrap:wrap;gap:8px;margin-top:14px}
  button.btn{cursor:pointer;border:1px solid var(--line);background:var(--card);color:var(--txt);
    padding:8px 12px;border-radius:10px;font-size:13px;font-weight:600}
  button.btn.primary{border-color:transparent;background:linear-gradient(135deg,#4d8cff,#8b6bff);color:#fff}
  button.btn:active{transform:translateY(1px)}
  .tabs{display:flex;gap:6px;overflow-x:auto;padding:4px;margin:14px 0;
    background:var(--bg2);border:1px solid var(--line);border-radius:12px}
  .tabs button{flex:1 0 auto;white-space:nowrap;cursor:pointer;border:0;background:transparent;
    color:var(--muted);padding:9px 12px;border-radius:9px;font-size:13px;font-weight:600}
  .tabs button.active{background:var(--card);color:var(--txt);box-shadow:0 1px 0 rgba(255,255,255,.05)}
  .tab-panel{display:none}
  .tab-panel.active{display:block}
  .panel-box{background:var(--card);border:1px solid var(--line);border-radius:16px;padding:18px 16px}
  .cards{display:grid;grid-template-columns:repeat(auto-fit,minmax(210px,1fr));gap:10px;margin:12px 0}
  .card{background:var(--card);border:1px solid var(--line);border-radius:14px;padding:12px 13px}
  .card h3{margin:0 0 6px;font-size:13px;color:var(--acc);text-transform:uppercase;letter-spacing:.06em}
  .card p{margin:0;font-size:13px;color:var(--txt)}
  .card small{color:var(--muted)}
  .progress{background:var(--card);border:1px solid var(--line);border-radius:14px;padding:12px 14px;margin:12px 0}
  .bar{height:9px;background:#0c1330;border-radius:999px;overflow:hidden;margin-top:8px}
  .bar>span{display:block;height:100%;width:0;background:linear-gradient(90deg,var(--acc),var(--acc2));transition:width .2s}
  .promptbox{position:relative;background:#0a0f20;border:1px dashed #3d4f85;border-radius:14px;padding:14px 14px 12px;margin:12px 0}
  .promptbox pre{margin:0;white-space:pre-wrap;font-family:ui-monospace,SFMono-Regular,Menlo,Consolas,monospace;font-size:12px;color:#dbe6ff}
  .hint{font-size:12px;color:var(--muted)}
  .toast{font-size:12px;color:var(--ok);margin-left:6px}
  .doc h1{font-size:22px}
  .doc h2{font-size:19px;margin:22px 0 8px;color:#dce7ff;scroll-margin-top:10px}
  .doc h3{font-size:16px;margin:18px 0 6px;color:#cfe0ff}
  .doc h4,.doc h5{font-size:14px;margin:14px 0 4px;color:#b9c9f2}
  .doc h2,.doc h3{border-bottom:1px solid rgba(110,168,255,.14);padding-bottom:5px}
  .doc p{margin:8px 0}
  .doc ul.md-list,.doc ol.md-list{margin:8px 0;padding-left:22px}
  .doc li{margin:4px 0}
  .doc li.task{list-style:none;margin-left:-20px}
  .doc li.task label{display:flex;gap:9px;align-items:flex-start;cursor:pointer}
  .doc li.task input{margin-top:4px;width:16px;height:16px;accent-color:#6ea8ff;flex:0 0 auto}
  .doc li.task input:checked + span{color:var(--muted);text-decoration:line-through}
  .doc code{background:var(--code);border:1px solid #223059;padding:1px 5px;border-radius:5px;
    font-family:ui-monospace,SFMono-Regular,Menlo,Consolas,monospace;font-size:12px;color:#bfe0ff}
  .doc pre{background:var(--code);border:1px solid #223059;border-radius:12px;padding:12px;overflow-x:auto}
  .doc pre code{background:transparent;border:0;padding:0;color:#cfe3ff;font-size:12px;line-height:1.55}
  .doc blockquote{margin:10px 0;padding:8px 12px;border-left:3px solid var(--acc);background:rgba(110,168,255,.08);border-radius:0 10px 10px 0;color:#cfe0ff}
  .doc hr{border:0;border-top:1px solid var(--line);margin:18px 0}
  .doc .ref{background:rgba(155,123,255,.14);border:1px solid rgba(155,123,255,.4);
    border-radius:6px;padding:0 5px;font-family:ui-monospace,Menlo,Consolas,monospace;font-size:.88em;color:#d9ccff}
  .table-wrap{overflow-x:auto;margin:10px 0}
  table{border-collapse:collapse;width:100%;font-size:13px;min-width:420px}
  th,td{border:1px solid var(--line);padding:7px 9px;text-align:left;vertical-align:top}
  th{background:rgba(110,168,255,.1);color:#dce7ff}
  tr:nth-child(even) td{background:rgba(255,255,255,.015)}
  .filelist{display:flex;flex-wrap:wrap;gap:8px;margin:10px 0}
  .filelist span{background:#0d1430;border:1px solid var(--line);border-radius:9px;padding:5px 9px;
    font-family:ui-monospace,Menlo,Consolas,monospace;font-size:12px;color:#cfe0ff}
  footer{margin-top:22px;color:var(--muted);font-size:12px;text-align:center}
  @media print{
    body{background:#fff;color:#111}
    .toolbar,.tabs,.toast,footer{display:none!important}
    .tab-panel{display:block!important}
    .panel-box,.card,.progress{background:#fff;border-color:#bbb}
    .promptbox{background:#f5f5f5}
  }
</style>
</head>
<body>
<div class="wrap">
  <header class="hero">
    <div class="brand"><span class="dot"></span> Pluse Studio · Handoff package</div>
    <h1>Love2D Engine · Pluse Studio</h1>
    <p class="sub">Gói bàn giao context từ AntiGem → <strong>Google Antigravity</strong> · dùng <strong>Gemini Helium</strong> xây nền (Phase 0)</p>
    <div class="chips">
      <span class="chip">Native Android + iOS</span>
      <span class="chip">Flutter + LÖVE native</span>
      <span class="chip">GitHub-only backend</span>
      <span class="chip">AI provider + quota/ngày</span>
      <span class="chip">Teamwork: presence + soft lock</span>
      <span class="chip">APK / IPA eSign</span>
    </div>
    <div class="toolbar">
      <button class="btn primary" id="btn-copy">📋 Copy prompt cho Helium</button>
      <button class="btn" id="btn-print">🖨 In / lưu PDF</button>
      <button class="btn" id="btn-reset">↺ Reset checkbox</button>
      <span class="toast" id="toast"></span>
    </div>
  </header>

  <nav class="tabs" id="tabs">
    <button data-tab="overview" class="active">Bắt đầu nhanh</button>
    <button data-tab="next">Cho Helium (Phase 0)</button>
    <button data-tab="plan">Kế hoạch đầy đủ</button>
    <button data-tab="agents">AGENTS.md</button>
  </nav>

  <section class="tab-panel active" id="panel-overview">
    <div class="panel-box">
      <h2 style="margin-top:0">Trạng thái & quyết định</h2>
      <div class="cards">
        <div class="card"><h3>Hiện tại</h3><p>Chưa có code app. Đã có tài liệu bàn giao: <code>AGENTS.md</code>, <code>PLAN.md</code>, <code>NEXT_FOR_HELIUM.md</code>.</p></div>
        <div class="card"><h3>Thứ tự</h3><p>Phase 0 (spike) → Phase 1 lõi editor + LÖVE → Phase 2 1 trợ lý AI → Phase 3 teamwork → Phase 4 multi-agent.</p></div>
        <div class="card"><h3>Giới hạn MVP</h3><p>Không chat chữ, không co-edit realtime/CRDT, không App Store. Chỉ presence file-level + soft lock.</p></div>
        <div class="card"><h3>Chống làm qua loa</h3><p>"Done" do hệ thống verify bằng bằng chứng thật (log/test/exit code); reviewer độc lập; worker không sửa test.</p></div>
        <div class="card"><h3>Kết nối MCP</h3><p>Server <code>pluse-studio</code> (stdio, Node thuần) ở <code>tools/mcp/pluse_mcp.mjs</code>; config <code>.agents/mcp_config.json</code> (tạo lại bằng <code>python3 tools/install_mcp.py</code>). Tools: <code>pluse_status</code>, <code>pluse_append_evidence</code>, <code>pluse_tick_plan</code>, <code>pluse_run_checks</code>, <code>pluse_get_doc</code>, <code>pluse_rebuild_handoff</code>.</p></div>
      </div>

      <h2>Prompt dán vào Antigravity (Gemini Helium)</h2>
      <div class="promptbox"><pre id="prompt-text">@@PROMPT@@</pre></div>
      <p class="hint">Cách dùng: mở thư mục dự án (hoặc repo GitHub chứa nó) trong Antigravity → chọn model <strong>Gemini Helium</strong> → dán prompt. Antigravity sẽ tự nạp <code>AGENTS.md</code> (always_on), trong đó inline <code>PLAN.md</code> và trỏ tới <code>NEXT_FOR_HELIUM.md</code>.</p>

      <h2>Tiến độ checkbox</h2>
      <div class="progress">
        <div id="progress-label">0 / 0 mục đã tick</div>
        <div class="bar"><span id="progress-bar"></span></div>
        <p class="hint" style="margin:6px 0 0">Tick trực tiếp trong tab <em>Cho Helium (Phase 0)</em> hoặc <em>Kế hoạch đầy đủ</em>; trạng thái lưu trong trình duyệt (localStorage).</p>
      </div>

      <h2>File trong gói</h2>
      <div class="filelist">
        <span>AGENTS.md</span><span>PLAN.md</span><span>NEXT_FOR_HELIUM.md</span><span>handoff.html</span><span>tools/build_handoff.py</span><span>.agents/mcp_config.json</span><span>tools/mcp/pluse_mcp.mjs</span><span>tools/install_mcp.py</span>
      </div>
      <p class="hint">File <code>handoff.html</code> được tạo tự động từ 3 file markdown bằng <code>python3 tools/build_handoff.py</code> — sửa markdown rồi chạy lại để cập nhật.</p>
    </div>
  </section>

  <div class="doc">
@@DOCS@@
  </div>

  <footer>Love2D Engine · Pluse Studio — gói bàn giao Phase 0 · 27/12/2026 · HTML tự chứa, không cần internet.</footer>
</div>

<script>
(function(){
  var KEY = "pluse_handoff_checks_v1";
  var store = {};
  try { store = JSON.parse(localStorage.getItem(KEY) || "{}") || {}; } catch(e) { store = {}; }

  // Tabs
  var tabs = document.getElementById("tabs");
  var buttons = tabs.querySelectorAll("button[data-tab]");
  function showTab(name){
    buttons.forEach(function(b){ b.classList.toggle("active", b.dataset.tab === name); });
    var panels = ["overview","next","plan","agents"];
    panels.forEach(function(id){
      var el = document.getElementById(id === "overview" ? "panel-overview" : "panel-" + id);
      if (el) el.classList.toggle("active", id === name);
    });
    try { history.replaceState(null, "", "#" + name); } catch(e) {}
  }
  buttons.forEach(function(b){ b.addEventListener("click", function(){ showTab(b.dataset.tab); }); });
  var initial = (location.hash || "#overview").slice(1);
  if (["overview","next","plan","agents"].indexOf(initial) >= 0) showTab(initial);

  // Checkboxes
  var boxes = Array.prototype.slice.call(document.querySelectorAll('input[type="checkbox"][data-task]'));
  boxes.forEach(function(box){
    if (store[box.dataset.task]) box.checked = true;
    box.addEventListener("change", function(){
      if (box.checked) store[box.dataset.task] = 1; else delete store[box.dataset.task];
      try { localStorage.setItem(KEY, JSON.stringify(store)); } catch(e) {}
      updateProgress();
    });
  });
  function updateProgress(){
    var total = boxes.length;
    var done = boxes.filter(function(b){ return b.checked; }).length;
    document.getElementById("progress-label").textContent = done + " / " + total + " mục đã tick";
    document.getElementById("progress-bar").style.width = (total ? (done / total * 100) : 0) + "%";
  }
  updateProgress();

  // Reset
  document.getElementById("btn-reset").addEventListener("click", function(){
    boxes.forEach(function(b){ b.checked = false; });
    store = {};
    try { localStorage.setItem(KEY, "{}"); } catch(e) {}
    updateProgress();
    flash("Đã reset checkbox");
  });

  // Copy prompt
  function flash(msg){
    var t = document.getElementById("toast");
    t.textContent = msg;
    clearTimeout(flash._tm);
    flash._tm = setTimeout(function(){ t.textContent = ""; }, 1800);
  }
  function copyPrompt(){
    var text = document.getElementById("prompt-text").textContent;
    if (navigator.clipboard && navigator.clipboard.writeText) {
      navigator.clipboard.writeText(text).then(function(){ flash("Đã copy prompt"); },
        function(){ fallbackCopy(text); });
    } else { fallbackCopy(text); }
  }
  function fallbackCopy(text){
    try {
      var ta = document.createElement("textarea");
      ta.value = text; ta.style.position = "fixed"; ta.style.opacity = "0";
      document.body.appendChild(ta); ta.select();
      var ok = document.execCommand("copy");
      document.body.removeChild(ta);
      flash(ok ? "Đã copy prompt" : "Không copy được — hãy bôi đen và copy tay");
    } catch(e) { flash("Không copy được — hãy bôi đen và copy tay"); }
  }
  document.getElementById("btn-copy").addEventListener("click", copyPrompt);
  document.getElementById("btn-print").addEventListener("click", function(){ window.print(); });
})();
</script>
</body>
</html>
"""


if __name__ == "__main__":
    path = build()
    size = path.stat().st_size
    text = path.read_text(encoding="utf-8")
    ok = text.count('class="tab-panel"') == len(FILES)
    print(json.dumps({"output": str(path), "bytes": size, "panels": ok}, ensure_ascii=False))
