#!/usr/bin/env node
/**
 * Pluse Studio MCP server (stdio, zero dependency).
 *
 * Cung cấp cho Antigravity / Gemini Helium (và client MCP khác):
 *  - Resources: trạng thái dự án, PLAN.md, NEXT_FOR_HELIUM.md, AGENTS.md, evidence.
 *  - Tools: đọc tài liệu, ghi bằng chứng Phase 0, tick checkbox PLAN.md,
 *           chạy kiểm tra local, rebuild handoff/editor preview.
 *  - Prompt: pluse_start để bắt đầu phiên Phase 0.
 *
 * Chỉ ghi log ra stderr; stdout chỉ chứa JSON-RPC.
 */
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { spawnSync } from "node:child_process";
import readline from "node:readline";

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..", "..");
const SERVER_INFO = { name: "pluse-studio", version: "0.1.0" };
const SUPPORTED_PROTOCOL = "2024-11-05";

const INSTRUCTIONS = [
  "Pluse Studio MCP server cho dự án Love2D Engine - Pluse Studio.",
  "Trước khi làm việc, gọi tool pluse_status để nắm trạng thái mới nhất.",
  "Đọc AGENTS.md, PLAN.md, NEXT_FOR_HELIUM.md (resources pluse://agents, pluse://plan, pluse://next).",
  "Mỗi bước xong phải ghi bằng chứng thật vào docs/phase0-results.md bằng tool pluse_append_evidence.",
  "Chỉ tick PLAN.md bằng pluse_tick_plan khi đã có bằng chứng; match phải duy nhất.",
  "Dùng pluse_run_checks để chạy lint/test/probe dry-run local.",
  "Không triển khai multi-agent (Phase 4) khi người dùng chưa duyệt; không hardcode token.",
].join(" ");

/* ----------------------------- helpers ----------------------------- */

function readText(relPath, fallback = "") {
  try {
    return fs.readFileSync(path.join(ROOT, relPath), "utf8");
  } catch {
    return fallback;
  }
}

function exists(relPath) {
  return fs.existsSync(path.join(ROOT, relPath));
}

function cmdExists(cmd) {
  const dirs = (process.env.PATH || "").split(path.delimiter).filter(Boolean);
  const exts = process.platform === "win32" ? [".exe", ".cmd", ".bat", ""] : [""];
  for (const dir of dirs) {
    for (const ext of exts) {
      try {
        const full = path.join(dir, cmd + ext);
        if (fs.existsSync(full)) {
          const st = fs.statSync(full);
          if (st.isFile()) return true;
        }
      } catch {
        /* ignore */
      }
    }
  }
  return false;
}

function safeRelPath(rel) {
  const cleaned = String(rel || "").replace(/\\/g, "/").trim();
  if (!cleaned) throw new Error("Thiếu đường dẫn file");
  if (path.isAbsolute(cleaned)) throw new Error("Chỉ chấp nhận đường dẫn tương đối trong workspace");
  const resolved = path.resolve(ROOT, cleaned);
  if (resolved !== ROOT && !resolved.startsWith(ROOT + path.sep)) {
    throw new Error("Đường dẫn vượt ra ngoài workspace");
  }
  return { abs: resolved, rel: path.relative(ROOT, resolved).replace(/\\/g, "/") };
}

