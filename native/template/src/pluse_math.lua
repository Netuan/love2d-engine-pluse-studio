-- Pure Lua math helpers for Pluse Studio games (Lua 5.1 / LuaJIT safe)
local pluse_math = {}

function pluse_math.clamp(value, min_val, max_val)
  if min_val > max_val then
    min_val, max_val = max_val, min_val
  end
  if value < min_val then return min_val end
  if value > max_val then return max_val end
  return value
end

function pluse_math.lerp(a, b, t)
  local clamped = pluse_math.clamp(t, 0, 1)
  return a + (b - a) * clamped
end

function pluse_math.distance(x1, y1, x2, y2)
  local dx = x2 - x1
  local dy = y2 - y1
  return math.sqrt(dx * dx + dy * dy)
end

function pluse_math.step_ring(ring, dt, speed, fade_rate)
  local next_radius = ring.radius + dt * (speed or 135)
  local next_alpha = pluse_math.clamp(ring.alpha - dt * (fade_rate or 0.85), 0, 1)
  return {
    x = ring.x,
    y = ring.y,
    radius = next_radius,
    alpha = next_alpha,
    alive = next_alpha > 0.02,
  }
end

return pluse_math
