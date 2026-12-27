#!/usr/bin/env node
/**
 * Phase 0 Live Verification Probe for Pluse Studio (GitHub-only backend).
 * Never hardcode tokens! Pass via env: GITHUB_TOKEN=... (fine-grained PAT or OAuth token).
 *
 * Usage:
 *   node tools/verify_phase0.mjs --dry-run
 *   GITHUB_TOKEN=ghp_xxx node tools/verify_phase0.mjs --repo owner/repo
 *   GITHUB_TOKEN=ghp_xxx node tools/verify_phase0.mjs --models   # catalog AI (OpenRouter; GitHub Models retired 2026-07-30)
 *   node tools/verify_phase0.mjs --models                          # chỉ probe catalog, không cần token
 */

const args = process.argv.slice(2);
const dryRun = args.includes("--dry-run") || args.length === 0;
const testModels = args.includes("--models");
const repoIdx = args.indexOf("--repo");
const repo = repoIdx >= 0 ? args[repoIdx + 1] : process.env.PLUSE_TEST_REPO;
const token = process.env.GITHUB_TOKEN || process.env.GH_TOKEN;

function log(status, label, detail = "") {
  const pad = status.padEnd(8);
  console.log(`[${pad}] ${label}${detail ? ` — ${detail}` : ""}`);
}

async function ghFetch(url, options = {}) {
  const headers = {
    Accept: "application/vnd.github+json",
    "X-GitHub-Api-Version": "2022-11-28",
    Authorization: `Bearer ${token}`,
    ...options.headers,
  };
  return fetch(url, { ...options, headers });
}

async function probeGitHubUser() {
  const res = await ghFetch("https://api.github.com/user");
  if (!res.ok) {
    throw new Error(`GET /user failed: HTTP ${res.status}`);
  }
  const user = await res.json();
  log("PASS", "GitHub auth", `login=${user.login}`);
  return user;
}

async function probeShaConflict(fullRepo) {
  const path = `.pluse/phase0-probe-${Date.now()}.txt`;
  const url = `https://api.github.com/repos/${fullRepo}/contents/${path}`;
  const b64 = (s) => Buffer.from(s, "utf8").toString("base64");

  const createRes = await ghFetch(url, {
    method: "PUT",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ message: "[probe] create file", content: b64("v1\n") }),
  });
  if (!createRes.ok) {
    throw new Error(`Create probe file failed: HTTP ${createRes.status}`);
  }
  const created = await createRes.json();
  const shaV1 = created.content.sha;

  const updateRes = await ghFetch(url, {
    method: "PUT",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ message: "[probe] update v2", content: b64("v2\n"), sha: shaV1 }),
  });
  if (!updateRes.ok) {
    throw new Error(`Update probe file failed: HTTP ${updateRes.status}`);
  }
  const updated = await updateRes.json();
  const shaV2 = updated.content.sha;

  const conflictRes = await ghFetch(url, {
    method: "PUT",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ message: "[probe] stale write", content: b64("stale\n"), sha: shaV1 }),
  });

  if (conflictRes.status === 409) {
    log("PASS", "SHA conflict detection", "stale SHA correctly rejected with HTTP 409");
  } else {
    log("WARN", "SHA conflict detection", `expected 409, got HTTP ${conflictRes.status}`);
  }

  await ghFetch(url, {
    method: "DELETE",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ message: "[probe] cleanup", sha: shaV2 }),
  });
}

async function probePresenceEtag(fullRepo, login) {
  const url = `https://api.github.com/repos/${fullRepo}/contents/presence/${login}.json?ref=presence`;
  const first = await ghFetch(url);
  if (first.status === 404) {
    log("INFO", "Presence ETag", "branch `presence` or file not found yet (create it first)");
    return;
  }
  const etag = first.headers.get("etag");
  if (!etag) {
    log("WARN", "Presence ETag", "no ETag header returned");
    return;
  }
  const second = await ghFetch(url, { headers: { "If-None-Match": etag } });
  if (second.status === 304) {
    log("PASS", "Presence ETag polling", "304 Not Modified saved rate-limit quota");
  } else {
    log("WARN", "Presence ETag polling", `expected 304, got HTTP ${second.status}`);
  }
}

async function probeAiCatalog() {
  // GitHub Models đã bị khai tử hoàn toàn từ 30/07/2026 (docs.github.com/github-models).
  // Probe catalog công khai của OpenRouter — ứng viên aggregator đơn giản nhất (chờ người dùng chốt).
  const res = await fetch("https://openrouter.ai/api/v1/models");
  if (!res.ok) {
    log("FAIL", "AI catalog (OpenRouter)", `HTTP ${res.status}`);
    return;
  }
  const json = await res.json();
  const models = Array.isArray(json.data) ? json.data : [];
  const isFree = (m) => {
    const p = m.pricing || {};
    return Number(p.prompt ?? 1) === 0 && Number(p.completion ?? 1) === 0;
  };
  const free = models.filter(isFree).length;
  log("PASS", "AI catalog (OpenRouter)", `${models.length} models (${free} free) — public, no key needed`);
  if (!process.env.OPENROUTER_API_KEY) {
    log("INFO", "AI chat probe", "Set OPENROUTER_API_KEY to test a real completion after provider is chosen");
  }
}

async function main() {
  if (dryRun) {
    log("INFO", "Phase 0 verifier dry-run", "No live GitHub calls executed.");
    console.log("\nChecks implemented:");
    console.log("  1. GitHub Auth (/user)");
    console.log("  2. Contents API create -> update -> stale SHA 409 conflict");
    console.log("  3. Branch `presence` ETag polling (304 Not Modified)");
    console.log("  4. AI model catalog (OpenRouter public; GitHub Models retired 2026-07-30)");
    console.log("\nTo run live:");
    console.log("  GITHUB_TOKEN=<pat> node tools/verify_phase0.mjs --repo <owner>/<repo> --models");
    console.log("  node tools/verify_phase0.mjs --models   # AI catalog only (no token)");
    return;
  }

  if (testModels && !token) {
    await probeAiCatalog();
    return;
  }

  if (!token) {
    log("BLOCKED", "Missing token", "Set GITHUB_TOKEN or GH_TOKEN in environment (never hardcode).");
    process.exit(1);
  }

  const user = await probeGitHubUser();
  if (repo) {
    await probeShaConflict(repo);
    await probePresenceEtag(repo, user.login);
  } else {
    log("SKIP", "Repo checks", "pass --repo <owner>/<repo> to test SHA conflict & presence ETag");
  }

  if (testModels) {
    await probeAiCatalog();
  }
}

main().catch((err) => {
  log("FAIL", "Verifier error", err.message);
  process.exit(1);
});
