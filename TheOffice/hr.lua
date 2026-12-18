-- HR: a seventh kind of staff. The game's staff roles are a fixed enum (0..5) with their data in the list
-- DCTStaffSettings.Roles; the game looks a role up by its number and falls back to an empty one past the end of the
-- list. Adding a seventh entry there makes role 6 a real role for the game: name, colour, salary factor, and a worker
-- that is hired, walks, sits, takes breaks, has mood and energy and is saved like any other. The game's own Staff page
-- and candidates only know roles 0..5, so HR is hired from our menu: we put one candidate of role 6 into the game's
-- candidate list and hire it with the game's own ServerHireStaff, which charges the signing bonus.
--
-- What HR does is ours: the game gives role 6 no work (it shows as idle). While HR people are at their desks, every
-- worker's MoodBoost (the game's own temporary mood bonus, which it adds to the mood target and lets fade) is topped
-- up to a bonus. When someone joins or leaves, the team's MoodBoost takes a hit, softened by HR. Lower mood means less
-- output, so hiring and firing cost the data centre some work for a while.
local HR = {}

HR.ROLE = 6                  -- the enum value after Technician
HR.NAME = "HR"

local SETTINGS = "/Script/AITycoon.Default__DCTStaffSettings"
local ID_BASE = 9000000      -- candidate ids of ours: far above the game's counter
local STATE_ARRIVING, STATE_WORKING, STATE_IDLE, STATE_LEAVING = 0, 1, 2, 8

-- Names for HR candidates: names.txt in the mod folder, one per line; these when it is missing or empty.
HR.NAMES_FILE = "names.txt"
local FIRST = { "Harper", "Morgan", "Riley", "Quinn", "Avery", "Jordan", "Taylor", "Casey", "Rowan", "Emery", "Skyler",
  "Hayden", "Reese", "Dakota", "Sage", "Parker" }

-- Pure helpers (tested) ------------------------------------------------------------------------------------

-- The share a perk takes off for n HR people at work: `per` percent each, at most `cap` percent. 0..1.
function HR.cut(n, per, cap)
  return math.min(cap, math.max(0, n) * math.max(0, per)) / 100
end

-- Pizza cooldown and the mean time between poaching offers for that cut: the cooldown shorter by the cut, poaching
-- offers rarer by it (the mean time longer by 1 / (1 - cut)).
function HR.pizza_minutes(base, cut) return base * (1 - cut) end
function HR.poach_minutes(base, cut) return base / (1 - math.min(cut, 0.9)) end

