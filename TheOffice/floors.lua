-- Two floors in the office. The game's rule "Leave the cell in front of the sockets of ... free" looks at the floor
-- plan only (checked in game, 2026-12-18): a desk downstairs blocks the same spot upstairs and the other way round.
-- The mod runs that check again with only the things on the same floor, and lets a placement through when nothing
-- there is in the way. Boxes are { x1, y1, x2, y2 }, seen from above. No game objects: testable on its own.
local Floors = {}

Floors.CELL = 25
-- The game's refusal, in English. Other languages are left as the game says them.
Floors.REASON = "Leave the cell in front of the sockets"

-- 1 for the ground floor, 2 for the upper floor (upper: the upper floor's height).
function Floors.level(z, upper) return z >= upper - 50 and 2 or 1 end

-- A footprint: extent ex, ey around its middle (offset cx, cy from x, y), turned by yaw (degrees).
function Floors.box(x, y, yaw, ex, ey, cx, cy)
  local a = math.rad(yaw)
  local c, s = math.cos(a), math.sin(a)
  cx, cy = cx or 0, cy or 0
  local mx, my = x + cx * c - cy * s, y + cx * s + cy * c
  local hx = math.abs(ex * c) + math.abs(ey * s)
  local hy = math.abs(ex * s) + math.abs(ey * c)
  return { mx - hx, my - hy, mx + hx, my + hy }
end

-- Do two boxes overlap by more than `gap` (default 0.5 cm)? Touching edges don't count.
function Floors.overlap(a, b, gap)
  gap = gap or 0.5
  return a[1] < b[3] - gap and b[1] < a[3] - gap and a[2] < b[4] - gap and b[2] < a[4] - gap
end

function Floors.inside(a, b)
  return a[1] >= b[1] - 0.5 and a[2] >= b[2] - 0.5 and a[3] <= b[3] + 0.5 and a[4] <= b[4] + 0.5
end

-- The grid cell in front of a socket at px, py on an object whose middle is ox, oy and turned by yaw: the cell next
-- to the socket, away from the object's middle along the object's own axis. corner: the grid's corner.
function Floors.socket_cell(px, py, ox, oy, yaw, corner_x, corner_y)
  local a = math.rad(yaw)
  local c, s = math.cos(a), math.sin(a)
  local dx, dy = px - ox, py - oy
  local lx, ly = dx * c + dy * s, -dx * s + dy * c
  local ux, uy
  if math.abs(lx) >= math.abs(ly) then
    local k = lx >= 0 and 1 or -1
    ux, uy = k * c, k * s
  else
    local k = ly >= 0 and 1 or -1
    ux, uy = -k * s, k * c
  end
  local qx, qy = px + ux * Floors.CELL / 2, py + uy * Floors.CELL / 2
  local i = math.floor((qx - corner_x) / Floors.CELL)
  local j = math.floor((qy - corner_y) / Floors.CELL)
  local x1, y1 = corner_x + i * Floors.CELL, corner_y + j * Floors.CELL
  return { x1, y1, x1 + Floors.CELL, y1 + Floors.CELL }
end

-- The same check as the game's, for one floor. want: { box, cells } of the object to place; others: list of
-- { box, cells } of the things on the same floor; room: the box it must stay in. Returns nil if it may go there,
-- or what is in the way.
function Floors.check(want, others, room)
  if room and not Floors.inside(want.box, room) then return "outside the office" end
  for _, o in ipairs(others) do
    if Floors.overlap(want.box, o.box) then return "in the way of something on this floor" end
    for _, cell in ipairs(o.cells) do
      if Floors.overlap(want.box, cell) then return "on the socket cell of something on this floor" end
    end
    for _, cell in ipairs(want.cells) do
      if Floors.overlap(o.box, cell) then return "its socket cell is taken on this floor" end
    end
  end
  return nil
end

return Floors
