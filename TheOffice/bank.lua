-- A bank of desks: two rows of workstations back to back (2 x 1 up to 2 x 4), or one row (1 x 2 up to 1 x 6, for
-- along a wall), with an 8-way power box stacked on an 8-way network switch at one end, cabled to every desk along
-- the gap between the rows (one row: along the free cell behind the desks). Where everything goes, worked out from
-- where the player put the bank: that place is the first desk (A1); the bank grows to its right (and behind it).
-- No game objects: testable on its own.
--
-- Measured in game (2026-12-16). Workstation at yaw 0: chair toward +x, footprint 150 x 150 cm, power socket at
-- (-75, -12, 22), data socket at (-75, 12, 22), on whole grid lines. 8-way box at yaw 0: about 57 x 197 cm, outputs
-- at (22, -88 / -62 / -38 / -12 / 13 / 38 / 62 / 88, 7), input at (-22, 12, 7), on whole grid lines; the power box
-- stacks on the switch through the switch's StackPoint.
local Bank = {}

Bank.MAX = 4                  -- desks per row: 2 x 4 = 8 desks, the outputs of one 8-way box
Bank.ROW_MIN, Bank.ROW_MAX = 2, 6   -- one row: 1 x 2 to 1 x 6
Bank.GAP = 150                -- along a row, middle to middle: the desks touch
Bank.ROW_B = -200             -- row B's middles behind row A's: a 50 cm cable gap between the backs
Bank.LANE = -100              -- the middle of that gap
Bank.ROW_LANE = -90           -- one row: the cables run 15 cm behind the desks' backs, in the cell the game keeps free
Bank.BOX_END = 125            -- the boxes' middle this far past the last desk's middle, along the row
Bank.DESK_PORT = { power = { x = -75, y = -12 }, data = { x = -75, y = 12 } }
Bank.BOX_OUT = { x = 22, y = { -88, -62, -38, -12, 13, 38, 62, 88 } }
Bank.BOX_IN = { x = -22, y = 12 }
Bank.LEAD = 15                -- a cable leaves a socket this straight before it turns
Bank.KIND = { power = 0, data = 2 }   -- EDCTCableKind as the desks store it

local function turn(yaw, x, y)
  local r = math.rad(yaw)
  local c, s = math.cos(r), math.sin(r)
  return x * c - y * s, x * s + y * c
end

-- A point given relative to the bank (x: the way row A faces, y: along the rows) in the world.
local function world(o, x, y)
  local wx, wy = turn(o.yaw, x, y)
  return { x = o.x + wx, y = o.y + wy }
end

-- o: the placed bank's { x, y, z, yaw }; n: desks per row (2 x 1..4, or 1 x 2..6); rows: 2 (default) or 1.
-- Returns desks (each { x, y, yaw, row = "A"/"B", outlet }), box { x, y, yaw } and cables per desk
-- { power = points, data = points } (world { x, y, z } on the floor).
function Bank.layout(o, n, rows)
  local B = Bank
  rows = rows == 1 and 1 or 2
  n = rows == 1 and math.max(1, math.min(B.ROW_MAX, n)) or math.max(1, math.min(B.MAX, n))
  local out = { desks = {}, cables = {} }
  -- The box: across the end of the bank, outputs toward the desks (box +x = bank -y). Two rows: over the cable gap;
  -- one row: in line with the desks.
  local lane = rows == 1 and B.ROW_LANE or B.LANE
  local bx = rows == 1 and 0 or B.LANE
  local by = (n - 1) * B.GAP + B.BOX_END
  local bp = world(o, bx, by)
  out.box = { x = bp.x, y = bp.y, yaw = o.yaw - 90 }
  local function box_point(lx, ly)                         -- a point on the box, in the bank's frame
    local x, y = turn(-90, lx, ly)
    return bx + x, by + y
  end
  -- Two rows: row B on outputs 0..3 (that side of the box), row A on 4..7. One row: 0..5, the side of the lane.
  for j = 1, n do
    for _, row in ipairs(rows == 1 and { "A" } or { "A", "B" }) do
      local cx = row == "A" and 0 or B.ROW_B
      local cy = (j - 1) * B.GAP
      local p = world(o, cx, cy)
      local desk = { x = p.x, y = p.y, yaw = row == "A" and o.yaw or o.yaw + 180, row = row,
        outlet = (rows == 1 or row == "B") and j - 1 or 4 + j - 1 }
      out.desks[#out.desks + 1] = desk
      local cable = {}
      for kind, port in pairs(B.DESK_PORT) do
        -- The desk's socket in the bank's frame: row B is turned round.
        local sx, sy = port.x, port.y
        if row == "B" then sx, sy = -sx, -sy end
        sx, sy = cx + sx, cy + sy
        local ox, oy = box_point(B.BOX_OUT.x, B.BOX_OUT.y[desk.outlet + 1])
        local into = row == "A" and sx - B.LEAD / 2 or sx + B.LEAD / 2
        local pts = { { ox, oy - B.LEAD / 2 }, { ox, oy - B.LEAD }, { lane, oy - B.LEAD }, { lane, sy }, { into, sy } }
        local list = {}
        for _, q in ipairs(pts) do
          local w = world(o, q[1], q[2])
          list[#list + 1] = { x = w.x, y = w.y, z = (o.z or 0) + 1 }
        end
        cable[kind] = list
      end
      out.cables[#out.desks] = cable
    end
  end
  -- Where the inputs end up, for the message: on the box's back, away from the desks.
  local ix, iy = box_point(B.BOX_IN.x, B.BOX_IN.y)
  out.inputs = world(o, ix, iy)
  return out
end

-- The id of the bank buildable for n desks per row (rows 2 = "DeskBank2x<n>", rows 1 = "DeskRow1x<n>").
function Bank.id(n, rows) return rows == 1 and ("DeskRow1x" .. n) or ("DeskBank2x" .. n) end

-- Every bank buildable: { n, rows }.
function Bank.kinds()
  local list = {}
  for n = 1, Bank.MAX do list[#list + 1] = { n = n, rows = 2 } end
  for n = Bank.ROW_MIN, Bank.ROW_MAX do list[#list + 1] = { n = n, rows = 1 } end
  return list
end

return Bank
