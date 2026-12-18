-- Live view through the doorway. The hall is one 3D model that can't be cut, so each side of the doorway gets a flat
-- panel that shows what a camera behind it sees. The camera sits at the player's eye, looks straight through the wall
-- and uses an off-axis projection whose window is exactly the door opening. Its near plane is the cut: everything
-- between the eye and the cut, such as the hall's wall, is left out. Verified in game with the Garage (2026-12-15).
local Portal = {}

Portal.RANGE = 1500        -- cameras only run while the player is this close to the door (cm)
Portal.MIN = 5             -- ... and at least this far in front of the panel
local UNLIT = "/Engine/EngineMaterials/Widget3DPassThrough_Opaque_OneSided.Widget3DPassThrough_Opaque_OneSided"

local function valid(o)
  if o == nil then return false end
  local ok, r = pcall(function() return o:IsValid() end)
  return ok and r == true
end

-- An off-axis perspective (UE's reversed Z, row vectors): the window l..r, b..t lies at distance dist in front of the
-- eye; nothing nearer than near is drawn.
function Portal.matrix(dist, near, l, r, b, t)
  local A, B = 2 * dist / (r - l), 2 * dist / (t - b)
  local C, D = -(r + l) / (r - l), -(t + b) / (t - b)
  return { XPlane = { X = A, Y = 0, Z = 0, W = 0 }, YPlane = { X = 0, Y = B, Z = 0, W = 0 },
    ZPlane = { X = C, Y = D, Z = 0, W = 1 }, WPlane = { X = 0, Y = 0, Z = near, W = 0 } }
end

-- One side of the doorway. o: { world, door = { x1, x2, z1, z2 }, side = 1 (viewer in the hall, at larger y) or
-- -1 (viewer in the office), plane = y of the panel, cut = y of the near plane, view = how far the camera sees,
-- hide = components the camera leaves out, list = actors to remove later, pixels = height of the picture }.
function Portal.create(o)
  local d = o.door
  local K = StaticFindObject("/Script/Engine.Default__KismetRenderingLibrary")
  local height = o.pixels or 1024
  local width = math.floor(height * (d.x2 - d.x1) / (d.z2 - d.z1) + 0.5)
  local rt = K:CreateRenderTarget2D(o.world, width, height, 2, { R = 0, G = 0, B = 0, A = 1 }, false, false)
  if not valid(rt) then error("no render target", 0) end

  local cam = o.world:SpawnActor(StaticFindObject("/Script/Engine.SceneCapture2D"), { X = (d.x1 + d.x2) / 2, Y = o.plane + 300 * o.side, Z = 160 },
    { Pitch = 0, Yaw = 0, Roll = 0 })
  if not valid(cam) then error("no camera", 0) end
  o.list[#o.list + 1] = cam
  cam:K2_SetActorRotation({ Pitch = 0, Yaw = o.side > 0 and -90 or 90, Roll = 0 }, false)
  local c = cam.CaptureComponent2D
  c.TextureTarget = rt
  c.CaptureSource = 2                                     -- final colour, as the player sees it
  c.bUseCustomProjectionMatrix = true
  c.bCaptureEveryFrame = false
  c.bCaptureOnMovement = false
  pcall(function() c.MaxViewDistanceOverride = o.view end)
  for _, h in ipairs(o.hide or {}) do pcall(function() c:HideComponent(h) end) end
  -- The other side's door leaf stands in this camera's way: a block, seen from both sides.
  for _, a in ipairs(o.hide_actors or {}) do pcall(function() c:HideActorComponents(a, false) end) end

  local panel = o.world:SpawnActor(StaticFindObject("/Script/Engine.StaticMeshActor"),
    { X = (d.x1 + d.x2) / 2, Y = o.plane, Z = (d.z1 + d.z2) / 2 }, { Pitch = 0, Yaw = 0, Roll = 0 })
  if not valid(panel) then error("no panel", 0) end
  o.list[#o.list + 1] = panel
  local m = panel.StaticMeshComponent
  m:SetMobility(2)
  m:SetStaticMesh(StaticFindObject("/Engine/BasicShapes/Plane.Plane"))
  m:SetCollisionEnabled(0)
  m:SetCastShadow(false)
  local mat = m:CreateDynamicMaterialInstance(0, StaticFindObject(UNLIT), FName("None"))
  if not valid(mat) then error("no panel material", 0) end
  mat:SetTextureParameterValue(FName("SlateUI"), rt)
  -- The plane faces up; turned so that it faces the viewer, with the picture's left on the viewer's left.
  panel:K2_SetActorRotation(o.side > 0 and { Pitch = 0, Yaw = 0, Roll = 90 } or { Pitch = 0, Yaw = 180, Roll = 90 }, false)
  panel:SetActorScale3D({ X = (d.x2 - d.x1) / 100, Y = (d.z2 - d.z1) / 100, Z = 1 })

  local v = { cam = cam, panel = panel, comp = c, rt = rt, door = d, side = o.side, plane = o.plane, cut = o.cut,
    leaf = o.leaf or {}, on = false }
  Portal.show(v, false)
  return v
end

-- on: the live picture; off: the closed door (o.leaf), as seen from far away. The panel holds the last picture,
-- so without a leaf it would show an old or black picture while the camera rests.
function Portal.show(v, on)
  pcall(function() v.panel:SetActorHiddenInGame(not on) end)
  for _, a in ipairs(v.leaf) do pcall(function() a:SetActorHiddenInGame(on) end) end
end

-- Every frame: the camera of the side the player is on follows the eye; the other one rests.
function Portal.update(views, eye, look)
  for _, v in ipairs(views) do
    if valid(v.cam) then
      local d = v.door
      local dist = (eye.Y - v.plane) * v.side               -- in front of this panel
      local mx, my = (d.x1 + d.x2) / 2 - eye.X, v.plane - eye.Y
      local far = mx * mx + my * my > Portal.RANGE * Portal.RANGE
      local facing = look.X * mx + look.Y * my > 0          -- the door is in front of the camera
      -- On the door's floor: from the hall's floor the balcony door above shows its closed leaf, and the other way.
      local level = eye.Z > d.z1 - 50 and eye.Z < d.z2 + 100
      local on = dist > Portal.MIN and not far and facing and level
      if on ~= v.on then
        v.on = on
        v.comp.bCaptureEveryFrame = on
        if not on then Portal.show(v, false) end            -- shown again after the first new picture, below
      end
      if on then
        local near = (eye.Y - v.cut) * v.side
        local b, t = d.z1 - eye.Z, d.z2 - eye.Z
        if v.side > 0 then                                  -- looking -Y: right is +X
          v.comp.CustomProjectionMatrix = Portal.matrix(dist, near, d.x1 - eye.X, d.x2 - eye.X, b, t)
        else                                                -- looking +Y: right is -X
          v.comp.CustomProjectionMatrix = Portal.matrix(dist, near, eye.X - d.x2, eye.X - d.x1, b, t)
        end
        v.cam:K2_SetActorLocation({ X = eye.X, Y = eye.Y, Z = eye.Z }, false, {}, false)
        -- The panel comes back one frame after the camera starts, so it never shows the picture from last time.
        if not v.shown then v.shown = 0 end
        if v.shown < 2 then v.shown = v.shown + 1; if v.shown == 2 then Portal.show(v, true) end end
      elseif v.shown then
        v.shown = nil
      end
    end
  end
end

return Portal
