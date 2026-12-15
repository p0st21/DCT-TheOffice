-- The Office: buy an office room behind the south wall of the hall, with a power and a data port next to its door.
-- Decoration only: the room is a place to build the game's own office items (desks, workstations, sofas, ...).
--
-- How it works (the approach comes from the OutdoorArea mod by MajinBarx, MIT License):
-- - The purchase is a mark in the save's own list of XP marks, so the save remembers it without a file.
-- - The room is made of simple shapes and built again after every load. The game does not save it.
-- - The hall is one 3D model that can't be cut, so the doorway shows a painted view on both sides, and the wall's
--   collision box is replaced by three boxes around the doorway.
-- - Office and cable items may be built outside the hall's build zone while the office is owned.
-- - The ports are the game's own Power junction and Network junction, placed with the game's own build call, so
--   they are saved and work like any other.
--
-- Single player / host only: guests in co-op do not get the room.
local Layout = require("layout")
local Hint = require("hint")
local Letters = require("letters")

local cfg = DCT.config({ price = 2500000, buy_key = "E", lights = true, ports = true, sign = true })
local price = math.floor(math.max(0, tonumber(cfg.price) or 2500000))
local buy_key = type(cfg.buy_key) == "string" and cfg.buy_key ~= "" and cfg.buy_key or "E"

local MARK = "Mod_TheOffice"            -- in the save's list of XP marks: the office is bought
local PORTS_MARK = "Mod_TheOffice_Ports_" -- .. hall: the ports were placed in this hall
local LOCATION = 7                      -- EDCTFinanceCategory::Location, the same as buying a hall
local FLOOR = 0.6                       -- floor height of the halls
local EYE, DISTANCE = 165, 300          -- for the painted views in the doorway

-- Items that may be built in the office. Cable items too, so power and data can be run inside.
local ITEMS = {
  "Desk", "OfficeChair", "Workstation", "Sofa", "CoffeeCorner", "Plant", "TallPlant", "FloorLamp", "MobileWhiteboard",
  "WaterCooler", "VendingMachine", "ArcadeMachine", "RecycleBin", "FireExtinguisher", "Wardrobe", "WallSign",
  "WallShelf", "WallShelf_1x1", "WallRevenueBoard", "GlassPartition", "GlassPartition25cm", "OfficePartition",
  "OfficePartition25cm", "HalfWall", "HalfWall25cm", "HalfWallPost",
  "PowerJunction", "NetworkJunction", "PowerRepeater", "NetworkRepeater", "PowerDistributor", "PowerDistributor3",
  "PowerDistributor8", "PowerDistributor12", "NetworkSwitch", "NetworkSwitch3", "NetworkSwitch8", "NetworkSwitch12",
  "CableShelf", "CableShelf_1x1", "RepeaterCableShelf",
}
-- OutdoorArea allows these outside too: never switch them off while it is loaded.
local SHARED = { PowerJunction = true, PowerRepeater = true, PowerDistributor = true, PowerDistributor3 = true,
  PowerDistributor8 = true, CableShelf = true, CableShelf_1x1 = true }

local CARPET, WALL, CEILING, TRIM = { 0.10, 0.12, 0.16 }, { 0.55, 0.55, 0.52 }, { 0.62, 0.62, 0.62 }, { 0.08, 0.08, 0.09 }
local DOOR_WOOD, FRAME, PANEL, SIGN_TEXT = { 0.30, 0.18, 0.09 }, { 0.75, 0.75, 0.75 }, { 0.02, 0.025, 0.04 }, { 0.9, 0.55, 0.05 }
local LAMP = { 1, 1, 0.95 }

local function valid(o)
  if o == nil then return false end
  local ok, r = pcall(function() return o:IsValid() end)
  return ok and r == true
end

local function money(n)
  local s = tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse()
  return (s:gsub("^,", ""))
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

-- The hall in use -------------------------------------------------------------------------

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

-- The hall in use is the only one whose walls have collision. Our own shrunk wall keeps it on, so this still works
-- after the doorway is open.
local function hall_in_use()
  for _, loc in ipairs(DCT.find_all("DCTLocation")) do
    local on = false
    loc.Walls:ForEach(function(_, e) local c = e:get(); if valid(c) and c:GetCollisionEnabled() ~= 0 then on = true end end)
    if on then return loc end
  end
