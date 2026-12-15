-- From the OutdoorArea mod by MajinBarx (MIT License, https://github.com/ModworksDCT/DCT-OutdoorArea).
-- A prompt near the bottom of the screen that looks like the game's own: key, text and a grey addition.
local Hint = {}
local widget, shown, n = nil, nil, 0
local key_box, key_text, main_text, sub_text

local NAVY, EDGE = { R = 0.0015, G = 0.005, B = 0.016, A = 0.96 }, { R = 0.012, G = 0.035, B = 0.09, A = 1 }
local WHITE, GREY, CLEAR = { R = 0.9, G = 0.94, B = 1, A = 1 }, { R = 0.3, G = 0.4, B = 0.55, A = 1 }, { R = 0, G = 0, B = 0, A = 0 }
local COLLAPSED, NO_MOUSE = 1, 3

local function valid(o)
  if o == nil then return false end
  local ok, r = pcall(function() return o:IsValid() end)
  return ok and r == true
end

local function new(class, outer)
  n = n + 1
  local o = StaticConstructObject(StaticFindObject("/Script/UMG." .. class), outer, FName("TheOffice_" .. class .. n))
  if not valid(o) then error("could not create " .. class, 0) end
  return o
end

-- Rounded boxes and the game's font are only looks: without them, the prompt is plain but still there.
local function try(what, fn)
  local ok, e = pcall(fn)
  if not ok then DCT.log("plain prompt, no %s: %s", what, tostring(e)) end
  return ok
end

local function box(tree, fill, edge, radius, width, pad)
  local b = new("Border", tree)
  b:SetPadding({ Left = pad[1], Top = pad[2], Right = pad[1], Bottom = pad[2] })
  if try("rounded box", function()
    local brush = b.Background
    brush.OutlineSettings.CornerRadii = { X = radius, Y = radius, Z = radius, W = radius }
    brush.OutlineSettings.RoundingType = 0
    brush.OutlineSettings.Width = width
    brush.OutlineSettings.Color.SpecifiedColor = edge
    brush.TintColor.SpecifiedColor = fill
    brush.DrawAs = 4                                      -- ESlateBrushDrawType::RoundedBox
  end) then b:SetBrushColor({ R = 1, G = 1, B = 1, A = 1 }) else b:SetBrushColor(fill) end
  return b
end

-- Font and size of the prompt the game shows at its own things.
local function game_font()
  local font
  pcall(function()
    for _, p in ipairs(DCT.find_all("DCTInteractionPromptWidget")) do
      local t = p.ActionText
      if valid(t) and valid(t.Font.FontObject) then
        font = { object = t.Font.FontObject, face = t.Font.TypefaceFontName:ToString(), size = t.Font.Size }
        return
      end
    end
  end)
  return font
end

local function label(tree, font, scale, color)
  local t = new("TextBlock", tree)
  try("game font", function()
    t.Font.Size = math.floor((font and font.size or 16) * scale + 0.5)
    if font then
      t.Font.FontObject = font.object
      t.Font.TypefaceFontName = FName(font.face)
    end
  end)
  t:SetColorAndOpacity({ SpecifiedColor = color, ColorUseRule = 0 })
  return t
end

local function add(row, child, left)
  local slot = row:AddChildToHorizontalBox(child)
  slot:SetPadding({ Left = left, Top = 0, Right = 0, Bottom = 0 })
  slot:SetVerticalAlignment(2)                            -- centred
end

local function build(owner)
  local w = new("UserWidget", owner)
  local tree = new("WidgetTree", w); w.WidgetTree = tree
  local canvas = new("CanvasPanel", tree); tree.RootWidget = canvas
  local panel = box(tree, NAVY, EDGE, 8, 1, { 10, 8 })
  local slot = canvas:AddChildToCanvas(panel)
  slot:SetAnchors({ Minimum = { X = 0.5, Y = 0.72 }, Maximum = { X = 0.5, Y = 0.72 } })
  slot:SetAlignment({ X = 0.5, Y = 0.5 })
  slot:SetAutoSize(true)
  local row = new("HorizontalBox", tree)
  panel:SetContent(row)
  local font = game_font()
  key_box = box(tree, CLEAR, GREY, 5, 1.5, { 8, 2 })
  key_text = label(tree, font, 0.85, WHITE)
  key_box:SetContent(key_text)
  main_text = label(tree, font, 1, WHITE)
  sub_text = label(tree, font, 0.85, GREY)
  add(row, key_box, 0)
  add(row, main_text, 12)
  add(row, sub_text, 10)
  w:AddToViewport(900)
  widget = w
  DCT.log("hint created, %s", font and "font of the game" or "plain font")
end

-- The widget belongs to one world: forget it, untouched, when another one is loaded.
function Hint.reset() widget, shown, key_box, key_text, main_text, sub_text = nil, nil, nil, nil, nil, nil end

-- msg: { text = ..., key = ..., sub = ... }, key and sub are optional. nil hides the prompt.
function Hint.show(owner, msg)
  local id = msg and table.concat({ msg.key or "", msg.text, msg.sub or "" }, "\n")
  if id == shown then return end
  if msg == nil then
    shown = nil
    if valid(widget) then widget:SetVisibility(COLLAPSED) end
    return
  end
  if not valid(widget) or not valid(main_text) then build(owner) end
  key_text:SetText(FText(msg.key or ""))
  main_text:SetText(FText(msg.text))
  sub_text:SetText(FText(msg.sub or ""))
  key_box:SetVisibility(msg.key and NO_MOUSE or COLLAPSED)
  sub_text:SetVisibility(msg.sub and NO_MOUSE or COLLAPSED)
  widget:SetVisibility(NO_MOUSE)
  shown = id
end

return Hint
