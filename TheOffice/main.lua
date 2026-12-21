-- The Office: buy an office room behind the south wall of the hall in the Locations tab, with power and data ports
-- through the wall next to its door. Decoration only: the room is a place for the game's own office items.
--
-- How it works (verified in game, see CLAUDE.md "Verified game facts"):
-- - The purchase is a mark in the save's own list of XP marks (idea from the OutdoorArea mod by MajinBarx, MIT).
-- - The room is made of simple shapes and built again after every load. The game does not save it.
-- - The hall is one 3D model that can't be cut, so the doorway has a sliding door on each face; while it is open, a
--   live view of the other side shows in the opening (portal.lua). The wall's collision box is replaced by three
--   boxes around the doorway.
-- - The game's build zone and grid are stretched over the office, and its navigation mesh is told about the new
--   floor and doorway, so items can be built inside and staff can walk to them.
-- - The ports are the game's own 3-way Power distributor and Network switch, placed with the game's own build call
--   against the hall side of the wall, each with one extra output on the office side (DCT.ports.add).
--
-- Single player / host only: guests in co-op do not get the room.
local Layout = require("layout")
local Card = require("card")
local Bank = require("bank")
local Floors = require("floors")
local HR = require("hr")
local Corner = require("corner")
local Ops = require("ops")
local Portal = require("portal")
DCT.save_data()                               -- this save's own data (the Ops screen's place): start the watch

local cfg = DCT.config({ price = 2500000, price_upper = 1500000, lights = true, ports = true,
  balcony = true, hr_mood = 5, hr_unrest = 10, hr_pizza = 25, hr_poach = 25, price_ops = 250000 })
cfg.balcony = cfg.balcony ~= false                  -- with the second floor: the balcony and its door, or a closed wall
local price = math.floor(math.max(0, tonumber(cfg.price) or 2500000))
local price_upper = math.floor(math.max(0, tonumber(cfg.price_upper) or 1500000))
local price_ops = math.floor(math.max(0, tonumber(cfg.price_ops) or 250000))
local OPS_MARK = "OpsScreen"                  -- DCT.mark: the office's Ops screen is bought

