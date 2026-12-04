-------------------------------------------------------------------------------
-- LibEclipseOptions-1.0 — a settings window with its own flat widgets
-------------------------------------------------------------------------------
-- One fixed look, modelled on the "Quiet" theme of BetterBags Next's settings
-- window: cool grays, flat fills with one-pixel edges, a sidebar with the
-- pages, a header with the page's title, sections as cards, small flat
-- controls (switches, thin sliders, a drop-down with its own list). The
-- look and the color palette are adapted from BetterBags (MIT License,
-- Copyright (c) 2023 Antonio Lobato), no art is. Its license is in
-- LICENSE-BetterBags.txt, which must ship with this library.
--
-- Every widget is built here from plain frames and color textures; even the
-- close cross and the drop-down chevron are rotated lines, so the library
-- ships no art of its own (the brand shows the host addon's logo, opts.logo).
-- Tooltips are its own too. From Blizzard it uses only ColorPickerFrame (a
-- color picker of its own would be a project of its own) and, for text the
-- host's font can't draw, WoW's default fonts (see Fonts). Every edge and
-- line is one screen pixel at any UI scale (Hairline). No Blizzard UI
-- templates: their art would have to be hidden and their scripts keep
-- restyling it.
--
-- Plain addon-owned frames only, no secure templates: the window never becomes
-- protected in combat. The drop-down list and the confirm dialog are the
-- library's own frames too (Blizzard's Menu frames and StaticPopups are shared
-- and pooled; touching them risks taint).
--
-- Usage (embedded via LibStub, loaded before the host's options code):
--
--   local UI = LibStub("LibEclipseOptions-1.0"):New({
--     prefix = "MyAddon",                         -- global font object names: MyAddonFont_<role>
--     font = [[Interface\AddOns\MyAddon\Media\MyFont.ttf]], -- optional, else WoW's default font
--     glyphs = { { 0x20, 0x7E }, ... },          -- code point ranges the font has (optional)
--   })
--   local win = UI.Window({ name = "MyAddonOptions", title = "My Addon", width = 960, height = 680 })
--   win:AddTab("general", "General", function(parent, width)
--     local page = UI.FormPage(parent, width)
--     local f = page.form
--     f:Section("Appearance")
--     f:Row({ f:Toggle({ name = "Enabled", get = ..., set = ... }) })
--     return page
--   end, "One line under the page's title.")
--   win:Toggle()
--
-- Globals: the window frames (opts.name; UISpecialFrames needs the name for
-- Escape) and the font objects (CreateFont needs unique names), named by the
-- host through cfg.prefix and opts.name.

local MAJOR, MINOR = "LibEclipseOptions-1.0", 2
local lib = LibStub:NewLibrary(MAJOR, MINOR)
if not lib then return end

-- Creates one independent instance of the library for an addon: its own font
-- objects, tooltip, drop-down list and confirm dialog. Instances never share
-- state, so two addons (or two library versions) can't step on each other.
-- cfg: prefix (required: start of the global font object names), font (path
-- of the font file for every text it can draw; nil: WoW's default font only),
-- glyphs (the font's code points as { first, last } ranges; nil: ASCII).
function lib.New(_, cfg) -- called as lib:New(cfg); "_" keeps self free for the methods inside
  assert(type(cfg) == "table" and type(cfg.prefix) == "string", MAJOR .. ":New: cfg.prefix is required")
  local UI = {}

  -- ── Palette ─────────────────────────────────────────────────────────────────

  local C = {
    body = { 0.07, 0.075, 0.09, 0.95 },    -- the window
    wash = { 0.6, 0.7, 0.9, 0.08 },        -- the glow down from the window's top
    accent = { 0.85, 0.87, 0.92, 1 },      -- chosen page, switch on, slider fill, primary
    line = { 0.7, 0.75, 0.85, 1 },         -- edges, lines, knobs (at an alpha)
    text = { 0.94, 0.95, 0.97, 1 },
    muted = { 0.6, 0.62, 0.68, 1 },
    white = { 1, 1, 1, 1 },
    icon = { 0.8, 0.82, 0.88, 1 },         -- the close cross
    card = { 0.1, 0.11, 0.14, 0.98 },      -- drop-down list, dialog
    fill = { 0.107, 0.116, 0.142, 1 },     -- a control, idle
    hover = { 0.138, 0.15, 0.184, 1 },     -- under the pointer, focused, open
    pressed = { 0.085, 0.092, 0.114, 1 },
    track = { 0.18, 0.195, 0.24, 1 },      -- switch off, slider track
    danger = { 1, 0.45, 0.45, 1 },
    sidebar = { 0, 0, 0, 0.28 },
    scrim = { 0, 0, 0, 0.6 },
    shadow = { 0, 0, 0, 0.85 },
  }

  -- Text drawn with UI.HINT as its color is a hint (Form:Text).
  UI.HINT = C.muted

  -- ── Sizes ───────────────────────────────────────────────────────────────────

  local SIDEBAR_WIDTH = 230
  local BRAND_SIZE, BRAND_MIN_SIZE = 17, 12 -- the title shrinks to fit (FitBrand)
  local LOGO_SIZE = 32             -- about this many units: the host's logo left of the title (FitLogo)
  local SIDEBAR_PAD = 16
  local BRAND_HEIGHT = 64
  local NAV_HEIGHT = 28
  local HEADER_HEIGHT = 78
  local HEADER_PAD = 28            -- the header's and the pages' side padding
  local FOOTER_HEIGHT = 52
  local CLOSE_SIZE = 22
  local SCROLLBAR_WIDTH = 12

  local SECTION_TITLE_HEIGHT = 24
  local SECTION_GAP = 22
  local CARD_PAD = 14              -- inside a section's card
  local COLUMNS = 4
  local CELL_GUTTER = 14
  local LABEL_HEIGHT = 18          -- control name above sliders/drop-downs/inputs
  local CONTROL_HEIGHT = 26
  local ROW_HEIGHT = LABEL_HEIGHT + 2 + CONTROL_HEIGHT
  local ROW_PAD = 10               -- above and below a row's controls

  local SLIDER_TRACK = 4
  local THUMB_SIZE = 12
  local VALUE_WIDTH = 46
  local VALUE_GAP = 10
  local SWITCH_WIDTH, SWITCH_HEIGHT, KNOB_SIZE, KNOB_INSET = 36, 18, 12, 3
  local SWATCH_SIZE = 20
  local MENU_ROW = 24
  local MENU_ROWS = 12             -- longer lists (LibSharedMedia) scroll
  local MENU_PAD = 4
  local DIALOG_WIDTH = 380
  local DIALOG_PAD = 20

  -- Vertical center of the "control line" every row lines up on, so a switch
  -- or color swatch sits level with the slider next to it.
  local CONTROL_CENTER = -(LABEL_HEIGHT + 2 + CONTROL_HEIGHT / 2)

  -- Seconds a switch's knob takes across.
  local KNOB_TIME = 0.12

  -- ── Drawing helpers ─────────────────────────────────────────────────────────

  local function SetColor(texture, color, alpha)
    texture:SetColorTexture(color[1], color[2], color[3], alpha or color[4] or 1)
  end

  local function NewTexture(parent, layer, subLevel, color, alpha)
    local texture = parent:CreateTexture(nil, layer or "BACKGROUND", nil, subLevel)
    if color then SetColor(texture, color, alpha) end
    return texture
  end

  -- A texture filling parent (inset by n pixels).
  local function NewFill(parent, layer, subLevel, color, alpha, inset)
    local texture = NewTexture(parent, layer, subLevel, color, alpha)
    inset = inset or 0
    texture:SetPoint("TOPLEFT", inset, -inset)
    texture:SetPoint("BOTTOMRIGHT", -inset, inset)
    return texture
  end

  -- Hairlines: every edge, divider and separator is exactly one screen pixel
  -- thick, whatever the UI scale. One UI unit is a fraction of a pixel at most
  -- scales and would blur or vanish. A pixel is 768 / screen height UI units
  -- at scale 1 (Blizzard's PixelUtil factor), divided by the line's effective
  -- scale. Every hairline is registered and sized again whenever the window
  -- opens (RefreshHairlines), so a UI scale change applies on the next open.
  local Hairlines = setmetatable({}, { __mode = "k" }) -- texture -> "H" (horizontal) | "V"

  local function PixelSize(region)
    local _, height = GetPhysicalScreenSize()
    return 768 / height / region:GetEffectiveScale()
  end

  local function SizeHairline(line, axis)
    if axis == "H" then line:SetHeight(PixelSize(line)) else line:SetWidth(PixelSize(line)) end
  end

  -- Makes texture a hairline across (axis "H": its height is one pixel) or
  -- down (axis "V": its width).
  local function Hairline(texture, axis)
    Hairlines[texture] = axis
    texture:SetSnapToPixelGrid(false)
    texture:SetTexelSnappingBias(0)
    SizeHairline(texture, axis)
    return texture
  end

  local function RefreshHairlines()
    for line, axis in pairs(Hairlines) do SizeHairline(line, axis) end
  end

  -- A one-pixel edge inside region's border, drawn on owner: edge:Paint(color, alpha).
  local Edge = {}
  Edge.__index = Edge

  local EDGE_POINTS = { { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" },
    { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }

  local function NewEdge(owner, region, layer)
    local edge = setmetatable({}, Edge)
    region = region or owner
    for i = 1, 4 do
      local line = owner:CreateTexture(nil, layer or "BORDER", nil, 7)
      line:SetPoint(EDGE_POINTS[i][1], region)
      line:SetPoint(EDGE_POINTS[i][2], region)
      Hairline(line, i <= 2 and "H" or "V")
      edge[i] = line
    end
    return edge
  end

  function Edge:Paint(color, alpha)
    for i = 1, 4 do SetColor(self[i], color, alpha) end
  end

  -- A straight stroke (part of the cross and the chevron): length x 1.5,
  -- turned by angle (radians) round its center.
  local function NewStroke(parent, length, angle, color)
    local stroke = NewTexture(parent, "ARTWORK", nil, color)
    stroke:SetSize(length, 1.5)
    stroke:SetRotation(angle)
    return stroke
  end

  -- ── Fonts ───────────────────────────────────────────────────────────────────
  -- Two font objects per role, made on first use, at the role's size and color:
  --   * the host's font (cfg.font) for text it has every glyph of (cfg.glyphs);
  --   * WoW's default for any other text: a font family like Blizzard's own
  --     (SystemFont_Shadow_Med1, Blizzard_Fonts_Shared/Shared/Fonts.xml, the same
  --     on Retail and Forever), one file per alphabet.
  -- The choice is made per text whenever it is set (NewText's SetText, buttons,
  -- edit boxes), so e.g. a Cyrillic profile name on a German client gets WoW's
  -- font, not squares. Without cfg.font every text uses WoW's font.

  local FONT_FILE = cfg.font
  local FONT_GLYPHS = cfg.glyphs or { { 0x20, 0x7E } }
  local PREFIX = cfg.prefix

  -- WoW's default font, per alphabet (SystemFont_Shadow_Med1's members).
  local WOW_FONTS = {
    { alphabet = "roman", file = [[Fonts\FRIZQT__.TTF]] },
    { alphabet = "korean", file = [[Fonts\2002.TTF]] },
    { alphabet = "simplifiedchinese", file = [[Fonts\ARKai_T.ttf]] },
    { alphabet = "traditionalchinese", file = [[Fonts\blei00d.TTF]] },
    { alphabet = "russian", file = [[Fonts\FRIZQT___CYR.TTF]] },
  }

  local function FontHas(code)
    for _, range in ipairs(FONT_GLYPHS) do
      if code >= range[1] and code <= range[2] then return true end
    end
    return false
  end

  -- True when the host's font can draw every character of text (UTF-8;
  -- control characters such as line breaks don't count).
  local function FontCovers(text)
    if not FONT_FILE then return false end
    if type(text) ~= "string" then return true end
    if not text:find("[\128-\255]") and FONT_GLYPHS[1][1] <= 0x20 and FONT_GLYPHS[1][2] >= 0x7E then
      return true
    end
    local i, length = 1, #text
    while i <= length do
      local byte = text:byte(i)
      local code, size
      if byte < 0x80 then
        code, size = byte, 1
      elseif byte >= 0xF0 then
        code, size = 0x110000, 4
      elseif byte >= 0xE0 then
        local b2, b3 = text:byte(i + 1, i + 2)
        code, size = (byte - 0xE0) * 0x1000 + ((b2 or 0x80) - 0x80) * 0x40 + ((b3 or 0x80) - 0x80), 3
      elseif byte >= 0xC0 then
        code, size = (byte - 0xC0) * 0x40 + ((text:byte(i + 1) or 0x80) - 0x80), 2
      else
        code, size = 0xFFFD, 1 -- a stray continuation byte
      end
      if code >= 0x20 and not FontHas(code) then return false end
      i = i + size
    end
    return true
  end

  local FONTS = {
    brand = { BRAND_SIZE, "text", true },
    title = { 20, "white", true },        -- a page's title
    description = { 13, "muted" },        -- under it
    section = { 11, "line" },             -- section titles, in capitals
    label = { 13, "text" },               -- control names, captions
    hint = { 12, "muted" },
    control = { 12, "text" },             -- inside fields, drop-downs, the list
    menuSelected = { 12, "accent" },
    button = { 12, "text", true },
    primary = { 12, "accent", true },
    danger = { 12, "danger", true },
    nav = { 13, "muted" },
    navHover = { 13, "text" },
    navSelected = { 13, "white", true },
    version = { 10, "muted" },
    dialog = { 12, "text" },
    tooltipTitle = { 13, "white", true },
    tooltip = { 12, "muted" },
  }

  local Fonts = { own = {}, wow = {} }

  -- WoW's default font at a size: a family like Blizzard's (CreateFontFamily),
  -- or, should a client lack it, the default font object's file.
  local function NewWowFont(name, size)
    if CreateFontFamily then
      local members = {}
      for i, member in ipairs(WOW_FONTS) do
        members[i] = { alphabet = member.alphabet, file = member.file, height = size, flags = "" }
      end
      return CreateFontFamily(name, members)
    end
    local font = CreateFont(name)
    font:SetFont((GameFontNormal:GetFont()), size, "")
    return font
  end

  -- The font object of a role: the host's font, or WoW's default when wow is
  -- true (always, without cfg.font).
  local function Font(role, wow)
    wow = wow or not FONT_FILE
    local set = wow and Fonts.wow or Fonts.own
    local font = set[role]
    if font then return font end
    local spec = FONTS[role]
    local name = PREFIX .. "Font_" .. role .. (wow and "_wow" or "")
    if wow then
      font = NewWowFont(name, spec[1])
    else
      font = CreateFont(name)
      font:SetFont(FONT_FILE, spec[1], "")
    end
    font:SetTextColor(unpack(C[spec[2]]))
    if spec[3] then
      font:SetShadowColor(unpack(C.shadow))
      font:SetShadowOffset(0, -1)
    else
      font:SetShadowColor(0, 0, 0, 0)
      font:SetShadowOffset(0, 0)
    end
    set[role] = font
    return font
  end

  -- The font object of a role for this text.
  local function FontFor(role, text)
    return Font(role, not FontCovers(text))
  end

  -- A font string drawn with a role. Its SetText picks the host's or WoW's font for
  -- the new text; text:SetRole(role) changes the role (a state's look).
  local function NewText(parent, role, layer)
    local text = parent:CreateFontString(nil, layer or "OVERLAY")
    local setText = text.SetText
    text.role = role
    function text:SetText(value)
      self:SetFontObject(FontFor(self.role, value))
      setText(self, value)
    end
    function text:SetRole(newRole)
      self.role = newRole
      self:SetFontObject(FontFor(newRole, self:GetText()))
    end
    text:SetFontObject(Font(role))
    text:SetWordWrap(false)
    return text
  end

  -- ── Small helpers ───────────────────────────────────────────────────────────

  local function Resolve(value)
    if type(value) == "function" then return value() end
    return value
  end

  -- ── Tooltip ─────────────────────────────────────────────────────────────────
  -- The window's own tooltip (not GameTooltip, which every addon and Blizzard
  -- share and which keeps Blizzard's look): a card right of the hovered frame,
  -- its title and, when given, its description wrapped TOOLTIP_WIDTH wide.

  local TOOLTIP_WIDTH = 280
  local TOOLTIP_PAD = 10
  local Tooltip

  local function GetTooltip()
    if Tooltip then return Tooltip end
    Tooltip = CreateFrame("Frame", nil, UIParent)
    Tooltip:SetFrameStrata("TOOLTIP")
    Tooltip:SetClampedToScreen(true)
    Tooltip:Hide()
    NewFill(Tooltip, "BACKGROUND", nil, C.card)
    NewEdge(Tooltip):Paint(C.line, 0.35)
    Tooltip.title = NewText(Tooltip, "tooltipTitle")
    Tooltip.title:SetPoint("TOPLEFT", TOOLTIP_PAD, -TOOLTIP_PAD)
    Tooltip.title:SetJustifyH("LEFT")
    Tooltip.text = NewText(Tooltip, "tooltip")
    Tooltip.text:SetPoint("TOPLEFT", Tooltip.title, "BOTTOMLEFT", 0, -4)
    Tooltip.text:SetJustifyH("LEFT")
    Tooltip.text:SetWordWrap(true)
    Tooltip.text:SetSpacing(2)
    return Tooltip
  end

  local function ShowTooltip(owner, title, desc)
    local tip = GetTooltip()
    local inner = TOOLTIP_WIDTH - 2 * TOOLTIP_PAD
    tip.title:SetWidth(0)
    tip.title:SetText(title or "")
    local width = math.min(tip.title:GetStringWidth(), inner)
    tip.title:SetWidth(width)
    local height = tip.title:GetStringHeight()
    if desc and desc ~= "" then
      tip.text:SetWidth(inner)
      tip.text:SetText(desc)
      tip.text:Show()
      width = inner
      height = height + 4 + tip.text:GetStringHeight()
    else
      tip.text:Hide()
    end
    tip:SetSize(width + 2 * TOOLTIP_PAD, height + 2 * TOOLTIP_PAD)
    tip:ClearAllPoints()
    tip:SetPoint("TOPLEFT", owner, "TOPRIGHT", 8, 0)
    tip:Show()
  end

  local function HideTooltip()
    if Tooltip then Tooltip:Hide() end
  end

  -- A tooltip for any frame; hooked, so it never replaces the frame's own
  -- OnEnter/OnLeave. title and desc may be functions, read on every show.
  function UI.SetTooltip(frame, title, desc)
    if not (title or desc) then return end
    frame:HookScript("OnEnter", function(self) ShowTooltip(self, Resolve(title), Resolve(desc)) end)
    frame:HookScript("OnLeave", HideTooltip)
    frame:HookScript("OnHide", HideTooltip)
  end

  -- Tracks the pointer over frame (frame.over) and calls paint on every change.
  local function Hover(frame, paint)
    frame:HookScript("OnEnter", function() frame.over = true paint() end)
    frame:HookScript("OnLeave", function() frame.over = false paint() end)
  end

  -- ── Button ──────────────────────────────────────────────────────────────────

  local LOOKS = {
    Plain = { fill = C.fill, hover = C.hover, pressed = C.pressed, edge = C.line, edgeAlpha = 0.3,
      hoverEdgeAlpha = 0.6, font = "button" },
    Primary = { fill = C.accent, fillAlpha = 0.14, hoverAlpha = 0.24, pressedAlpha = 0.08, edge = C.accent,
      edgeAlpha = 0.6, hoverEdgeAlpha = 1, font = "primary" },
    Danger = { fill = C.danger, fillAlpha = 0.1, hoverAlpha = 0.2, pressedAlpha = 0.06, edge = C.danger,
      edgeAlpha = 0.5, hoverEdgeAlpha = 0.9, font = "danger" },
  }
  local DISABLED_ALPHA = 0.4

  local function PaintButton(button)
    local look, enabled = button.look, button:IsEnabled()
    local over = enabled and button.over
    if button.pressed and over then
      SetColor(button.fill, look.pressed or look.fill, look.pressedAlpha)
    elseif over then
      SetColor(button.fill, look.hover or look.fill, look.hoverAlpha)
    else
      SetColor(button.fill, look.fill, look.fillAlpha)
    end
    button.edge:Paint(look.edge, over and look.hoverEdgeAlpha or look.edgeAlpha)
    button:SetAlpha(enabled and 1 or DISABLED_ALPHA)
  end

  -- style: "Plain" (default), "Primary" or "Danger".
  function UI.Button(parent, text, width, height, style)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width or 120, math.max(height or CONTROL_HEIGHT, CONTROL_HEIGHT))
    button:SetMotionScriptsWhileDisabled(true)
    button.look = LOOKS[style or "Plain"] or LOOKS.Plain
    button.fill = NewFill(button)
    button.edge = NewEdge(button)
    local label = NewText(button, button.look.font)
    label:SetPoint("LEFT", 8, 0)
    label:SetPoint("RIGHT", -8, 0)
    button:SetFontString(label)
    -- the button sets its state's font object on its label, so the font for
    -- the text goes into all three state fonts
    local setText = button.SetText
    function button:SetText(value)
      local font = FontFor(self.look.font, value)
      self:SetNormalFontObject(font)
      self:SetHighlightFontObject(font)
      self:SetDisabledFontObject(font)
      setText(self, value)
    end
    button:SetText(text or "")
    local function Paint() PaintButton(button) end
    Hover(button, Paint)
    button:SetScript("OnMouseDown", function() button.pressed = true Paint() end)
    button:SetScript("OnMouseUp", function() button.pressed = false Paint() end)
    button:SetScript("OnEnable", Paint)
    button:SetScript("OnDisable", Paint)
    Paint()
    return button
  end

  -- ── Text field ──────────────────────────────────────────────────────────────

  local function PaintEditBox(box)
    local focused = box:HasFocus()
    SetColor(box.fill, (focused or box.over) and C.hover or C.fill)
    box.edge:Paint(C.line, focused and 0.9 or box.over and 0.5 or 0.25)
  end

  local function NewEditBox(parent, width)
    local box = CreateFrame("EditBox", nil, parent)
    box:SetSize(width or 120, CONTROL_HEIGHT)
    box:SetAutoFocus(false)
    box:SetFontObject(Font("control"))
    box:SetTextInsets(8, 8, 0, 0)
    box.fill = NewFill(box)
    box.edge = NewEdge(box)
    -- typed or set: the host's font while it can draw the text, else WoW's font
    box:SetScript("OnTextChanged", function()
      local font = FontFor("control", box:GetText())
      if box:GetFontObject() ~= font then box:SetFontObject(font) end
    end)
    local function Paint() PaintEditBox(box) end
    Hover(box, Paint)
    box:SetScript("OnEditFocusGained", Paint)
    box:SetScript("OnEditFocusLost", Paint)
    box:SetScript("OnEscapePressed", box.ClearFocus)
    Paint()
    return box
  end

  -- ── Slider ──────────────────────────────────────────────────────────────────
  -- A Slider frame: a thin track filled up to the thumb. No mouse wheel — the
  -- page scrolls, and the wheel must scroll the page.

  local function PaintSlider(slider)
    local low, high = slider:GetMinMaxValues()
    local share = high > low and (slider:GetValue() - low) / (high - low) or 0
    local travel = math.max(slider:GetWidth() - THUMB_SIZE, 0)
    slider.filled:SetWidth(math.max(THUMB_SIZE / 2 + share * travel, 1))
    SetColor(slider:GetThumbTexture(), (slider.over or slider.dragging) and C.white or C.line)
  end

  local function NewSlider(parent)
    local slider = CreateFrame("Slider", nil, parent)
    slider:SetOrientation("HORIZONTAL")
    slider:SetHeight(CONTROL_HEIGHT)
    slider:SetObeyStepOnDrag(true)
    slider:EnableMouseWheel(false)
    local track = NewTexture(slider, "BACKGROUND", nil, C.track)
    track:SetPoint("LEFT")
    track:SetPoint("RIGHT")
    track:SetHeight(SLIDER_TRACK)
    slider.filled = NewTexture(slider, "BORDER", nil, C.accent, 0.9)
    slider.filled:SetPoint("LEFT", track, "LEFT")
    slider.filled:SetHeight(SLIDER_TRACK)
    local thumb = NewTexture(slider, "OVERLAY", nil, C.line)
    thumb:SetSize(THUMB_SIZE, THUMB_SIZE)
    slider:SetThumbTexture(thumb)
    local function Paint() PaintSlider(slider) end
    Hover(slider, Paint)
    slider:SetScript("OnMouseDown", function() slider.dragging = true Paint() end)
    slider:SetScript("OnMouseUp", function() slider.dragging = false Paint() end)
    slider:SetScript("OnSizeChanged", Paint)
    return slider
  end

  -- ── Switch ──────────────────────────────────────────────────────────────────
  -- A CheckButton drawn as a switch: track (off: track gray, on: accent), its
  -- edge, a knob sliding across in KNOB_TIME, a light under the pointer.

  local function KnobOffset(on)
    return on and (SWITCH_WIDTH - KNOB_INSET - KNOB_SIZE) or KNOB_INSET
  end

  local function PlaceKnob(switch, x)
    switch.knob:ClearAllPoints()
    switch.knob:SetPoint("LEFT", switch, "LEFT", x, 0)
  end

  local function PaintSwitch(switch, animate)
    local on = switch:GetChecked()
    if on then SetColor(switch.track, C.accent, 0.9) else SetColor(switch.track, C.track) end
    SetColor(switch.knob, on and C.white or C.line)
    local target = KnobOffset(on)
    if not animate then
      switch.knobX = target
      switch:SetScript("OnUpdate", nil)
      PlaceKnob(switch, target)
      return
    end
    local from = switch.knobX or KnobOffset(not on)
    local elapsed = 0
    switch:SetScript("OnUpdate", function(_, delta)
      elapsed = elapsed + delta
      local t = math.min(elapsed / KNOB_TIME, 1)
      t = 1 - (1 - t) ^ 3            -- ease out
      switch.knobX = from + (target - from) * t
      PlaceKnob(switch, switch.knobX)
      if t >= 1 then switch:SetScript("OnUpdate", nil) end
    end)
  end

  local function NewSwitch(parent)
    local switch = CreateFrame("CheckButton", nil, parent)
    switch:SetSize(SWITCH_WIDTH, SWITCH_HEIGHT)
    switch.track = NewFill(switch)
    NewEdge(switch):Paint(C.line, 0.2)
    switch.knob = NewTexture(switch, "ARTWORK")
    switch.knob:SetSize(KNOB_SIZE, KNOB_SIZE)
    NewFill(switch, "HIGHLIGHT", nil, C.white, 0.08)
    return switch
  end

  -- ── Color swatch ────────────────────────────────────────────────────────────

  local function NewSwatch(parent)
    local swatch = CreateFrame("Frame", nil, parent)
    swatch:SetSize(SWATCH_SIZE, SWATCH_SIZE)
    swatch.color = NewFill(swatch, "ARTWORK")
    swatch.edge = NewEdge(swatch, nil, "OVERLAY")
    function swatch:SetHovered(over) self.edge:Paint(C.white, over and 0.9 or 0.45) end
    swatch:SetHovered(false)
    return swatch
  end

  -- ── Drop-down list ──────────────────────────────────────────────────────────
  -- One list for every drop-down of an instance, the library's own frame: a card under the
  -- drop-down with up to MENU_ROWS rows, scrolled with the mouse wheel; a click
  -- anywhere else closes it (a screen-wide catcher behind it).

  local Menu

  local function GetMenu()
    if Menu then return Menu end
    local catcher = CreateFrame("Button", nil, UIParent)
    catcher:SetAllPoints(UIParent)
    catcher:SetFrameStrata("FULLSCREEN_DIALOG")
    catcher:RegisterForClicks("AnyUp")
    catcher:Hide()

    local frame = CreateFrame("Frame", nil, catcher)
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetFrameLevel(catcher:GetFrameLevel() + 5)
    frame:SetClampedToScreen(true) -- a drop-down near the screen's bottom
    frame:EnableMouse(true)
    frame:EnableMouseWheel(true)
    NewFill(frame, "BACKGROUND", nil, C.card)
    NewEdge(frame):Paint(C.line, 0.35)
    local bar = NewTexture(frame, "OVERLAY", nil, C.line, 0.35)
    bar:SetWidth(3)

    Menu = { catcher = catcher, frame = frame, bar = bar, rows = {}, offset = 0, items = {} }

    function Menu:Close()
      if self.anchor then
        local anchor = self.anchor
        self.anchor = nil
        self.catcher:Hide()
        if anchor.OnMenuClosed then anchor.OnMenuClosed() end
      end
    end

    function Menu:Row(i)
      local row = self.rows[i]
      if row then return row end
      row = CreateFrame("Button", nil, self.frame)
      row:SetHeight(MENU_ROW)
      row:SetPoint("TOPLEFT", MENU_PAD, -(MENU_PAD + (i - 1) * MENU_ROW))
      row:SetPoint("RIGHT", self.frame, "RIGHT", -MENU_PAD - 4, 0)
      row.preview = NewFill(row, "BACKGROUND", nil, nil, nil, 2)
      NewFill(row, "HIGHLIGHT", nil, C.line, 0.14)
      row.text = NewText(row, "control")
      row.text:SetPoint("LEFT", 8, 0)
      row.text:SetPoint("RIGHT", -8, 0)
      row.text:SetJustifyH("LEFT")
      row:SetScript("OnClick", function()
        local item = self.items[self.offset + i]
        local anchor = self.anchor
        self:Close()
        if item and anchor then anchor.OnMenuPick(item.key) end
      end)
      self.rows[i] = row
      return row
    end

    function Menu:Draw()
      local count = #self.items
      local shown = math.min(count, MENU_ROWS)
      for i = 1, shown do
        local row, item = self:Row(i), self.items[self.offset + i]
        row.text.role = item.selected and "menuSelected" or "control"
        row.text:SetText(item.text)
        -- a font entry in its own font (after SetText, which sets the role's)
        local preview = item.preview
        if preview and preview.font then
          local _, size = Font("control"):GetFont()
          row.text:SetFont(preview.font, size, "")
          row.text:SetTextColor(unpack(item.selected and C.accent or C.text))
        end
        if preview and preview.texture then
          row.preview:SetTexture(preview.texture)
          row.preview:SetVertexColor(1, 1, 1, 0.6)
          row.preview:Show()
        else
          row.preview:Hide()
        end
        row:Show()
      end
      for i = shown + 1, #self.rows do self.rows[i]:Hide() end
      -- the scroll position along the right edge, when it scrolls
      if count > MENU_ROWS then
        local height = self.frame:GetHeight() - 2 * MENU_PAD
        local thumb = math.max(height * MENU_ROWS / count, 12)
        self.bar:ClearAllPoints()
        self.bar:SetPoint("TOPRIGHT", self.frame, "TOPRIGHT", -3,
          -(MENU_PAD + (height - thumb) * self.offset / (count - MENU_ROWS)))
        self.bar:SetHeight(thumb)
        self.bar:Show()
      else
        self.bar:Hide()
      end
    end

    -- items: { key, text, selected, preview = { font = path } | { texture = path } }
    function Menu:Open(anchor, items)
      self:Close()
      self.anchor, self.items = anchor, items
      local count = #items
      local shown = math.min(count, MENU_ROWS)
      -- the chosen entry in view
      local chosen = 1
      for i, item in ipairs(items) do
        if item.selected then chosen = i end
      end
      self.offset = math.max(0, math.min(chosen - math.ceil(MENU_ROWS / 2), count - shown))
      self.frame:ClearAllPoints()
      self.frame:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
      self.frame:SetWidth(anchor:GetWidth())
      self.frame:SetHeight(math.max(shown, 1) * MENU_ROW + 2 * MENU_PAD)
      self.catcher:Show()
      self:Draw()
    end

    catcher:SetScript("OnClick", function() Menu:Close() end)
    frame:SetScript("OnMouseWheel", function(_, delta)
      local most = math.max(#Menu.items - MENU_ROWS, 0)
      Menu.offset = math.max(0, math.min(Menu.offset - delta, most))
      Menu:Draw()
    end)
    return Menu
  end

  local function CloseMenu()
    if Menu then Menu:Close() end
  end

  -- ── Drop-down ───────────────────────────────────────────────────────────────

  local function PaintDropdown(dropdown)
    local open = Menu and Menu.anchor == dropdown
    SetColor(dropdown.fill, (open or dropdown.over) and C.hover or C.fill)
    dropdown.edge:Paint(C.line, open and 0.9 or dropdown.over and 0.5 or 0.25)
  end

  local function NewDropdown(parent)
    local dropdown = CreateFrame("Button", nil, parent)
    dropdown:SetHeight(CONTROL_HEIGHT)
    dropdown.fill = NewFill(dropdown)
    dropdown.edge = NewEdge(dropdown)
    dropdown.text = NewText(dropdown, "control")
    dropdown.text:SetPoint("LEFT", 10, 0)
    dropdown.text:SetPoint("RIGHT", -28, 0)
    dropdown.text:SetJustifyH("LEFT")
    -- the chevron: two strokes meeting below
    local left = NewStroke(dropdown, 6, -math.pi / 4, C.line)
    left:SetPoint("CENTER", dropdown, "RIGHT", -16, 0)
    local right = NewStroke(dropdown, 6, math.pi / 4, C.line)
    right:SetPoint("CENTER", dropdown, "RIGHT", -12, 0)
    local function Paint() PaintDropdown(dropdown) end
    dropdown.OnMenuClosed = Paint
    Hover(dropdown, Paint)
    dropdown:SetScript("OnClick", function()
      if Menu and Menu.anchor == dropdown then
        CloseMenu()
      else
        GetMenu():Open(dropdown, dropdown.Items())
        Paint()
      end
    end)
    Paint()
    return dropdown
  end

  -- ── Scroll page ─────────────────────────────────────────────────────────────
  -- A ScrollFrame with a thin bar along its right edge (a vertical Slider: its
  -- thumb drags natively), wider and lighter under the pointer; the wheel
  -- scrolls it. The bar hides while there is nothing to scroll.

  local function PaintScrollBar(bar)
    local thumb = bar:GetThumbTexture()
    thumb:SetWidth((bar.over or bar.dragging) and 6 or 4)
    if bar.dragging then
      SetColor(thumb, C.accent, 0.85)
    else
      SetColor(thumb, C.line, bar.over and 0.65 or 0.35)
    end
  end

  local function NewScrollPage(parent, width)
    local page = CreateFrame("ScrollFrame", nil, parent)
    page:SetPoint("TOPLEFT")
    page:SetPoint("BOTTOMRIGHT", -SCROLLBAR_WIDTH, 0)
    local content = CreateFrame("Frame", nil, page)
    content:SetSize(width, 1)
    page:SetScrollChild(content)

    local bar = CreateFrame("Slider", nil, page)
    bar:SetOrientation("VERTICAL")
    bar:SetPoint("TOPLEFT", page, "TOPRIGHT", 0, 0)
    bar:SetPoint("BOTTOMLEFT", page, "BOTTOMRIGHT", 0, 0)
    bar:SetWidth(SCROLLBAR_WIDTH)
    bar:SetValueStep(1)
    local track = NewTexture(bar, "BACKGROUND", nil, C.line, 0.06)
    track:SetPoint("TOP")
    track:SetPoint("BOTTOM")
    track:SetWidth(4)
    local thumb = NewTexture(bar, "OVERLAY")
    thumb:SetSize(4, 24)
    bar:SetThumbTexture(thumb)
    local function Paint() PaintScrollBar(bar) end
    Hover(bar, Paint)
    bar:SetScript("OnMouseDown", function() bar.dragging = true Paint() end)
    bar:SetScript("OnMouseUp", function() bar.dragging = false Paint() end)
    bar:SetScript("OnValueChanged", function(_, value) page:SetVerticalScroll(value) end)
    Paint()

    local function Update()
      local range = page:GetVerticalScrollRange()
      bar:SetMinMaxValues(0, range)
      bar:SetShown(range > 0)
      local visible = page:GetHeight()
      thumb:SetHeight(math.max(24, visible > 0 and visible * visible / (visible + range) or 24))
      if bar:GetValue() > range then bar:SetValue(range) end
    end
    page:SetScript("OnScrollRangeChanged", Update)
    page:SetScript("OnSizeChanged", Update)
    page:EnableMouseWheel(true)
    page:SetScript("OnMouseWheel", function(_, delta)
      bar:SetValue(bar:GetValue() - delta * 40)
    end)
    page:HookScript("OnHide", CloseMenu)
    return page, content
  end

  -- ── Confirmation dialog ─────────────────────────────────────────────────────
  -- An own small dialog instead of StaticPopupDialogs: StaticPopup's frames are
  -- shared with Blizzard's own popups, and an addon-defined popup leaves taint
  -- on them (host addons may fight secret-value taint elsewhere and keep
  -- everything they show addon-owned). A scrim dims the options window behind it.

  local ConfirmDialog
  local WindowFrame -- the options window, for the scrim

  local function CreateConfirmDialog()
    local dialog = CreateFrame("Frame", nil, UIParent)
    dialog:SetWidth(DIALOG_WIDTH)
    dialog:SetPoint("CENTER", 0, 120)
    dialog:SetFrameStrata("DIALOG")
    dialog:SetToplevel(true)
    dialog:EnableMouse(true)
    dialog:Hide()

    dialog.scrim = NewTexture(dialog, "BACKGROUND", -8, C.scrim)
    NewFill(dialog, "BACKGROUND", -7, C.card)
    NewEdge(dialog):Paint(C.accent, 0.45)

    dialog.text = NewText(dialog, "dialog")
    dialog.text:SetPoint("TOPLEFT", DIALOG_PAD, -DIALOG_PAD)
    dialog.text:SetWidth(DIALOG_WIDTH - 2 * DIALOG_PAD)
    dialog.text:SetJustifyH("LEFT")
    dialog.text:SetWordWrap(true)
    dialog.text:SetSpacing(2)

    dialog.buttons = {}
    for _, style in ipairs({ "Primary", "Danger" }) do
      local yes = UI.Button(dialog, YES, 110, CONTROL_HEIGHT, style)
      yes:SetPoint("BOTTOMRIGHT", -DIALOG_PAD, DIALOG_PAD)
      yes:SetScript("OnClick", function()
        local onAccept = dialog.onAccept
        dialog:Hide()
        if onAccept then onAccept() end
      end)
      dialog.buttons[style] = yes
    end
    dialog.no = UI.Button(dialog, CANCEL, 110, CONTROL_HEIGHT)
    dialog.no:SetScript("OnClick", function() dialog:Hide() end)
    dialog:SetScript("OnHide", function() dialog.onAccept = nil end)
    return dialog
  end

  -- danger: the accept button in the danger look (deleting, resetting).
  function UI.Confirm(text, onAccept, acceptLabel, danger)
    ConfirmDialog = ConfirmDialog or CreateConfirmDialog()
    local dialog = ConfirmDialog
    dialog.text:SetText(text)
    local yes = dialog.buttons[danger and "Danger" or "Primary"]
    dialog.buttons.Primary:SetShown(yes == dialog.buttons.Primary)
    dialog.buttons.Danger:SetShown(yes == dialog.buttons.Danger)
    yes:SetText(acceptLabel or YES)
    dialog.no:ClearAllPoints()
    dialog.no:SetPoint("RIGHT", yes, "LEFT", -8, 0)
    dialog.onAccept = onAccept
    dialog:SetHeight(DIALOG_PAD + dialog.text:GetStringHeight() + 16 + CONTROL_HEIGHT + DIALOG_PAD)
    dialog.scrim:ClearAllPoints()
    if WindowFrame then
      dialog.scrim:SetAllPoints(WindowFrame)
      dialog.scrim:Show()
    else
      dialog.scrim:Hide()
    end
    dialog:Show()
  end

  function UI.HideConfirm()
    if ConfirmDialog then ConfirmDialog:Hide() end
  end

  -- ── Form ────────────────────────────────────────────────────────────────────
  -- Rows of controls on a 4-column grid inside section cards. A control spec
  -- keeps AceConfig's shape (name, desc, get, set, hidden, min/max/step/
  -- isPercent, hasAlpha, values) plus span (columns, default 1). Form:Refresh()
  -- re-reads every get() and re-runs every hidden(), then lays the rows out
  -- again so hidden rows/controls leave no gap.

  local Form = {}
  Form.__index = Form

  local function NewCell(form, spec, defaultSpan, height)
    local span = spec.span or defaultSpan or 1
    local width = span * form.colWidth - CELL_GUTTER
    local frame = CreateFrame("Frame", nil, form.frame)
    frame:SetSize(width, height or ROW_HEIGHT)
    local cell = { form = form, spec = spec, frame = frame, span = span, width = width }
    cell.GetHeight = function() return frame:GetHeight() end
    cell.Refresh = function() end
    form.cells[#form.cells + 1] = cell
    return cell
  end

  -- Control name above a slider/drop-down/input; doubles as tooltip host.
  local function AddTopLabel(cell)
    local label = NewText(cell.frame, "label")
    label:SetPoint("TOPLEFT", 0, 0)
    label:SetPoint("TOPRIGHT", 0, 0)
    label:SetHeight(LABEL_HEIGHT)
    label:SetJustifyH("LEFT")
    label:SetText(cell.spec.name or "")
    cell.frame:EnableMouse(true)
    UI.SetTooltip(cell.frame, cell.spec.name, cell.spec.desc)
    return label
  end

  -- A name right of a switch or swatch.
  local function AddSideLabel(cell, control, owner)
    local label = NewText(owner, "label")
    label:SetPoint("LEFT", control, "RIGHT", 8, 0)
    label:SetPoint("RIGHT", cell.frame, "RIGHT", 0, 0)
    label:SetJustifyH("LEFT")
    label:SetText(cell.spec.name or "")
    return label
  end

  local function SnapToStep(spec, value)
    local step = spec.step or 1
    value = math.min(math.max(value, spec.min), spec.max)
    value = spec.min + math.floor((value - spec.min) / step + 0.5) * step
    -- drop float noise (0.1 + 3 * 0.05 = 0.25000000000000006)
    return tonumber(("%.4f"):format(value))
  end

  local function FormatValue(spec, value)
    if spec.isPercent then
      return ("%d%%"):format(math.floor(value * 100 + 0.5))
    end
    if (spec.step or 1) >= 1 then
      return ("%d"):format(value)
    end
    return (("%.2f"):format(value):gsub("0+$", ""):gsub("%.$", ""))
  end

  -- gsub's second result must not reach strtrim (it would be its trim set).
  local function ParseValue(spec, text)
    local cleaned = (text or ""):gsub("%%", "")
    local value = tonumber(strtrim(cleaned))
    if value and spec.isPercent then value = value / 100 end
    return value
  end

  -- Slider with a value box: type a value and press Enter.
  function Form:Range(spec)
    local cell = NewCell(self, spec, 1)
    AddTopLabel(cell)

    local slider = NewSlider(cell.frame)
    slider:SetPoint("LEFT", cell.frame, "TOPLEFT", 0, CONTROL_CENTER)
    slider:SetPoint("RIGHT", cell.frame, "TOPRIGHT", -(VALUE_WIDTH + VALUE_GAP), CONTROL_CENTER)
    slider:SetMinMaxValues(spec.min, spec.max)
    slider:SetValueStep(spec.step or 1)
    UI.SetTooltip(slider, spec.name, spec.desc)

    local box = NewEditBox(cell.frame, VALUE_WIDTH)
    box:SetPoint("LEFT", slider, "RIGHT", VALUE_GAP, 0)
    box:SetJustifyH("CENTER")
    box:SetTextInsets(4, 4, 0, 0)
    UI.SetTooltip(box, spec.name, spec.desc)

    local updating = false
    local function ShowValue(value)
      box:SetText(FormatValue(spec, value))
      box:SetCursorPosition(0)
    end

    slider:SetScript("OnValueChanged", function(_, value)
      PaintSlider(slider)
      if updating then return end
      value = SnapToStep(spec, value)
      ShowValue(value)
      if value ~= spec.get() then spec.set(value) end
    end)

    local function Apply(value)
      updating = true
      slider:SetValue(value)
      updating = false
      PaintSlider(slider)
      ShowValue(value)
    end

    box:SetScript("OnEnterPressed", function()
      local value = ParseValue(spec, box:GetText())
      if value then
        value = SnapToStep(spec, value)
        Apply(value)
        if value ~= spec.get() then spec.set(value) end
      end
      box:ClearFocus()
      ShowValue(spec.get())
    end)
    box:HookScript("OnEditFocusLost", function() ShowValue(spec.get()) end)

    cell.Refresh = function() Apply(spec.get()) end
    return cell
  end

  local function SortedKeys(values)
    local keys = {}
    for key in pairs(values) do keys[#keys + 1] = key end
    table.sort(keys, function(a, b)
      return tostring(values[a]):lower() < tostring(values[b]):lower()
    end)
    return keys
  end

  -- Drop-down; values is a key -> name table or a function returning one, sorted
  -- by name. preview(key) may return { font = path } or { texture = path }.
  -- placeholder is shown while get() matches no entry (e.g. "Copy From").
  function Form:Select(spec)
    local cell = NewCell(self, spec, 1)
    AddTopLabel(cell)

    local dropdown = NewDropdown(cell.frame)
    dropdown:SetPoint("LEFT", cell.frame, "TOPLEFT", 0, CONTROL_CENTER)
    dropdown:SetPoint("RIGHT", cell.frame, "TOPRIGHT", 0, CONTROL_CENTER)
    UI.SetTooltip(dropdown, spec.name, spec.desc)

    local function ShowSelection()
      local values = Resolve(spec.values) or {}
      local name = values[spec.get()]
      dropdown.text.role = name and "control" or "hint"
      dropdown.text:SetText(name and tostring(name) or spec.placeholder or "")
    end

    dropdown.Items = function()
      local values = Resolve(spec.values) or {}
      local current = spec.get()
      local items = {}
      for _, key in ipairs(SortedKeys(values)) do
        items[#items + 1] = {
          key = key, text = tostring(values[key]), selected = key == current,
          preview = spec.preview and spec.preview(key),
        }
      end
      return items
    end

    dropdown.OnMenuPick = function(key)
      spec.set(key)
      ShowSelection()
    end

    cell.Refresh = ShowSelection
    return cell
  end

  -- Color swatch plus name; opens Blizzard's color picker (strata DIALOG, above
  -- the HIGH window). get() returns r, g, b, a; set(r, g, b, a).
  function Form:Color(spec)
    local cell = NewCell(self, spec, 1)

    local button = CreateFrame("Button", nil, cell.frame)
    button:SetPoint("LEFT", cell.frame, "TOPLEFT", 0, CONTROL_CENTER)
    button:SetSize(cell.width, CONTROL_HEIGHT)

    local swatch = NewSwatch(button)
    swatch:SetPoint("LEFT", 0, 0)
    AddSideLabel(cell, swatch, button)
    Hover(button, function() swatch:SetHovered(button.over) end)
    UI.SetTooltip(button, spec.name, spec.desc)

    local function ShowColor()
      local r, g, b, a = spec.get()
      SetColor(swatch.color, { r, g, b }, spec.hasAlpha and a or 1)
    end

    button:SetScript("OnClick", function()
      local r, g, b, a = spec.get()
      local function Picked()
        local nr, ng, nb = ColorPickerFrame:GetColorRGB()
        local na = spec.hasAlpha and ColorPickerFrame:GetColorAlpha() or a
        spec.set(nr, ng, nb, na)
        ShowColor()
      end
      ColorPickerFrame:SetupColorPickerAndShow({
        r = r, g = g, b = b, opacity = a, hasOpacity = spec.hasAlpha,
        swatchFunc = Picked,
        opacityFunc = Picked,
        cancelFunc = function(previous)
          spec.set(previous.r, previous.g, previous.b, previous.a or a)
          ShowColor()
        end,
      })
    end)

    cell.Refresh = ShowColor
    return cell
  end

  -- A switch plus its name (the name is part of the clickable area).
  function Form:Toggle(spec)
    local cell = NewCell(self, spec, 1)

    local switch = NewSwitch(cell.frame)
    switch:SetPoint("LEFT", cell.frame, "TOPLEFT", 0, CONTROL_CENTER)
    local label = AddSideLabel(cell, switch, cell.frame)
    switch:SetHitRectInsets(0, -math.min(label:GetStringWidth() + 8, cell.width - SWITCH_WIDTH), 0, 0)
    UI.SetTooltip(switch, spec.name, spec.desc)

    switch:SetScript("OnClick", function()
      local checked = switch:GetChecked() and true or false
      PlaySound(checked and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
      PaintSwitch(switch, true)
      spec.set(checked)
    end)

    cell.Refresh = function()
      switch:SetChecked(spec.get() and true or false)
      PaintSwitch(switch, false)
    end
    return cell
  end

  -- Row caption ("Rake:"), level with the controls next to it.
  function Form:Label(spec)
    local cell = NewCell(self, spec, 1)
    local label = NewText(cell.frame, "label")
    label:SetPoint("LEFT", cell.frame, "TOPLEFT", 0, CONTROL_CENTER)
    label:SetPoint("RIGHT", cell.frame, "RIGHT")
    label:SetJustifyH("LEFT")
    label:SetText(Resolve(spec.text) or "")
    if spec.desc then
      cell.frame:EnableMouse(true)
      UI.SetTooltip(cell.frame, spec.text, spec.desc)
    end
    return cell
  end

  -- Free text across the full row (or span); text may be a function, re-read on
  -- every refresh. With color = UI.HINT it is a muted hint. The cell grows with
  -- the wrapped text.
  function Form:Text(spec)
    local cell = NewCell(self, spec, COLUMNS, 20)
    local fs = NewText(cell.frame, spec.color and "hint" or "label")
    fs:SetPoint("TOPLEFT", 0, -2)
    fs:SetWidth(cell.width)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(true)
    fs:SetSpacing(2)
    cell.Refresh = function()
      fs:SetText(Resolve(spec.text) or "")
      cell.frame:SetHeight(fs:GetStringHeight() + 6)
    end
    return cell
  end

  -- spec.style: a button look ("Plain", "Primary", "Danger").
  function Form:Button(spec)
    local cell = NewCell(self, spec, 1)
    local button = UI.Button(cell.frame, spec.name, math.min(spec.width or cell.width, cell.width),
      CONTROL_HEIGHT, spec.style)
    button:SetPoint("LEFT", cell.frame, "TOPLEFT", 0, CONTROL_CENTER)
    button:SetScript("OnClick", function() spec.func() end)
    UI.SetTooltip(button, spec.name, spec.desc)
    return cell
  end

  -- Text field with a button (spec.button, default OKAY); Enter does the same.
  -- func(text) gets the trimmed, non-empty text; the field is cleared afterwards.
  function Form:Input(spec)
    local cell = NewCell(self, spec, 1)
    AddTopLabel(cell)

    local button = UI.Button(cell.frame, spec.button or OKAY, 90, CONTROL_HEIGHT)
    button:SetPoint("RIGHT", cell.frame, "TOPRIGHT", 0, CONTROL_CENTER)

    local box = NewEditBox(cell.frame)
    box:SetPoint("LEFT", cell.frame, "TOPLEFT", 0, CONTROL_CENTER)
    box:SetPoint("RIGHT", button, "LEFT", -8, 0)
    UI.SetTooltip(box, spec.name, spec.desc)

    local function Submit()
      local text = strtrim(box:GetText() or "")
      box:ClearFocus()
      box:SetText("")
      if text ~= "" then spec.func(text) end
    end
    box:SetScript("OnEnterPressed", Submit)
    button:SetScript("OnClick", Submit)
    UI.SetTooltip(button, spec.name, spec.desc)
    return cell
  end

  -- A section: its title in capitals above a card holding its rows.
  function Form:Section(title)
    local header = NewText(self.frame, "section")
    header:SetText(string.upper(title))
    local card = CreateFrame("Frame", nil, self.frame)
    NewFill(card, "BACKGROUND", -8, C.line, 0.035)
    self.rows[#self.rows + 1] = { header = header, card = card }
  end

  -- controls: cells created by the methods above; hidden() hides the whole row.
  function Form:Row(controls, hidden)
    local row = { cells = controls, hidden = hidden }
    -- the line above it, between two rows of a card
    row.divider = NewTexture(self.frame, "BORDER", nil, C.line, 0.08)
    Hairline(row.divider, "H")
    self.rows[#self.rows + 1] = row
  end

  -- A card spans its section's visible rows (none: hidden with its title).
  local function PlaceCard(form, section, top, bottom)
    local shown = bottom > top
    section.card:SetShown(shown)
    section.header:SetShown(shown)
    if shown then
      section.card:ClearAllPoints()
      section.card:SetPoint("TOPLEFT", form.frame, "TOPLEFT", 0, -top)
      section.card:SetSize(form.width, bottom - top)
    end
  end

  function Form:Layout()
    local y = 0
    local section, cardTop, rowsInCard = nil, 0, 0
    for _, row in ipairs(self.rows) do
      if row.header then
        if section then
          PlaceCard(self, section, cardTop, y)
          if rowsInCard > 0 then y = y + SECTION_GAP else y = cardTop - SECTION_TITLE_HEIGHT end
        end
        row.header:ClearAllPoints()
        row.header:SetPoint("BOTTOMLEFT", self.frame, "TOPLEFT", 2, -(y + SECTION_TITLE_HEIGHT - 8))
        y = y + SECTION_TITLE_HEIGHT
        section, cardTop, rowsInCard = row, y, 0
      else
        local rowHidden = row.hidden and row.hidden()
        local x, height = CARD_PAD, 0
        for _, cell in ipairs(row.cells) do
          local shown = not rowHidden and not (cell.spec.hidden and cell.spec.hidden())
          cell.frame:SetShown(shown)
          if shown then
            cell.frame:ClearAllPoints()
            cell.frame:SetPoint("TOPLEFT", self.frame, "TOPLEFT", x, -(y + ROW_PAD))
            x = x + cell.span * self.colWidth
            height = math.max(height, cell:GetHeight())
          end
        end
        row.divider:SetShown(height > 0 and rowsInCard > 0)
        if height > 0 then
          row.divider:ClearAllPoints()
          row.divider:SetPoint("TOPLEFT", self.frame, "TOPLEFT", CARD_PAD, -y)
          row.divider:SetPoint("TOPRIGHT", self.frame, "TOPLEFT", self.width - CARD_PAD, -y)
          y = y + height + 2 * ROW_PAD
          rowsInCard = rowsInCard + 1
        end
      end
    end
    if section then PlaceCard(self, section, cardTop, y) end
    self.frame:SetHeight(math.max(y + 8, 1))
  end

  function Form:Refresh()
    for _, cell in ipairs(self.cells) do cell.Refresh() end
    self:Layout()
  end

  function Form:CloseMenus()
    CloseMenu()
  end

  -- A scrollable page holding one Form; width is the usable content width.
  function UI.FormPage(parent, width)
    local page, content = NewScrollPage(parent, width)
    page.form = setmetatable({
      frame = content,
      width = width,
      colWidth = (width - 2 * CARD_PAD + CELL_GUTTER) / COLUMNS,
      rows = {},
      cells = {},
    }, Form)
    return page
  end

  -- ── Window ──────────────────────────────────────────────────────────────────
  -- The settings window: the sidebar (brand, one entry per page, the version
  -- at its foot), the header (the page's title and description, the close
  -- cross), the page, and the footer for extra buttons (win.footer). Moved by
  -- dragging any empty spot.

  local Window = {}
  Window.__index = Window

  local function PaintNav(entry, selected)
    entry.text:SetRole(selected and "navSelected" or entry.over and "navHover" or "nav")
    entry.indicator:SetShown(selected)
    if selected then
      SetColor(entry.fill, C.line, 0.1)
      entry.fill:Show()
    elseif entry.over then
      SetColor(entry.fill, C.line, 0.05)
      entry.fill:Show()
    else
      entry.fill:Hide()
    end
  end

  local function NewCloseButton(parent, onClick)
    local close = CreateFrame("Button", nil, parent)
    close:SetSize(CLOSE_SIZE, CLOSE_SIZE)
    local strokes = { NewStroke(close, 14, math.pi / 4, C.icon), NewStroke(close, 14, -math.pi / 4, C.icon) }
    for _, stroke in ipairs(strokes) do stroke:SetPoint("CENTER") end
    Hover(close, function()
      for _, stroke in ipairs(strokes) do SetColor(stroke, close.over and C.white or C.icon) end
    end)
    close:SetScript("OnClick", onClick)
    return close
  end

  -- opts: name (global frame name, registered in UISpecialFrames), title,
  -- subtitle (version line), logo ({ file = path with %d, sizes = { pixel sizes } }: the logo left of the title, see FitLogo), width, height.
  function UI.Window(opts)
    local frame = CreateFrame("Frame", opts.name, UIParent)
    frame:SetSize(opts.width, opts.height)
    frame:SetPoint("CENTER")
    -- HIGH: Blizzard's ColorPickerFrame is DIALOG and must open on top.
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function() frame:StartMoving() end)
    frame:SetScript("OnDragStop", function() frame:StopMovingOrSizing() end)
    frame:Hide()
    WindowFrame = frame

    NewFill(frame, "BACKGROUND", -8, C.body)
    local wash = NewTexture(frame, "BACKGROUND", -7)
    wash:SetColorTexture(1, 1, 1, 1)
    wash:SetGradient("VERTICAL", CreateColor(C.wash[1], C.wash[2], C.wash[3], 0),
      CreateColor(C.wash[1], C.wash[2], C.wash[3], C.wash[4]))
    wash:SetBlendMode("ADD")
    wash:SetPoint("TOPLEFT")
    wash:SetPoint("TOPRIGHT")
    wash:SetHeight(220)
    NewEdge(frame, nil, "OVERLAY"):Paint(C.line, 0.35)

    -- sidebar
    local sidebar = CreateFrame("Frame", nil, frame)
    sidebar:SetPoint("TOPLEFT")
    sidebar:SetPoint("BOTTOMLEFT")
    sidebar:SetWidth(SIDEBAR_WIDTH)
    NewFill(sidebar, "BACKGROUND", -6, C.sidebar)
    local sideLine = NewTexture(sidebar, "BORDER", nil, C.line, 0.15)
    sideLine:SetPoint("TOPRIGHT")
    sideLine:SetPoint("BOTTOMRIGHT")
    Hairline(sideLine, "V")

    local brand = NewText(sidebar, "brand")
    brand:SetText(opts.title or "")
    local logo
    if opts.logo then
      logo = NewTexture(sidebar, "ARTWORK")
      logo:SetSize(LOGO_SIZE, LOGO_SIZE)
      logo:SetPoint("LEFT", sidebar, "TOPLEFT", SIDEBAR_PAD, -BRAND_HEIGHT / 2)
      brand:SetPoint("LEFT", logo, "RIGHT", 10, 0)
    else
      brand:SetPoint("LEFT", sidebar, "TOPLEFT", SIDEBAR_PAD, -BRAND_HEIGHT / 2)
    end
    brand:SetPoint("RIGHT", sidebar, "RIGHT", -8, 0)
    brand:SetJustifyH("LEFT")
    -- The logo pixel for pixel: of its copies (opts.logo.sizes, in pixels) the
    -- one closest to LOGO_SIZE units on this screen, drawn exactly its pixels
    -- big. Any scaling — down from a big file or up from a small one — makes a
    -- small round logo with a thin rim blurry or jagged. Run on every open, as
    -- the hairlines (the UI scale may have changed).
    local function FitLogo()
      if not logo then return end
      local pixel = PixelSize(logo)
      local wanted = LOGO_SIZE / pixel
      local best = opts.logo.sizes[1]
      for _, size in ipairs(opts.logo.sizes) do
        if math.abs(size - wanted) < math.abs(best - wanted) then best = size end
      end
      logo:SetTexture(opts.logo.file:format(best))
      logo:SetSize(best * pixel, best * pixel)
    end
    -- The title in full: a size smaller until it fits beside the icon (a
    -- longer title, a wider font file in another locale), at least
    -- BRAND_MIN_SIZE. Run on every open, once the brand has its width.
    local function FitBrand()
      local file = FontCovers(brand:GetText()) and FONT_FILE or (GameFontNormal:GetFont())
      local room = brand:GetWidth()
      if room <= 0 then return end
      local size = BRAND_SIZE
      brand:SetFont(file, size, "")
      while size > BRAND_MIN_SIZE and brand:GetUnboundedStringWidth() > room do
        size = size - 1
        brand:SetFont(file, size, "")
      end
    end
    -- the accent line under the brand, fading out to the right
    local brandLine = NewTexture(sidebar, "ARTWORK")
    brandLine:SetColorTexture(1, 1, 1, 1)
    brandLine:SetGradient("HORIZONTAL", CreateColor(C.accent[1], C.accent[2], C.accent[3], 0.7),
      CreateColor(C.accent[1], C.accent[2], C.accent[3], 0))
    brandLine:SetPoint("TOPLEFT", sidebar, "TOPLEFT", SIDEBAR_PAD, -BRAND_HEIGHT)
    brandLine:SetPoint("TOPRIGHT", sidebar, "TOPRIGHT", -SIDEBAR_PAD, -BRAND_HEIGHT)
    Hairline(brandLine, "H")

    if opts.subtitle then
      local version = NewText(sidebar, "version")
      version:SetPoint("BOTTOMLEFT", SIDEBAR_PAD, 14)
      version:SetPoint("BOTTOMRIGHT", -SIDEBAR_PAD, 14)
      version:SetJustifyH("LEFT")
      version:SetText(opts.subtitle)
    end

    -- header
    local title = NewText(frame, "title")
    title:SetPoint("TOPLEFT", sidebar, "TOPRIGHT", HEADER_PAD, -22)
    title:SetPoint("RIGHT", frame, "RIGHT", -(HEADER_PAD + CLOSE_SIZE), 0)
    title:SetJustifyH("LEFT")
    local description = NewText(frame, "description")
    description:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    description:SetPoint("RIGHT", title, "RIGHT")
    description:SetJustifyH("LEFT")
    local close = NewCloseButton(frame, function() frame:Hide() end)
    close:SetPoint("TOPRIGHT", -14, -14)

    -- footer
    local footer = CreateFrame("Frame", nil, frame)
    footer:SetPoint("BOTTOMLEFT", sidebar, "BOTTOMRIGHT", HEADER_PAD, 0)
    footer:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -HEADER_PAD, 0)
    footer:SetHeight(FOOTER_HEIGHT)
    local footerLine = NewTexture(frame, "BORDER", nil, C.line, 0.12)
    footerLine:SetPoint("BOTTOMLEFT", sidebar, "BOTTOMRIGHT", 0, FOOTER_HEIGHT)
    footerLine:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, FOOTER_HEIGHT)
    Hairline(footerLine, "H")

    -- page area (its scroll bar takes the right SCROLLBAR_WIDTH of the header padding)
    local content = CreateFrame("Frame", nil, frame)
    content:SetPoint("TOPLEFT", sidebar, "TOPRIGHT", HEADER_PAD, -HEADER_HEIGHT)
    content:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -(HEADER_PAD - SCROLLBAR_WIDTH), FOOTER_HEIGHT + 12)

    tinsert(UISpecialFrames, opts.name)
    frame:HookScript("OnShow", function()
      RefreshHairlines()
      FitLogo()
      FitBrand()
      PlaySound(SOUNDKIT.IG_CHARACTER_INFO_OPEN)
    end)
    frame:HookScript("OnHide", function()
      PlaySound(SOUNDKIT.IG_CHARACTER_INFO_CLOSE)
      CloseMenu()
      UI.HideConfirm()
    end)

    return setmetatable({
      frame = frame, sidebar = sidebar, title = title, description = description,
      content = content, footer = footer,
      pageWidth = opts.width - SIDEBAR_WIDTH - 2 * HEADER_PAD,
      order = {}, builders = {}, pages = {}, entries = {}, descriptions = {}, labels = {},
    }, Window)
  end

  -- build(parent, width) returns a page from UI.FormPage; it runs on first
  -- open. description is shown under the page's title.
  function Window:AddTab(key, label, build, description)
    local index = #self.order + 1
    local entry = CreateFrame("Button", nil, self.sidebar)
    entry:SetHeight(NAV_HEIGHT)
    entry:SetPoint("TOPLEFT", self.sidebar, "TOPLEFT", 0, -(BRAND_HEIGHT + 12 + (index - 1) * NAV_HEIGHT))
    entry:SetPoint("RIGHT", self.sidebar, "RIGHT", -1, 0)
    entry.fill = NewFill(entry, "BACKGROUND")
    entry.indicator = NewTexture(entry, "ARTWORK", nil, C.accent)
    entry.indicator:SetPoint("TOPLEFT")
    entry.indicator:SetPoint("BOTTOMLEFT")
    entry.indicator:SetWidth(3)
    entry.text = NewText(entry, "nav")
    entry.text:SetPoint("LEFT", SIDEBAR_PAD + 14, 0)
    entry.text:SetPoint("RIGHT", -8, 0)
    entry.text:SetJustifyH("LEFT")
    entry.text:SetText(label)
    Hover(entry, function() PaintNav(entry, self.current == key) end)
    entry:SetScript("OnClick", function()
      if self.current ~= key then PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) end
      self:Select(key)
    end)
    PaintNav(entry, false)
    self.order[index] = key
    self.entries[key] = entry
    self.builders[key] = build
    self.labels[key] = label
    self.descriptions[key] = description
  end

  function Window:Select(key)
    for otherKey, page in pairs(self.pages) do
      if otherKey ~= key then page:Hide() end
    end
    local page = self.pages[key]
    if not page then
      page = self.builders[key](self.content, self.pageWidth)
      self.pages[key] = page
    end
    self.current = key
    self.title:SetText(self.labels[key])
    self.description:SetText(self.descriptions[key] or "")
    for entryKey, entry in pairs(self.entries) do PaintNav(entry, entryKey == key) end
    page:Show()
    page.form:Refresh()
  end

  -- Re-reads every value on the visible page (and runs onRefresh for extra controls like the footer's).
  function Window:Refresh()
    if self.onRefresh then self.onRefresh() end
    local page = self.current and self.pages[self.current]
    if page then page.form:Refresh() end
  end

  function Window:IsShown()
    return self.frame:IsShown()
  end

  function Window:Toggle()
    if self.frame:IsShown() then
      self.frame:Hide()
      return
    end
    self.frame:Show()
    if self.onRefresh then self.onRefresh() end
    self:Select(self.current or self.order[1])
  end

  return UI
end
