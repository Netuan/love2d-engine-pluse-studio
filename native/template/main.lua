-- Pluse Studio starter game (Tokyo Night portrait demo)
local pluse_math = require("src.pluse_math")

local PALETTE = {
  bg = { 0x1a / 255, 0x1b / 255, 0x26 / 255 },
  surface = { 0x24 / 255, 0x28 / 255, 0x3b / 255 },
  blue = { 0x7a / 255, 0xa2 / 255, 0xf7 / 255 },
  purple = { 0xbb / 255, 0x9a / 255, 0xf7 / 255 },
  green = { 0x9e / 255, 0xce / 255, 0x6a / 255 },
  fg = { 0xc0 / 255, 0xca / 255, 0xf5 / 255 },
  comment = { 0x56 / 255, 0x5f / 255, 0x89 / 255 },
}

local state = {
  time = 0,
  rings = {},
  score = 0,
}

local function spawn_ring(x, y)
  state.rings[#state.rings + 1] = {
    x = x,
    y = y,
    radius = 12,
    alpha = 0.9,
    color = (#state.rings % 2 == 0) and PALETTE.blue or PALETTE.purple,
  }
  state.score = state.score + 1
end

function love.load()
  love.graphics.setBackgroundColor(PALETTE.bg)
  local w, h = love.graphics.getDimensions()
  spawn_ring(w * 0.5, h * 0.45)
  state.score = 0
end

function love.update(dt)
  state.time = state.time + dt
  for i = #state.rings, 1, -1 do
    local ring = state.rings[i]
    ring.radius = ring.radius + dt * 135
    ring.alpha = pluse_math.clamp(ring.alpha - dt * 0.85, 0, 1)
    if ring.alpha <= 0.02 then
      table.remove(state.rings, i)
    end
  end
end

function love.mousepressed(x, y, button)
  if button == 1 then
    spawn_ring(x, y)
  end
end

function love.touchpressed(_, x, y)
  spawn_ring(x, y)
end

function love.draw()
  local w, h = love.graphics.getDimensions()
  local cx, cy = w * 0.5, h * 0.45
  local orb_r = 38 + math.sin(state.time * 3.0) * 6

  for i = 1, #state.rings do
    local ring = state.rings[i]
    love.graphics.setColor(ring.color[1], ring.color[2], ring.color[3], ring.alpha)
    love.graphics.setLineWidth(2.5)
    love.graphics.circle("line", ring.x, ring.y, ring.radius)
  end

  love.graphics.setColor(PALETTE.surface[1], PALETTE.surface[2], PALETTE.surface[3], 1)
  love.graphics.circle("fill", cx, cy, orb_r + 12)

  love.graphics.setColor(PALETTE.blue[1], PALETTE.blue[2], PALETTE.blue[3], 0.95)
  love.graphics.circle("fill", cx, cy, orb_r)

  love.graphics.setColor(PALETTE.fg)
  love.graphics.printf("Pluse Studio", 0, h * 0.14, w, "center")

  love.graphics.setColor(PALETTE.green)
  love.graphics.printf("Taps: " .. tostring(state.score), 0, h * 0.72, w, "center")

  love.graphics.setColor(PALETTE.comment)
  love.graphics.printf("Tap anywhere to ripple", 0, h * 0.78, w, "center")
end
