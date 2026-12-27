-- Minimal deterministic Lua 5.1 / LuaJIT unit test runner for Pluse Studio.
-- Usage: lua tools/run_lua_tests.lua  (or luajit tools/run_lua_tests.lua)

package.path = "./native/template/?.lua;./native/template/?/init.lua;./?.lua;" .. package.path

local function assert_eq(actual, expected, msg)
  if actual ~= expected then
    error(string.format("%sexpected %s, got %s", msg and (msg .. ": ") or "", tostring(expected), tostring(actual)), 2)
  end
end

local function assert_approx(actual, expected, tol, msg)
  local diff = math.abs(actual - expected)
  if diff > (tol or 1e-6) then
    error(string.format(
      "%sexpected ~%s (±%s), got %s",
      msg and (msg .. ": ") or "",
      tostring(expected),
      tostring(tol or 1e-6),
      tostring(actual)
    ), 2)
  end
end

local function assert_true(cond, msg)
  if not cond then
    error(msg or "expected truthy value", 2)
  end
end

local t = {
  eq = assert_eq,
  approx = assert_approx,
  truthy = assert_true,
}

local suites = {
  "tests/test_pluse_math.lua",
}

local total = 0
local passed = 0
local failed = 0

print("Runtime: " .. (jit and jit.version or _VERSION))

for _, suite_path in ipairs(suites) do
  local ok_load, suite_or_err = pcall(dofile, suite_path)
  if not ok_load or type(suite_or_err) ~= "table" then
    failed = failed + 1
    print(string.format("FAIL [suite load] %s -> %s", suite_path, tostring(suite_or_err)))
  else
    local names = {}
    for name in pairs(suite_or_err) do
      names[#names + 1] = name
    end
    table.sort(names)

    for _, name in ipairs(names) do
      total = total + 1
      local fn = suite_or_err[name]
      local ok, err = pcall(fn, t)
      if ok then
        passed = passed + 1
        print(string.format("PASS %s :: %s", suite_path, name))
      else
        failed = failed + 1
        print(string.format("FAIL %s :: %s -> %s", suite_path, name, tostring(err)))
      end
    end
  end
end

print(string.format("\nSummary: %d total, %d passed, %d failed", total, passed, failed))
if failed > 0 then
  os.exit(1)
end
