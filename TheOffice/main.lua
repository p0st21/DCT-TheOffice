-- The Office: a buyable office room next to the hall. Decoration only.
-- Work in progress: this version only logs and offers a probe test while the room's place is measured.
-- The OutdoorArea mod uses the east wall (x = 1000 .. 2930), so the office must stay clear of it.

DCT.log("loaded TheOffice")

-- Read-only: lists every hall (DCTLocation) and its wall collision boxes, so the room's place can be chosen.
DCT.test("walls readable", function()
  local halls = DCT.find_all("DCTLocation")
  assert(#halls > 0, "no DCTLocation found")
  for _, loc in ipairs(halls) do
    local n = 0
    loc.Walls:ForEach(function(_, e)
      local c = e:get()
      local p, x = c:K2_GetComponentLocation(), c:GetScaledBoxExtent()
      n = n + 1
      DCT.log("%s wall %d on=%s at (%.0f, %.0f, %.0f) half (%.0f, %.0f, %.0f)", loc:GetFullName():match("[^.]+$"), n,
        tostring(c:GetCollisionEnabled() ~= 0), p.X, p.Y, p.Z, x.X, x.Y, x.Z)
    end)
  end
end)
