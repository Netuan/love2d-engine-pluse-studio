#!/usr/bin/env bash
set -euo pipefail

echo "=== Pluse Studio · Environment Check ==="
date -u "+UTC: %Y-%m-%dT%H:%M:%SZ"
echo ""

echo "-- Available / Missing Tools --"
for cmd in flutter dart java javac gradle adb love lua luajit luacheck busted node npm pnpm python3 git gh; do
  if command -v "$cmd" >/dev/null 2>&1; then
    printf "  [OK]      %-10s %s\n" "$cmd" "$(command -v "$cmd")"
  else
    printf "  [MISSING] %-10s\n" "$cmd"
  fi
done

echo ""
echo "-- Versions --"
command -v lua >/dev/null 2>&1 && lua -v 2>&1 | sed 's/^/  /' || true
command -v luajit >/dev/null 2>&1 && luajit -v 2>&1 | sed 's/^/  /' || true
command -v node >/dev/null 2>&1 && printf "  node %s\n" "$(node -v)" || true
command -v pnpm >/dev/null 2>&1 && printf "  pnpm %s\n" "$(pnpm -v)" || true
command -v python3 >/dev/null 2>&1 && python3 --version 2>&1 | sed 's/^/  /' || true
command -v gh >/dev/null 2>&1 && gh --version 2>&1 | head -n 1 | sed 's/^/  /' || true

echo ""
echo "-- GitHub Auth --"
if command -v gh >/dev/null 2>&1; then
  gh auth status 2>&1 | sed 's/^/  /' || true
else
  echo "  gh CLI missing"
fi