end

-- Everything below belongs to one loaded world.
local S = {}
local function reset(world)
  S = { world = world, halls = {}, actors = {}, offer = nil, message_until = 0, confirm_until = 0 }
  Hint.reset()
end

-- Shapes -----------------------------------------------------------------------------------

local function class(path)
  local c = StaticFindObject(path)
  if not valid(c) then error(path .. " not found", 0) end
  return c
end

local function spawn(list, path, x, y, z)
  local a = S.world_obj:SpawnActor(class(path), { X = x, Y = y, Z = z }, { Pitch = 0, Yaw = 0, Roll = 0 })
  if not valid(a) then error("could not create " .. path, 0) end
  list[#list + 1] = a
  return a
end

-- A box from corner to corner. color = nil: invisible. solid = false: no collision.
local function block(list, x1, y1, z1, x2, y2, z2, color, solid)
  if x2 - x1 < 0.01 or y2 - y1 < 0.01 or z2 - z1 < 0.01 then return end
  local a = spawn(list, "/Script/Engine.StaticMeshActor", (x1 + x2) / 2, (y1 + y2) / 2, (z1 + z2) / 2)
  local c = a.StaticMeshComponent
  c:SetMobility(2)
  c:SetStaticMesh(class("/Engine/BasicShapes/Cube.Cube"))
  a:SetActorScale3D({ X = (x2 - x1) / 100, Y = (y2 - y1) / 100, Z = (z2 - z1) / 100 })
  c:SetCollisionEnabled(solid == false and 0 or 3)
  if color then
    local m = c:CreateDynamicMaterialInstance(0, class("/Engine/BasicShapes/BasicShapeMaterial.BasicShapeMaterial"), FName("None"))
    if valid(m) then m:SetVectorParameterValue(FName("Color"), { R = color[1], G = color[2], B = color[3], A = 1 }) end
  else
    a:SetActorHiddenInGame(true)
  end
  return a
end

local function destroy(list)
  for _, a in ipairs(list or {}) do if valid(a) then a:K2_DestroyActor() end end
end

-- Painted views in the doorway ---------------------------------------------------------------
-- Flat boxes in the doorway, drawn as an eye 1.65 m high and 3 m in front of the door would see what lies behind.
-- face: y of the wall face; toward: +1 if the viewer is at larger y (the hall), -1 if at smaller y (the office).

local function painter(list, L, face, toward)
  local d = L.door
  local function rect(layer, x1, z1, x2, z2, color)       -- higher layers lie in front
    local front = face + toward * layer * 0.6
    local back = face - toward * (3 - layer * 0.5)          -- no two layers share a plane, or they flicker
    block(list, math.max(x1, d.x1), math.min(front, back), math.max(z1, FLOOR),
      math.min(x2, d.x2), math.max(front, back), math.min(z2, d.height), color, false)
  end
  local function seen(depth)                               -- where something at this depth appears on the door
    local f = DISTANCE / (DISTANCE + depth)
    return function(z) return EYE + (z - EYE) * f end, function(x) return d.x + (x - d.x) * f end
  end
  return rect, seen
end

local function paint_office(L)                             -- seen from the hall: carpet, walls, ceiling, a lamp
  local list, r, d = S.actors, L.room, L.door
  local rect, seen = painter(list, L, L.wall_inner + 4, 1)
  local zb, xb = seen(r.y2 - r.y1 + (L.wall_inner - L.wall_outer))
  rect(0, d.x1, FLOOR, d.x2, d.height, WALL)                -- side walls
  rect(1, d.x1, FLOOR, d.x2, zb(FLOOR), CARPET)              -- floor up to the back wall
  rect(1, d.x1, zb(r.height), d.x2, d.height, CEILING)
  rect(2, xb(r.x1), zb(FLOOR), xb(r.x2), zb(r.height), { 0.6, 0.6, 0.57 })   -- back wall, a bit brighter
  rect(3, xb(r.x1), zb(FLOOR), xb(r.x2), zb(FLOOR + 10), TRIM)               -- skirting
  local zl = seen((r.y2 - r.y1) / 2)
  rect(3, d.x - 20, zl(r.height) - 4, d.x + 20, zl(r.height), LAMP)         -- ceiling lamp
end

local function paint_hall(L)                               -- seen from the office: hall floor, far wall, light strip
  local rect, seen = painter(S.actors, L, L.wall_outer - 4, -1)
  local d = L.door
  local z = seen(L.hall.north - L.hall.south)
  rect(0, d.x1, FLOOR, d.x2, d.height, { 0.05, 0.06, 0.10 })
  rect(1, d.x1, FLOOR, d.x2, z(0), { 0.38, 0.28, 0.39 })    -- colours as in OutdoorArea's view of the hall
  rect(1, d.x1, z(0), d.x2, z(430), { 0.13, 0.13, 0.22 })
  rect(2, d.x1, z(60), d.x2, z(60) + 2, { 0.6, 1, 1 })
end

-- The room ------------------------------------------------------------------------------------

local function build_room(L)
  local list, r, d = S.actors, L.room, L.door
  local t = 15                                              -- thickness of the office's own walls
  -- Not movable: in co-op the game sends positions relative to a movable floor (see OutdoorArea).
  local floor = block(list, r.x1 - t, r.y1 - t, FLOOR - 20, r.x2 + t, r.y2, FLOOR, CARPET)
  floor.StaticMeshComponent:SetMobility(1)
  block(list, r.x1 - t, r.y1 - t, r.height, r.x2 + t, r.y2, r.height + t, CEILING)
  block(list, r.x1 - t, r.y1 - t, FLOOR, r.x1, r.y2, r.height, WALL)      -- west
  block(list, r.x2, r.y1 - t, FLOOR, r.x2 + t, r.y2, r.height, WALL)      -- east
  block(list, r.x1, r.y1 - t, FLOOR, r.x2, r.y1, r.height, WALL)          -- south (back)
  -- North: the office's own face of the hall wall, with the doorway left open.
  local y1, y2 = r.y2 - 3, r.y2
  block(list, r.x1, y1, FLOOR, d.x1, y2, r.height, WALL)
  block(list, d.x2, y1, FLOOR, r.x2, y2, r.height, WALL)
  block(list, d.x1, y1, d.height, d.x2, y2, r.height, WALL)
  -- Skirting along the walls and a frame around the doorway on both sides.
  block(list, r.x1, r.y1, FLOOR, r.x2, r.y1 + 2, FLOOR + 10, TRIM, false)
  block(list, r.x1, r.y1, FLOOR, r.x1 + 2, r.y2 - 3, FLOOR + 10, TRIM, false)
  block(list, r.x2 - 2, r.y1, FLOOR, r.x2, r.y2 - 3, FLOOR + 10, TRIM, false)
  for _, y in ipairs({ { r.y2 - 5, r.y2 - 3 }, { L.wall_inner, L.wall_inner + 5 } }) do
    block(list, d.x1 - 10, y[1], FLOOR, d.x1, y[2], d.height + 10, FRAME, false)
    block(list, d.x2, y[1], FLOOR, d.x2 + 10, y[2], d.height + 10, FRAME, false)
    block(list, d.x1 - 10, y[1], d.height, d.x2 + 10, y[2], d.height + 10, FRAME, false)
  end
  -- Ceiling lamps: white panels, with lights under them if wanted.
  local w = r.x2 - r.x1
  local n = math.max(1, math.floor(w / 300 + 0.5))
  for i = 1, n do
    for _, f in ipairs({ 0.3, 0.7 }) do
      local x, y = r.x1 + w * (i - 0.5) / n, r.y1 + (r.y2 - r.y1) * f
      block(list, x - 60, y - 30, r.height - 3, x + 60, y + 30, r.height, LAMP, false)
      if cfg.lights then
        local c = spawn(list, "/Script/Engine.PointLight", x, y, r.height - 40).PointLightComponent
        c:SetMobility(2)
        c:SetCastShadows(true)                               -- so the walls keep the light out of the hall
        c:SetAttenuationRadius(450)
        c:SetIntensity(9000)
      end
    end
  end
  paint_office(L)
  paint_hall(L)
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

-- Three boxes around the doorway take over from the south wall. The game may switch the wall of the hall in use
-- on again at any time, so it stays on, but shrunk to a sliver away from the doorway.
local function open_wall(H)
  local w, d = H.south, H.layout.door
  if not H.parts then
    if w.x > d.x1 - 1 and w.x < d.x2 + 1 then error("the middle of the wall is in the doorway", 0) end
    local bottom, top = w.z - w.hz, w.z + w.hz
    H.parts = {
      wall_box(H.loc, w.comp, w.x - w.hx, d.x1, w.y, w.hy, bottom, top),
      wall_box(H.loc, w.comp, d.x2, w.x + w.hx, w.y, w.hy, bottom, top),
      wall_box(H.loc, w.comp, d.x1, d.x2, w.y, w.hy, d.height, top),
    }
  end
  for _, c in ipairs(H.parts) do if valid(c) and c:GetCollisionEnabled() == 0 then c:SetCollisionEnabled(3) end end
  if w.comp:GetScaledBoxExtent().X > 2 then w.comp:SetBoxExtent({ X = 1, Y = w.hy, Z = 1 }, true) end
end

local function close_wall(H)
  if valid(H.south.comp) then H.south.comp:SetBoxExtent({ X = H.south.hx, Y = H.south.hy, Z = H.south.hz }, true) end
  for _, c in ipairs(H.parts or {}) do if valid(c) then c:SetCollisionEnabled(0) end end
end

-- Build rules -------------------------------------------------------------------------------------

local function allow_items(on)
  local n = 0
  for _, name in ipairs(ITEMS) do
    local def = DCT.object("/Game/DCT/Data/DA_Build_" .. name .. ".DA_Build_" .. name)
    if def then
      n = n + 1
      local keep = not on and SHARED[name] and DCT.is_loaded("OutdoorArea")
      if not keep and DCT.get(def, "Placement.bIgnoreZones") ~= on then DCT.set(def, "Placement.bIgnoreZones", on) end
    end
  end
  return n
end

-- The hall's layout, read once per hall and world, before the mod changes its wall.
local function hall_info(loc)
  local id = loc:GetFullName()
  local H = S.halls[id]
  if H then return H end
  local walls = side_walls(loc)
  local inside, thick = Layout.inside(walls)
  if not inside then error(thick, 0) end
  local L, why = Layout.compute(inside, thick)
  if not L then error(why, 0) end
  local south
  for _, w in ipairs(walls) do if w.hx > w.hy and (not south or w.y < south.y) then south = w end end
  H = { id = id, name = loc:GetFullName():match("[^.]+$"), loc = loc, layout = L,
    south = { comp = south.comp, x = south.x, y = south.y, z = south.z, hx = south.hx, hy = south.hy, hz = south.hz } }
  S.halls[id] = H
  return H
end

-- Before the purchase: a closed door with a sign ---------------------------------------------------

local function build_offer(H, host)
  local list, L = {}, H.layout
  local d, face = L.door, L.wall_inner
  local function plate(depth, x1, z1, x2, z2, color) block(list, x1, face, z1, x2, face + depth, z2, color, false) end
  local function write(text, zc, width, height, depth, color)
    local boxes, dots = Letters.boxes(text)
    local s = math.min(width / dots, height / 7)
    local left, bottom = d.x - dots * s / 2, zc - 3.5 * s
    for _, q in ipairs(boxes) do
      plate(depth, left + q[1] * s, bottom + q[2] * s, left + (q[1] + q[3]) * s, bottom + (q[2] + q[4]) * s, color)
    end
  end
  plate(4, d.x1, FLOOR, d.x2, d.height, DOOR_WOOD)
  plate(5, d.x1 - 10, FLOOR, d.x1, d.height + 10, FRAME)
  plate(5, d.x2, FLOOR, d.x2 + 10, d.height + 10, FRAME)
  plate(5, d.x1 - 10, d.height, d.x2 + 10, d.height + 10, FRAME)
  plate(8, d.x2 - 22, 100, d.x2 - 8, 106, FRAME)            -- handle
  plate(3, d.x - 140, d.height + 25, d.x + 140, d.height + 135, PANEL)
  write("OFFICE", d.height + 112, 200, 26, 4, SIGN_TEXT)
  write(host and ("$" .. money(price)) or "HOST BUYS", d.height + 78, 220, 20, 4, { 0.9, 0.9, 0.9 })
  write(host and ("PRESS " .. buy_key) or "", d.height + 45, 220, 20, 4, SIGN_TEXT)
  return list
end

local function show_offer(H, on, host)
  if S.offer and (not on or S.offer.hall ~= H) then destroy(S.offer.list); S.offer = nil end
  if not on or S.offer or S.no_offer then return end
  local ok, r = pcall(build_offer, H, host)
  if ok then S.offer = { hall = H, list = r }; DCT.log("door and sign built in %s", H.name)
  else S.no_offer = true; DCT.warn("no sign: %s", tostring(r)) end   -- the office can still be bought
end

-- The ports: the game's own junctions, placed like the player would --------------------------------

local function place_ports(gs, pc, H)
  local mark = PORTS_MARK .. H.name:gsub("_C_%d+$", "")
  if has_mark(gs, mark) then return end
  local builder = pc:GetBuilder()
  local yaw = math.rad(90) / 2                               -- turned to face into the hall
  local placed = 0
  for _, p in ipairs(H.layout.ports) do
    local def = DCT.object("/Game/DCT/Data/DA_Build_" .. p.name .. ".DA_Build_" .. p.name)
    if def then
      local ok, e = pcall(function()
        builder:ServerRequestPlace(def, { Rotation = { X = 0, Y = 0, Z = math.sin(yaw), W = math.cos(yaw) },
          Translation = { X = p.x, Y = p.y, Z = FLOOR }, Scale3D = { X = 1, Y = 1, Z = 1 } }, 0, nil, nil, 0)
      end)
      if ok then placed = placed + 1 else DCT.warn("could not place %s: %s", p.name, tostring(e)) end
    end
  end
  add_mark(gs, mark)                                         -- once per hall, also if the player removes them later
  DCT.log("asked the game to place %d ports in %s", placed, H.name)
end

-- Open and close --------------------------------------------------------------------------------

local function close_all()
  destroy(S.actors); S.actors = {}
  for _, H in pairs(S.halls) do close_wall(H) end
  S.built = nil
  if S.allowed then allow_items(false); S.allowed = nil end
end

local function open_all(H)
  if S.built ~= H then
    if S.built then close_all() end
    build_room(H.layout)
    S.built = H
    DCT.log("office built behind %s, %d objects", H.name, #S.actors)
  end
  open_wall(H)
  if not S.allowed then S.allowed = allow_items(true); DCT.log("%d office items allowed in the office", S.allowed) end
end

-- Buying ------------------------------------------------------------------------------------------

local function say(text, seconds) S.message, S.message_until = { text = text }, os.clock() + seconds end

-- E is also the game's key for using things, so the door only counts while the player looks at it from close by.
local function near_door(pc, H)
  local L = H.layout
  local pawn = pc.Pawn
  if not valid(pawn) then return false end
  local p = pawn:K2_GetActorLocation()
  if p.Y < L.wall_inner or p.Y > L.wall_inner + 400 or math.abs(p.X - L.door.x) > 300 then return false end
  local ok, hit = pcall(function()
    local cam = pc.PlayerCameraManager
    local c, r = cam:GetCameraLocation(), cam:GetCameraRotation()
    local pitch, yaw = math.rad(r.Pitch), math.rad(r.Yaw)
    local dx, dy, dz = math.cos(pitch) * math.cos(yaw), math.cos(pitch) * math.sin(yaw), math.sin(pitch)
    if dy > -0.05 then return false end                      -- not facing the wall
    local t = (L.wall_inner + 4 - c.Y) / dy
    if t < 0 or t > 450 then return false end
    local x, z = c.X + dx * t, c.Z + dz * t
    return math.abs(x - L.door.x) < 150 and z > 0 and z < L.door.height + 140
  end)
  if ok then return hit end
  return true
end

local function buy()
  local gs = current_game()
  if not gs or S.world ~= ready_world or S.failed or not S.hall then return end
  local pc = current_player(gs)
  if not pc or not is_host(gs) or has_mark(gs, MARK) or not near_door(pc, S.hall) then return end
  if not gs:CanAfford(price) then return end
  if os.clock() > S.confirm_until then S.confirm_until = os.clock() + 6; return end
  S.confirm_until = 0
  show_offer(S.hall, false)
  -- Build first, then charge: nobody pays for an office that could not be built.
  local ok, e = pcall(open_all, S.hall)
  if ok and (price == 0 or gs:TrySpendMoney(price, LOCATION)) then
    if not add_mark(gs, MARK) then DCT.warn("the purchase could not be stored in the save") end
    say("The office is yours. Come in!", 6)
    DCT.log("bought for %d", price)
  else
    S.failed = true
    pcall(close_all)
    DCT.warn("office not built: %s", tostring(e))
    say("The office could not be built. Nothing was charged.", 8)
  end
end

DCT.key(buy_key, buy)

-- Main loop ----------------------------------------------------------------------------------------

local function tick()
  local gs = current_game()
  local id = gs and ready_world
  if id ~= S.world then reset(id); DCT.log("world: %s", tostring(id and id:match("[^.]+$"))) end
  if not gs or S.failed then return end
  S.world_obj = gs:GetWorld()
  local host = is_host(gs)
  if not host then return end                                -- guests: not supported yet
  local loc = hall_in_use()
  if not loc then return end
  local H = hall_info(loc)
  if S.hall ~= H then S.hall = H; DCT.log("hall in use: %s, door at x %.0f", H.name, H.layout.door.x) end
  local mine = has_mark(gs, MARK)
  local pc = current_player(gs)
  if mine then
    local ok, e = pcall(open_all, H)
    if not ok then S.failed = true; pcall(close_all); error(e, 0) end   -- once, not twice a second
    if cfg.ports and pc and S.ports_tried ~= H then
      S.ports_tried = H
      local ok2, e2 = pcall(place_ports, gs, pc, H)
      if not ok2 then DCT.warn("ports: %s", tostring(e2)) end
    end
  end
  show_offer(H, cfg.sign and not mine, host)
  if not pc then return end
  local msg
  if os.clock() < S.message_until then msg = S.message
  elseif not mine and near_door(pc, H) then
    local cost = "$" .. money(price)
    if not gs:CanAfford(price) then msg = { text = "Not enough money for the office", sub = cost }
    else msg = { key = buy_key, text = os.clock() < S.confirm_until and "Confirm purchase" or "Buy office", sub = cost } end
  end
  Hint.show(pc, msg)
end

DCT.every(500, function()
  local ok, e = pcall(tick)
  if not ok and S.error ~= e then S.error = e; DCT.warn("%s", tostring(e)) end
end)

-- Tests (read-only) ----------------------------------------------------------------------------------

DCT.test("layout: door where the player chose it in the Datacenter hall", function()
  local hall, thick = Layout.inside({ { x = 1015, y = -200, hx = 15, hy = 1730 }, { x = -2015, y = -200, hx = 15, hy = 1730 },
    { x = -500, y = 1515, hx = 1500, hy = 15 }, { x = -500, y = -1915, hx = 1500, hy = 15 } })
  local L = Layout.compute(hall, thick)
  assert(L.door.x == -1810, "door at " .. L.door.x)
  assert(L.room.y2 == -1930 and L.room.x2 <= 1000, "room in the wrong place")
end)

DCT.test("layout: room stays west of the east wall in the Garage", function()
  local hall, thick = Layout.inside({ { x = 1015, y = -200, hx = 15, hy = 480 }, { x = 285, y = -200, hx = 15, hy = 480 },
    { x = 650, y = 265, hx = 350, hy = 15 }, { x = 650, y = -665, hx = 350, hy = 15 } })
  local L = Layout.compute(hall, thick)
  assert(L.room.x2 == 1000 and L.ports[2].x + 50 < 1000, "too far east")
end)

DCT.test("hall in use and its south wall readable", function()
  local loc = hall_in_use()
  assert(loc, "no hall in use")
  local inside, thick = Layout.inside(side_walls(loc))
  assert(inside, thick)
  local L = Layout.compute(inside, thick)
  return string.format("%s: door at x %.0f, room x %.0f..%.0f y %.0f..%.0f", loc:GetFullName():match("[^.]+$"),
    L.door.x, L.room.x1, L.room.x2, L.room.y1, L.room.y2)
end)

DCT.test("save marks and office items readable", function()
  local gs = DCT.game_state()
  assert(gs, "no game")
  local n = 0
  gs:GetProgression().XPMarks:ForEach(function() n = n + 1 end)
  local found = 0
  for _, name in ipairs(ITEMS) do if DCT.object("/Game/DCT/Data/DA_Build_" .. name .. ".DA_Build_" .. name) then found = found + 1 end end
  assert(found == #ITEMS, string.format("%d of %d office items found", found, #ITEMS))
  return string.format("%d marks, office bought: %s", n, tostring(has_mark(gs, MARK)))
end)
