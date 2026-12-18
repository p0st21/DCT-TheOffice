-- A second Ops screen in the office: where its parts go and where it fits. Pure: no game objects.
--
-- The game's own screen (BP_DCT_OpsScreen, a level actor) can't be copied: a second one takes the hall's keyboards and
-- hubs on BeginPlay and moves them to itself. So the office gets only the screen: its frame mesh and the game's live
-- display widget, hung on the wall. Looking at it and pressing E opens the Agent Console, as at the hall's screen.
--
-- Measured on the hall's screen (2026-12-18), local +X = the way the screen faces, the actor 9 cm off the wall:
--   frame mesh at 0, 0, 0, its box x -9..1, y -201..201, z -118..116 (the middle 180 above the floor, so its bottom edge
--   is 62 cm up), display widget at 0.6, 0, 0 scaled 0.4 (960 x 540 px).
local Ops = {}

Ops.WIDTH = 402            -- of the frame
Ops.WALL_GAP = 9           -- from the wall to the actor
Ops.HEIGHT = 180           -- of the actor above the floor
Ops.DEPTH = 30             -- kept clear from the wall: the screen hangs 62 cm up, nothing tall may stand under it
Ops.SIDE = 25              -- kept clear on each side
Ops.FACE = { x = 1, y1 = -201, y2 = 201, z1 = -118, z2 = 116 }   -- the screen's front, relative to the actor
Ops.REACH = 400            -- how far away looking at it and pressing E works (the game's interaction distance)
Ops.SCALES = { 1, 0.75 }   -- full size first; smaller if no wall is long enough

local function rot(x, y, yaw)
  local r = math.rad(yaw)
  local c, s = math.floor(math.cos(r) + 0.5), math.floor(math.sin(r) + 0.5)   -- yaw: a multiple of 90
  return x * c - y * s, x * s + y * c
end

-- o = { x, y, z (floor), yaw, scale }: x, y the actor's place against the wall. Returns the parts in world
-- coordinates: { part = "frame" | "display", x, y, z, yaw, scale }. The screen's middle stays 180 cm up at any size.
function Ops.parts(o)
  local s = o.scale or 1
  local function at(part, lx, ly, lz)
    local dx, dy = rot(lx * s, ly * s, o.yaw)
    return { part = part, x = o.x + dx, y = o.y + dy, z = o.z + lz, yaw = o.yaw, scale = s }
  end
  return { at("frame", 0, 0, Ops.HEIGHT), at("display", 0.6, 0, Ops.HEIGHT) }
end

-- Is the player looking at the screen? cam: the camera's place {x, y, z}, dir: where it looks (unit vector),
-- o: the screen as for Ops.parts. True and the distance if the view ray meets its front within reach.
function Ops.looking_at(o, cam, dir)
  local s = o.scale or 1
  local r = math.rad(o.yaw)
  local nx, ny = math.cos(r), math.sin(r)                -- the way the screen faces
  local den = dir.x * nx + dir.y * ny
  if den > -0.05 then return false end                   -- looking away from it, or along it
  local cx, cy, cz = o.x + nx * Ops.FACE.x * s, o.y + ny * Ops.FACE.x * s, o.z + Ops.HEIGHT
  local t = ((cx - cam.x) * nx + (cy - cam.y) * ny) / den
  if t < 0 or t > Ops.REACH then return false end
  local hx, hy, hz = cam.x + dir.x * t, cam.y + dir.y * t, cam.z + dir.z * t
  local u = (hx - cx) * -ny + (hy - cy) * nx             -- along the screen
  local v = hz - cz
  if u < Ops.FACE.y1 * s or u > Ops.FACE.y2 * s or v < Ops.FACE.z1 * s or v > Ops.FACE.z2 * s then return false end
  return true, t
end

-- The floor area the screen keeps clear: x1, y1, x2, y2.
function Ops.box(o)
  local s = o.scale or 1
  local half = Ops.WIDTH * s / 2 + Ops.SIDE
  local ax, ay = rot(-Ops.WALL_GAP, -half, o.yaw)
  local bx, by = rot(Ops.DEPTH, half, o.yaw)
  return o.x + math.min(ax, bx), o.y + math.min(ay, by), o.x + math.max(ax, bx), o.y + math.max(ay, by)
end

local function overlaps(a, b)
  return a[1] < b[3] - 0.01 and b[1] < a[3] - 0.01 and a[2] < b[4] - 0.01 and b[2] < a[4] - 0.01
end

-- Places on the walls of a room for the screen, best first: full size before smaller, then nearest the middle of its
-- wall. room = { x1, y1, x2, y2 } (inside faces of the walls), blocked = list of { x1, y1, x2, y2 } to keep clear.
-- Returns a list of { x, y, yaw, scale, score }.
function Ops.places(room, blocked)
  local out = {}
  for rank, s in ipairs(Ops.SCALES) do
    local walls = {   -- the screen faces away from its wall
      { yaw = 90,  y = room.y1 + Ops.WALL_GAP, from = room.x1, to = room.x2 },   -- south wall
      { yaw = -90, y = room.y2 - Ops.WALL_GAP, from = room.x1, to = room.x2 },   -- north
      { yaw = 0,   x = room.x1 + Ops.WALL_GAP, from = room.y1, to = room.y2 },   -- west
      { yaw = 180, x = room.x2 - Ops.WALL_GAP, from = room.y1, to = room.y2 },   -- east
    }
    for _, w in ipairs(walls) do
      local mid = (w.from + w.to) / 2
      for c = w.from, w.to, 25 do
        local o = { x = w.x or c, y = w.y or c, yaw = w.yaw, scale = s }
        local x1, y1, x2, y2 = Ops.box(o)
        if x1 >= room.x1 - 0.01 and x2 <= room.x2 + 0.01 and y1 >= room.y1 - 0.01 and y2 <= room.y2 + 0.01 then
          local free = true
          for _, b in ipairs(blocked or {}) do
            if overlaps({ x1, y1, x2, y2 }, b) then free = false; break end
          end
          if free then
            o.score = rank * 100000 + math.abs(c - mid)
            out[#out + 1] = o
          end
        end
      end
    end
  end
  table.sort(out, function(a, b) return a.score < b.score end)
  return out
end

return Ops
