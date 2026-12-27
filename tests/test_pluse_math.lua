-- Unit tests for native/template/src/pluse_math.lua
-- Worker agents MUST NOT modify test files to make checks pass.
local pluse_math = require("src.pluse_math")

return {
  ["clamp keeps value inside bounds"] = function(t)
    t.eq(pluse_math.clamp(5, 0, 10), 5)
    t.eq(pluse_math.clamp(-3, 0, 10), 0)
    t.eq(pluse_math.clamp(25, 0, 10), 10)
  end,

  ["clamp handles reversed bounds"] = function(t)
    t.eq(pluse_math.clamp(5, 10, 0), 5)
    t.eq(pluse_math.clamp(-1, 10, 0), 0)
  end,

  ["lerp interpolates and clamps t"] = function(t)
    t.approx(pluse_math.lerp(10, 20, 0.5), 15, 1e-6)
    t.approx(pluse_math.lerp(10, 20, -2), 10, 1e-6)
    t.approx(pluse_math.lerp(10, 20, 3), 20, 1e-6)
  end,

  ["distance computes 3-4-5 triangle"] = function(t)
    t.approx(pluse_math.distance(0, 0, 3, 4), 5, 1e-6)
  end,

  ["step_ring expands and expires"] = function(t)
    local r = pluse_math.step_ring({ x = 10, y = 20, radius = 12, alpha = 0.5 }, 0.5, 100, 1.0)
    t.approx(r.radius, 62, 1e-6)
    t.approx(r.alpha, 0.0, 1e-6)
    t.eq(r.alive, false)
  end,
}