-- The names in a names file: one per line; blank lines, "#" comments and repeats are skipped, at most 40 characters.
function HR.parse_names(text)
  local out, seen = {}, {}
  text = (text or ""):gsub("^\239\187\191", "")         -- a BOM from Notepad
  for line in text:gmatch("[^\r\n]+") do
    local name = line:gsub("#.*$", ""):match("^%s*(.-)%s*$")
    if name ~= "" and #name <= 40 and not seen[name:lower()] then
      seen[name:lower()] = true
      out[#out + 1] = name
    end
  end
  return out
end

-- A random name from `list` that is not in `taken` (a set of lower-case names); any name when all are taken.
function HR.pick_name(list, taken, random)
  random = random or math.random
  if #list == 0 then return nil end
  local free = {}
  for _, n in ipairs(list) do if not taken[n:lower()] then free[#free + 1] = n end end
  if #free == 0 then free = list end
  return free[random(#free)]
end

-- Salary per minute like the game's: level salary x role factor x star factor.
function HR.salary(level_salary, role_factor, stars, star_base, star_step)
  return level_salary * role_factor * (star_base + star_step * (stars - 1))
end

-- The team's mood bonus for n HR people at their desks.
function HR.bonus(n, per_person, cap)
  return math.min(cap, math.max(0, n) * per_person)
end

-- The mood hit for everyone when someone joins or leaves; each HR person at a desk halves what is left of it.
function HR.hit(base, n)
  return base / (2 ^ math.max(0, n))
end

-- One step of the top-up: towards the bonus at `rate` per second per HR person, never above it, never down.
function HR.top_up(boost, bonus, n, rate, dt)
  if boost >= bonus or n <= 0 then return boost end
  return math.min(bonus, boost + rate * n * dt)
end

-- Game side ------------------------------------------------------------------------------------------------

local function valid(o)
  if o == nil then return false end
  local ok, r = pcall(function() return o:IsValid() end)
  return ok and r == true
end

local function settings()
  local s = StaticFindObject(SETTINGS)
  return valid(s) and s or nil
end

-- The HR entry in the game's role list, added if missing. Returns the role number or nil and the reason.
function HR.add_role()
  local s = settings()
  if not s then return nil, "staff settings not found" end
  local roles = s.Roles
  local n = roles:GetArrayNum()
  for i = 1, n do
    if roles[i].DisplayName:ToString() == HR.NAME then
      if i - 1 ~= HR.ROLE then return nil, "HR is role " .. (i - 1) .. ", expected " .. HR.ROLE end
      return HR.ROLE
    end
  end
  if n ~= HR.ROLE then return nil, "the game has " .. n .. " staff roles, HR needs exactly " .. HR.ROLE end
  roles[n + 1] = roles[1]                              -- a copy of the project manager, then made HR
  local h = roles[n + 1]
  h.DisplayName = FText(HR.NAME)
  h.PluralName = FText("HR people")
  h.Description = FText("Keeps the team happy: everyone's mood goes up while HR is at work, and joining or leaving " ..
    "colleagues unsettle the team less.")
  h.BaseOutput = 0.0 -- HR does no work points; the card's "pts/s" then reads ~0
  h.SalaryFactor = 1.1
  h.UnlockLevel = 2
  h.bNeedsPlatform = false
  h.Color.R, h.Color.G, h.Color.B, h.Color.A = 0.85, 0.35, 0.6, 1
  return HR.ROLE
end

local function staff()
  local gs = DCT.game_state()
  local ok, st = pcall(function() return gs.Staff end)
  if ok and valid(st) then return st end
end

-- HR people at their desks (working or idle there) and all employees.
local function team(st)
  local list, present = {}, 0
  local e = st.Employees
  for i = 1, e:GetArrayNum() do
    local m = e[i]
    list[#list + 1] = m
    if m.Role == HR.ROLE and (m.State == STATE_WORKING or m.State == STATE_IDLE) then present = present + 1 end
  end
  return list, present
end

function HR.level()
  local ok, lvl = pcall(function() return DCT.game_state():GetProgression().Level end)
  return ok and lvl or 0
end

-- Free workstations (no employee on them).
local function free_desks(st)
  local taken = {}
  local e = st.Employees
  for i = 1, e:GetArrayNum() do
    local w = e[i].Workstation
    if valid(w) then taken[w:GetAddress()] = true end
  end
  local free = {}
  for _, w in ipairs(DCT.find_all("DCTWorkstation")) do
    if valid(w) and not taken[w:GetAddress()] and not w:GetFullName():find("Default__", 1, true) then free[#free + 1] = w end
  end
  return free
end

-- State kept per world --------------------------------------------------------------------------------------

local S = { offers = {}, next_offer = 0, known = nil, n = 0, names = nil }

local function role_def(s, i) return s.Roles[i + 1] end

-- The names list, read once per loaded save (so an edited names.txt is used after loading a save).
function HR.names()
  if S.names then return S.names end
  local list = {}
  local dir = DCT.mod and DCT.mod.dir
  local f = dir and io.open(dir .. "/" .. HR.NAMES_FILE, "rb")
  if f then
    list = HR.parse_names(f:read("a"))
    f:close()
  end
  if #list == 0 then list = FIRST end
  S.names = list
  return list
end

-- Names in use by the team and the candidates, lower case.
local function taken_names(st)
  local taken = {}
  for _, arr in ipairs({ st.Employees, st.Candidates }) do
    for i = 1, arr:GetArrayNum() do
      local ok, n = pcall(function() return arr[i].Name:ToString() end)
      if ok and n then taken[n:lower()] = true end
    end
  end
  return taken
end

-- Gives the game's HR candidates names from the list. A candidate already named from the list is left alone, so
-- names stay the same over a save and load.
local function name_candidates(st)
  local list = HR.names()
  local inlist = {}
  for _, n in ipairs(list) do inlist[n:lower()] = true end
  local c = st.Candidates
  local taken
  for i = 1, c:GetArrayNum() do
    local cand = c[i]
    if cand.Role == HR.ROLE then
      local name = cand.Name:ToString()
      if not inlist[name:lower()] then
        taken = taken or taken_names(st)
        local new = HR.pick_name(list, taken)
        if new then
          cand.Name = new
          taken[new:lower()] = true
        end
      end
    end
  end
end

local function new_offer(s)
  local stars = math.random(1, 5)
  local level = math.random() < 0.8 and 0 or 1
  local lvl = s.Levels[level + 1]
  local pay = HR.salary(lvl.Salary, role_def(s, HR.ROLE).SalaryFactor, stars, s.StarSalaryBase, s.StarSalaryStep)
  S.n = S.n + 1
  return { id = ID_BASE + (os.time() % 100000) * 10 + S.n % 10, name = HR.pick_name(HR.names(), {}), stars = stars,
    level = level, level_name = lvl.DisplayName:ToString(), salary = math.floor(pay + 0.5) }
end

local function refresh_offers(force)
  local s = settings()
  if not s then return end
  if force or os.clock() >= S.next_offer or #S.offers == 0 then
    S.offers = { new_offer(s), new_offer(s) }
    S.next_offer = os.clock() + 60 * s.CandidateMinutes
  end
end

function HR.offers()
  refresh_offers(false)
  return S.offers
end

function HR.new_offers() refresh_offers(true) end

-- Hire an offer: a candidate of role 6 in the game's list, then the game's own hire. Returns ok, message.
function HR.hire(offer)
  if not DCT.has_authority() then return false, "Only the host can hire" end
  local st, s = staff(), settings()
  if not st or not s then return false, "The team isn't ready yet" end
  if HR.add_role() ~= HR.ROLE then return false, "HR is not available in this game version" end
  if HR.level() < role_def(s, HR.ROLE).UnlockLevel then return false, "HR comes with level " .. role_def(s, HR.ROLE).UnlockLevel end
  local desks = free_desks(st)
  if #desks == 0 then return false, "Build a free workstation first (Build → Company)" end
  local fee = math.floor(offer.salary * s.HireFeeMinutes + 0.5)
  local okm, afford = pcall(function() return DCT.game_state():CanAfford(fee) end)
  if okm and afford == false then return false, "The signing bonus is $" .. fee end
  local c = st.Candidates
  local n = c:GetArrayNum()
  if n == 0 then return false, "No candidate to copy right now: try again in a minute" end
  local before = st.Employees:GetArrayNum()
  c[n + 1] = c[math.random(n)]                      -- a real candidate struct (look, trait), then ours
  local h = c[n + 1]
  h.ID = offer.id
  h.Name = offer.name
  h.Role = HR.ROLE
  h.Level = offer.level
  h.Stars = offer.stars
  h.Salary = offer.salary
  h.ExpiresAt = st.Clock + 120
  DCT.player():ServerHireStaff(offer.id, desks[1])
  if st.Employees:GetArrayNum() <= before then
    for i = c:GetArrayNum(), 1, -1 do                 -- not hired: expired, so the game drops our candidate
      if c[i].ID == offer.id then c[i].ExpiresAt = 0 break end
    end
    return false, "Not hired: the game refused it (see UE4SS.log)"
  end
  for i, o in ipairs(S.offers) do if o.id == offer.id then table.remove(S.offers, i) break end end
  return true, offer.name .. " joins the team as " .. offer.level_name .. " HR"
end

-- Effects, every `dt` seconds on the host ---------------------------------------------------------------------

HR.PERK_CAP = 50                      -- percent: the most the perks take off, however many HR people
local BASE = nil                      -- the game's own pizza cooldown and poach time, read once before we change them

-- The game reads its staff settings from the settings default object when it orders pizza or plans the next
-- poaching offer, so the perks set those two values for the HR people at work (back to the game's with none).
local function apply_perks(cfg, present)
  local s = settings()
  if not s then return end
  BASE = BASE or { pizza = s.PizzaCooldownMinutes, poach = s.PoachMeanMinutes }
  local pizza = HR.pizza_minutes(BASE.pizza, HR.cut(present, cfg.hr_pizza, HR.PERK_CAP))
  local poach = HR.poach_minutes(BASE.poach, HR.cut(present, cfg.hr_poach, HR.PERK_CAP))
  if math.abs(s.PizzaCooldownMinutes - pizza) > 0.001 or math.abs(s.PoachMeanMinutes - poach) > 0.001 then
    s.PizzaCooldownMinutes, s.PoachMeanMinutes = pizza, poach
    DCT.log("HR perks (%d HR at work): pizza every %.1f min (game %.1f), poaching offers every %.1f min on average " ..
      "(game %.1f)", present, pizza, BASE.pizza, poach, BASE.poach)
  end
  S.pizza, S.poach = pizza, poach
end

function HR.tick(cfg, dt)
  if not DCT.has_authority() then return end
  local st = staff()
  if not st then return end
  local list, present = team(st)
  -- who joined or left since the last tick
  local ids = {}
  for _, m in ipairs(list) do if m.State ~= STATE_LEAVING then ids[m.ID] = true end end
  local joined, left = 0, 0
  if S.known then
    for id in pairs(ids) do if not S.known[id] then joined = joined + 1 end end
    for id in pairs(S.known) do if not ids[id] then left = left + 1 end end
  end
  S.known = ids
  name_candidates(st)
  local hit = HR.hit(cfg.hr_unrest * 0.3, present) * joined + HR.hit(cfg.hr_unrest, present) * left
  local bonus = HR.bonus(present, cfg.hr_mood, 3 * cfg.hr_mood)
  local text = present > 0 and string.format("Looking after the team (mood +%d)", math.floor(bonus + 0.5)) or nil
  for _, m in ipairs(list) do
    if m.State ~= STATE_LEAVING then
      local b = m.MoodBoost
      if hit > 0 and not (m.State == STATE_ARRIVING and joined > 0) then b = b - hit end
      b = HR.top_up(b, bonus, present, 0.05, dt)
      if b ~= m.MoodBoost then m.MoodBoost = b end
      if m.Role == HR.ROLE and text and (m.State == STATE_WORKING or m.State == STATE_IDLE) then
        if m.Activity:ToString() ~= text then m.Activity = FText(text) end
      end
    end
  end
  if hit > 0 then
    DCT.log("HR: %d joined, %d left, team mood -%.1f (%d HR at work)", joined, left, hit, present)
  end
  S.present, S.bonus = present, bonus
  apply_perks(cfg, present)
end

function HR.summary()
  local st = staff()
  local count = 0
  if st then
    local e = st.Employees
    for i = 1, e:GetArrayNum() do if e[i].Role == HR.ROLE then count = count + 1 end end
  end
  return { count = count, present = S.present or 0, bonus = S.bonus or 0, free = st and #free_desks(st) or 0,
    pizza = S.pizza, poach = S.poach }
end

-- True when patches/hr.json is active: the game's own Staff page has an HR card and makes HR candidates itself.
function HR.native()
  local ok, ps = pcall(DCT.patch_state)
  if not ok or type(ps) ~= "table" or not ps.groups then return false end
  for _, g in ipairs(ps.groups) do
    if tostring(g.file):find("hr.json", 1, true) then return g.state == "active" end
  end
  return false
end

-- The menu (opened from the Office card) -------------------------------------------------------------------

local menu
function HR.open()
  if not menu then
    menu = DCT.ui.menu({
      title = "HR", subtitle = "People who keep the team happy", width = 680, height = 480, over_game_ui = true,
      build = function(m)
        local s, cfg = settings(), HR.cfg
        local sum = HR.summary()
        local unlock = s and role_def(s, HR.ROLE) and role_def(s, HR.ROLE).UnlockLevel or 2
        m:section("Your HR team")
        m:text(string.format("%d HR %s, %d at the desk: team mood +%d", sum.count, sum.count == 1 and "person" or "people",
          sum.present, math.floor(sum.bonus + 0.5)))
        m:text(string.format("Each HR person at work adds +%d mood for everyone (up to +%d). Someone leaving costs " ..
          "the team %d mood, a new colleague %d; each HR person at work halves that.", cfg.hr_mood, 3 * cfg.hr_mood,
          math.floor(cfg.hr_unrest + 0.5), math.floor(cfg.hr_unrest * 0.3 + 0.5)))
        if sum.pizza and sum.poach then
          m:text(string.format("Perks: pizza can be ordered every %.1f min, and poaching offers come about every %.0f " ..
            "min (each HR person at work: %d%% and %d%%, up to %d%%).", sum.pizza, sum.poach, cfg.hr_pizza, cfg.hr_poach,
            HR.PERK_CAP))
        end
        m:section("Candidates")
        if HR.level() < unlock then
          m:text("HR comes with level " .. unlock .. ".")
        else
          local fee_min = s and s.HireFeeMinutes or 2
          for _, o in ipairs(HR.offers()) do
            m:item(string.format("%s · %s HR · %d %s", o.name, o.level_name, o.stars, o.stars == 1 and "star" or "stars"),
              string.format("$%d/min · signing bonus $%d", o.salary, math.floor(o.salary * fee_min + 0.5)), "Hire",
              function()
                local ok, msg = HR.hire(o)
                DCT.toast(msg, ok and "success" or "warning")
                menu:refresh()
              end)
          end
          m:text(sum.free == 0 and "No free workstation: build one (Build → Company) to hire." or
            string.format("Hires go to a free workstation (%d free).", sum.free))
          m:text("Let HR people go on the game's Staff page, like anyone else.")
        end
        m:button("New candidates", "Secondary", function() HR.new_offers(); menu:refresh() end)
        m:button("Close", "Primary", function() menu:close() end)
      end,
    })
  end
  return menu:open()
end

-- A new world: offers and the joined/left memory start again.
function HR.reset() S.offers, S.next_offer, S.known, S.present, S.bonus, S.names = {}, 0, nil, 0, 0, nil end

return HR
