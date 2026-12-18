-- The "Office" card on the game's Locations page (Company menu), below the Milestones card. It copies the look of
-- that card. A click is a left mouse press while the button is under the mouse: UE4SS can't bind to the button's own
-- click event. The idea comes from the DCT_SecondFloor mod; this code is our own.
local Card = {}

local W = nil                 -- { page, root, title, meta, button, label, shown = {} }
local count = 0

local function valid(o)
  if o == nil then return false end
  local ok, r = pcall(function() return o:IsValid() end)
  return ok and r == true
end

local function new(class, outer)
  count = count + 1
  -- Names must be unique within their outer, or the game can crash.
  local o = StaticConstructObject(StaticFindObject(class), outer, FName(string.format("TheOffice_Card%d_%d", os.time() % 100000, count)))
  if not valid(o) then error("could not create " .. class, 0) end
  return o
end

local function is(w, class)
  local ok, r = pcall(function() return w:IsA(StaticFindObject(class)) end)
  return ok and r == true
end

-- The first text with letters inside a widget: the Milestones card's title.
local function first_text(w, depth)
  if depth > 8 or not valid(w) then return nil end
  if is(w, "/Script/UMG.TextBlock") then
    local ok, s = pcall(function() return w:GetText():ToString() end)
    if ok and s:match("%a%a%a") then return w end
    return nil
  end
  if not is(w, "/Script/UMG.PanelWidget") and not is(w, "/Script/UMG.ContentWidget") then
    -- User widgets (e.g. a ScaleBox child) keep their content elsewhere: look into their tree.
    local ok, root = pcall(function() return w.WidgetTree.RootWidget end)
    if ok and valid(root) then return first_text(root, depth + 1) end
    return nil
  end
  local ok, n = pcall(function() return w:GetChildrenCount() end)
  for i = 0, (ok and n or 0) - 1 do
    local found = first_text(w:GetChildAt(i), depth + 1)
    if found then return found end
  end
end

local function style_like(text, like, size)
  if not like then return end
  pcall(function() text:SetFont(like.Font) end)
  pcall(function() text:SetColorAndOpacity(like.ColorAndOpacity) end)
  if size then pcall(function() local f = text.Font; f.Size = size; text:SetFont(f) end) end
end

local function page()
  for _, p in ipairs(FindAllOf("DCTLocationsPageWidget") or {}) do
    if valid(p) and valid(p.MilestoneCard) then return p end
  end
end

local function build(p)
  local milestones = p.MilestoneCard
  local column = milestones:GetParent()
  local outer = column:GetOuter()
  for i = column:GetChildrenCount() - 1, 0, -1 do                            -- an older card of ours
    local c = column:GetChildAt(i)
    if valid(c) and c:GetFName():ToString():find("^TheOffice_Card") then column:RemoveChild(c) end
  end
  local title_like = first_text(milestones, 0)
  local meta_like
  pcall(function() meta_like = p.MilestoneRows[1].MetaText end)
  if not valid(meta_like) then meta_like = nil end

  local root = new("/Script/UMG.Border", outer)
  pcall(function() root:SetBrush(milestones.Background) end)
  pcall(function() root:SetBrushColor(milestones.BrushColor) end)
  pcall(function() root:SetPadding(milestones.Padding) end)
  -- Text on top over the whole width, the buttons in a row below it.
  local col = new("/Script/UMG.VerticalBox", outer)
  root:SetContent(col)
  local row = new("/Script/UMG.HorizontalBox", outer)

  local texts = new("/Script/UMG.VerticalBox", outer)
  local title = new("/Script/UMG.TextBlock", outer)
  style_like(title, title_like)
  title:SetText(FText("Office"))
  local meta = new("/Script/UMG.TextBlock", outer)
  style_like(meta, meta_like or title_like, not meta_like and 13 or nil)
  pcall(function() meta:SetAutoWrapText(true) end)
  texts:AddChildToVerticalBox(title)
  local ms = texts:AddChildToVerticalBox(meta)
  pcall(function() ms:SetPadding({ Left = 0, Top = 4, Right = 0, Bottom = 0 }) end)
  col:AddChildToVerticalBox(texts)
  local rs = col:AddChildToVerticalBox(row)
  pcall(function() rs:SetPadding({ Left = 0, Top = 12, Right = 0, Bottom = 0 }); rs:SetHorizontalAlignment(0) end)

  local function make_button(left)
    local button = nil
    pcall(function() button = new("/Script/AITycoon.DCTStyledButton", outer); button:SetKind(0) end)
    if not valid(button) then button = new("/Script/UMG.Border", outer) end    -- plain, but still clickable
    local label = new("/Script/UMG.TextBlock", outer)
    style_like(label, title_like, 14)
    pcall(function() label:SetVisibility(3) end)                               -- the button gets the mouse
    local inner = button:SetContent(label)
    pcall(function() inner:SetPadding({ Left = 16, Top = 8, Right = 16, Bottom = 8 }); inner:SetHorizontalAlignment(2); inner:SetVerticalAlignment(2) end)
    local bs = row:AddChildToHorizontalBox(button)
    pcall(function() bs:SetPadding({ Left = left, Top = 0, Right = 0, Bottom = 0 }); bs:SetVerticalAlignment(2) end)
    return { button = button, label = label }
  end
  local buttons = { make_button(0), make_button(8), make_button(8), make_button(8), make_button(8) }

  local slot = column:AddChildToVerticalBox(root)
  pcall(function() slot:SetPadding(milestones.Slot.Padding) end)
  W = { page = p, root = root, title = title, meta = meta, buttons = buttons, shown = { {}, {}, {}, {}, {} } }
  DCT.log("card added to the Locations page%s", title_like and "" or " (plain look)")
end

local function show_button(b, s, text, enabled)
  if s.text ~= text then s.text = text; b.label:SetText(FText(text or "")) end
  local vis = text ~= nil
  if s.vis ~= vis then s.vis = vis; b.button:SetVisibility(vis and 0 or 1) end
  enabled = enabled == true
  if s.enabled ~= enabled then
    s.enabled = enabled
    pcall(function() b.button:SetIsEnabled(enabled) end)
    pcall(function() b.label:SetRenderOpacity(enabled and 1 or 0.45) end)
  end
end

-- state: { meta = text, button = text, enabled = bool, button2..button5 = text or nil (hidden), enabled2..enabled5 = bool }
function Card.update(state)
  local p = page()
  if not p then return end
  if not W or W.page:GetAddress() ~= p:GetAddress() or not valid(W.root) then
    W = nil
    build(p)
  end
  if W.meta_shown ~= state.meta then W.meta_shown = state.meta; W.meta:SetText(FText(state.meta)) end
  show_button(W.buttons[1], W.shown[1], state.button, state.enabled)
  show_button(W.buttons[2], W.shown[2], state.button2, state.enabled2)
  show_button(W.buttons[3], W.shown[3], state.button3, state.enabled3)
  show_button(W.buttons[4], W.shown[4], state.button4, state.enabled4)
  show_button(W.buttons[5], W.shown[5], state.button5, state.enabled5)
end

-- True if button i (1 to 5) is under the mouse, shown and enabled.
function Card.button_hovered(i)
  local b, s = W and W.buttons[i or 1], W and W.shown[i or 1]
  if not b or not valid(b.button) or not s.vis or not s.enabled then return false end
  local ok, r = pcall(function() return W.root:IsVisible() and b.button:IsHovered() end)
  return ok and r == true
end

-- Forget the widgets, untouched (another world was loaded).
function Card.reset() W = nil end

return Card