function parsePlan() {
  const text = readText("PLAN.md");
  const lines = text.split(/\r?\n/);
  const phases = [];
  let current = null;
  for (const line of lines) {
    const heading = line.match(/^###\s+(.+)$/);
    if (heading) {
      current = { name: heading[1].trim(), total: 0, done: 0, unchecked: [] };
      phases.push(current);
      continue;
    }
    if (/^##\s+/.test(line)) {
      current = null;
      continue;
    }
    if (!current) continue;
    const task = line.match(/^\s*-\s+\[([ xX])\]\s+(.*)$/);
    if (task) {
      current.total += 1;
      if (task[1].toLowerCase() === "x") current.done += 1;
      else current.unchecked.push(task[2].replace(/\s+/g, " ").trim().slice(0, 220));
    }
  }
  const total = phases.reduce((a, p) => a + p.total, 0);
  const done = phases.reduce((a, p) => a + p.done, 0);
  return { phases, total, done };
}

function projectStatus() {
  const plan = parsePlan();
  const evidenceExists = exists("docs/phase0-results.md");
  const evidenceText = evidenceExists ? readText("docs/phase0-results.md") : "";
  const evidenceLines = evidenceText ? evidenceText.trim().split(/\r?\n/) : [];

  const keyFiles = [
    "AGENTS.md",
    "PLAN.md",
    "NEXT_FOR_HELIUM.md",
    "handoff.html",
    "README.md",
    "app/pubspec.yaml",
    "app/lib/main.dart",
    "editor/index.html",
    "editor/pluse-studio-preview.html",
    "native/template/main.lua",
    "docs/DESIGN_TOKYO_NIGHT.md",
    "docs/phase0-results.md",
    "docs/phase0-report.md",
    ".pluse/project.json",
    ".github/workflows/lua-ci.yml",
    ".github/workflows/flutter-android.yml",
    ".github/workflows/flutter-ios.yml",
    ".agents/mcp_config.json",
  ];

  const tools = {};
  for (const c of ["flutter", "dart", "java", "love", "lua", "luajit", "node", "python3", "git", "gh"]) {
    tools[c] = cmdExists(c);
  }

  let ghAuthenticated = false;
  try {
    const r = spawnSync("gh", ["auth", "status"], { encoding: "utf8", timeout: 4000 });
    ghAuthenticated = r.status === 0;
  } catch { /* ignore */ }

  let gitRoot = null;
  try {
    const r = spawnSync("git", ["rev-parse", "--show-toplevel"], { cwd: ROOT, encoding: "utf8", timeout: 4000 });
    if (r.status === 0) gitRoot = (r.stdout || "").trim() || null;
  } catch { /* ignore */ }

  return {
    generatedAt: new Date().toISOString(),
    workspace: ROOT,
    plan: {
      total: plan.total,
      done: plan.done,
      phases: plan.phases.map((p) => ({
        name: p.name,
        done: p.done,
        total: p.total,
        nextUnchecked: p.unchecked.slice(0, 4),
      })),
    },
    files: Object.fromEntries(keyFiles.map((f) => [f, exists(f)])),
    docs: listDocs().map((d) => d.rel),
    evidence: {
      exists: evidenceExists,
      bytes: Buffer.byteLength(evidenceText, "utf8"),
      tail: evidenceLines.slice(-12).join("\n"),
    },
    env: {
      tools,
      ghAuthenticated,
      gitRoot,
      dedicatedGitRepo: gitRoot === ROOT,
    },
  };
}

function listDocs() {
  const fixed = ["AGENTS.md", "PLAN.md", "NEXT_FOR_HELIUM.md", "README.md"];
  const out = [];
  for (const f of fixed) {
    if (exists(f)) out.push({ rel: f, mimeType: "text/markdown" });
  }
  for (const dir of ["docs", ".pluse"]) {
    const abs = path.join(ROOT, dir);
    if (!fs.existsSync(abs)) continue;
    for (const name of fs.readdirSync(abs).sort()) {
      const full = path.join(abs, name);
      if (!fs.statSync(full).isFile()) continue;
      if (name.endsWith(".md")) out.push({ rel: `${dir}/${name}`, mimeType: "text/markdown" });
      else if (name.endsWith(".json")) out.push({ rel: `${dir}/${name}`, mimeType: "application/json" });
    }
  }
  return out;
}

function runCmd(cmd, args, timeoutMs = 30000) {
  const r = spawnSync(cmd, args, {
    cwd: ROOT,
    encoding: "utf8",
    timeout: timeoutMs,
    maxBuffer: 4 * 1024 * 1024,
    env: process.env,
  });
  const combined = [r.stdout || "", r.stderr || ""].filter(Boolean).join("\n").trim();
  return {
    cmd: [cmd, ...args].join(" "),
    exitCode: r.status === null ? -1 : r.status,
    timedOut: Boolean(r.error && r.error.code === "ETIMEDOUT"),
    output: truncate(combined, 3000),
  };
}

function truncate(text, max) {
  if (!text) return "";
  if (text.length <= max) return text;
  return text.slice(0, max) + `\n… (đã cắt, tổng ${text.length} ký tự)`;
}

/* ------------------------------ tools ------------------------------ */

const TOOLS = [
  {
    name: "pluse_status",
    description:
      "Lấy trạng thái mới nhất của dự án: tiến độ checkbox PLAN.md, file nào đã có, môi trường toolchain, gh auth, bằng chứng Phase 0 gần nhất. Gọi đầu mỗi phiên.",
    inputSchema: { type: "object", properties: {}, additionalProperties: false },
    handler: async () => JSON.stringify(projectStatus(), null, 2),
  },
  {
    name: "pluse_list_docs",
    description: "Liệt kê các tài liệu markdown/json trong workspace có thể đọc qua pluse_get_doc.",
    inputSchema: { type: "object", properties: {}, additionalProperties: false },
    handler: async () => JSON.stringify(listDocs(), null, 2),
  },
  {
    name: "pluse_get_doc",
    description: "Đọc một file tài liệu trong workspace (chỉ .md/.json/.txt, đường dẫn tương đối).",
    inputSchema: {
      type: "object",
      properties: { path: { type: "string", description: "Ví dụ: PLAN.md, NEXT_FOR_HELIUM.md, docs/phase0-results.md" } },
      required: ["path"],
      additionalProperties: false,
    },
    handler: async ({ path: rel }) => {
      const { abs, rel: clean } = safeRelPath(rel);
      if (!/\.(md|json|txt)$/i.test(clean)) throw new Error("Chỉ cho phép đọc file .md/.json/.txt");
      if (!fs.existsSync(abs)) throw new Error(`Không tìm thấy file: ${clean}`);
      const st = fs.statSync(abs);
      if (st.size > 300 * 1024) throw new Error(`File quá lớn (${st.size} bytes): ${clean}`);
      return fs.readFileSync(abs, "utf8");
    },
  },
  {
    name: "pluse_append_evidence",
    description:
      "Ghi một mục bằng chứng thật (log lệnh, kết quả test, mô tả ảnh chụp...) vào docs/phase0-results.md kèm timestamp UTC.",
    inputSchema: {
      type: "object",
      properties: {
        title: { type: "string", description: "Tiêu đề ngắn, ví dụ: 'B1 — check_env.sh'" },
        content: { type: "string", description: "Nội dung bằng chứng (log/output thực tế)" },
      },
      required: ["title", "content"],
      additionalProperties: false,
    },
    handler: async ({ title, content }) => {
      if (!title || !title.trim()) throw new Error("Thiếu title");
      if (!content || !content.trim()) throw new Error("Thiếu content (bằng chứng thực tế)");
      const file = path.join(ROOT, "docs", "phase0-results.md");
      fs.mkdirSync(path.dirname(file), { recursive: true });
      let prefix = "";
      if (!fs.existsSync(file)) {
        prefix = "# Phase 0 — Bằng chứng kiểm chứng\n\n> Ghi bằng tool MCP `pluse_append_evidence` (hoặc thêm tay). Mỗi mục phải là bằng chứng thật.\n";
      }
      const stamp = new Date().toISOString();
      const block = `\n\n## ${title.trim()}\n- Thời gian (UTC): ${stamp}\n\n${content.trim()}\n`;
      fs.appendFileSync(file, prefix + block, "utf8");
      const st = fs.statSync(file);
      return `Đã ghi bằng chứng "${title.trim()}" vào docs/phase0-results.md (file hiện ${st.size} bytes).`;
    },
  },
  {
    name: "pluse_tick_plan",
    description:
      "Tick hoặc bỏ tick một checkbox trong PLAN.md. Match phải khớp duy nhất 1 dòng checkbox (không phân biệt hoa thường). Chỉ dùng khi đã có bằng chứng.",
    inputSchema: {
      type: "object",
      properties: {
        match: { type: "string", description: "Đoạn text duy nhất của dòng checkbox cần tick" },
        checked: { type: "boolean", description: "true = tick [x], false = bỏ tick [ ]", default: true },
      },
      required: ["match"],
      additionalProperties: false,
    },
    handler: async ({ match, checked = true }) => {
      if (!match || !match.trim()) throw new Error("Thiếu match");
      const rel = "PLAN.md";
      const abs = path.join(ROOT, rel);
      const lines = fs.readFileSync(abs, "utf8").split(/\r?\n/);
      const needle = match.trim().toLowerCase();
      const hits = [];
      lines.forEach((line, idx) => {
        if (/^\s*-\s+\[[ xX]\]\s+/.test(line) && line.toLowerCase().includes(needle)) hits.push(idx);
      });
      if (hits.length === 0) throw new Error(`Không tìm thấy checkbox nào khớp: "${match}"`);
      if (hits.length > 1) {
        const list = hits.slice(0, 5).map((i) => `- dòng ${i + 1}: ${lines[i].trim().slice(0, 140)}`).join("\n");
        throw new Error(`Match không duy nhất (${hits.length} dòng). Hãy đưa đoạn text cụ thể hơn:\n${list}`);
      }
      const idx = hits[0];
      const updated = lines[idx].replace(/^(\s*-\s+)\[[ xX]\]/, `$1[${checked ? "x" : " "}]`);
      lines[idx] = updated;
      fs.writeFileSync(abs, lines.join("\n"), "utf8");
      return `Đã cập nhật PLAN.md dòng ${idx + 1}:\n${updated.trim()}`;
    },
  },
  {
    name: "pluse_run_checks",
    description:
      "Chạy các kiểm tra local an toàn trong workspace: tools/check_env.sh, tools/lua_lint.py, tools/run_lua_tests.lua, tools/verify_phase0.mjs --dry-run (nếu có). Trả về exit code + output.",
    inputSchema: { type: "object", properties: {}, additionalProperties: false },
    handler: async () => {
      const results = [];
      if (exists("tools/check_env.sh")) results.push(runCmd("bash", ["tools/check_env.sh"]));
      if (exists("tools/lua_lint.py")) results.push(runCmd("python3", ["tools/lua_lint.py"]));
      if (exists("tools/run_lua_tests.lua")) {
        const luaCmd = cmdExists("lua") ? "lua" : cmdExists("luajit") ? "luajit" : null;
        if (luaCmd) results.push(runCmd(luaCmd, ["tools/run_lua_tests.lua"]));
        else results.push({ cmd: "lua tools/run_lua_tests.lua", exitCode: -1, output: "Không có lua/luajit" });
      }
      if (exists("tools/verify_phase0.mjs")) results.push(runCmd("node", ["tools/verify_phase0.mjs", "--dry-run"]));
      const ok = results.every((r) => r.exitCode === 0);
      const md = results
        .map((r) => `### \`${r.cmd}\` → exit ${r.exitCode}\n\`\`\`\n${r.output}\n\`\`\``)
        .join("\n\n");
      return `${ok ? "TẤT CẢ PASS" : "CÓ LỖI / THIẾU"} (${results.filter((r) => r.exitCode === 0).length}/${results.length})\n\n${md}`;
    },
  },
  {
    name: "pluse_rebuild_handoff",
    description:
      "Dựng lại handoff.html và editor/pluse-studio-preview.html từ markdown/editor hiện tại (chạy tools/build_handoff.py và tools/bundle_editor.py).",
    inputSchema: { type: "object", properties: {}, additionalProperties: false },
    handler: async () => {
      const lines = [];
      for (const script of ["tools/build_handoff.py", "tools/bundle_editor.py"]) {
        if (!exists(script)) continue;
        const r = runCmd("python3", [script]);
        lines.push(`${script} → exit ${r.exitCode}\n${r.output}`);
      }
      return lines.join("\n\n") || "Không tìm thấy script build nào";
    },
  },
];

/* ---------------------------- resources ---------------------------- */

const RESOURCES = [
  { uri: "pluse://status", name: "Project status (JSON)", description: "Trạng thái hiện tại của dự án", mimeType: "application/json" },
  { uri: "pluse://plan", name: "PLAN.md", description: "Kế hoạch đầy đủ Phase 0–5", mimeType: "text/markdown" },
  { uri: "pluse://next", name: "NEXT_FOR_HELIUM.md", description: "Kế hoạch tiếp theo cho Gemini Helium", mimeType: "text/markdown" },
  { uri: "pluse://agents", name: "AGENTS.md", description: "Luật làm việc và quyết định đã chốt", mimeType: "text/markdown" },
  { uri: "pluse://evidence", name: "Phase 0 evidence", description: "docs/phase0-results.md", mimeType: "text/markdown" },
];

function readResource(uri) {
  switch (uri) {
    case "pluse://status":
      return { uri, mimeType: "application/json", text: JSON.stringify(projectStatus(), null, 2) };
    case "pluse://plan":
      return { uri, mimeType: "text/markdown", text: readText("PLAN.md", "(chưa có PLAN.md)") };
    case "pluse://next":
      return { uri, mimeType: "text/markdown", text: readText("NEXT_FOR_HELIUM.md", "(chưa có NEXT_FOR_HELIUM.md)") };
    case "pluse://agents":
      return { uri, mimeType: "text/markdown", text: readText("AGENTS.md", "(chưa có AGENTS.md)") };
    case "pluse://evidence":
      return { uri, mimeType: "text/markdown", text: readText("docs/phase0-results.md", "(chưa có docs/phase0-results.md — chưa ghi bằng chứng nào)") };
    default:
      throw new Error(`Resource không tồn tại: ${uri}`);
  }
}

const PROMPTS = [
  {
    name: "pluse_start_phase0",
    description: "Prompt bắt đầu phiên Phase 0 cho Gemini Helium, dùng MCP pluse-studio",
    arguments: [],
  },
];

function getPrompt(name) {
  if (name !== "pluse_start_phase0") throw new Error(`Prompt không tồn tại: ${name}`);
  return {
    description: "Bắt đầu Phase 0 cho Gemini Helium",
    messages: [
      {
        role: "user",
        content: {
          type: "text",
          text:
            "Bắt đầu phiên làm việc Phase 0 cho Love2D Engine - Pluse Studio.\n" +
            "1) Gọi tool MCP `pluse_status` và đọc resource `pluse://agents`, `pluse://plan`, `pluse://next`.\n" +
            "2) Làm theo thứ tự trong NEXT_FOR_HELIUM.md (B1 → B6). Nếu chưa có quyền GitHub, làm B1 rồi xin tôi token/login.\n" +
            "3) Mỗi bước xong: gọi `pluse_append_evidence` với log thật; sau đó `pluse_tick_plan` khi đủ bằng chứng.\n" +
            "4) Chưa làm multi-agent (Phase 4). Không hardcode token.",
        },
      },
    ],
  };
}

/* ------------------------------ JSON-RPC ------------------------------ */

function send(obj) {
  process.stdout.write(JSON.stringify(obj) + "\n");
}

async function handleMessage(msg) {
  if (!msg || typeof msg !== "object") return;
  const { id, method, params } = msg;
  const isNotification = id === undefined || id === null;

  if (method === "initialize") {
    const requested = params && params.protocolVersion ? params.protocolVersion : SUPPORTED_PROTOCOL;
    send({
      jsonrpc: "2.0",
      id,
      result: {
        protocolVersion: requested,
        capabilities: { tools: {}, resources: {}, prompts: {} },
        serverInfo: SERVER_INFO,
        instructions: INSTRUCTIONS,
      },
    });
    return;
  }
  if (isNotification) return; // notifications/initialized, cancelled, ...
  if (method === "ping") {
    send({ jsonrpc: "2.0", id, result: {} });
    return;
  }
  try {
    if (method === "tools/list") {
      send({
        jsonrpc: "2.0",
        id,
        result: {
          tools: TOOLS.map(({ name, description, inputSchema }) => ({ name, description, inputSchema })),
        },
      });
      return;
    }
    if (method === "tools/call") {
      const name = params && params.name;
      const args = (params && params.arguments) || {};
      const tool = TOOLS.find((t) => t.name === name);
      if (!tool) throw new Error(`Tool không tồn tại: ${name}`);
      const text = await tool.handler(args);
      send({ jsonrpc: "2.0", id, result: { content: [{ type: "text", text: String(text) }], isError: false } });
      return;
    }
    if (method === "resources/list") {
      send({ jsonrpc: "2.0", id, result: { resources: RESOURCES } });
      return;
    }
    if (method === "resources/read") {
      const uri = params && params.uri;
      const content = readResource(uri);
      send({ jsonrpc: "2.0", id, result: { contents: [content] } });
      return;
    }
    if (method === "prompts/list") {
      send({ jsonrpc: "2.0", id, result: { prompts: PROMPTS } });
      return;
    }
    if (method === "prompts/get") {
      const name = params && params.name;
      send({ jsonrpc: "2.0", id, result: getPrompt(name) });
      return;
    }
    send({ jsonrpc: "2.0", id, error: { code: -32601, message: `Method not found: ${method}` } });
  } catch (err) {
    if (method === "tools/call") {
      send({
        jsonrpc: "2.0",
        id,
        result: { content: [{ type: "text", text: `LỖI: ${err && err.message ? err.message : String(err)}` }], isError: true },
      });
    } else {
      send({ jsonrpc: "2.0", id, error: { code: -32603, message: err && err.message ? err.message : String(err) } });
    }
  }
}

const rl = readline.createInterface({ input: process.stdin, crlfDelay: Infinity });
rl.on("line", (line) => {
  const trimmed = line.trim();
  if (!trimmed) return;
  let msg;
  try {
    msg = JSON.parse(trimmed);
  } catch (err) {
    process.stderr.write(`[pluse-mcp] JSON parse error: ${err.message}\n`);
    return;
  }
  Promise.resolve(handleMessage(msg)).catch((err) => {
    process.stderr.write(`[pluse-mcp] handler error: ${err && err.stack ? err.stack : err}\n`);
  });
});
rl.on("close", () => process.exit(0));
process.stderr.write(`[pluse-mcp] ready (workspace: ${ROOT})\n`);
