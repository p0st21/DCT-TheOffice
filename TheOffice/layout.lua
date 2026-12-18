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
-- Second floor: the ground floor's ceiling (300) becomes a 20 cm slab whose top is the upper floor.
Layout.FLOOR = 0.6         -- floor height of the halls
Layout.UPPER = 320         -- the upper floor
Layout.UPPER_HEIGHT = 300  -- from the upper floor to its ceiling
Layout.WALL = 15           -- the office's own walls
-- A stairwell on the west side of the office, outside it, so nothing built in the office is in the way. Staff walk
-- steps of up to 35 cm and slopes of up to 44 degrees (RecastNavMesh-Default): 16 risers of 20 cm on 27 cm treads.
Layout.STAIR_WIDTH = 130   -- inside the stairwell
Layout.STAIR_RISERS = 16
Layout.STAIR_TREAD = 27
Layout.STAIR_LANDING = 140 -- at the foot and the head of the stairs; the openings into the office are on them
Layout.OPENING_HALF = 60   -- half the width of the openings from the stairwell into the office (120 cm)
-- A balcony on the hall side of the wall in front of the upper door, as high as the upper floor.
Layout.BALCONY_HALF = 200  -- along the wall, from the door's middle each way (never past the hall's west wall)
Layout.BALCONY_DEPTH = 200 -- into the hall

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
    -- z1: the door's sill, height: its top (both above the world's zero, like every z here).
    door = { x = door_x, x1 = door_x - L.DOOR_HALF, x2 = door_x + L.DOOR_HALF, z1 = L.FLOOR, height = L.DOOR_HEIGHT },
    room = { x1 = x1, x2 = x2, y1 = y2 - depth, y2 = y2, height = L.ROOM_HEIGHT },
    ports = {},
  }
  -- East of the door, seen from the office: where the player marked them. Each socket goes straight through the wall;
  -- the second floor gets one more right above it.
  for i, name in ipairs({ "PowerDistributor3", "NetworkSwitch3" }) do
    local x = hall.west + L.PORT_START + (i - 1) * L.PORT_GAP
    local y = hall.south + L.PORT_OUT
    o.ports[i] = { name = name, x = x, y = y,
      socket = { x = 0, y = (y2 - 3) - y, z = L.SOCKET_HEIGHT },    -- relative to the port, on the office face
      socket_up = { x = 0, y = (y2 - 3) - y, z = L.UPPER - L.FLOOR + L.SOCKET_HEIGHT } }
  end
  o.upper = Layout.upper(o)
  return o
end

-- The second floor of layout o: upper room, the door to the balcony above the office door, the balcony, the
-- stairwell with its steps, and the area staff need.
function Layout.upper(o)
  local L = Layout
  local r, d, t = o.room, o.door, L.WALL
  local up = { z = L.UPPER, height = L.UPPER + L.UPPER_HEIGHT }
  up.door = { x = d.x, x1 = d.x1, x2 = d.x2, z1 = L.UPPER, height = L.UPPER + L.DOOR_HEIGHT }
  up.balcony = { x1 = math.max(o.hall.west, d.x - L.BALCONY_HALF), x2 = math.min(o.hall.east, d.x + L.BALCONY_HALF),
    y1 = o.wall_inner, y2 = o.wall_inner + L.BALCONY_DEPTH, z = L.UPPER }
  -- The stairwell: inside x sx1..sx2 (its east side is the office's west wall), y from the hall's wall south.
  local sx2 = r.x1 - t
  local sx1 = sx2 - L.STAIR_WIDTH
  local sy2 = r.y2 - t                                   -- north wall against the hall's wall
  local foot = sy2 - L.STAIR_LANDING
  local treads = L.STAIR_RISERS - 1
  local head = foot - treads * L.STAIR_TREAD
  local sy1 = head - L.STAIR_LANDING
  local rise = (L.UPPER - L.FLOOR) / L.STAIR_RISERS
  local steps = {}
  for i = 1, treads do
    steps[i] = { y1 = foot - i * L.STAIR_TREAD, y2 = foot - (i - 1) * L.STAIR_TREAD, top = L.FLOOR + i * rise }
  end
  up.stairs = { x1 = sx1, x2 = sx2, y1 = sy1, y2 = sy2, foot = foot, head = head, rise = rise, steps = steps,
    -- the openings in the office's west wall: on the landing at the foot (ground floor) and at the head (upper floor)
    low = { y = (sy2 + foot) / 2 }, high = { y = (head + sy1) / 2 } }
  for _, op in ipairs({ up.stairs.low, up.stairs.high }) do
    op.y1, op.y2 = op.y - L.OPENING_HALF, op.y + L.OPENING_HALF
  end
  -- Staff work and walk in the office, both floors, and the stairwell.
  up.area = { sx1 - t, math.min(r.y1, sy1) - t, r.x2, r.y2 }
  return up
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