-- In the save's list of XP marks: the office is bought. The marks per hall use DCT.mark, which names them
-- "Mod_TheOffice_" .. name, the same names as before: "WallPorts_" .. hall (the ports were placed in this hall),
-- "In_" .. hall (the office has been open behind this hall), "Moved_" .. hall (what was in its office has moved to a
-- bigger hall's office). This one has no name after the mod's, which DCT.mark can't write, so it stays our own.
local MARK = "Mod_TheOffice"
local UPPER_MARK = "Floor2"                    -- DCT.mark: the second floor is bought
local FLOOR = 0.6                             -- floor height of the halls
local GRID_MODE = 1                           -- EBaquPlacementMode::Grid: the ports refuse free placement

local CARPET, WALL, CEILING, TRIM = { 0.10, 0.12, 0.16 }, { 0.55, 0.55, 0.52 }, { 0.62, 0.62, 0.62 }, { 0.08, 0.08, 0.09 }
local DOOR_WOOD, FRAME, LINING, LAMP = { 0.30, 0.18, 0.09 }, { 0.36, 0.22, 0.12 }, { 0.42, 0.27, 0.15 }, { 1, 1, 0.95 }
local ARCHITRAVE, OVERLAP = 8, 1          -- width of the wooden frame around the door; it covers the opening's edge by 1 cm

local valid = DCT.valid                   -- exists and is not destroyed; safe on empty object references

local function money(n)
  local s = tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse()
  return "$" .. (s:gsub("^,", ""))
end

local function toast(text, warn)
  local ok, e = pcall(DCT.toast, text, warn and "warning" or "success")
  if not ok then DCT.warn("toast: %s", tostring(e)) end
end

-- After a load, the previous world's game state and player stay in memory for a while, and DCT.game_state() /
-- DCT.player() can return those. So both are matched to the world that is ready (as in OutdoorArea).
local ready_world, ready_at = nil, 0
DCT.on("map_loaded", function() ready_world = nil end)
DCT.on("game_ready", function(gs) ready_world, ready_at = gs:GetFullName(), os.clock() + 1 end)

local function current_game()
  if not ready_world or os.clock() < ready_at then return nil end
  for _, gs in ipairs(DCT.find_all("DCTGameState")) do
    if gs:GetFullName() == ready_world then return gs end
  end
end

local function is_local(pc)
  local ok, r = pcall(function() return pc:IsLocalPlayerController() end)
  return not ok or r == true
end

local function current_player(gs)
  local world = gs:GetWorld():GetAddress()
  for _, pc in ipairs(DCT.find_all("DCTPlayerController")) do
    local w = pc:GetWorld()
    if valid(w) and w:GetAddress() == world and is_local(pc) and valid(pc.Pawn) then return pc end
  end
end

local function is_host(gs)
  local ok, r = pcall(function() return gs:HasAuthority() end)
  if ok and type(r) == "boolean" then return r end
  return DCT.has_authority()
end

-- Marks in the save ---------------------------------------------------------------------

local function has_mark(gs, mark)
  local found = false
  gs:GetProgression().XPMarks:ForEach(function(_, e) if e:get():ToString() == mark then found = true end end)
  return found
end

local function add_mark(gs, mark)
  local list = gs:GetProgression().XPMarks
  list[list:GetArrayNum() + 1] = FName(mark)
  return has_mark(gs, mark)
end

-- Halls -------------------------------------------------------------------------------------

-- The side walls of a hall: boxes that are tall, not the floor or the ceiling.
local function side_walls(loc)
  local list = {}
  loc.Walls:ForEach(function(_, e)
    local c = e:get()
    if valid(c) then
      local p, x = c:K2_GetComponentLocation(), c:GetScaledBoxExtent()
      if x.Z > 50 then list[#list + 1] = { comp = c, x = p.X, y = p.Y, z = p.Z, hx = x.X, hy = x.Y, hz = x.Z } end
    end
  end)
  return list
end

-- The hall in use is the only one whose walls have collision. The shrunk wall keeps it on.
local function hall_in_use()
  for _, loc in ipairs(DCT.find_all("DCTLocation")) do
    local on = false
    loc.Walls:ForEach(function(_, e) local c = e:get(); if valid(c) and c:GetCollisionEnabled() ~= 0 then on = true end end)
    if on then return loc end
  end
end

local function short_name(loc) return loc:GetFullName():match("[^.]+$"):gsub("_C_%d+$", "") end

-- Layouts of every hall, by short name. The halls don't change, so they are read once, before the mod changes a wall.
local layouts = nil
local function all_layouts()
  if layouts then return layouts end
  local found = {}
  for _, loc in ipairs(DCT.find_all("DCTLocation")) do
    local inside, thick = Layout.inside(side_walls(loc))
    local L = inside and Layout.compute(inside, thick)
    if L then found[short_name(loc)] = L end
  end
  if next(found) then layouts = found end
  return found
end

-- Everything below belongs to one loaded world.
local S = {}
local function reset(world)
  S = { world = world, halls = {}, actors = {}, confirm_until = 0, confirm2_until = 0, confirm3_until = 0, confirm4_until = 0 }
end

local function hall_info(loc)
  local id = loc:GetFullName()
  local H = S.halls[id]
  if H then return H end
  local name = short_name(loc)
  local L = all_layouts()[name]
  if not L then error("no layout for " .. name, 0) end
  local south
  for _, w in ipairs(side_walls(loc)) do if w.hx > w.hy and (not south or w.y < south.y) then south = w end end
  if not south then error("no south wall in " .. name, 0) end
  H = { id = id, name = name, loc = loc, layout = L,
    south = { comp = south.comp, x = south.x, y = south.y, z = south.z, hx = south.hx, hy = south.hy, hz = south.hz } }
  S.halls[id] = H
  return H
end

-- Shapes -----------------------------------------------------------------------------------

local function class(path)
  local c = StaticFindObject(path)
  if not valid(c) then error(path .. " not found", 0) end
  return c
end

local function spawn(list, path, x, y, z, pitch, yaw)
  local a = S.world_obj:SpawnActor(class(path), { X = x, Y = y, Z = z }, { Pitch = pitch or 0, Yaw = yaw or 0, Roll = 0 })
  if not valid(a) then error("could not create " .. path, 0) end
  list[#list + 1] = a
  return a
end

-- Shapes come from the ModKit (DCT.block, DCT.shape: one material per colour). They are also kept in our own lists,
-- which hold the lights and the plaque's text too. ROOM and DOOR are their groups for DCT.blocks_clear.
local ROOM, DOOR = "room", "door"
local group_of = ROOM

-- A box from corner to corner. solid = false: no collision.
local function block(list, x1, y1, z1, x2, y2, z2, color, solid)
  local a = DCT.block(x1, y1, z1, x2, y2, z2, { color = color, solid = solid ~= false, group = group_of })
  if a then list[#list + 1] = a end
  return a
end

-- Removes the actors of a list, and the ModKit's record of the shapes of that group.
local function destroy(list, group)
  for _, a in ipairs(list or {}) do if valid(a) then a:K2_DestroyActor() end end
  if group then pcall(DCT.blocks_clear, group) end
end

-- The doorway -------------------------------------------------------------------------------
-- A 110 x 210 cm opening with a wooden frame on both faces, wooden lining through the wall and a threshold.
-- The hall's own wall stays drawn in the opening: a sliding door on each face hides it, and while the door is open a
-- live view of the other side (portal.lua) shows in the opening.

local OFFICE_FACE_GAP = 3                  -- the office's own wall in front of the hall wall's outer face

-- A wooden frame on a wall face. face: y of the face; out: +1 if it sticks out toward larger y.
local function architrave(list, d, face, out)
  local y1, y2 = face, face + 4 * out
  if y1 > y2 then y1, y2 = y2, y1 end
  local a, i = ARCHITRAVE, OVERLAP
  block(list, d.x1 - a + i, y1, d.z1, d.x1 + i, y2, d.height + i, FRAME, false)
  block(list, d.x2 - i, y1, d.z1, d.x2 + a - i, y2, d.height + i, FRAME, false)
  block(list, d.x1 - a + i, y1, d.height - i, d.x2 + a - i, y2, d.height + a - i, FRAME, false)
end

-- A door leaf in front of a wall face, with a handle on the viewer's right. No collision: it can be walked through.
local function leaf(list, d, face, out)
  local y1, y2 = face, face + 2 * out
  if y1 > y2 then y1, y2 = y2, y1 end
  block(list, d.x1, y1, d.z1, d.x2, y2, d.height, DOOR_WOOD, false)
  local hx = out > 0 and d.x2 - 15 or d.x1 + 5             -- the viewer's right: +X from the hall, -X from the office
  local hy1, hy2 = face + 2 * out, face + 6 * out
  if hy1 > hy2 then hy1, hy2 = hy2, hy1 end
  block(list, hx, hy1, d.z1 + 100, hx + 10, hy2, d.z1 + 104, { 0.75, 0.75, 0.75 }, false)
end

-- Components the hall-side camera leaves out: every hall's model and the level's ground. They lie between the
-- player in the hall and the office.
local function hall_models()
  local list = {}
  for _, loc in ipairs(DCT.find_all("DCTLocation")) do if valid(loc.Shell) then list[#list + 1] = loc.Shell end end
  for _, c in ipairs(DCT.find_all("StaticMeshComponent")) do
    local ok, owner = pcall(function() return c:GetOwner():GetFName():ToString() end)
    if ok and owner == "floor_0" then list[#list + 1] = c end
  end
  return list
end

-- One doorway through the hall's south wall: d is the office door or the upper door to the balcony.
-- Its live views are added to S.views.
local function build_doorway(L, d)
  local list = S.actors
  local office_face = L.wall_outer - OFFICE_FACE_GAP
  -- Lining through the wall, and a threshold. Upstairs the threshold is as thick as the floor slab: it is the floor
  -- from the office to the balcony.
  local sill = d.z1 > FLOOR + 1 and d.z1 - (Layout.UPPER - Layout.ROOM_HEIGHT) or d.z1
  block(list, d.x1 - 3, office_face, d.z1, d.x1, L.wall_inner, d.height, LINING, false)
  block(list, d.x2, office_face, d.z1, d.x2 + 3, L.wall_inner, d.height, LINING, false)
  block(list, d.x1 - 3, office_face, d.height, d.x2 + 3, L.wall_inner, d.height + 3, LINING, false)
  block(list, d.x1, office_face, sill, d.x2, L.wall_inner, d.z1 + 0.8, LINING, sill < d.z1)
  architrave(list, d, L.wall_inner, 1)
  architrave(list, d, office_face, -1)
  -- The sliding doors are made after the room: they move.
  S.slide_pending = S.slide_pending or {}
  S.slide_pending[#S.slide_pending + 1] = d
  -- The live views lie just behind the doors' leaves, so they only show while the door is open. With no leaf of
  -- their own: while a view's camera rests, its panel is hidden and the opening shows the hall's wall.
  local door = { x1 = d.x1, x2 = d.x2, z1 = d.z1, z2 = d.height }
  local ok, e = pcall(function()
    local views = {
      -- From the hall: the panel just in front of the hall's wall; the cut just behind that wall's face.
      Portal.create({ world = S.world_obj, door = door, side = 1, plane = L.wall_inner + 2, cut = L.wall_inner - 0.5,
        view = 2000, hide = hall_models(), list = list, pixels = 1024 }),
      -- From the office: the hall model is what we want to see, so only its outer face is cut away.
      Portal.create({ world = S.world_obj, door = door, side = -1, plane = office_face - 1, cut = L.wall_outer + 1,
        view = 6000, list = list, pixels = 1024 }),
    }
    S.views = S.views or {}
    for _, v in ipairs(views) do S.views[#S.views + 1] = v end
  end)
  if not ok then DCT.warn("no live view: %s", tostring(e)) end
end

-- Signs ------------------------------------------------------------------------------------------
-- An "OFFICE" plaque above the door on the hall side, and a power and a data symbol above the wall sockets on both
-- faces of the wall (the sockets sit 35 cm up, straight through the wall). Drawn from boxes; no collision.

local SIGN_DARK, SIGN_TEXT = { 0.08, 0.08, 0.09 }, { R = 235, G = 225, B = 200, A = 255 }
local POWER_YELLOW, DATA_GREEN = { 1.0, 0.78, 0.05 }, { 0.05, 0.62, 0.42 }
local INK_DARK, INK_WHITE = { 0.05, 0.05, 0.05 }, { 0.95, 0.95, 0.95 }
local SYMBOL_HEIGHT = 56                  -- middle of a symbol above the floor; the plates are 13 x 13 cm

-- A box sx long (along x before turning), sz high and sy thick, its middle at x, y, z, turned by pitch in the wall.
local function bar(list, x, y, z, sx, sy, sz, pitch, color)
  local a = DCT.shape("Cube", { x, y, z }, { sx, sy, sz },
    { color = color, solid = false, group = ROOM, rot = pitch and pitch ~= 0 and { pitch = pitch } or nil })
  list[#list + 1] = a
  return a
end

-- One wall face: y of the face, out = +1 if it is seen from larger y (the hall), -1 from the office.
local function face_of(y, out)
  return { y = y, out = out, right = out > 0 and -1 or 1 }   -- right: the viewer's right, in world x
end

-- A stroke on a wall face from (u1, v1) to (u2, v2): u to the viewer's right, v up, around (cx, cz).
local function stroke(list, f, cx, cz, u1, v1, u2, v2, w, color)
  local x1, x2, z1, z2 = cx + f.right * u1, cx + f.right * u2, cz + v1, cz + v2
  if x2 < x1 then x1, x2, z1, z2 = x2, x1, z2, z1 end
  local dx, dz = x2 - x1, z2 - z1
  bar(list, (x1 + x2) / 2, f.y + 1.4 * f.out, (z1 + z2) / 2, math.sqrt(dx * dx + dz * dz) + w * 0.6, 1, w,
    math.deg(math.atan(dz, dx)), color)
end

local function power_symbol(list, f, x, z)
  bar(list, x, f.y + 0.6 * f.out, z, 13, 1.2, 13, 0, POWER_YELLOW)
  stroke(list, f, x, z, 2.2, 4.8, -1.4, 0.2, 1.6, INK_DARK)          -- a lightning bolt in three strokes
  stroke(list, f, x, z, -1.4, 0.2, 1.4, 0.2, 1.6, INK_DARK)
  stroke(list, f, x, z, 1.4, 0.2, -2.2, -4.8, 1.6, INK_DARK)
end

local function data_symbol(list, f, x, z)
  local y = f.y + 1.4 * f.out
  bar(list, x, f.y + 0.6 * f.out, z, 13, 1.2, 13, 0, DATA_GREEN)
  bar(list, x, y, z + 3.2, 4.4, 1, 3.2, 0, INK_WHITE)               -- a network: one box linked to two below
  bar(list, x, y, z + 0.4, 0.9, 1, 2.6, 0, INK_WHITE)
  bar(list, x, y, z - 0.9, 7.4, 1, 0.9, 0, INK_WHITE)
  for _, s in ipairs({ -1, 1 }) do
    bar(list, x + 3.3 * s, y, z - 2.0, 0.9, 1, 1.6, 0, INK_WHITE)
    bar(list, x + 3.3 * s, y, z - 4.0, 3.6, 1, 2.8, 0, INK_WHITE)
  end
end

local function plaque(list, f, x, z, text)
  bar(list, x, f.y + 1 * f.out, z, 70, 2, 20, 0, SIGN_DARK)
  local a = spawn(list, "/Script/Engine.TextRenderActor", x, f.y + 2.2 * f.out, z, 0, f.out > 0 and 90 or -90)
  local t = a.TextRender
  t:SetText(FText(text))
  t:SetHorizontalAlignment(1)
  t:SetVerticalAlignment(1)
  t:SetWorldSize(13)
  t:SetTextRenderColor(SIGN_TEXT)
end

local function build_signs(L, two)
  local list, d = S.actors, L.door
  local hall, office = face_of(L.wall_inner, 1), face_of(L.wall_outer - OFFICE_FACE_GAP, -1)
  plaque(list, hall, d.x, d.height + ARCHITRAVE + 18, "OFFICE")
  if cfg.ports then
    for _, port in ipairs(L.ports) do
      local draw = port.name:find("Power") and power_symbol or data_symbol
      for _, f in ipairs({ hall, office }) do draw(list, f, port.x, FLOOR + SYMBOL_HEIGHT) end
      if two then draw(list, office, port.x, Layout.UPPER + SYMBOL_HEIGHT) end   -- the upstairs socket: office side only
    end
  end
end

-- The room ------------------------------------------------------------------------------------

-- A wall along y, x1..x2 thick, from y ya to yb and z za to zb, with openings { y1, y2, z1, z2 } left open.
local function wall_y(list, x1, x2, ya, yb, za, zb, openings, color)
  table.sort(openings, function(a, b) return a.y1 < b.y1 end)
  local y = ya
  for _, op in ipairs(openings) do
    block(list, x1, y, za, x2, op.y1, zb, color)
    if op.z1 > za then block(list, x1, op.y1, za, x2, op.y2, op.z1, color) end
    block(list, x1, op.y1, op.z2, x2, op.y2, zb, color)
    y = op.y2
  end
  block(list, x1, y, za, x2, yb, zb, color)
end

-- A lamp about every 4.5 m each way under the ceiling at `top`: shadowed lights are dear, so a big office gets 8,
-- not 20.
local function lamps(list, r, top)
  local w, depth = r.x2 - r.x1, r.y2 - r.y1
  local n = math.max(1, math.floor(w / 450 + 0.5))
  local rows = math.max(2, math.floor(depth / 450 + 0.5))
  for i = 1, n do
    for j = 1, rows do
      local x, y = r.x1 + w * (i - 0.5) / n, r.y1 + depth * (j - 0.5) / rows
      block(list, x - 60, y - 30, top - 3, x + 60, y + 30, top, LAMP, false)
      if cfg.lights then
        local c = spawn(list, "/Script/Engine.PointLight", x, y, top - 40).PointLightComponent
        c:SetMobility(2)
        c:SetCastShadows(true)                               -- so the walls keep the light out of the hall
        c:SetAttenuationRadius(450)
        c:SetIntensity(9000)
      end
    end
  end
end

-- The stairwell on the west side of the office: two storeys high, the steps rising south from the hall's wall.
local function build_stairs(L)
  local list, U, t = S.actors, L.upper, Layout.WALL
  local s, top = U.stairs, U.height
  local x1, x2, y1, y2 = s.x1, s.x2, s.y1, s.y2
  block(list, x1 - t, y1 - t, FLOOR - 20, x2, y2 + t, FLOOR, CARPET)
  block(list, x1 - t, y1 - t, FLOOR, x1, y2 + t, top, WALL)             -- west
  block(list, x1, y1 - t, FLOOR, x2, y1, top, WALL)                     -- south
  block(list, x1, y2, FLOOR, x2, y2 + t, top, WALL)                     -- north, against the hall's wall
  block(list, x1 - t, y1 - t, top, x2, y2 + t, top + t, CEILING)
  for _, st in ipairs(s.steps) do                                      -- solid down to the floor: no gaps below
    block(list, x1, st.y1, FLOOR, x2, st.y2, st.top, LINING)
    block(list, x1, st.y2 - 3, st.top, x2, st.y2, st.top + 0.5, FRAME, false)   -- a darker edge where the foot lands
  end
  block(list, x1, y1, FLOOR, x2, s.head, U.z, LINING)                   -- the landing at the head
  if cfg.lights then
    local c = spawn(list, "/Script/Engine.PointLight", (x1 + x2) / 2, (y1 + y2) / 2, top - 40).PointLightComponent
    c:SetMobility(2)
    c:SetCastShadows(true)
    c:SetAttenuationRadius(500)
    c:SetIntensity(7000)
  end
  block(list, (x1 + x2) / 2 - 30, (y1 + y2) / 2 - 30, top - 3, (x1 + x2) / 2 + 30, (y1 + y2) / 2 + 30, top, LAMP, false)
end

-- The balcony on the hall side of the wall, in front of the upper door: a wooden deck with a railing.
local function build_balcony(L)
  local list, U = S.actors, L.upper
  local b, z = U.balcony, U.z
  block(list, b.x1, b.y1, z - 25, b.x2, b.y2, z, LINING)
  -- Two corbels against the wall carry it.
  for _, x in ipairs({ b.x1 + 30, b.x2 - 30 }) do block(list, x - 10, b.y1, z - 85, x + 10, b.y1 + 40, z - 25, FRAME) end
  -- The railing: a top rail on posts, and a clear wall behind it so nobody falls off.
  local h = 100
  local sides = { { b.x1, b.y2 - 5, b.x2, b.y2 } }                     -- along the hall
  if b.x1 > L.hall.west + 1 then sides[#sides + 1] = { b.x1, b.y1, b.x1 + 5, b.y2 } end
  sides[#sides + 1] = { b.x2 - 5, b.y1, b.x2, b.y2 }
  for _, sd in ipairs(sides) do
    block(list, sd[1], sd[2], z + h - 5, sd[3], sd[4], z + h, FRAME, false)
    block(list, sd[1], sd[2], z + 10, sd[3], sd[4], z + 14, FRAME, false)
    local along_x = sd[3] - sd[1] > sd[4] - sd[2]
    local len = along_x and sd[3] - sd[1] or sd[4] - sd[2]
    local n = math.max(1, math.floor(len / 100 + 0.5))
    for i = 0, n do
      local f = i / n
      local px = along_x and sd[1] + f * (len - 5) or sd[1]
      local py = along_x and sd[2] or sd[2] + f * (len - 5)
      block(list, px, py, z, px + 5, py + 5, z + h - 5, FRAME, false)
    end
    local a = DCT.block(sd[1], sd[2], z, sd[3], sd[4], z + h, { hidden = true, group = ROOM })
    if a then list[#list + 1] = a end
  end
end

-- The sliding door ------------------------------------------------------------------------------
-- A leaf on each face of the doorway, in front of the frame and of the live view's panel, under a rail. Both run west
-- along the wall together (east of the door stand the wall ports) while somebody is near, on that door's floor.
local SLIDE_GAP = 4                       -- the leaf covers the frame by this much on each side
local function build_sliding_door(L, d)
  local list = S.actors
  local x1, x2 = d.x1 - SLIDE_GAP, d.x2 + SLIDE_GAP
  local run = (x2 - x1) + 4
  local parts = {}
  local function part(ax1, ay1, az1, ax2, ay2, az2, color)
    local a = DCT.block(ax1, ay1, az1, ax2, ay2, az2, { color = color, solid = false, group = ROOM })
    if a then list[#list + 1] = a; parts[#parts + 1] = a end
  end
  -- face: y of the wall face; out: +1 toward the hall (larger y), -1 toward the office.
  for _, f in ipairs({ { L.wall_inner, 1 }, { L.wall_outer - OFFICE_FACE_GAP, -1 } }) do
    local face, out = f[1], f[2]
    local function y(a, b) return math.min(face + a * out, face + b * out), math.max(face + a * out, face + b * out) end
    local ry1, ry2 = y(0, 9)
    block(list, x1 - run, ry1, d.height + ARCHITRAVE, x2 + 4, ry2, d.height + ARCHITRAVE + 5, TRIM, false)   -- the rail
    local ly1, ly2 = y(5, 8)
    part(x1, ly1, d.z1 + 0.5, x2, ly2, d.height + ARCHITRAVE - 1, DOOR_WOOD)
    local py1, py2 = y(8, 11)
    part(x2 - 14, py1, d.z1 + 85, x2 - 10, py2, d.z1 + 125, { 0.75, 0.75, 0.75 })   -- the pull, at the leading edge
  end
  if #parts == 0 then error("no door leaf", 0) end
  local near = { d.x1 - 150, L.wall_outer - 250, d.x2 + 150, L.wall_inner + 250 }
  local handle = DCT.door(parts, { slide = { -run, 0, 0 }, seconds = 1.2, near = near })
  -- Who opens it: anybody in front of it, at its height (the doors of both floors lie one above the other).
  S.slides = S.slides or {}
  S.slides[#S.slides + 1] = { handle = handle, near = near, z1 = d.z1 - 20, z2 = d.z1 + 230 }
end

local function remove_slides()
  for _, s in ipairs(S.slides or {}) do pcall(s.handle.remove) end
  S.slides, S.slide_pending = nil, nil
end

-- Opens a sliding door while a pawn (a player or staff) stands near it at its height; else closes it.
local function drive_slides()
  if not S.slides then return end
  local pawns = {}
  for _, a in ipairs(DCT.find_all("Pawn") or {}) do
    local ok, q = pcall(function() return a:K2_GetActorLocation() end)
    if ok and q then pawns[#pawns + 1] = q end
  end
  for _, s in ipairs(S.slides) do
    local n, open = s.near, false
    for _, q in ipairs(pawns) do
      if q.X > n[1] and q.X < n[3] and q.Y > n[2] and q.Y < n[4] and q.Z > s.z1 and q.Z < s.z2 then open = true; break end
    end
    if s.open ~= open then s.open = open; s.handle.open(open) end
  end
end

-- two: with the second floor and its stairs; balcony: with it also the balcony and the door out to it.
local function build_room(L, two, balcony)
  local list, r, d, t = S.actors, L.room, L.door, Layout.WALL
  local U = L.upper
  balcony = two and balcony
  local top = two and U.height or r.height                  -- top of the office's walls
  S.views, S.slide_pending = nil, nil
  -- Not movable: in co-op the game sends positions relative to a movable floor (see OutdoorArea).
  -- It reaches through the doorway to the hall's wall face.
  local floor = block(list, r.x1 - t, r.y1 - t, FLOOR - 20, r.x2 + t, L.wall_inner, FLOOR, CARPET)
  floor.StaticMeshComponent:SetMobility(1)
  if two then
    block(list, r.x1 - t, r.y1 - t, r.height, r.x2 + t, r.y2, U.z - 1, CEILING)   -- the slab between the floors
    block(list, r.x1 - t, r.y1 - t, U.z - 1, r.x2 + t, r.y2, U.z, CARPET)        -- carpet on it
    block(list, r.x1 - t, r.y1 - t, U.height, r.x2 + t, r.y2, U.height + t, CEILING)
  else
    block(list, r.x1 - t, r.y1 - t, r.height, r.x2 + t, r.y2, r.height + t, CEILING)
  end
  -- West: with the second floor, an opening to the stairwell on each floor.
  local openings = {}
  if two then
    local s = U.stairs
    openings = { { y1 = s.low.y1, y2 = s.low.y2, z1 = FLOOR, z2 = FLOOR + Layout.DOOR_HEIGHT },
      { y1 = s.high.y1, y2 = s.high.y2, z1 = U.z, z2 = U.z + Layout.DOOR_HEIGHT } }
  end
  wall_y(list, r.x1 - t, r.x1, r.y1 - t, r.y2, FLOOR, top, openings, WALL)
  block(list, r.x2, r.y1 - t, FLOOR, r.x2 + t, r.y2, top, WALL)          -- east
  block(list, r.x1, r.y1 - t, FLOOR, r.x2, r.y1, top, WALL)              -- south (back)
  -- North: the office's own face of the hall wall, with the doorway (and the upper door) left open.
  local y1, y2 = r.y2 - 3, r.y2
  block(list, r.x1, y1, FLOOR, d.x1, y2, top, WALL)
  block(list, d.x2, y1, FLOOR, r.x2, y2, top, WALL)
  if balcony then
    block(list, d.x1, y1, d.height, d.x2, y2, U.door.z1, WALL)
    block(list, d.x1, y1, U.door.height, d.x2, y2, top, WALL)
  else
    block(list, d.x1, y1, d.height, d.x2, y2, top, WALL)
  end
  -- Skirting on the back and side walls, on each floor (not across the openings).
  for _, z in ipairs(two and { FLOOR, U.z } or { FLOOR }) do
    block(list, r.x1, r.y1, z, r.x2, r.y1 + 2, z + 10, TRIM, false)
    block(list, r.x2 - 2, r.y1, z, r.x2, r.y2 - 3, z + 10, TRIM, false)
    local cut = two and (z == FLOOR and U.stairs.low or U.stairs.high)
    if cut then
      block(list, r.x1, r.y1, z, r.x1 + 2, cut.y1, z + 10, TRIM, false)
      block(list, r.x1, cut.y2, z, r.x1 + 2, r.y2 - 3, z + 10, TRIM, false)
    else
      block(list, r.x1, r.y1, z, r.x1 + 2, r.y2 - 3, z + 10, TRIM, false)
    end
  end
  lamps(list, r, r.height)
  build_doorway(L, d)
  if two then
    lamps(list, r, U.height)
    build_stairs(L)
    if balcony then
      build_balcony(L)
      build_doorway(L, U.door)
    end
  end
  local ok, e = pcall(build_signs, L, two)
  if not ok then DCT.warn("signs: %s", tostring(e)) end
  -- The sliding doors, last: they move along the wall.
  for _, dw in ipairs(S.slide_pending or {}) do build_sliding_door(L, dw) end
  S.slide_pending = nil
end

-- Before the purchase: a closed door on the hall side.
local function build_door(L)
  local list = {}
  group_of = DOOR
  local ok, e = pcall(function()
    architrave(list, L.door, L.wall_inner, 1)
    leaf(list, L.door, L.wall_inner, 1)
  end)
  group_of = ROOM
  if not ok then destroy(list, DOOR); error(e, 0) end
  return list
end

local function show_door(H, on)
  if S.door and (not on or S.door.hall ~= H) then destroy(S.door.list, DOOR); S.door = nil end
  if not on or S.door or S.no_door then return end
  local ok, r = pcall(build_door, H.layout)
  if ok then S.door = { hall = H, list = r } else S.no_door = true; DCT.warn("no door: %s", tostring(r)) end
end

-- The doorway in the hall's collision -----------------------------------------------------------

local function wall_box(loc, like, x1, x2, y, hy, z1, z2)
  if x2 - x1 < 1 or z2 - z1 < 1 then return end
  local o = loc:K2_GetActorLocation()
  local at = { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Scale3D = { X = 1, Y = 1, Z = 1 },
    Translation = { X = (x1 + x2) / 2 - o.X, Y = y - o.Y, Z = (z1 + z2) / 2 - o.Z } }
  local c = loc:AddComponentByClass(class("/Script/Engine.BoxComponent"), false, at, false)
  if not valid(c) then error("could not create a wall part", 0) end
  c:SetBoxExtent({ X = (x2 - x1) / 2, Y = hy, Z = (z2 - z1) / 2 }, true)
  c:SetCollisionObjectType(like:GetCollisionObjectType())
  for ch = 0, 31 do c:SetCollisionResponseToChannel(ch, like:GetCollisionResponseToChannel(ch)) end
  c:SetCollisionEnabled(3)
  return c
end

-- A strip inside each edge of the doorway that only the navigation mesh sees, so staff paths keep clear of the
-- frame. The mesh counts what blocks pawns or vehicles; these block vehicles only, and nothing in the game is one.
local function nav_strip(loc, x1, x2, y, hy, z1, z2)
  local o = loc:K2_GetActorLocation()
  local at = { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Scale3D = { X = 1, Y = 1, Z = 1 },
    Translation = { X = (x1 + x2) / 2 - o.X, Y = y - o.Y, Z = (z1 + z2) / 2 - o.Z } }
  local c = loc:AddComponentByClass(class("/Script/Engine.BoxComponent"), false, at, false)
  if not valid(c) then error("could not create a doorway strip", 0) end
  c:SetBoxExtent({ X = (x2 - x1) / 2, Y = hy, Z = (z2 - z1) / 2 }, true)
  c:SetCollisionObjectType(6)                               -- a vehicle too, so the game's own sweeps skip it
  c:SetCollisionResponseToAllChannels(0)
  c:SetCollisionResponseToChannel(6, 2)                     -- ECC_Vehicle: block
  c:SetCollisionEnabled(1)
  return c
end

local function drop_parts(H)
  for _, c in ipairs(H.parts or {}) do pcall(function() c:SetCollisionEnabled(0); c:K2_DestroyComponent(c) end) end
  for _, c in ipairs(H.strips or {}) do pcall(function() c:SetCollisionEnabled(0); c:K2_DestroyComponent(c) end) end
  H.parts, H.strips, H.parts_two = nil, nil, nil
end

-- Boxes around the doorway (and the upper door, with the second floor) take over from the south wall. The game may
-- switch the wall of the hall in use on again at any time, so it stays on, but shrunk to a sliver away from the
-- doorway.
local function open_wall(H, two)
  local w, d = H.south, H.layout.door
  if H.parts and H.parts_two ~= two then drop_parts(H) end
  if not H.parts then
    if w.x > d.x1 - 1 and w.x < d.x2 + 1 then error("the middle of the wall is in the doorway", 0) end
    local bottom, top = w.z - w.hz, w.z + w.hz
    H.parts = {
      wall_box(H.loc, w.comp, w.x - w.hx, d.x1, w.y, w.hy, bottom, top),
      wall_box(H.loc, w.comp, d.x2, w.x + w.hx, w.y, w.hy, bottom, top),
    }
    -- Deeper than the wall by 25 cm on each side, so paths go straight through, not across a corner.
    local inset, hy = Layout.NAV_INSET, w.hy + 25
    H.strips = {
      nav_strip(H.loc, d.x1, d.x1 + inset, w.y, hy, 0, d.height),
      nav_strip(H.loc, d.x2 - inset, d.x2, w.y, hy, 0, d.height),
    }
    if two then
      local u = H.layout.upper.door
      H.parts[3] = wall_box(H.loc, w.comp, d.x1, d.x2, w.y, w.hy, d.height, u.z1)
      H.parts[4] = wall_box(H.loc, w.comp, d.x1, d.x2, w.y, w.hy, u.height, top)
    else
      H.parts[3] = wall_box(H.loc, w.comp, d.x1, d.x2, w.y, w.hy, d.height, top)
    end
    H.parts_two = two
  end
  local changed = false
  for _, c in ipairs(H.parts) do if valid(c) and c:GetCollisionEnabled() == 0 then c:SetCollisionEnabled(3); changed = true end end
  for _, c in ipairs(H.strips) do if valid(c) and c:GetCollisionEnabled() == 0 then c:SetCollisionEnabled(1); changed = true end end
  if w.comp:GetScaledBoxExtent().X > 2 then w.comp:SetBoxExtent({ X = 1, Y = w.hy, Z = 1 }, true); changed = true end
  return changed
end

local function close_wall(H)
  if valid(H.south.comp) then H.south.comp:SetBoxExtent({ X = H.south.hx, Y = H.south.hy, Z = H.south.hz }, true) end
  for _, c in ipairs(H.parts or {}) do if valid(c) then c:SetCollisionEnabled(0) end end
  for _, c in ipairs(H.strips or {}) do if valid(c) then c:SetCollisionEnabled(0) end end
end

-- Build zone, grid and navigation ---------------------------------------------------------------

local function zone_boxes()
  local list = {}
  for _, cn in ipairs({ "BaquBuildZone", "BaquBuildGrid" }) do
    for _, a in ipairs(DCT.find_all(cn)) do if valid(a) and valid(a.Area) then list[#list + 1] = a.Area end end
  end
  return list
end

-- to = true: stretch the boxes south over the office; false: back to the hall. Only boxes whose south edge is
-- where we expect are changed. Returns true if one was changed.
local function stretch_zone(L, to)
  local changed = false
  for _, box in ipairs(zone_boxes()) do
    local p, e, s = box:K2_GetComponentLocation(), box:GetScaledBoxExtent(), box:K2_GetComponentScale()
    local south = p.Y - e.Y
    local from_edge, to_edge = L.wall_inner, L.wall_inner - L.extend
    if not to then from_edge, to_edge = to_edge, from_edge end
    if math.abs(south - from_edge) < 1 then
      local half = (p.Y + e.Y - to_edge) / 2
      box:SetBoxExtent({ X = e.X / s.X, Y = half / s.Y, Z = e.Z / s.Z }, true)
      box:K2_SetWorldLocation({ X = p.X, Y = to_edge + half, Z = p.Z }, false, {}, false)
      changed = true
    elseif to and math.abs(south - to_edge) >= 1 and not S.zone_warned then
      S.zone_warned = true
      DCT.warn("build zone ends at y %.0f, expected %.0f: left as it is", south, from_edge)
    end
  end
  return changed
end

-- The build zone and grid reach only as high as the hall in use (Garage 400, measured; Datacenter 900): with the second
-- floor (320) the office needs them up to its top, or tall things upstairs are refused. top: raise to at least this;
-- nil: back to what they were. Only raised, never lowered, so a taller hall keeps its own.
local function zone_top(top)
  local changed = false
  S.zone_z = S.zone_z or {}
  for _, box in ipairs(zone_boxes()) do
    local key = box:GetAddress()
    local p, e, s = box:K2_GetComponentLocation(), box:GetScaledBoxExtent(), box:K2_GetComponentScale()
    local bottom, now = p.Z - e.Z, p.Z + e.Z
    local want = nil
    if top and now < top - 1 then
      S.zone_z[key] = S.zone_z[key] or { was = now, set = top }
      S.zone_z[key].set = top
      want = top
    elseif not top and S.zone_z[key] then
      if math.abs(now - S.zone_z[key].set) < 1 then want = S.zone_z[key].was end   -- untouched by the game since
      S.zone_z[key] = nil
    end
    if want then
      local half = (want - bottom) / 2
      box:SetBoxExtent({ X = e.X / s.X, Y = e.Y / s.Y, Z = half / s.Z }, true)
      box:K2_SetWorldLocation({ X = p.X, Y = p.Y, Z = bottom + half }, false, {}, false)
      changed = true
    end
  end
  return changed
end

-- The navigation mesh is rebuilt while playing, but only where the game says something changed. Switching
-- collision off and on again says so (UE4SS can't reach the navigation system's own functions).
local function refresh_nav(H)
  local comps = { H.south.comp }
  for _, c in ipairs(H.parts or {}) do comps[#comps + 1] = c end
  for _, c in ipairs(H.strips or {}) do comps[#comps + 1] = c end
  for _, a in ipairs(S.actors) do pcall(function() comps[#comps + 1] = a.StaticMeshComponent end) end
  local n = 0
  for _, c in ipairs(comps) do
    pcall(function()
      local was = c:GetCollisionEnabled()
      if was ~= 0 then c:SetCollisionEnabled(0); c:SetCollisionEnabled(was); n = n + 1 end
    end)
  end
  return n
end

-- Staff only set off for a desk if their way stays inside the hall's area (DCTLocation.Size), and only walk where the
-- level's navigation bounds reach (NavMeshBounds_Staff ends at y -2050). DCT.staff_area stretches both over the
-- office and puts them back on nil. The hall's area grows north as well as south (it can't grow one way only); north
-- of the hall there is no floor and the wall is closed, so nobody goes there. Not saved: asked again after every load.
-- With the second floor the area takes in the stairwell, and the navigation bounds (z -100..400 in the level) are
-- made taller so the upper floor gets a navigation mesh: DCT.staff_area only stretches them sideways, keeping our
-- height, and puts the level's own height back with the rest. Returns true when the area was asked for anew.
local NAV_HEADROOM = 250                    -- above the upper floor: the staff are 160 cm tall to the navigation mesh

local function raise_nav(top)
  local v = DCT.find_all("NavMeshBoundsVolume")[1]
  local ns = DCT.find_all("NavigationSystemV1")[1]
  if not (valid(v) and valid(ns)) then return false end
  local o, e = {}, {}
  v:GetActorBounds(false, o, e, false)
  local bottom, now = o.Z - e.Z, o.Z + e.Z
  if now >= top - 1 then return false end
  local s, p = v:GetActorScale3D(), v:K2_GetActorLocation()
  v.RootComponent:SetMobility(2)
  v:SetActorScale3D({ X = s.X, Y = s.Y, Z = s.Z * (top - bottom) / (2 * e.Z) })
  v:K2_SetActorLocation({ X = p.X, Y = p.Y, Z = p.Z + (top - now) / 2 }, false, {}, false)
  ns:OnNavigationBoundsUpdated(v)
  return true
end

local function set_staff_area(H, two)
  if not H then
    if S.area then S.area = nil; DCT.staff_area(nil) end
    return false
  end
  local key = H.id .. (two and "+2" or "")
  if S.area == key then return false end
  local r = H.layout.room
  DCT.staff_area(two and H.layout.upper.area or { r.x1, r.y1, r.x2, r.y2 })
  if two and raise_nav(H.layout.upper.z + NAV_HEADROOM) then DCT.log("navigation bounds raised for the upper floor") end
  S.area = key
  return true
end

-- Wall ports ----------------------------------------------------------------------------------------

-- What of a port stays visible: its input on the hall's wall and the added output on the office's wall.
local PORT_BODY = { ArtMesh = true, StatusLed = true, StatusText = true, ScreenBezel = true, Screen = true,
  Strip = true, Stripe = true, StackCollar = true }

local OWN_OUTPUTS = 3                         -- of a 3-way distributor or switch; ours come after them

local function yaw_of(c, yaw) c:K2_SetWorldRotation({ Pitch = 0, Yaw = yaw, Roll = 0 }, false, {}, false) end

-- Hides the box, moves its input onto the hall's wall facing the hall, hides its own outputs and turns the
-- office-side output to face the office. Nothing of this is saved, so it runs again after every load.
local function dress_port(actor, port)
  local root = actor:K2_GetRootComponent()
  for i = 0, root:GetNumChildrenComponents() - 1 do
    local c = root:GetChildComponent(i)
    if valid(c) and PORT_BODY[c:GetFName():ToString()] then
      c:SetVisibility(false, true)
      pcall(function() c:SetCollisionEnabled(0) end)
    end
  end
  actor.OutletPorts:ForEach(function(k, v)
    local out = v:get()
    if k <= OWN_OUTPUTS then                                -- the box's own outputs: hidden and not pluggable
      out:SetVisibility(false, true)
      for j = 0, out:GetNumChildrenComponents() - 1 do pcall(function() out:GetChildComponent(j):SetCollisionEnabled(0) end) end
    else
      yaw_of(out, -90)
    end
  end)
  actor.InputPort:K2_SetRelativeLocation({ X = 0, Y = -Layout.PORT_OUT + 1.5, Z = Layout.SOCKET_HEIGHT }, false, {}, false)
  yaw_of(actor.InputPort, 90)
end

-- Gives a placed distributor or switch at a port's place its sockets on the office side and dresses it: output 4 on
-- the ground floor, output 5 upstairs (switched off until the second floor is bought, see upper_sockets). The game
-- does not save added outputs, so this runs right after BeginPlay of every object, also while a save loads: a cable
-- on an output that is not back by then is moved to another one.
local function give_socket(actor)
  local ok, cn = pcall(function() return actor:GetClass():GetFName():ToString() end)
  if not ok or not (cn:find("PowerDistributor3") or cn:find("NetworkSwitch3")) then return end
  local p = actor:K2_GetActorLocation()
  for _, L in pairs(all_layouts()) do
    for _, port in ipairs(L.ports) do
      if cn:find(port.name) and math.abs(p.X - port.x) < 1 and math.abs(p.Y - port.y) < 1 then
        local n = DCT.ports.count(actor)
        if n and n >= OWN_OUTPUTS and n < OWN_OUTPUTS + 2 then
          local want, at = { port.socket, port.socket_up }, {}
          for i = n - OWN_OUTPUTS + 1, 2 do at[#at + 1] = want[i] end
          DCT.ports.add(actor, OWN_OUTPUTS + 2, { at = at })
        end
        if DCT.ports.count(actor) == OWN_OUTPUTS + 2 then
          local ok2, e = pcall(dress_port, actor, port)
          if not ok2 then DCT.warn("port not dressed: %s", tostring(e)) end
        end
        return true
      end
    end
  end
end

-- The upstairs sockets show and take a cable only with the second floor.
local function upper_sockets(L, two)
  for _, port in ipairs(L.ports) do
    for _, a in ipairs(DCT.find_all("DCTDistributor")) do
      local p = a:K2_GetActorLocation()
      if a:GetClass():GetFName():ToString():find(port.name) and math.abs(p.X - port.x) < 1 and math.abs(p.Y - port.y) < 1
          and DCT.ports.count(a) == OWN_OUTPUTS + 2 and DCT.ports.is_active(a, OWN_OUTPUTS + 2) ~= two then
        DCT.ports.set_active(a, OWN_OUTPUTS + 2, two)
      end
    end
  end
end

DCT.on_begin_play(give_socket)

-- The game's answer to a build request: the reason if it refused.
local last_build = nil
DCT.hook("/Script/BaquBuild.BaquBuilderComponent:ClientBuildResult", function(_, ok, _, reason)
  local r = ""
  pcall(function() r = reason:get():ToString() end)
  last_build = { ok = ok:get(), reason = r }
end)

local function port_at(port)
  for _, a in ipairs(DCT.find_all("DCTDistributor")) do
    local p = a:K2_GetActorLocation()
    if a:GetClass():GetFName():ToString():find(port.name) and math.abs(p.X - port.x) < 1 and math.abs(p.Y - port.y) < 1 then return a end
  end
end

-- The game only builds and moves within 8 m of the player (BaquBuildSettings.MaxBuildDistance, read on every
-- request). The mod builds at fixed places, so the limit is lifted while fn runs and then put back.
local function with_reach(fn)
  local s = StaticFindObject("/Script/BaquBuild.Default__BaquBuildSettings")
  local was = valid(s) and s.MaxBuildDistance
  if was then s.MaxBuildDistance = 1000000 end
  local ok, e = pcall(fn)
  if was then s.MaxBuildDistance = was end
  if not ok then error(e, 0) end
  return e
end

-- Asks the game to place both ports with DCT.place, like the player would in grid mode (the ports' places are on the
-- game's own grid places, checked in game). They cost their normal price.
local function place_ports(H)
  local waiting, why = 0, nil
  local function finish()
    if S.hall ~= H then return end
    local placed = 0
    for _, port in ipairs(H.layout.ports) do
      local a = port_at(port)
      if a then placed = placed + 1; give_socket(a) end
    end
    if placed == #H.layout.ports then
      DCT.mark("WallPorts_" .. H.name)
      DCT.log("wall ports ready in %s", H.name)
    else
      why = why or "unknown"
      DCT.warn("only %d of %d wall ports could be placed in %s: %s", placed, #H.layout.ports, H.name, why)
      toast("Office: the wall ports could not be placed (" .. why .. "). Clear the wall right of the door and load again.", true)
    end
  end
  local function answered(actor, reason)
    if not actor then why = why or reason end
    waiting = waiting - 1
    if waiting == 0 then finish() end
  end
  local missing = {}
  for _, port in ipairs(H.layout.ports) do if not port_at(port) then missing[#missing + 1] = port end end
  waiting = #missing
  for _, port in ipairs(missing) do
    local ok, e = DCT.place("DA_Build_" .. port.name, { x = port.x, y = port.y, z = FLOOR }, { done = answered })
    if not ok then answered(nil, e) end
  end
  if #missing == 0 then finish() end
  DCT.log("asked the game to place %d wall ports in %s", #missing, H.name)
end

-- Moving to a bigger hall ---------------------------------------------------------------------------

-- Everything the player built: the build manager's registry of placed buildables.
local function placed_actors()
  local list = {}
  for _, m in ipairs(DCT.find_all("BaquBuildManager")) do
    m.Placed:ForEach(function(_, e)
      local a = e:get().Actor
      if valid(a) then list[#list + 1] = a end
    end)
  end
  return list
end

-- Moves one thing to x, y with the game's own move (saved, cables stay plugged in). Grid first, as the player
-- places most things; free placement for things that were placed off the grid. True once it stands there: something
-- stacked on another thing (an 8-way power box on a network box) moves along with it and needs no move of its own.
local function move_to(builder, a, x, y)
  local function there()
    local n = a:K2_GetActorLocation()
    return math.abs(n.X - x) < 1 and math.abs(n.Y - y) < 1
  end
  if there() then return true end
  local t = a:GetTransform()
  t.Translation = { X = x, Y = y, Z = t.Translation.Z }
  for _, mode in ipairs({ GRID_MODE, 0 }) do
    builder:ServerRequestMove(a, t, mode, nil)
    if there() then return true end
  end
  return false
end

-- The game answers a move here; kept for the log.
local last_move = nil
DCT.hook("/Script/BaquBuild.BaquBuilderComponent:ClientMoveResult", function(_, ok, reason)
  local r = ""
  pcall(function() r = reason:get():ToString() end)
  last_move = { ok = ok:get(), reason = r }
end)

-- After the move to a bigger hall, what was built in the old office (and its wall ports) stands in the new hall.
-- It goes to the same place in the new office, seen from the door's wall.
local function move_office(gs, pc, from, H)
  local F, T = all_layouts()[from], H.layout
  local dx, dy = Layout.shift(F, T)
  -- Where everything goes is worked out before anything moves.
  local todo = {}
  local function add(a)
    local p = a:K2_GetActorLocation()
    todo[#todo + 1] = { actor = a, x = p.X + dx, y = p.Y + dy }
  end
  for _, a in ipairs(placed_actors()) do
    local p = a:K2_GetActorLocation()
    if Layout.in_office(F, p.X, p.Y) then add(a) end
  end
  for _, port in ipairs(F.ports) do
    local a = port_at(port)
    if a then add(a) end
  end
  local moved, left = 0, todo
  local builder = pc:GetBuilder()
  with_reach(function()
    -- The old and new offices can overlap: something may wait for another to move out of its way first.
    for _ = 1, 3 do
      local again = {}
      for _, m in ipairs(left) do
        if valid(m.actor) and move_to(builder, m.actor, m.x, m.y) then moved = moved + 1 else again[#again + 1] = m end
      end
      left = again
      if #left == 0 then break end
    end
  end)
  -- Staff in the old office (sitting at the desks that just moved) go along, or they would stand in the new hall's
  -- wall and walk over. Moved next to their seat, they sit down again in a second or two.
  local staff = 0
  for _, e in ipairs(DCT.find_all("DCTEmployee")) do
    local ok = pcall(function()
      local p = e:K2_GetActorLocation()
      if Layout.in_office(F, p.X, p.Y) then
        e:K2_SetActorLocation({ X = p.X + dx, Y = p.Y + dy, Z = p.Z }, false, {}, true)
        staff = staff + 1
      end
    end)
    if not ok then DCT.warn("a worker could not move along") end
  end
  if staff > 0 then DCT.log("%d staff moved along to their desks", staff) end
  -- Done once, also if something could not move: later moves would take what the player built there since.
  DCT.mark("Moved_" .. from)
  local ports = 0
  for _, port in ipairs(T.ports) do if port_at(port) then ports = ports + 1 end end
  if ports == #T.ports and not DCT.has_mark("WallPorts_" .. H.name) then DCT.mark("WallPorts_" .. H.name) end
  DCT.log("moved %d of %d things from the office of %s to the office of %s", moved, #todo, from, H.name)
  if #left > 0 then
    DCT.warn("%d could not move (%s)", #left, last_move and last_move.reason or "unknown")
    toast(string.format("Office: %d of %d things moved to the new office. %d could not move and stand where they were.",
      moved, #todo, #left), true)
  elseif moved > 0 then
    toast(string.format("Office: %d things moved from your old office into the new one.", moved))
  end
end

-- Offices of smaller halls whose contents have not moved yet, nearest first. Saves from 0.1.0 only have the port mark.
local function old_offices(gs, H)
  local list = {}
  for name, L in pairs(all_layouts()) do
    if name ~= H.name and L.room.y2 > H.layout.room.y2 and not DCT.has_mark("Moved_" .. name)
      and (DCT.has_mark("In_" .. name) or DCT.has_mark("WallPorts_" .. name)) then
      list[#list + 1] = name
    end
  end
  table.sort(list, function(a, b) return all_layouts()[a].room.y2 < all_layouts()[b].room.y2 end)
  return list
end

-- Desk banks ------------------------------------------------------------------------------------------
-- The player places a "Desk bank 2 x N" (buildables/desk_bank.json, a copy of the workstation). The mod takes it away
-- again (full refund) and builds 2N normal workstations back to back, an 8-way network switch and an 8-way power box
-- stacked on it at the end of the bank, with the game's own build call: they cost their normal price and the save
-- holds only the game's own things. Then it writes the cables from the boxes to the desks the way the game stores
-- them (verified: they show, carry power and are saved). The player runs power and network into the two
-- boxes' inputs.

local BOX_ITEM = { power = "PowerDistributor8", data = "NetworkSwitch8" }

local function build_def(name)
  return DCT.object("/Game/DCT/Data/DA_Build_" .. name .. ".DA_Build_" .. name)
end

local function at_transform(x, y, z, yaw)
  local h = math.rad(yaw) / 2
  return { Rotation = { X = 0, Y = 0, Z = math.sin(h), W = math.cos(h) }, Translation = { X = x, Y = y, Z = z },
    Scale3D = { X = 1, Y = 1, Z = 1 } }
end

-- The placed thing of this kind (part of its class name) standing at x, y (and near z if given); the highest one if
-- several.
local function placed_at(kind, x, y, z)
  local best, bz
  for _, a in ipairs(placed_actors()) do
    local p = a:K2_GetActorLocation()
    if math.abs(p.X - x) < 1 and math.abs(p.Y - y) < 1 and (not z or math.abs(p.Z - z) < 30)
        and a:GetClass():GetFName():ToString():find(kind) and (not bz or p.Z > bz) then
      best, bz = a, p.Z
    end
  end
  return best
end

-- The corner of the build grid, from which its 25 cm cells count.
local function grid_corner()
  for _, a in ipairs(DCT.find_all("BaquBuildGrid")) do
    if valid(a) and valid(a.Area) then
      local p, e = a.Area:K2_GetComponentLocation(), a.Area:GetScaledBoxExtent()
      return p.X - e.X, p.Y - e.Y
    end
  end
  return 0, 0
end

-- Writes one cable into a desk, as the game stores it: kind, source box, the box's output and the route on the floor.
local function lay_cable(desk, kind, source, outlet, points)
  local list = desk.Inputs.States
  local index = list:GetArrayNum() + 1
  list:ForEach(function(i, e) if e:get().Kind == kind then index = i end end)
  list[index] = { Kind = kind, Source = source }
  local s = list[index]
  s.Kind, s.Source, s.Outlet = kind, source, outlet       -- set one by one: not every field takes from the table
  for i, p in ipairs(points) do s.Points[i] = { X = p.x, Y = p.y, Z = p.z } end
  desk.Inputs:OnRep_States()
end

-- The game puts a box stacked through a stack point 5.7 cm too low, into the box below (seen: an 8-way power box on
-- an 8-way switch at z 9.2, the switch's top at 14.9), and refuses to move it higher ("Not resting on the ground").
-- A box saved at the right height stays there (one the player stacked: z 14.9, no stack parent). So: lift it onto
-- the lower box's stack point and write that height into the build manager's record, which is what is saved.
-- True if it stands right now.
local function lift_onto(top, below)
  local sp = below.StackPoint
  if not valid(sp) then return false end
  local z = sp:K2_GetComponentLocation().Z
  local p = top:K2_GetActorLocation()
  -- The record can be low while the box itself already stands right (seen with a bank just built), so both.
  local was, saved = nil, false
  local m = DCT.find_all("BaquBuildManager")[1]
  if valid(m) then
    local addr = top:GetAddress()
    m.Placed:ForEach(function(_, e)
      local v = e:get()
      if was == nil and valid(v.Actor) and v.Actor:GetAddress() == addr then
        local t = v.Transform
        was = t.Translation.Z
        if math.abs(was - z) >= 0.5 then
          v.Transform = { Rotation = { X = t.Rotation.X, Y = t.Rotation.Y, Z = t.Rotation.Z, W = t.Rotation.W },
            Translation = { X = t.Translation.X, Y = t.Translation.Y, Z = z }, Scale3D = { X = 1, Y = 1, Z = 1 } }
        end
        saved = math.abs(v.Transform.Translation.Z - z) < 0.5
      end
    end)
  end
  local moved = math.abs(p.Z - z) >= 0.5
  if moved then top:K2_SetActorLocation({ X = p.X, Y = p.Y, Z = z }, false, {}, true) end
  if moved or (was and math.abs(was - z) >= 0.5) then
    DCT.log("power box at %.0f,%.0f lifted onto its switch: stood at z %.1f, saved at %s, now %.1f (saved: %s)", p.X, p.Y,
      p.Z, was and string.format("%.1f", was) or "?", z, tostring(saved))
  end
  return saved
end

-- After a load: 8-way power boxes sunk into the 8-way switch under them (banks built before the lift, or by the
-- game's own stacking) are put on top of it.
local function fix_sunk_boxes()
  local switches = {}
  for _, a in ipairs(placed_actors()) do
    if a:GetClass():GetFName():ToString():find(BOX_ITEM.data) then switches[#switches + 1] = a end
  end
  for _, a in ipairs(placed_actors()) do
    if a:GetClass():GetFName():ToString():find(BOX_ITEM.power) then
      local p = a:K2_GetActorLocation()
      for _, s in ipairs(switches) do
        local q = s:K2_GetActorLocation()
        if math.abs(p.X - q.X) < 1 and math.abs(p.Y - q.Y) < 1 and p.Z < q.Z + 30 then
          local ok, e = pcall(lift_onto, a, s)
          if not ok then DCT.warn("power box lift: %s", tostring(e)) end
          break
        end
      end
    end
  end
end

DCT.on("game_ready", function() DCT.after(2500, function()
  local gs = DCT.game_state()
  if gs and is_host(gs) then
    local ok, e = pcall(fix_sunk_boxes)
    if not ok then DCT.warn("power boxes: %s", tostring(e)) end
  end
end) end)

local finish_bank                                           -- below: the second step

local function build_bank(pc, bank, n, rows)
  local t = bank:GetTransform()
  local yaw = bank:K2_GetActorRotation().Yaw
  -- On the grid, square to it: the boxes only go on the grid.
  local gx, gy = grid_corner()
  local o = { x = gx + math.floor((t.Translation.X - gx) / 25 + 0.5) * 25, y = gy + math.floor((t.Translation.Y - gy) / 25 + 0.5) * 25,
    z = t.Translation.Z, yaw = math.floor(yaw / 90 + 0.5) * 90 }
  local plan = Bank.layout(o, n, rows)
  local builder = pc:GetBuilder()
  -- Full refund. The bank shrinks away for about 0.4 s and blocks the first desk's place until then, so the rest is
  -- built a second later.
  with_reach(function() builder:ServerRequestRemove(bank) end)
  DCT.after(1000, function()
    local ok, e = pcall(function() finish_bank(pc, o, Bank.id(n, rows), plan) end)
    if not ok then DCT.warn("desk bank: %s", tostring(e)) end
  end)
end

finish_bank = function(pc, o, name, plan)
  local builder, z, b = pc:GetBuilder(), o.z, plan.box
  local desks, boxes, why = {}, {}, nil
  local function failed() if last_build and last_build.reason ~= "" then why = last_build.reason end end
  with_reach(function()
    for i, d in ipairs(plan.desks) do
      builder:ServerRequestPlace(build_def("Workstation"), at_transform(d.x, d.y, z, d.yaw), GRID_MODE, nil, nil, 0)
      desks[i] = placed_at("Workstation", d.x, d.y)
      if not desks[i] then failed() end
    end
    -- The switch on the floor, the power box on top of it through the switch's stack point.
    builder:ServerRequestPlace(build_def(BOX_ITEM.data), at_transform(b.x, b.y, z, b.yaw), GRID_MODE, nil, nil, 0)
    boxes.data = placed_at(BOX_ITEM.data, b.x, b.y)
    if boxes.data then
      local sp = boxes.data.StackPoint
      local sz = valid(sp) and sp:K2_GetComponentLocation().Z or z
      builder:ServerRequestPlace(build_def(BOX_ITEM.power), at_transform(b.x, b.y, sz, b.yaw), GRID_MODE,
        valid(sp) and sp or nil, nil, 0)
      boxes.power = placed_at(BOX_ITEM.power, b.x, b.y)
      if not boxes.power then failed() end
    else
      failed()
    end
  end)
  local placed = 0
  for i = 1, #plan.desks do if desks[i] then placed = placed + 1 end end
  local nboxes = (boxes.power and 1 or 0) + (boxes.data and 1 or 0)
  if placed < #plan.desks or nboxes < 2 then
    -- Not all of it fits: take back what was placed (full refund), so no half bank without cables is left.
    with_reach(function()
      for _, a in ipairs({ boxes.power, boxes.data }) do if valid(a) then builder:ServerRequestRemove(a) end end
      for i = 1, #plan.desks do if valid(desks[i]) then builder:ServerRequestRemove(desks[i]) end end
    end)
    DCT.log("%s at %.0f,%.0f yaw %.0f does not fit: %d of %d desks, %d of 2 boxes (%s); taken back",
      name, o.x, o.y, o.yaw, placed, #plan.desks, nboxes, why or "blocked")
    toast(string.format("The desk bank doesn't fit here: %s. Nothing was built.", why or "something is in the way"), true)
    return
  end
  local cabled = 0
  for i, d in ipairs(plan.desks) do
    for kind, box in pairs(boxes) do
      local ok, e = pcall(lay_cable, desks[i], Bank.KIND[kind], box, d.outlet, plan.cables[i][kind])
      if ok then cabled = cabled + 1 else DCT.warn("bank cable: %s", tostring(e)) end
    end
  end
  DCT.log("%s at %.0f,%.0f yaw %.0f: %d desks, %d boxes, %d cables", name, o.x, o.y, o.yaw, placed, nboxes, cabled)
  toast("Desk bank built. Run power and network into the two boxes at its end.")
  -- The game lowers the stacked power box into the switch a moment after placing it: lift it once that happened.
  local power, switch = boxes.power, boxes.data
  for _, ms in ipairs({ 1000, 3000 }) do
    DCT.after(ms, function()
      if not (valid(power) and valid(switch)) then return end
      local ok, e = pcall(lift_onto, power, switch)
      if not ok then DCT.warn("power box lift: %s", tostring(e)) end
    end)
  end
end

-- Break corner (corner.lua): the game's own items are placed and charged one by one, so they are ordinary items in
-- the save. Coffee corner and sofas or nothing (taken back, full refund); the rest if it fits.
-- Returns true if built, or false and the reason.
local function place_corner(builder, o, quiet)
  local plan = Corner.layout(o)
  local got, missing, why = {}, {}, nil
  with_reach(function()
    for i, it in ipairs(plan) do
      last_build = nil
      builder:ServerRequestPlace(build_def(it.name), at_transform(it.x, it.y, it.z, it.yaw), GRID_MODE, nil, nil, 0)
      got[i] = placed_at(it.name, it.x, it.y, it.z)
      if not got[i] then
        missing[#missing + 1] = it
        if last_build and last_build.reason ~= "" then why = why or last_build.reason end
        if it.required then break end
      end
    end
  end)
  for _, it in ipairs(missing) do
    if it.required then                                        -- no corner without its coffee and seats: take it back
      with_reach(function()
        for i = #plan, 1, -1 do if valid(got[i]) then builder:ServerRequestRemove(got[i]) end end
      end)
      DCT.log("break corner at %.0f,%.0f,%.0f yaw %.0f does not fit: %s (%s); taken back", o.x, o.y, o.z, o.yaw, it.name,
        why or "blocked")
      if not quiet then
        toast(string.format("The break corner doesn't fit here: %s. Nothing was built.", why or "something is in the way"), true)
      end
      return false, why or "something is in the way"
    end
  end
  local names = {}
  for _, it in ipairs(missing) do names[#names + 1] = it.name end
  DCT.log("break corner at %.0f,%.0f,%.0f yaw %.0f: %d items%s", o.x, o.y, o.z, o.yaw, #plan - #missing,
    #names > 0 and (", left out: " .. table.concat(names, ", ") .. " (" .. (why or "blocked") .. ")") or "")
  toast(#names == 0 and "Break corner built." or
    string.format("Break corner built without %s: no room.", table.concat(names, ", ")))
  return true
end

-- The kit from the build menu: taken back (full refund), then the items where it stood.
local function build_corner(pc, kit)
  local t = kit:GetTransform()
  local yaw = kit:K2_GetActorRotation().Yaw
  local gx, gy = grid_corner()
  local function cell(v, g) return g + math.floor((v - g - 12.5) / 25 + 0.5) * 25 + 12.5 end   -- a cell's centre
  local o = { x = cell(t.Translation.X, gx), y = cell(t.Translation.Y, gy), z = t.Translation.Z,
    yaw = math.floor(yaw / 90 + 0.5) * 90 }
  local builder = pc:GetBuilder()
  with_reach(function() builder:ServerRequestRemove(kit) end)
  DCT.after(1000, function()                                  -- the kit shrinks away and blocks its place until then
    local ok, e = pcall(place_corner, builder, o)
    if not ok then DCT.warn("break corner: %s", tostring(e)) end
  end)
end

-- What stands on a floor of the office (z: that floor), as boxes, and the places to keep clear: the door, the wall
-- sockets (the game keeps the cell in front of them free) and the openings to the stairs. Margin: room to walk.
local WALK = 50
local function office_blocked(L, z, upper)
  local r, out = L.room, {}
  for _, a in ipairs(placed_actors()) do
    local o, e = {}, {}
    if pcall(function() a:GetActorBounds(false, o, e, false) end) and o.Z and o.Z + e.Z > z + 5 and o.Z - e.Z < z + 250 then
      out[#out + 1] = { o.X - e.X - WALK, o.Y - e.Y - WALK, o.X + e.X + WALK, o.Y + e.Y + WALK }
    end
  end
  if not upper then out[#out + 1] = { L.door.x1 - 50, r.y2 - 175, L.door.x2 + 50, r.y2 + 50 } end
  for _, p in ipairs(L.ports) do out[#out + 1] = { p.x - 50, r.y2 - 75, p.x + 50, r.y2 + 50 } end
  local s = L.upper.stairs
  local op = upper and s.high or s.low
  out[#out + 1] = { r.x1 - 50, op.y1 - 50, r.x1 + 150, op.y2 + 50 }
  return out
end

-- The Office card's "Break area": a corner in a free corner of the office, ground floor first, then upstairs.
local corner_cost = nil
local function corner_price()
  if corner_cost then return corner_cost end
  local t = 0
  for _, it in ipairs(Corner.ITEMS) do
    local d = build_def(it.name)
    local ok, c = pcall(function() return d.Cost end)
    t = t + ((ok and tonumber(c)) or Corner.PRICE[it.name])
  end
  corner_cost = t
  return t
end

-- Is there a coffee corner in the office already (either floor)?
local function office_has_corner(L)
  for _, a in ipairs(placed_actors()) do
    if a:GetClass():GetFName():ToString():find("CoffeeCorner") then
      local p = a:K2_GetActorLocation()
      if Layout.in_office(L, p.X, p.Y) then return true end
    end
  end
  return false
end

local function buy_corner()
  local gs = current_game()
  if not gs or S.world ~= ready_world or S.failed or not S.hall or not is_host(gs) or not has_mark(gs, MARK) then return end
  local L = S.hall.layout
  if office_has_corner(L) or not gs:CanAfford(corner_price()) then return end
  if os.clock() > S.confirm3_until then S.confirm3_until = os.clock() + 6; return end
  S.confirm3_until = 0
  local pc = current_player(gs)
  if not pc then return end
  local builder, gx, gy = pc:GetBuilder(), grid_corner()
  local r = L.room
  local floors = { { z = FLOOR, upper = false } }
  if S.two then floors[2] = { z = L.upper.z, upper = true } end
  local why = nil
  for _, f in ipairs(floors) do
    local places = Corner.places({ x1 = r.x1, y1 = r.y1, x2 = r.x2, y2 = r.y2 }, gx, gy, office_blocked(L, f.z, f.upper))
    for i = 1, math.min(3, #places) do                        -- the game may still refuse one: try the next
      local o = places[i]
      o.z = f.z
      local ok, e = pcall(place_corner, builder, o, true)
      if not ok then DCT.warn("break area: %s", tostring(e)); return end
      if e == true then S.corner_at = 0; return end
    end
  end
  DCT.log("break area: no free place in the office")
  toast("There is no free corner in the office for the break area (about 3.75 x 4.5 m against a wall). " ..
    "Make room, or place the Break corner from the build menu.", true)
end

-- Ops screen (ops.lua): the screen's frame and the game's live display; E while looking at it opens the Agent Console. Not saved by the
-- game: built again after every load from this save's data (DCT.save_data().ops), which keeps its place relative to
-- the office's north-west corner (so it moves along with the office when the hall is upgraded).
local OPS_FRAME = "/Game/DCT/Art/Meshes/SM_DCT_OpsScreenFrame.SM_DCT_OpsScreenFrame"
local OPS_WIDGET = "/Game/DCT/UI/WBP_DCT_OpsScreen.WBP_DCT_OpsScreen_C"

local function ops_clear()
  destroy(S.ops_actors); S.ops_actors, S.ops_key, S.ops_at, S.ops_frame = nil, nil, nil, nil
end

local function ops_build(o)
  local list = {}
  S.ops_actors = list
  local w = S.world_obj
  local function mesh_actor(p, path)
    local a = w:SpawnActor(class("/Script/Engine.StaticMeshActor"), { X = p.x, Y = p.y, Z = p.z }, { Pitch = 0, Yaw = p.yaw, Roll = 0 })
    if not valid(a) then error("could not create the Ops screen", 0) end
    list[#list + 1] = a
    local c = a.StaticMeshComponent
    c:SetMobility(2)
    c:SetStaticMesh(DCT.object(path))
    if p.scale ~= 1 then a:SetActorScale3D({ X = p.scale, Y = p.scale, Z = p.scale }) end
    return a
  end
  local frame
  for _, p in ipairs(Ops.parts(o)) do
    if p.part == "frame" then
      frame = mesh_actor(p, OPS_FRAME)
      -- The game's interaction system: its trace (channel 16) hits the frame, and an interactable component gives the
      -- same "E Agent Ops" prompt and outline as the hall's screen (tested). E itself is handled below.
      local ok, e = pcall(function()
        frame.StaticMeshComponent:SetCollisionResponseToChannel(16, 2)
        local ic = frame:AddComponentByClass(class("/Script/InteractionSystem.InteractableComponent"), false,
          { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Translation = { X = 0, Y = 0, Z = 0 }, Scale3D = { X = 1, Y = 1, Z = 1 } }, false)
        local opts = ic.InteractionOptions
        opts.ActionText, opts.ObjectName, opts.bShowOutline = FText("Agent Ops"), FText("Ops screen"), true
        ic:SetInteractionEnabled(true)
      end)
      if not ok then DCT.warn("Ops screen prompt: %s", tostring(e)) end
      S.ops_frame = frame
    elseif p.part == "display" then
      -- The game's own widget, live: it reads the game's state itself (tested).
      local wc = frame:AddComponentByClass(class("/Script/UMG.WidgetComponent"), false,
        { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Translation = { X = 0.6, Y = 0, Z = 0 }, Scale3D = { X = 1, Y = 0.4, Z = 0.4 } }, false)
      wc:SetDrawSize({ X = 960, Y = 540 })
      wc:SetWidgetSpace(0)
      local widget = DCT.object("/Script/UMG.Default__WidgetBlueprintLibrary"):Create(w, class(OPS_WIDGET), current_player(DCT.game_state()))
      if valid(widget) then wc:SetWidget(widget) else DCT.warn("Ops screen: no display") end
    end
  end
  S.ops_at = o
  DCT.log("Ops screen in the office at %.0f,%.0f,%.0f yaw %.0f, size %.0f%%, %d parts", o.x, o.y, o.z, o.yaw,
    (o.scale or 1) * 100, #list)
end

-- Builds, moves or takes away the screen to match this save's data. H: the hall in use, two: the second floor.
local function ops_update(H, two)
  local data = DCT.save_data()
  local want = data and data.ops
  if not want or (want.upper and not two) or not DCT.has_mark(OPS_MARK) then
    if S.ops_actors then ops_clear() end
    return
  end
  local r = H.layout.room
  local o = { x = r.x1 + want.rx, y = r.y2 + want.ry, z = want.upper and H.layout.upper.z or FLOOR, yaw = want.yaw,
    scale = want.scale or 1 }
  local key = string.format("%s %.1f %.1f %.1f %d %.2f", H.name, o.x, o.y, o.z, o.yaw, o.scale)
  if S.ops_key == key and S.ops_actors then return end
  ops_clear()
  S.ops_key = key
  ops_build(o)
end

-- The Office card's "Ops screen" button: bought once (then on), then on (on the best free wall of the office, ground
-- floor first) or off for free.
local function toggle_ops()
  local gs = current_game()
  if not gs or S.world ~= ready_world or S.failed or not S.hall or not is_host(gs) or not has_mark(gs, MARK) then return end
  local data = DCT.save_data()
  if not data then toast("The Ops screen needs a game in play.", true); return end
  if data.ops then
    data.ops = nil
    ops_clear()
    DCT.log("Ops screen in the office: off")
    return
  end
  local bought = DCT.has_mark(OPS_MARK)
  if not bought then
    if not gs:CanAfford(price_ops) then return end
    if os.clock() > S.confirm4_until then S.confirm4_until = os.clock() + 6; return end
    S.confirm4_until = 0
  end
  local L = S.hall.layout
  local r = L.room
  local floors = { { z = FLOOR, upper = false } }
  if S.two then floors[2] = { z = L.upper.z, upper = true } end
  for _, f in ipairs(floors) do
    local places = Ops.places({ x1 = r.x1, y1 = r.y1, x2 = r.x2, y2 = r.y2 }, office_blocked(L, f.z, f.upper))
    local o = places[1]
    if o then
      if not bought then                                     -- a place first, then the money: nothing charged without one
        if price_ops > 0 and not DCT.spend_money(price_ops, "location") then return end
        if not DCT.mark(OPS_MARK) then DCT.warn("the Ops screen could not be stored in the save") end
        DCT.log("Ops screen bought for %d", price_ops)
      end
      data.ops = { rx = o.x - r.x1, ry = o.y - r.y2, yaw = o.yaw, scale = o.scale, upper = f.upper }
      ops_update(S.hall, S.two)
      toast(string.format("Ops screen on the %s wall%s%s. Look at it and press E for the Agent Console.",
        ({ [90] = "south", [-90] = "north", [0] = "west", [180] = "east" })[o.yaw] or "",
        f.upper and " upstairs" or "", o.scale < 1 and " (smaller, to fit)" or ""))
      return
    end
  end
  toast("No free wall in the office for an Ops screen (about 4.5 m of wall with nothing tall in front of it). Make room first.", true)
end

-- E while looking at the office's screen: the Agent Console, like the hall's screen opens it.
DCT.key("E", function()
  local o = S.ops_at
  if not o or not S.ops_actors then return end
  local ok, e = pcall(function()
    local pc = DCT.player()
    if not valid(pc) then return end
    local hud = pc:GetHUD()
    if not valid(hud) or not valid(pc.PlayerCameraManager) then return end
    -- The game's interaction system has the screen in focus (its prompt and outline show): the same reach as the
    -- hall's screen. Without it, our own look check.
    local frame = S.ops_frame
    local okf, focused = pcall(function() return pc.Pawn.Interaction:GetFocusedActor() end)
    if okf and valid(frame) then
      if not (valid(focused) and focused:GetAddress() == frame:GetAddress()) then return end
    else
      local cam = pc.PlayerCameraManager
      local c, r = cam:GetCameraLocation(), cam:GetCameraRotation()
      local p, y = math.rad(r.Pitch), math.rad(r.Yaw)
      local dir = { x = math.cos(p) * math.cos(y), y = math.cos(p) * math.sin(y), z = math.sin(p) }
      if not Ops.looking_at(o, { x = c.X, y = c.Y, z = c.Z }, dir) then return end
    end
    -- Open already? A closed console stays in the viewport, hidden (collapsed): ask the HUD, not the viewport.
    local open = false
    if not pcall(function() open = hud:IsAgentConsoleOpen() == true end) then
      local w = hud.AgentConsoleWidget
      open = valid(w) and w:IsInViewport() and w:GetVisibility() ~= 1 and w:GetVisibility() ~= 2
    end
    if open then return end
    hud:OpenAgentConsole()
    DCT.log("Agent Console opened from the office's Ops screen")
  end)
  if not ok then DCT.warn("Ops screen: %s", tostring(e)) end
end)

-- Open and close --------------------------------------------------------------------------------

local function close_all()
  remove_slides()
  destroy(S.actors, ROOM); S.actors, S.views = {}, nil
  pcall(ops_clear)
  for _, H in pairs(S.halls) do
    close_wall(H)
    pcall(stretch_zone, H.layout, false)
    pcall(zone_top, nil)
  end
  pcall(set_staff_area, nil)
  S.built, S.built_two, S.built_balcony = nil, nil, nil
end

-- The balcony hangs in the hall: only the Datacenter hall (ceiling 9 m) is high enough for it and its door. Garage
-- 4 m, Warehouse 6.5 m and Logistics 8 m keep their wall closed.
local function balcony_hall(H) return H ~= nil and H.name:find("Datacenter") ~= nil end

-- two: with the second floor (and the balcony if cfg.balcony and the hall has room for it).
local function open_all(H, two)
  two = two == true
  local balcony = two and cfg.balcony and balcony_hall(H)
  local changed = false
  if S.built ~= H or S.built_two ~= two or S.built_balcony ~= balcony then
    if S.built then close_all() end
    build_room(H.layout, two, balcony)
    S.built, S.built_two, S.built_balcony = H, two, balcony
    changed = true
    DCT.log("office built behind %s%s, %d objects", H.name,
      two and (balcony and " with its second floor and the balcony" or " with its second floor, no balcony") or "", #S.actors)
  end
  if open_wall(H, balcony) then changed = true end   -- the upper door through the hall's wall only with the balcony
  if stretch_zone(H.layout, true) then changed = true; DCT.log("build zone stretched over the office") end
  local top = H.layout.upper.height + Layout.WALL
  if two and zone_top(top) then changed = true; DCT.log("build zone raised to %.0f for the second floor", top) end
  local ok, e = pcall(set_staff_area, H, two)
  if not ok then DCT.warn("staff area not set: %s", tostring(e))
  elseif e then
    changed = true
    DCT.log("staff area set over the office, hall area now %.0f x %.0f", H.loc.Size.X, H.loc.Size.Y)
  end
  -- The ports can come later (placed, or loaded): looked at again every few seconds.
  if changed or os.clock() > (S.sockets_at or 0) then
    S.sockets_at = os.clock() + 5
    local ok2, e2 = pcall(upper_sockets, H.layout, two)
    if not ok2 then DCT.warn("upstairs sockets: %s", tostring(e2)) end
  end
  if changed then
    DCT.after(500, function() if S.built == H then DCT.log("navigation updated for %d parts", refresh_nav(H)) end end)
  end
end

-- Buying ------------------------------------------------------------------------------------------

local function buy()
  local gs = current_game()
  if not gs or S.world ~= ready_world or S.failed or not S.hall then return end
  if not is_host(gs) or has_mark(gs, MARK) or not gs:CanAfford(price) then return end
  if os.clock() > S.confirm_until then S.confirm_until = os.clock() + 6; return end
  S.confirm_until = 0
  show_door(S.hall, false)
  -- Build first, then charge: nobody pays for an office that could not be built.
  local ok, e = pcall(open_all, S.hall, false)
  if ok and (price == 0 or DCT.spend_money(price, "location")) then
    if not add_mark(gs, MARK) then DCT.warn("the purchase could not be stored in the save") end
    toast("The office is yours. Its door is on the south wall.")
    DCT.log("bought for %d", price)
  else
    S.failed = true
    pcall(close_all)
    DCT.warn("office not built: %s", tostring(e))
    toast("The office could not be built. Nothing was charged.", true)
  end
end

-- The second floor: a mark of its own ("Mod_TheOffice_Floor2").
local function buy_upper()
  local gs = current_game()
  if not gs or S.world ~= ready_world or S.failed or not S.hall or S.two then return end
  if not is_host(gs) or not has_mark(gs, MARK) or not gs:CanAfford(price_upper) then return end
  if os.clock() > S.confirm2_until then S.confirm2_until = os.clock() + 6; return end
  S.confirm2_until = 0
  local ok, e = pcall(open_all, S.hall, true)
  if ok and (price_upper == 0 or DCT.spend_money(price_upper, "location")) then
    if not DCT.mark(UPPER_MARK) then DCT.warn("the second floor could not be stored in the save") end
    S.two = true
    toast("The second floor is yours. The stairs are on the west side of the office.")
    DCT.log("second floor bought for %d", price_upper)
  else
    DCT.warn("second floor not built: %s", tostring(e))
    local ok2, e2 = pcall(open_all, S.hall, false)            -- back to one floor
    if not ok2 then S.failed = true; pcall(close_all); DCT.warn("office not rebuilt: %s", tostring(e2)) end
    toast("The second floor could not be built. Nothing was charged.", true)
  end
end

-- The balcony (and the upstairs door out to it) on or off, from the card. Kept in config.json.
local function toggle_balcony()
  cfg.balcony = not cfg.balcony
  local ok, e = pcall(DCT.save_config, cfg)
  if not ok then DCT.warn("setting not saved: %s", tostring(e)) end
  local H, two = S.built, S.built_two
  if H then                                                   -- rebuilt on the next tick too; now, so it shows at once
    local ok2, e2 = pcall(open_all, H, two)
    if not ok2 then S.failed = true; pcall(close_all); DCT.warn("office not rebuilt: %s", tostring(e2)) end
  end
  DCT.log("balcony %s", cfg.balcony and "on" or "off")
end

DCT.key("LEFT_MOUSE_BUTTON", function()
  local gs = current_game()
  if Card.button_hovered(1) then
    if not (gs and has_mark(gs, MARK)) then buy() end
  elseif Card.button_hovered(2) then
    if not S.two then buy_upper() elseif balcony_hall(S.hall) then toggle_balcony() end
  elseif Card.button_hovered(3) then
    if not HR.open() then DCT.toast("Close the other menu first", "warning") end
  elseif Card.button_hovered(4) then
    local ok, e = pcall(buy_corner)
    if not ok then DCT.warn("break area: %s", tostring(e)) end
  elseif Card.button_hovered(5) then
    if os.clock() < (S.ops_click or 0) then return end       -- a double click is one click
    S.ops_click = os.clock() + 0.5
    local ok, e = pcall(toggle_ops)
    if not ok then DCT.warn("Ops screen: %s", tostring(e)) end
  end
end)

local function card_state(gs, host, mine)
  if mine then
    local where = S.hall and S.hall.name:gsub("BP_DCT_Location_", "") or "hall"
    local state = { meta = string.format("Yours. The door is on the south wall of the %s: it slides open when someone " ..
      "comes near.", where) }
    if S.two and not balcony_hall(S.hall) then
      state.meta = state.meta .. " Second floor: stairs on the west side. A balcony over the hall comes with the " ..
        "Datacenter hall (this hall is too low for it)."
    elseif S.two then
      state.meta = state.meta .. " Second floor: stairs on the west side" ..
        (cfg.balcony and ", a door upstairs to a balcony over the hall." or "; the balcony is off.")
      state.button2 = cfg.balcony and "Balcony: on" or "Balcony: off"
      state.enabled2 = host
    elseif host then
      state.meta = state.meta .. " Add a second floor with stairs and more sockets" ..
        (balcony_hall(S.hall) and ", and a balcony over the hall." or " (a balcony over the hall comes with the Datacenter hall).")
      local afford = gs:CanAfford(price_upper)
      local confirm = afford and os.clock() < S.confirm2_until
      state.button2 = (confirm and "Confirm " or "2nd floor ") .. money(price_upper)
      state.enabled2 = afford
    end
    if host then                                              -- a second Ops screen in the office, on or off
      local data = DCT.save_data()
      if DCT.has_mark(OPS_MARK) then
        state.button5 = (data and data.ops) and "Ops screen: on" or "Ops screen: off"
        state.enabled5 = data ~= nil
      else
        local afford = gs:CanAfford(price_ops)
        state.button5 = ((afford and os.clock() < S.confirm4_until) and "Confirm " or "Ops screen ") .. money(price_ops)
        state.enabled5 = data ~= nil and afford
        state.meta = state.meta .. " Add a second Ops screen: the hall's live screen on an office wall, E opens the Agent Console."
      end
    end
    if host and S.hall then                                   -- the break area: once per office, while none stands there
      if os.clock() > (S.corner_at or 0) then           -- a look every 3 s is enough
        S.corner_at = os.clock() + 3
        local ok, has = pcall(office_has_corner, S.hall.layout)
        S.corner_has = ok and has
        S.corner_ok = ok
      end
      local ok, has = S.corner_ok, S.corner_has
      if ok and has then
        state.meta = state.meta .. " Break area: built."
      elseif ok then
        local cost = corner_price()
        local afford = gs:CanAfford(cost)
        state.meta = state.meta .. " Add a break area: coffee corner, water cooler, vending machine, plants and two " ..
          "sofas, placed for you in a free corner of the office (ground floor first, then upstairs)."
        state.button4 = ((afford and os.clock() < S.confirm3_until) and "Confirm " or "Break area ") .. money(cost)
        state.enabled4 = afford
      end
    end
    return state
  end
  local meta = "An office behind the south wall of your hall, with power and data ports through the wall. It grows " ..
    "with your hall and takes its furniture along. Furnish it with desks, workstations and sofas from the build menu."
  if not host then return { meta = meta, button = "Host only", enabled = false } end
  if not gs:CanAfford(price) then return { meta = meta, button = "Buy " .. money(price), enabled = false } end
  if os.clock() < S.confirm_until then return { meta = meta, button = "Confirm " .. money(price), enabled = true } end
  return { meta = meta, button = "Buy " .. money(price), enabled = true }
end

-- Two floors and the game's socket rule ----------------------------------------------------------------
-- The game refuses "Leave the cell in front of the sockets of ... free" with things on the other floor (it looks at
-- the floor plan only). In an office with two floors the mod checks again with the things on the same floor
-- (floors.lua) and lets it through when none is in the way. Only for that refusal and only inside the office.

local PORT_CLASS = nil
-- Desks whose preview has no sockets yet: their two inputs at the back (measured on a placed workstation).
local KNOWN_PORTS = { { -75, -12 }, { -75, 12 } }

local function ports_of(a)
  PORT_CLASS = PORT_CLASS or StaticFindObject("/Script/AITycoon.DCTCablePortComponent")
  local list = {}
  if not valid(PORT_CLASS) then return list end
  local comps = a:K2_GetComponentsByClass(PORT_CLASS)
  for i = 1, #comps do
    local c = comps[i]:get()
    local ok, vis = pcall(function() return c:IsVisible() end)
    if valid(c) and ok and vis then
      local w = c:K2_GetComponentLocation()
      list[#list + 1] = { x = w.X, y = w.Y }
    end
  end
  return list
end

local function def_box(def, x, y, yaw)
  local ok, auto = pcall(function() return def.bAutoFootprint end)
  if not ok or auto ~= false then return nil end
  local e, c = def.FootprintExtent, def.FootprintCenter
  return Floors.box(x, y, yaw, e.X, e.Y, c.X, c.Y)
end

-- Footprint and socket cells of a placed thing.
local function shape_of(a, def, corner)
  local p, yaw = a:K2_GetActorLocation(), a:K2_GetActorRotation().Yaw
  local box = valid(def) and def_box(def, p.X, p.Y, yaw)
  if not box then
    local o, e = {}, {}
    a:GetActorBounds(true, o, e, false)
    box = { o.X - e.X + 2, o.Y - e.Y + 2, o.X + e.X - 2, o.Y + e.Y - 2 }
  end
  local cells = {}
  for _, q in ipairs(ports_of(a)) do
    cells[#cells + 1] = Floors.socket_cell(q.x, q.y, p.X, p.Y, yaw, corner[1], corner[2])
  end
  return { box = box, cells = cells, z = p.Z, addr = a:GetAddress() }
end

-- What stands in and around the office, read at most once a second: the check runs every frame while the player
-- holds a refused preview.
local shapes = { at = -10 }
local function office_shapes(L)
  if shapes.L == L and os.clock() - shapes.at < 1 then return shapes.list end
  local area, corner, list = L.upper.area, { grid_corner() }, {}
  for _, m in ipairs(DCT.find_all("BaquBuildManager")) do
    m.Placed:ForEach(function(_, e)
      local v = e:get()
      local a = v.Actor
      if valid(a) then
        local p = a:K2_GetActorLocation()
        if p.X > area[1] - 200 and p.X < area[3] + 200 and p.Y > area[2] - 200 and p.Y < area[4] + 200 then
          local ok, sh = pcall(shape_of, a, v.Definition, corner)
          if ok then list[#list + 1] = sh end
        end
      end
    end)
  end
  shapes = { at = os.clock(), L = L, list = list }
  return list
end

-- Footprint and socket cells of the thing the player holds, at the place asked for. src: the thing being moved, or
-- the build preview.
local function wanted_shape(def, x, y, yaw, src)
  local corner = { grid_corner() }
  local box = def_box(def, x, y, yaw)
  local cells = {}
  if valid(src) then
    local p, syaw = src:K2_GetActorLocation(), src:K2_GetActorRotation().Yaw
    if not box then
      local o, e = {}, {}
      src:GetActorBounds(true, o, e, false)
      local hx, hy = e.X - 2, e.Y - 2
      if math.abs(((yaw - syaw) % 180) - 90) < 45 then hx, hy = hy, hx end
      box = { x - hx, y - hy, x + hx, y + hy }
    end
    local a = math.rad(yaw - syaw)
    local c, s = math.cos(a), math.sin(a)
    for _, pt in ipairs(ports_of(src)) do
      local dx, dy = pt.x - p.X, pt.y - p.Y
      cells[#cells + 1] = Floors.socket_cell(x + dx * c - dy * s, y + dx * s + dy * c, x, y, yaw, corner[1], corner[2])
    end
  end
  local name = valid(def) and def:GetFName():ToString() or ""
  if #cells == 0 and (name:find("Workstation") or name:find("DeskBank") or name:find("DeskRow")) then
    local a = math.rad(yaw)
    local c, s = math.cos(a), math.sin(a)
    for _, lp in ipairs(KNOWN_PORTS) do
      cells[#cells + 1] = Floors.socket_cell(x + lp[1] * c - lp[2] * s, y + lp[1] * s + lp[2] * c, x, y, yaw, corner[1], corner[2])
    end
  end
  return { box = box or Floors.box(x, y, yaw, 50, 50), cells = cells }
end

local function unwrap(v)
  local ok, inner = pcall(function() return v:get() end)
  return (ok and inner ~= nil) and inner or v
end

local function after_can_place(_, ...)
  local H = S.built
  if not (H and S.built_two) then return end
  local check, req
  local args = { ... }
  for i = 1, select("#", ...) do
    local x = unwrap(args[i])
    if x ~= nil then
      local okb, b = pcall(function() return x.bAllowed end)
      if okb and type(b) == "boolean" then
        check = x
      else
        local okz, z = pcall(function() return x.Transform.Translation.Z end)
        if okz and type(z) == "number" then req = x end
      end
    end
  end
  if not (check and req) or check.bAllowed ~= false then return end
  local okr, reason = pcall(function() return check.Reason:ToString() end)
  if not (okr and type(reason) == "string" and reason:find(Floors.REASON, 1, true)) then return end
  local t = req.Transform
  local x, y, z = t.Translation.X, t.Translation.Y, t.Translation.Z
  local r = H.layout.room
  local room = { r.x1, r.y1, r.x2, r.y2 }
  if not (x > room[1] and x < room[3] and y > room[2] and y < room[4]) then return end
  local def = req.Definition
  if not valid(def) then return end
  local q = t.Rotation
  local yaw = math.deg(2 * math.atan(q.Z, q.W))
  local mover
  local okm, mt = pcall(function() return req.MoveTarget end)
  if okm and valid(mt) then mover = mt end
  local src = mover
  if not src then
    local okp, pv = pcall(function() return S.pc.Builder.Preview end)
    if okp and valid(pv) then src = pv end
  end
  local want = wanted_shape(def, x, y, yaw, src)
  local level, skip, others = Floors.level(z, Layout.UPPER), mover and mover:GetAddress(), {}
  for _, o in ipairs(office_shapes(H.layout)) do
    if o.addr ~= skip and Floors.level(o.z, Layout.UPPER) == level then others[#others + 1] = o end
  end
  if Floors.check(want, others, room) then return end      -- something on this floor is in the way: the game is right
  check.bAllowed = true
  pcall(function() check.Reason = FText("") end)
end

DCT.hook("/Script/BaquBuild.BaquBuildRules:CanPlace", nil, after_can_place)

-- The wall ports can't be demolished. Before removing anything, the game asks BaquBuildRules:CanRemove(check,
-- controller, actor, definition), also every frame while the player points at it in demolish mode (checked in game,
-- 2026-12-21). For the office's two ports the mod says no. Only the host decides, so this holds in co-op too.
local PORT_KEEP = "The office's wall sockets can't be removed"
local function after_can_remove(_, check, _, actor)
  local H = S.built
  if not H then return end
  local c, a = unwrap(check), unwrap(actor)
  if not valid(a) then return end
  local okn, name = pcall(function() return a:GetClass():GetFName():ToString() end)
  if not okn then return end
  local p = a:K2_GetActorLocation()
  for _, port in ipairs(H.layout.ports) do
    if name:find(port.name, 1, true) and math.abs(p.X - port.x) < 1 and math.abs(p.Y - port.y) < 1 then
      c.bAllowed = false
      pcall(function() c.Reason = FText(PORT_KEEP) end)
      return
    end
  end
end
DCT.hook("/Script/BaquBuild.BaquBuildRules:CanRemove", nil, after_can_remove)

-- Main loop ----------------------------------------------------------------------------------------

local function tick()
  local gs = current_game()
  local id = gs and ready_world
  if id ~= S.world then reset(id); DCT.log("world: %s", tostring(id and id:match("[^.]+$"))) end
  if not gs then return end
  S.world_obj = gs:GetWorld()
  local host = is_host(gs)
  local mine = has_mark(gs, MARK)
  S.two = mine and DCT.has_mark(UPPER_MARK) or false
  local state = card_state(gs, host, mine)
  if host and not HR.native() then state.button3, state.enabled3 = "HR", true end   -- HR menu when the game has no HR card
  local ok, e = pcall(Card.update, state)
  if not ok and not S.card_warned then S.card_warned = true; DCT.warn("card: %s", tostring(e)) end
  if host then                                                -- desk banks just placed: built for real
    for _, kind in ipairs(Bank.kinds()) do
      local n, rows = kind.n, kind.rows
      local ok3, banks = pcall(DCT.placed, Bank.id(n, rows))
      if ok3 and banks and #banks > 0 then
        local pc = current_player(gs)
        S.banks_seen = S.banks_seen or {}
        for _, b in ipairs(banks) do
          local key = valid(b) and b:GetAddress()
          if pc and key and not S.banks_seen[key] then           -- once: it stays listed while it shrinks away
            S.banks_seen[key] = true
            local ok4, e4 = pcall(build_bank, pc, b, n, rows)
            if not ok4 then DCT.warn("desk bank: %s", tostring(e4)) end
          end
        end
      end
    end
    local ok5, kits = pcall(DCT.placed, Corner.ID)           -- break corners just placed: the game's items
    if ok5 and kits and #kits > 0 then
      local pc = current_player(gs)
      S.banks_seen = S.banks_seen or {}
      for _, k in ipairs(kits) do
        local key = valid(k) and k:GetAddress()
        if pc and key and not S.banks_seen[key] then
          S.banks_seen[key] = true
          local ok6, e6 = pcall(build_corner, pc, k)
          if not ok6 then DCT.warn("break corner: %s", tostring(e6)) end
        end
      end
    end
  end
  if not host or S.failed then return end                    -- guests: not supported yet
  all_layouts()                                               -- read the halls before any wall is changed
  local loc = hall_in_use()
  if not loc then return end
  local H = hall_info(loc)
  if S.hall ~= H then S.hall = H; DCT.log("hall in use: %s, door at x %.0f", H.name, H.layout.door.x) end
  if mine then
    local ok2, e2 = pcall(open_all, H, S.two)
    if not ok2 then S.failed = true; pcall(close_all); error(e2, 0) end   -- once, not twice a second
    local ok4, e4 = pcall(ops_update, H, S.two)
    if not ok4 and S.ops_error ~= e4 then S.ops_error = e4; DCT.warn("Ops screen: %s", tostring(e4)) end
    if not ok4 then S.ops_key = S.ops_key or "failed" end
    local pc = current_player(gs)
    S.pc = pc
    if not DCT.has_mark("In_" .. H.name) then DCT.mark("In_" .. H.name) end
    if pc and S.move_checked ~= H then                       -- first, so the old ports move before new ones are bought
      S.move_checked = H
      for _, from in ipairs(old_offices(gs, H)) do
        local ok3, e3 = pcall(move_office, gs, pc, from, H)
        if not ok3 then DCT.warn("moving the old office: %s", tostring(e3)) end
      end
    end
    if cfg.ports and pc and S.ports_tried ~= H and not DCT.has_mark("WallPorts_" .. H.name) then
      S.ports_tried = H
      local ok3, e3 = pcall(place_ports, H)
      if not ok3 then DCT.warn("ports: %s", tostring(e3)) end
    end
  end
  show_door(H, not mine)
end

-- Console (the ` key, with UE4SS's ConsoleEnablerMod): "office ports" places the wall sockets again. Host only.
-- Missing ports are bought and placed like at first; ports that stand give their office-side sockets again (both
-- floors). UE4SS runs console commands on the game thread.
local function regen_ports()
  local gs = current_game()
  if not gs then return "No game in play." end
  if not is_host(gs) then return "Only the host can place the wall sockets." end
  if not has_mark(gs, MARK) then return "You don't have the office yet." end
  local H = S.hall
  if not H or not current_player(gs) then return "The office isn't ready yet: try again in a moment." end
  local missing = 0
  for _, port in ipairs(H.layout.ports) do if not port_at(port) then missing = missing + 1 end end
  S.ports_tried = H
  place_ports(H)                     -- places what is missing; the ports that stand get their sockets again
  pcall(upper_sockets, H.layout, S.two)
  DCT.log("console: office ports (%d missing in %s)", missing, H.name)
  return missing > 0 and string.format("Placing %d wall socket(s) in the %s office again.", missing,
      H.name:gsub("BP_DCT_Location_", "")) or "Both wall sockets stand: their office-side sockets are back."
end

local COMMANDS = {
  ports = { regen_ports, "place the wall sockets (power and data) again, on both floors" },
}

local ok_cmd, e_cmd = pcall(RegisterConsoleCommandHandler, "office", function(_, params, out)
  local name = params and params[1] and tostring(params[1]):lower() or ""
  local cmd = COMMANDS[name]
  local function say(text)
    pcall(function() out:Log(text) end)
    DCT.log("console: %s", text)
  end
  if not cmd then
    say("The Office commands:")
    for k, c in pairs(COMMANDS) do say("  office " .. k .. ": " .. c[2]) end
    return true
  end
  local ok, r = pcall(cmd[1])
  say(ok and tostring(r) or ("office " .. name .. " failed: " .. tostring(r)))
  if ok then toast(tostring(r)) end
  return true
end)
if not ok_cmd then DCT.warn("console command not available: %s", tostring(e_cmd)) end

DCT.every(500, function()
  local ok, e = pcall(tick)
  if not ok and S.error ~= e then S.error = e; DCT.warn("%s", tostring(e)) end
end)

-- The sliding doors of the real doorways open for whoever comes near.
DCT.every(250, function()
  local ok, e = pcall(drive_slides)
  if not ok and S.slide_error ~= e then S.slide_error = e; DCT.warn("sliding door: %s", tostring(e)) end
end)

-- The live view behind the sliding doors follows the player's eye every frame.
DCT.every(1, function()
  if not S.views or not S.built then return end
  local ok, e = pcall(function()
    local pc = S.pc
    if not valid(pc) then return end
    local cam = pc.PlayerCameraManager
    local r = cam:GetCameraRotation()
    local yaw = math.rad(r.Yaw)
    Portal.update(S.views, cam:GetCameraLocation(), { X = math.cos(yaw), Y = math.sin(yaw) })
  end)
  if not ok and S.view_error ~= e then S.view_error = e; DCT.warn("live view: %s", tostring(e)) end
end)

-- HR (hr.lua): the role is added once per game start, the effects run on the host.
HR.cfg = cfg
cfg.hr_mood = math.max(0, math.min(20, tonumber(cfg.hr_mood) or 5))
cfg.hr_unrest = math.max(0, math.min(50, tonumber(cfg.hr_unrest) or 10))
cfg.hr_pizza = math.max(0, math.min(50, tonumber(cfg.hr_pizza) or 25))
cfg.hr_poach = math.max(0, math.min(50, tonumber(cfg.hr_poach) or 25))
local function add_hr_role()
  local role, why = HR.add_role()
  if role then DCT.log("staff role %d is HR", role) else DCT.warn("no HR role: %s", tostring(why)) end
end
pcall(add_hr_role)                                          -- now, before a save with HR people loads
DCT.on("game_ready", function() HR.reset(); add_hr_role() end)
DCT.on("map_loaded", function() HR.reset() end)
DCT.every(2000, function()
  local ok, e = pcall(HR.tick, cfg, 2)
  if not ok and S.hr_error ~= e then S.hr_error = e; DCT.warn("HR: %s", tostring(e)) end
end)

-- A port that loaded before the halls were readable gets its socket here.
DCT.on("game_ready", function()
  DCT.after(2000, function()
    for _, a in ipairs(DCT.find_all("DCTDistributor")) do pcall(give_socket, a) end
  end)
end)

-- Tests (read-only) ----------------------------------------------------------------------------------

local DATACENTER = { { x = 1015, y = -200, hx = 15, hy = 1730 }, { x = -2015, y = -200, hx = 15, hy = 1730 },
  { x = -500, y = 1515, hx = 1500, hy = 15 }, { x = -500, y = -1915, hx = 1500, hy = 15 } }
local GARAGE = { { x = 1015, y = -200, hx = 15, hy = 480 }, { x = 285, y = -200, hx = 15, hy = 480 },
  { x = 650, y = 265, hx = 350, hy = 15 }, { x = 650, y = -665, hx = 350, hy = 15 } }

DCT.test("hr: salary, mood bonus, unrest and top-up math", function()
  assert(math.abs(HR.salary(45, 1.1, 1, 0.85, 0.075) - 42.075) < 1e-6, "salary")
  assert(HR.bonus(0, 5, 15) == 0 and HR.bonus(2, 5, 15) == 10 and HR.bonus(5, 5, 15) == 15, "bonus")
  assert(HR.hit(10, 0) == 10 and HR.hit(10, 1) == 5 and HR.hit(10, 2) == 2.5, "hit")
  assert(HR.top_up(0, 10, 1, 0.05, 2) == 0.1 and HR.top_up(9.95, 10, 2, 0.05, 2) == 10, "top-up")
  assert(HR.top_up(12, 10, 1, 0.05, 2) == 12 and HR.top_up(-3, 10, 0, 0.05, 2) == -3, "top-up never down, nothing without HR")
end)

DCT.test("hr: the game's staff list has HR as role 6 and the team is readable", function()
  local s = StaticFindObject("/Script/AITycoon.Default__DCTStaffSettings")
  assert(s and s:IsValid(), "staff settings")
  assert(s.Roles:GetArrayNum() == 7, "roles: " .. s.Roles:GetArrayNum())
  assert(s.Roles[7].DisplayName:ToString() == "HR", "role 6 is " .. s.Roles[7].DisplayName:ToString())
  assert(s.Roles[6].DisplayName:ToString() ~= "HR", "technician untouched")
  local st = DCT.game_state().Staff
  assert(st and st:IsValid(), "staff component")
  local e = st.Employees
  for i = 1, e:GetArrayNum() do local _ = e[i].MoodBoost + e[i].Role + e[i].State end
end)

DCT.test("hr: perks (pizza sooner, fewer poaching offers) and the settings they change", function()
  assert(HR.cut(0, 25, 50) == 0 and HR.cut(1, 25, 50) == 0.25 and HR.cut(3, 25, 50) == 0.5, "cut")
  assert(HR.cut(2, 0, 50) == 0, "off when the setting is 0")
  assert(HR.pizza_minutes(8, 0) == 8 and HR.pizza_minutes(8, 0.5) == 4, "pizza")
  assert(HR.poach_minutes(25, 0) == 25 and HR.poach_minutes(25, 0.5) == 50, "poach")
  local s = StaticFindObject("/Script/AITycoon.Default__DCTStaffSettings")
  assert(s and s:IsValid() and s.PizzaCooldownMinutes > 0 and s.PoachMeanMinutes > 0, "staff settings")
  return string.format("now: pizza every %.1f min, poaching every %.1f min", s.PizzaCooldownMinutes, s.PoachMeanMinutes)
end)

DCT.test("hr: names list from names.txt", function()
  local l = HR.parse_names("\239\187\191Ada\r\n\n# comment\n  Grace Hopper  \nada # repeat\n" .. string.rep("x", 41) .. "\nLinus")
  assert(table.concat(l, "|") == "Ada|Grace Hopper|Linus", "parse: " .. table.concat(l, "|"))
  assert(HR.pick_name(l, { ada = true, ["grace hopper"] = true }) == "Linus", "skips taken names")
  assert(HR.pick_name(l, { ada = true, ["grace hopper"] = true, linus = true }) ~= nil, "any name when all are taken")
  assert(HR.pick_name({}, {}) == nil, "empty list")
  assert(#HR.names() > 0, "names.txt or the built-in list")
end)

DCT.test("layout: door where the player chose it in the Datacenter hall", function()
  local L = Layout.compute(Layout.inside(DATACENTER))
  assert(L.door.x == -1810, "door at " .. L.door.x)
  assert(L.room.y2 == -1930 and L.room.x2 <= 1000, "room in the wrong place")
  assert(L.extend % 50 == 0 and L.extend >= 30 + L.room.y2 - L.room.y1, "zone stretch " .. L.extend)
end)

DCT.test("layout: the office grows with the hall", function()
  local want = { Garage = { 700, 700 }, Warehouse = { 900, 700 }, Logistics = { 1300, 800 }, Datacenter = { 1800, 1000 } }
  local halls = {
    Garage = { west = 300, east = 1000, south = -650, north = 250 },
    Warehouse = { west = -400, east = 1000, south = -1100, north = 700 },
    Logistics = { west = -1200, east = 1000, south = -1500, north = 1100 },
    Datacenter = { west = -2000, east = 1000, south = -1900, north = 1500 } }
  local got = {}
  for name, hall in pairs(halls) do
    local L = Layout.compute(hall, 30)
    local w, d = L.room.x2 - L.room.x1, L.room.y2 - L.room.y1
    assert(w == want[name][1] and d == want[name][2], string.format("%s: %d x %d", name, w, d))
    assert(L.extend >= 30 + d, name .. ": zone too short")
    got[#got + 1] = string.format("%s %g x %g m", name, w / 100, d / 100)
  end
  table.sort(got)
  return table.concat(got, ", ")
end)

DCT.test("layout: moving to a bigger hall keeps things on the grid and in the office", function()
  local G = Layout.compute({ west = 300, east = 1000, south = -650, north = 250 }, 30)
  local W = Layout.compute({ west = -400, east = 1000, south = -1100, north = 700 }, 30)
  local dx, dy = Layout.shift(G, W)
  assert(dx == -700 and dy == -450, string.format("shift %d, %d", dx, dy))
  assert(dx % 25 == 0 and dy % 25 == 0, "not whole cells")
  -- A workstation in the Garage office lands in the Warehouse office; the Garage ports land on the Warehouse ports.
  assert(Layout.in_office(G, 600, -1150) and Layout.in_office(W, 600 + dx, -1150 + dy), "workstation not in the office")
  for i, p in ipairs(G.ports) do
    assert(p.x + dx == W.ports[i].x and p.y + dy == W.ports[i].y, p.name .. " does not land on the new port")
  end
  assert(not Layout.in_office(G, G.ports[1].x, G.ports[1].y), "ports are in the hall, not the office")
  return string.format("Garage to Warehouse: %d, %d cm", dx, dy)
end)

DCT.test("game: hall area readable (staff only walk inside it)", function()
  local loc = hall_in_use()
  assert(loc, "no hall in use")
  local s = loc.Size
  assert(s.X > 0 and s.Y > 0, "no hall size")
  local H = S.built
  if H and S.area and S.area:sub(1, #H.id) == H.id and H.loc:GetAddress() == loc:GetAddress() then
    local p, r = loc:K2_GetActorLocation(), H.layout.room
    local x1, y1 = r.x1, r.y1
    if S.built_two then x1, y1 = H.layout.upper.area[1], H.layout.upper.area[2] end
    assert(s.X >= p.X - x1 and s.Y / 2 >= math.abs(y1 - p.Y), "area not stretched over the office")
  end
  return string.format("%s area %.0f x %.0f", short_name(loc), s.X, s.Y)
end)

DCT.test("layout: second floor, stairs staff can walk and a balcony in the hall, in every hall", function()
  local halls = {
    Garage = { west = 300, east = 1000, south = -650, north = 250 },
    Warehouse = { west = -400, east = 1000, south = -1100, north = 700 },
    Logistics = { west = -1200, east = 1000, south = -1500, north = 1100 },
    Datacenter = { west = -2000, east = 1000, south = -1900, north = 1500 } }
  local out
  for name, hall in pairs(halls) do
    local L = Layout.compute(hall, 30)
    local U, r = L.upper, L.room
    local s = U.stairs
    -- Steps the navigation mesh walks: at most 35 cm high, at most 44 degrees steep; the last one meets the landing.
    assert(s.rise <= 35, name .. ": risers " .. s.rise)
    assert(math.deg(math.atan(s.rise, Layout.STAIR_TREAD)) <= 44, name .. ": stairs too steep")
    assert(math.abs(s.steps[#s.steps].top + s.rise - U.z) < 0.01, name .. ": the stairs miss the upper floor")
    -- The stairwell lies west of the office and no farther south than the office's back wall.
    assert(s.x2 <= r.x1 and s.y1 >= r.y1 and s.y2 <= r.y2, name .. ": stairwell out of place")
    -- The openings are on the landings, inside the office's wall.
    assert(s.low.y1 >= s.foot and s.low.y2 <= s.y2, name .. ": lower opening off the landing")
    assert(s.high.y1 >= s.y1 and s.high.y2 <= s.head, name .. ": upper opening off the landing")
    -- The balcony stays in the hall, above the door; the upper door is above the office door.
    local b = U.balcony
    assert(b.x1 >= hall.west and b.x2 <= hall.east and b.y1 == hall.south and b.y2 < hall.north, name .. ": balcony")
    assert(U.door.x1 == L.door.x1 and U.door.z1 > L.door.height and U.door.height < U.height, name .. ": upper door")
    -- The upper sockets are right above the ground floor ones.
    for _, p in ipairs(L.ports) do
      assert(p.socket_up.y == p.socket.y and p.socket_up.z - p.socket.z == U.z - Layout.FLOOR, name .. ": upper socket")
    end
    if name == "Datacenter" then
      out = string.format("Datacenter: stairs x %.0f..%.0f y %.0f..%.0f, %d steps of %.1f cm, balcony x %.0f..%.0f",
        s.x1, s.x2, s.y1, s.y2, #s.steps + 1, s.rise, b.x1, b.x2)
    end
  end
  return out
end)

DCT.test("game: the upper floor fits the hall (build zone, navigation)", function()
  if not (S.built and S.built_two) then return "no second floor in this game: nothing to check" end
  local top = S.built.layout.upper.height + Layout.WALL
  for _, cn in ipairs({ "BaquBuildZone", "BaquBuildGrid" }) do
    local a = DCT.find_all(cn)[1]
    assert(a and valid(a.Area), cn .. " not found")
    local p, e = a.Area:K2_GetComponentLocation(), a.Area:GetScaledBoxExtent()
    assert(p.Z + e.Z >= top - 1, string.format("%s reaches %.0f, the office %.0f", cn, p.Z + e.Z, top))
  end
  local v = DCT.find_all("NavMeshBoundsVolume")[1]
  assert(valid(v), "no navigation bounds")
  local o, e = {}, {}
  v:GetActorBounds(false, o, e, false)
  return string.format("office up to %.0f cm, navigation bounds up to %.0f", top, o.Z + e.Z)
end)

DCT.test("bank: 2 x N and 1 x N desks on the grid, box at the end, a cable to every desk", function()
  local function on_line(v) local r = v % 25; return r < 0.01 or r > 24.99 end
  for _, kind in ipairs(Bank.kinds()) do
    local n, rows = kind.n, kind.rows
    for _, yaw in ipairs({ 0, 90, 180, -90 }) do
      local o = { x = 1000, y = 500, z = 0.6, yaw = yaw }
      local plan = Bank.layout(o, n, rows)
      assert(#plan.desks == rows * n, Bank.id(n, rows) .. ": desk count")
      if rows == 1 then                                       -- one row: the box clears the last desk
        local last = plan.desks[#plan.desks]
        assert(math.max(math.abs(plan.box.x - last.x), math.abs(plan.box.y - last.y)) >= 75 + 28, "box on the last desk")
      end
      local outlets = {}
      for i, d in ipairs(plan.desks) do
        assert(on_line(d.x) and on_line(d.y), "desk " .. i .. " off the grid")
        assert(not outlets[d.outlet] and d.outlet >= 0 and d.outlet <= 7, "outlet " .. d.outlet .. " used twice or out of range")
        outlets[d.outlet] = true
        for j = 1, i - 1 do                                   -- desks don't overlap (150 cm footprints)
          local e = plan.desks[j]
          assert(math.max(math.abs(d.x - e.x), math.abs(d.y - e.y)) >= 150 - 0.01, "desks " .. j .. " and " .. i .. " overlap")
        end
        for _, kind in ipairs({ "power", "data" }) do
          local c = plan.cables[i][kind]
          assert(#c == 5, "cable " .. i .. " " .. kind)
          local last = c[#c]                                  -- the cable ends 7.5 cm short of the desk's socket
          local port = Bank.DESK_PORT[kind]
          local r = math.rad(d.yaw)
          local sx = d.x + port.x * math.cos(r) - port.y * math.sin(r)
          local sy = d.y + port.x * math.sin(r) + port.y * math.cos(r)
          assert(math.abs(math.sqrt((last.x - sx)^2 + (last.y - sy)^2) - Bank.LEAD / 2) < 0.01, "cable " .. i .. " " .. kind .. " misses the socket")
        end
      end
      assert(on_line(plan.box.x) and on_line(plan.box.y), "box off the grid")
      assert(o.x == 1000 and o.y == 500, "the bank's place changed")
    end
  end
  return string.format("2x1..2x%d and 1x%d..1x%d in 4 turns checked", Bank.MAX, Bank.ROW_MIN, Bank.ROW_MAX)
end)

DCT.test("bank: items and the bank buildables readable", function()
  for _, n in ipairs({ "Workstation", "PowerDistributor8", "NetworkSwitch8" }) do assert(build_def(n), n .. " not found") end
  local costs = {}
  for _, kind in ipairs(Bank.kinds()) do
    local id = Bank.id(kind.n, kind.rows)
    local b = DCT.buildable(id)
    assert(b, id .. " is not in the build menu")
    costs[#costs + 1] = tostring(b.Cost)
  end
  return "banks cost " .. table.concat(costs, ", ")
end)

DCT.test("corner: break items on the grid and apart in 4 turns", function()
  local function on_line(v) local r = v % 25; return r < 0.01 or r > 24.99 end
  for _, yaw in ipairs({ 0, 90, 180, -90 }) do
    local o = { x = 1012.5, y = 512.5, z = 0.6, yaw = yaw }     -- the kit stands on a cell centre (grid from 0, 0)
    local plan = Corner.layout(o)
    assert(#plan == #Corner.ITEMS, "item count")
    assert(plan[1].name == "CoffeeCorner" and plan[1].x == o.x and plan[1].y == o.y, "the coffee corner moved")
    local boxes = {}
    for i, it in ipairs(plan) do
      local x1, y1, x2, y2 = Corner.box(it)
      assert(on_line(x1) and on_line(y1) and on_line(x2) and on_line(y2),
        string.format("%s off the grid at yaw %d: %.2f,%.2f..%.2f,%.2f", it.name, yaw, x1, y1, x2, y2))
      for j, b in ipairs(boxes) do
        assert(x1 >= b[3] - 0.01 or x2 <= b[1] + 0.01 or y1 >= b[4] - 0.01 or y2 <= b[2] + 0.01,
          plan[j].name .. " and " .. it.name .. " overlap")
      end
      boxes[i] = { x1, y1, x2, y2 }
    end
  end
  return string.format("%d items, $%d", #Corner.ITEMS, Corner.total())
end)

DCT.test("corner: break area finds a free corner of the room and keeps clear of what's in the way", function()
  local room = { x1 = -400, y1 = -1830, x2 = 500, y2 = -1130 }    -- the Warehouse office, grid from -400, -1850
  local places = Corner.places(room, -400, -1850, {})
  assert(#places > 0, "no place in an empty room")
  assert(places[1].score < 25, "the best place is not in a corner: " .. places[1].score)
  local block = { -400, -1830, 100, -1130 }                     -- the west half taken
  local free = Corner.places(room, -400, -1850, { block })
  assert(#free > 0, "no place in the east half")
  for _, o in ipairs(free) do
    local x1, y1, x2, y2 = Corner.extent(Corner.layout(o))
    assert(not Corner.overlaps({ x1, y1, x2, y2 }, block), "a place overlaps what is in the way")
    assert(x1 >= room.x1 and x2 <= room.x2 and y1 >= room.y1 and y2 <= room.y2, "a place leaves the room")
  end
  assert(#Corner.places(room, -400, -1850, { { -400, -1830, 500, -1130 } }) == 0, "a place in a full room")
  return string.format("%d places in the empty office, %d with half of it taken", #places, #free)
end)

DCT.test("ops: screen as on the hall's, a free wall found, looking at it seen", function()
  -- The hall's screen: actor at 991, -200, 180 (yaw 180), against the wall at x 1000.
  local o = { x = 991, y = -200, z = 0, yaw = 180, scale = 1 }
  local parts = Ops.parts(o)
  assert(#parts == 2 and parts[1].part == "frame" and parts[1].x == 991 and parts[1].z == 180, "frame")
  assert(math.abs(parts[2].x - 990.4) < 0.01 and parts[2].z == 180, "display")
  local x1, _, x2 = Ops.box(o)
  assert(math.abs(x2 - 1000) < 0.01 and math.abs(x1 - 961) < 0.01, "kept clear in front: " .. x1 .. ".." .. x2)
  assert(Ops.looking_at(o, { x = 700, y = -200, z = 170 }, { x = -1, y = 0, z = 0 }) == false, "looking away counts")
  assert(Ops.looking_at(o, { x = 700, y = -200, z = 170 }, { x = 1, y = 0, z = 0 }) == true, "looking at it not seen")
  assert(Ops.looking_at(o, { x = 700, y = 100, z = 170 }, { x = 1, y = 0, z = 0 }) == false, "beside it counts")
  assert(Ops.looking_at(o, { x = -200, y = -200, z = 170 }, { x = 1, y = 0, z = 0 }) == false, "too far counts")
  local room = { x1 = -400, y1 = -1830, x2 = 500, y2 = -1130 }    -- the Warehouse office
  local places = Ops.places(room, {})
  assert(#places > 0 and places[1].scale == 1, "no full-size place in an empty office")
  local block = { -400, -1830, 500, -1300 }                     -- only the north strip free
  for _, q in ipairs(Ops.places(room, { block })) do
    local a1, b1, a2, b2 = Ops.box(q)
    assert(b1 >= -1300 - 0.01 and a1 >= room.x1 and a2 <= room.x2 and b2 <= room.y2 + 0.01, "a place in the way or outside")
  end
  assert(#Ops.places(room, { { -400, -1830, 500, -1130 } }) == 0, "a place in a full room")
  return string.format("%d places in the empty office", #places)
end)

DCT.test("ops: screen mesh, display widget and the Agent Console readable", function()
  for _, p in ipairs({ OPS_FRAME, OPS_WIDGET }) do assert(DCT.object(p), p .. " not found") end
  assert(DCT.object("/Script/UMG.Default__WidgetBlueprintLibrary"), "no widget library")
  assert(DCT.object("/Script/AITycoon.DCTHUD:OpenAgentConsole"), "no OpenAgentConsole on the HUD")
end)

DCT.test("corner: break items and the kit readable", function()
  for name in pairs(Corner.HALF) do assert(build_def(name), name .. " not found") end
  local b = DCT.buildable(Corner.ID)
  assert(b, Corner.ID .. " is not in the build menu")
  return "kit costs " .. tostring(b.Cost)
end)

DCT.test("game: move request and build reach readable", function()
  local s = StaticFindObject("/Script/BaquBuild.Default__BaquBuildSettings")
  assert(valid(s) and s.MaxBuildDistance > 0, "no build settings")
  assert(valid(StaticFindObject("/Script/BaquBuild.BaquBuilderComponent:ServerRequestMove")), "no move request")
  return string.format("reach %.0f cm, %d things built", s.MaxBuildDistance, #placed_actors())
end)

DCT.test("layout: ports on the grid and through the wall in the Garage", function()
  local L = Layout.compute(Layout.inside(GARAGE))
  for _, p in ipairs(L.ports) do
    assert((p.x - L.hall.west) % 25 == 0, p.name .. " x not on a whole cell: " .. p.x)
    assert((p.y - L.hall.south) % 25 == 12.5, p.name .. " y not on a half cell: " .. p.y)
    assert(p.y + p.socket.y < L.wall_outer, p.name .. " socket not on the office side")
    assert(p.x + 30 < L.room.x2, p.name .. " outside the room")
  end
  assert(L.ports[1].x - 30 > L.door.x2, "port in the doorway")
end)

DCT.test("hall in use and its south wall readable", function()
  local loc = hall_in_use()
  assert(loc, "no hall in use")
  local L = all_layouts()[short_name(loc)]
  assert(L, "no layout for " .. short_name(loc))
  return string.format("%s: door at x %.0f, room x %.0f..%.0f y %.0f..%.0f", short_name(loc),
    L.door.x, L.room.x1, L.room.x2, L.room.y1, L.room.y2)
end)

DCT.test("save marks, port items and Locations page readable", function()
  local gs = DCT.game_state()
  assert(gs, "no game")
  local n = 0
  gs:GetProgression().XPMarks:ForEach(function() n = n + 1 end)
  for _, name in ipairs({ "PowerDistributor3", "NetworkSwitch3" }) do
    assert(DCT.object("/Game/DCT/Data/DA_Build_" .. name .. ".DA_Build_" .. name), name .. " not found")
  end
  assert(#(FindAllOf("DCTLocationsPageWidget") or {}) > 0, "no Locations page")
  assert(#zone_boxes() == 2, "build zone and grid not found")
  return string.format("%d marks, office bought: %s", n, tostring(has_mark(gs, MARK)))
end)

DCT.test("floors: a desk downstairs no longer blocks the same spot upstairs, one on the same floor still does", function()
  -- Measured: a workstation at -1500,-2400 (yaw 0) has its sockets at -1575,-2412 and -1575,-2388; grid corner
  -- -2000,-2950. Upstairs the game refused a workstation at -1525,-2325 for that desk's socket cell.
  local below = { box = Floors.box(-1500, -2400, 0, 75, 75), z = 0.6,
    cells = { Floors.socket_cell(-1575, -2412, -1500, -2400, 0, -2000, -2950),
      Floors.socket_cell(-1575, -2388, -1500, -2400, 0, -2000, -2950) } }
  assert(below.cells[1][1] == -1600 and below.cells[1][2] == -2425 and below.cells[2][2] == -2400, "socket cells")
  local want = { box = Floors.box(-1525, -2325, 0, 75, 75), cells = {} }
  local room = { -2000, -2930, -200, -1930 }
  assert(Floors.check(want, { below }, room), "the floor plan check should see the desk below")
  assert(Floors.level(320, Layout.UPPER) == 2 and Floors.level(0.6, Layout.UPPER) == 1, "levels")
  assert(Floors.check(want, {}, room) == nil, "upstairs with nothing on that floor: allowed")
  -- A turned desk: its sockets face the other way.
  local c = Floors.socket_cell(-1500 + 75, -2400 + 12, -1500, -2400, 180, -2000, -2950)
  assert(c[1] == -1425 and c[3] == -1400, "cell of a turned desk")
  assert(Floors.check({ box = Floors.box(-1000, -2000, 0, 75, 75), cells = {} }, {}, room), "a desk across the wall")
end)
