-- Where the office goes, worked out from the walls of the hall in use. No game objects: testable on its own.
--
-- The office sits behind the hall's south wall (the one with the smallest y), at its west end. The door is where the
-- player chose it in the Datacenter hall: its middle 1.9 m east of the west wall. All halls share the east wall at
-- x = 1000, and the OutdoorArea mod builds behind it, so the room never reaches past x = 1000.
local Layout = {}

Layout.DOOR_OFFSET = 190   -- from the inner face of the west wall to the middle of the door
Layout.DOOR_HALF = 60      -- half the width of the door
Layout.DOOR_HEIGHT = 220
Layout.ROOM_WIDTH = 900    -- along the wall
Layout.ROOM_DEPTH = 700    -- away from the hall
Layout.ROOM_HEIGHT = 300
Layout.EAST_LIMIT = 1000   -- inner face of the shared east wall
Layout.PORT_GAP = 110      -- between the two ports, middle to middle
Layout.PORT_OUT = 60       -- from the wall into the hall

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

-- hall: result of Layout.inside; thick: thickness of the south wall.
function Layout.compute(hall, thick)
  local L = Layout
  local door_x = hall.west + L.DOOR_OFFSET
  local x1 = hall.west
  local x2 = math.min(hall.west + L.ROOM_WIDTH, hall.east, L.EAST_LIMIT)
  if x2 - x1 < 2 * L.DOOR_OFFSET then return nil, "hall too narrow" end
  local y2 = hall.south - thick                           -- outer face of the south wall
  local o = {
    hall = hall,
    wall_inner = hall.south,                              -- the hall side of the south wall
    wall_outer = y2,
    door = { x = door_x, x1 = door_x - L.DOOR_HALF, x2 = door_x + L.DOOR_HALF, height = L.DOOR_HEIGHT },
    room = { x1 = x1, x2 = x2, y1 = y2 - L.ROOM_DEPTH, y2 = y2, height = L.ROOM_HEIGHT },
    -- To the right of the door, seen from the hall (facing the wall, i.e. south, right is east).
    ports = {
      { name = "PowerJunction", x = door_x + L.DOOR_HALF + 80, y = hall.south + L.PORT_OUT },
      { name = "NetworkJunction", x = door_x + L.DOOR_HALF + 80 + L.PORT_GAP, y = hall.south + L.PORT_OUT },
    },
  }
  return o
end

return Layout
