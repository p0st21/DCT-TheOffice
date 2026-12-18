-- Break corner: where the game's own break items go when the "Break corner" kit is placed. Pure: no game objects.
--
-- Measured on placed items (2026-12-18), in 25 cm grid cells at yaw 0, +X = the side the item faces:
--   CoffeeCorner 64 x 104 cm = 3 x 5 cells, Sofa 85 x 200 = 4 x 8 (backrest at -X), WaterCooler 32 x 32 = 2 x 2,
--   Plant 38 x 38 = 2 x 2, TallPlant 69 x 61 = 3 x 3 (mesh 1.6 / 1.5 cm off the actor), VendingMachine 80 x 90 = 4 x 4.
-- The game wants a footprint's edges on grid lines ("Not aligned to the grid"): an item with an odd number of cells
-- stands on a cell's centre, one with an even number on a grid line.
--
-- The kit is a coffee corner (3 x 5 cells, both odd), so where the player puts it is a cell centre and the coffee corner
-- stays there. Local +X is the way the coffee corner faces, +Y is to its right (UE axes):
--
--      y: -237     -112   -62   62    112  137
--   x 337 +---------+                 +---------+
--         | sofa A  |                 | sofa B  |      the two sofas face each other across the lounge
--   x 137 +---------+                 +---------+
--                    (100 cm walkway in front)
--   x  37   tall  vending  [ coffee ]  cooler plant    back row, against the wall
--   x -37   plant
local Corner = {}

Corner.ITEMS = {                     -- name, local x, y (cm, of the actor), yaw, required
  { name = "CoffeeCorner",   x = 0,     y = 0,      yaw = 0,   required = true },
  { name = "Sofa",           x = 237.5, y = -162.5, yaw = 90,  required = true },   -- faces +Y, towards sofa B
  { name = "Sofa",           x = 237.5, y = 162.5,  yaw = -90, required = true },   -- faces -Y
  { name = "WaterCooler",    x = -12.5, y = 87.5,   yaw = 0 },
  { name = "Plant",          x = -12.5, y = 137.5,  yaw = 0 },
  { name = "VendingMachine", x = 12.5,  y = -112.5, yaw = 0 },
  { name = "TallPlant",      x = -1.6,  y = -201.5, yaw = 0 },   -- its mesh centre on the cell centre (0, -200)
}

-- Footprint half sizes in cm at yaw 0 (whole cells), for the tests and the layout check.
Corner.HALF = { CoffeeCorner = { 37.5, 62.5 }, Sofa = { 50, 100 }, WaterCooler = { 25, 25 }, Plant = { 25, 25 },
  TallPlant = { 37.5, 37.5 }, VendingMachine = { 50, 50 } }
Corner.MESH = { TallPlant = { 1.6, 1.5 } }   -- footprint centre relative to the actor, at yaw 0

Corner.ID = "BreakCorner"

local function rot(x, y, yaw)
  local r = math.rad(yaw)
  local c, s = math.cos(r), math.sin(r)
  -- yaw is a multiple of 90: round away float noise
  c, s = math.floor(c + 0.5), math.floor(s + 0.5)
  return x * c - y * s, x * s + y * c
end
Corner.rot = rot

-- o = { x, y, z, yaw }: the kit's place (a cell centre) and turn (a multiple of 90). Returns the items in world
-- coordinates: { name, x, y, z, yaw, required }.
function Corner.layout(o)
  local out = {}
  for _, it in ipairs(Corner.ITEMS) do
    local dx, dy = rot(it.x, it.y, o.yaw)
    out[#out + 1] = { name = it.name, x = o.x + dx, y = o.y + dy, z = o.z, yaw = (o.yaw + it.yaw + 180) % 360 - 180,
      required = it.required or false }
  end
  return out
end

-- The footprint box of a laid out item: x1, y1, x2, y2.
function Corner.box(item)
  local h = Corner.HALF[item.name]
  local m = Corner.MESH[item.name] or { 0, 0 }
  local cx, cy = rot(m[1], m[2], item.yaw)
  local hx, hy = rot(h[1], h[2], item.yaw)
  hx, hy = math.abs(hx), math.abs(hy)
  return item.x + cx - hx, item.y + cy - hy, item.x + cx + hx, item.y + cy + hy
end

-- The box around the whole corner (items and the lounge between the sofas): x1, y1, x2, y2.
function Corner.extent(plan)
  local a, b, c, d = math.huge, math.huge, -math.huge, -math.huge
  for _, it in ipairs(plan) do
    local x1, y1, x2, y2 = Corner.box(it)
    a, b, c, d = math.min(a, x1), math.min(b, y1), math.max(c, x2), math.max(d, y2)
  end
  return a, b, c, d
end

local function overlaps(a, b)
  return a[1] < b[3] - 0.01 and b[1] < a[3] - 0.01 and a[2] < b[4] - 0.01 and b[2] < a[4] - 0.01
end
Corner.overlaps = overlaps

-- Places for a whole corner in a room, best first: back against a wall, as close to a corner of the room as it goes.
-- room = { x1, y1, x2, y2 } (inside faces of the walls), gx, gy = the build grid's corner, blocked = list of
-- { x1, y1, x2, y2 } the corner must stay clear of. Returns a list of { x, y, yaw, score } (o for Corner.layout).
function Corner.places(room, gx, gy, blocked)
  local function up(v, g) return g + 12.5 + math.ceil((v - g - 12.5) / 25 - 1e-6) * 25 end      -- cell centre >= v
  local function down(v, g) return g + 12.5 + math.floor((v - g - 12.5) / 25 + 1e-6) * 25 end   -- cell centre <= v
  local walls = {                                         -- yaw: the corner faces away from this wall
    { yaw = 90,  fixed = "y", at = up(room.y1 + 37.5, gy) },    -- back on the south wall
    { yaw = -90, fixed = "y", at = down(room.y2 - 37.5, gy) },  -- north
    { yaw = 0,   fixed = "x", at = up(room.x1 + 37.5, gx) },    -- west
    { yaw = 180, fixed = "x", at = down(room.x2 - 37.5, gx) },  -- east
  }
  local out = {}
  for _, w in ipairs(walls) do
    local from, to, g
    if w.fixed == "y" then from, to, g = room.x1, room.x2, gx else from, to, g = room.y1, room.y2, gy end
    for v = up(from, g), down(to, g), 25 do
      local o = { x = w.fixed == "y" and v or w.at, y = w.fixed == "y" and w.at or v, z = 0, yaw = w.yaw }
      local x1, y1, x2, y2 = Corner.extent(Corner.layout(o))
      if x1 >= room.x1 - 0.01 and x2 <= room.x2 + 0.01 and y1 >= room.y1 - 0.01 and y2 <= room.y2 + 0.01 then
        local free = true
        for _, b in ipairs(blocked or {}) do
          if overlaps({ x1, y1, x2, y2 }, b) then free = false; break end
        end
        if free then
          o.score = math.min(x1 - room.x1, room.x2 - x2) + math.min(y1 - room.y1, room.y2 - y2)
          out[#out + 1] = o
        end
      end
    end
  end
  table.sort(out, function(a, b) return a.score < b.score end)
  return out
end

-- What the kit costs: the items at the game's prices (fallback: the prices when measured).
Corner.PRICE = { CoffeeCorner = 600, Sofa = 500, WaterCooler = 150, Plant = 80, TallPlant = 150, VendingMachine = 1200 }
function Corner.total()
  local t = 0
  for _, it in ipairs(Corner.ITEMS) do t = t + Corner.PRICE[it.name] end
  return t
end

return Corner
