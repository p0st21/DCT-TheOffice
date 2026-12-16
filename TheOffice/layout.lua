-- Where the office goes, worked out from the walls of the hall in use. No game objects: testable on its own.
--
-- The office sits behind the hall's south wall (the one with the smallest y), at its west end. The door is where the
-- player chose it in the Datacenter hall: its middle 1.9 m east of the west wall. All halls share the east wall at
-- x = 1000, and the OutdoorArea mod builds behind it, so the room never reaches past x = 1000.
local Layout = {}

Layout.DOOR_OFFSET = 190   -- from the inner face of the west wall to the middle of the door
-- Half the width of the door: a 110 cm office door. Staff are 30 cm wide from their middle, but the navigation mesh
-- lets paths pass 25 cm from an edge (in 19 cm cells), so through a 90 cm door they caught the frame and gave up.
Layout.DOOR_HALF = 55
Layout.NAV_INSET = 10      -- the navigation mesh sees the doorway this much narrower on each side: paths stay 38+ cm off
Layout.DOOR_HEIGHT = 210
-- The room grows with the hall: a share of the hall's width and depth, within limits, in whole 50 cm steps.
-- Garage 7 x 7 m (as wide as the hall), Warehouse 9 x 7, Logistics 13 x 8, Datacenter 18 x 10.
Layout.ROOM_WIDTH = 900    -- along the wall, at least (never wider than the hall)
Layout.WIDTH_SHARE = 0.6   -- of the hall's width
Layout.ROOM_DEPTH = 700    -- away from the hall, at least
Layout.DEPTH_SHARE = 0.3   -- of the hall's depth
Layout.MAX_DEPTH = 1000
Layout.ROOM_HEIGHT = 300
Layout.EAST_LIMIT = 1000   -- inner face of the shared east wall
-- Wall ports: a 3-way distributor or switch against the hall side of the wall (59 x 72 cm, measured), with one extra
-- output on the office side. The game wants them on whole grid cells along x and half cells along y.
Layout.PORT_START = 300    -- from the inner face of the west wall to the first port's middle (whole cells)
Layout.PORT_GAP = 75       -- between the two ports, middle to middle
Layout.PORT_OUT = 37.5     -- from the wall's hall face to the port's middle
Layout.SOCKET_HEIGHT = 35  -- of the office-side socket above the floor
Layout.CELL = 25           -- the game's build grid

-- walls: list of { x, y, hx, hy } (middle and half size of each side wall's box, seen from above).
-- Returns the hall's inside { west, east, south, north } and the south wall's thickness, or nil and a reason.
function Layout.inside(walls)
  local west, east, south, north, thick
  for _, w in ipairs(walls) do
    if w.hx < w.hy then                                   -- runs along y: west or east wall
      if not west or w.x < west.x then west = w end
      if not east or w.x > east.x then east = w end
    else                                                  -- runs along x: north or south wall
      if not south or w.y < south.y then south = w end
      if not north or w.y > north.y then north = w end
    end
  end
  if not (west and east and south and north) or west == east or south == north then return nil, "walls not found" end
  return { west = west.x + west.hx, east = east.x - east.hx, south = south.y + south.hy, north = north.y - north.hy },
    2 * south.hy
end

local function steps(v) return math.floor(v / 50 + 0.5) * 50 end

-- Width and depth of the office for a hall (result of Layout.inside).
function Layout.size(hall)
  local L = Layout
  local width = math.max(L.ROOM_WIDTH, steps((hall.east - hall.west) * L.WIDTH_SHARE))
  local depth = math.min(L.MAX_DEPTH, math.max(L.ROOM_DEPTH, steps((hall.north - hall.south) * L.DEPTH_SHARE)))
  return width, depth
end

-- hall: result of Layout.inside; thick: thickness of the south wall.
function Layout.compute(hall, thick)
  local L = Layout
  local width, depth = L.size(hall)
  local door_x = hall.west + L.DOOR_OFFSET
  local x1 = hall.west
  local x2 = math.min(hall.west + width, hall.east, L.EAST_LIMIT)
  if x2 - x1 < 2 * L.DOOR_OFFSET then return nil, "hall too narrow" end
  local y2 = hall.south - thick                           -- outer face of the south wall
  -- The game's build zone and grid cover the hall. They are stretched over the office by whole cells, so
  -- everything already built stays on the grid.
  local extend = math.ceil((thick + depth) / (2 * L.CELL)) * 2 * L.CELL
  local o = {
    hall = hall,
    wall_inner = hall.south,                              -- the hall side of the south wall
    wall_outer = y2,
    extend = extend,
    door = { x = door_x, x1 = door_x - L.DOOR_HALF, x2 = door_x + L.DOOR_HALF, height = L.DOOR_HEIGHT },
    room = { x1 = x1, x2 = x2, y1 = y2 - depth, y2 = y2, height = L.ROOM_HEIGHT },
    ports = {},
  }
  -- East of the door, seen from the office: where the player marked them. Each socket goes straight through the wall.
  for i, name in ipairs({ "PowerDistributor3", "NetworkSwitch3" }) do
    local x = hall.west + L.PORT_START + (i - 1) * L.PORT_GAP
    local y = hall.south + L.PORT_OUT
    o.ports[i] = { name = name, x = x, y = y,
      socket = { x = 0, y = (y2 - 3) - y, z = L.SOCKET_HEIGHT } }   -- relative to the port, on the office face
  end
  return o
end

-- How far everything in the office of hall `from` moves to stand at the same place in the office of hall `to`,
-- seen from the door's wall. from, to: results of Layout.compute. Whole grid cells when the walls are on the grid.
function Layout.shift(from, to)
  return to.hall.west - from.hall.west, to.wall_inner - from.wall_inner
end

-- Is the point x, y in the office of layout L (or at one of its wall ports)?
function Layout.in_office(L, x, y)
  return x > L.room.x1 - 1 and x < L.room.x2 + 1 and y > L.room.y1 - 1 and y < L.room.y2 + 1
end

return Layout
