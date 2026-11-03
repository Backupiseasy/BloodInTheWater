-------------------------------------------------------------------------------
-- Blood in the Water — internal UI library for the options window
-------------------------------------------------------------------------------
-- Built only from Blizzard's own templates, mixins and atlases — no art of
-- its own. Every template below exists on Retail (12.1.5) and on WoW Forever
-- (1.60.1, which loads the Mainline variants of Blizzard_SharedXML and
-- Blizzard_Menu); see CLAUDE.md "Options window" for where each one lives.
--
--   Window       ButtonFrameTemplate (title, portrait, close button, inset)
--   Tabs         PanelTopTabButtonTemplate + PanelTemplates_SetNumTabs/SetTab
--   Scrolling    ScrollFrameTemplate (creates a MinimalScrollBar itself)
--   Slider       MinimalSliderWithSteppersTemplate + InputBoxTemplate value box
--   Drop-down    WowStyle1DropdownTemplate (Blizzard_Menu, built via SetupMenu)
--   Checkbox     UICheckButtonArtTemplate (not UICheckButtonTemplate: its
--                "$parentText" label would leak a global per checkbox)
--   Color        ColorSwatchTemplate + ColorPickerFrame:SetupColorPickerAndShow
--   Buttons      UIPanelButtonTemplate
--   Text input   InputBoxTemplate
--   Confirm      DialogBorderTemplate frame (not StaticPopupDialogs, see UI.Confirm)
--   Sections     GameFontNormalLarge + the "Options_HorizontalDivider" atlas
--
-- Plain addon-owned frames only, no secure templates: the window never becomes
-- protected in combat. The library lives on the addon's private namespace
-- (ns.UI); the window frame is the only named frame (UISpecialFrames needs it).
-- ButtonFrameTemplate derives a few child names from it ("$parentBg",
-- "$parentCloseButton", "$parentInset", "$parentPortrait", "$parentTitleText"),
-- so those globals all start with the window's name.

local _, ns = ...
local UI = {}
ns.UI = UI

UI.HINT = { 0.62, 0.62, 0.62 }

local COLUMNS = 4
local PAGE_PADDING = 12       -- left edge of every row inside a page
local CELL_GUTTER = 14        -- space between two controls in a row
local LABEL_HEIGHT = 16       -- control name above sliders/drop-downs/inputs
local CONTROL_HEIGHT = 26
local ROW_HEIGHT = LABEL_HEIGHT + CONTROL_HEIGHT + 4
local ROW_SPACING = 10
local SECTION_HEIGHT = 40
local VALUE_BOX_WIDTH = 48
local MENU_MAX_HEIGHT = 320   -- longer drop-down lists (LibSharedMedia) scroll
-- First top tab, right of the portrait; its bottom edge meets the inset's top
-- (-60), as in Blizzard's own Wardrobe (Blizzard_Wardrobe.xml).
local TOP_TAB_X, TOP_TAB_Y = 58, -28
local BUTTON_BAR_CENTER = 14  -- vertical center of ButtonFrameTemplate's bottom bar

-- Vertical center of the "control line" every row lines up on, so a checkbox
-- or color swatch sits level with the slider bar next to it.
local CONTROL_CENTER = -(LABEL_HEIGHT + 2 + CONTROL_HEIGHT / 2)

-- ── Small helpers ───────────────────────────────────────────────────────────

local function Resolve(value)
  if type(value) == "function" then return value() end
  return value
end

function UI.NewFS(parent, fontObject, color)
  local fs = parent:CreateFontString(nil, "ARTWORK", fontObject or "GameFontHighlight")
  if color then fs:SetTextColor(color[1], color[2], color[3]) end
  return fs
end

-- Standard Blizzard tooltip for any frame; hooked, so it never replaces a
-- template's own OnEnter/OnLeave.
function UI.SetTooltip(frame, title, desc)
  if not (title or desc) then return end
  frame:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(Resolve(title) or "", 1, 1, 1)
    local text = Resolve(desc)
    if text then GameTooltip:AddLine(text, nil, nil, nil, true) end
    GameTooltip:Show()
  end)
  frame:HookScript("OnLeave", GameTooltip_Hide)
end

function UI.Button(parent, text, width, height)
  local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  button:SetSize(width or 120, height or 22)
  button:SetText(text or "")
  return button
end

-- ── Confirmation dialog ─────────────────────────────────────────────────────
-- An own small dialog instead of StaticPopupDialogs: StaticPopup's frames are
-- shared with Blizzard's own popups, and an addon-defined popup leaves taint
-- on them — this addon already fights secret-value taint elsewhere and keeps
-- everything it shows addon-owned.

local ConfirmDialog

local function CreateConfirmDialog()
  local dialog = CreateFrame("Frame", nil, UIParent)
  dialog:SetSize(380, 120)
  dialog:SetPoint("CENTER", 0, 120)
  dialog:SetFrameStrata("DIALOG")
  dialog:SetToplevel(true)
  dialog:EnableMouse(true)
  dialog:Hide()

  local border = CreateFrame("Frame", nil, dialog, "DialogBorderTemplate")
  border:SetAllPoints()

  dialog.text = UI.NewFS(dialog, "GameFontHighlight")
  dialog.text:SetPoint("TOP", 0, -22)
  dialog.text:SetWidth(330)
  dialog.text:SetJustifyH("CENTER")

  dialog.yes = UI.Button(dialog, YES, 130, 22)
  dialog.yes:SetPoint("BOTTOMRIGHT", dialog, "BOTTOM", -6, 18)
  dialog.yes:SetScript("OnClick", function()
    local onAccept = dialog.onAccept
    dialog:Hide()
    if onAccept then onAccept() end
  end)

  dialog.no = UI.Button(dialog, CANCEL, 130, 22)
  dialog.no:SetPoint("BOTTOMLEFT", dialog, "BOTTOM", 6, 18)
  dialog.no:SetScript("OnClick", function() dialog:Hide() end)

  dialog:SetScript("OnHide", function() dialog.onAccept = nil end)
  return dialog
end

function UI.Confirm(text, onAccept, acceptLabel)
  ConfirmDialog = ConfirmDialog or CreateConfirmDialog()
  ConfirmDialog.text:SetText(text)
  ConfirmDialog.yes:SetText(acceptLabel or YES)
  ConfirmDialog.onAccept = onAccept
  ConfirmDialog:SetHeight(ConfirmDialog.text:GetStringHeight() + 80)
  ConfirmDialog:Show()
end

function UI.HideConfirm()
  if ConfirmDialog then ConfirmDialog:Hide() end
end

-- ── Form ────────────────────────────────────────────────────────────────────
-- Rows of controls on a 4-column grid. A control spec keeps AceConfig's shape
-- (name, desc, get, set, hidden, min/max/step/isPercent, hasAlpha, values) plus
-- span (columns, default 1). Form:Refresh() re-reads every get() and re-runs
-- every hidden(), then lays the rows out again so hidden rows/controls leave
-- no gap.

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
  local label = UI.NewFS(cell.frame, "GameFontNormalSmall")
  label:SetPoint("TOPLEFT", 2, 0)
  label:SetPoint("RIGHT", cell.frame, "RIGHT")
  label:SetJustifyH("LEFT")
  label:SetWordWrap(false)
  label:SetText(cell.spec.name or "")
  cell.frame:EnableMouse(true)
  UI.SetTooltip(cell.frame, cell.spec.name, cell.spec.desc)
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

local function ParseValue(spec, text)
  local value = tonumber(strtrim((text or ""):gsub("%%", "")) or "")
  if value and spec.isPercent then value = value / 100 end
  return value
end

-- Slider (no mouse wheel — the page scrolls) with a value box: type a value
-- and press Enter.
function Form:Range(spec)
  local cell = NewCell(self, spec, 1)
  AddTopLabel(cell)

  local slider = CreateFrame("Frame", nil, cell.frame, "MinimalSliderWithSteppersTemplate")
  slider:SetPoint("TOPLEFT", -6, -(LABEL_HEIGHT + 2))
  slider:SetPoint("RIGHT", cell.frame, "RIGHT", -(VALUE_BOX_WIDTH + 6), 0)
  slider:SetHeight(CONTROL_HEIGHT)
  UI.SetTooltip(slider.Slider, spec.name, spec.desc)

  local box = CreateFrame("EditBox", nil, cell.frame, "InputBoxTemplate")
  box:SetSize(VALUE_BOX_WIDTH - 6, 20)
  box:SetPoint("LEFT", slider, "RIGHT", 6, 0)
  box:SetAutoFocus(false)
  box:SetJustifyH("CENTER")
  UI.SetTooltip(box, spec.name, spec.desc)

  local updating = false
  local function ShowValue(value)
    box:SetText(FormatValue(spec, value))
    box:SetCursorPosition(0)
  end

  local steps = math.max(1, math.floor((spec.max - spec.min) / (spec.step or 1) + 0.5))
  slider:Init(spec.min, spec.min, spec.max, steps)
  slider:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged, function(_, value)
    value = SnapToStep(spec, value)
    ShowValue(value)
    if not updating and value ~= spec.get() then spec.set(value) end
  end, cell)

  local function Apply(value)
    updating = true
    slider:SetValue(value)
    updating = false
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

-- LibSharedMedia preview inside the drop-down list: a font entry is written
-- in its own font, a statusbar entry gets its texture behind the name.
local function ApplyPreview(button, preview)
  if preview.font and button.fontString then
    local _, size = button.fontString:GetFont()
    button.fontString:SetFont(preview.font, size or 12, "")
  end
  if preview.texture then
    local texture = button:AttachTexture()
    texture:SetTexture(preview.texture)
    texture:SetDrawLayer("BACKGROUND")
    texture:SetPoint("TOPLEFT", 14, -2)
    texture:SetPoint("BOTTOMRIGHT", -2, 2)
    texture:SetAlpha(0.6)
  end
end

-- Drop-down; values is a key -> name table or a function returning one, sorted
-- by name. preview(key) may return { font = path } or { texture = path }.
-- placeholder is shown while get() matches no entry (e.g. "Copy From").
function Form:Select(spec)
  local cell = NewCell(self, spec, 1)
  AddTopLabel(cell)

  local dropdown = CreateFrame("DropdownButton", nil, cell.frame, "WowStyle1DropdownTemplate")
  dropdown:SetPoint("TOPLEFT", 2, -(LABEL_HEIGHT + 4))
  dropdown:SetPoint("RIGHT", cell.frame, "RIGHT", -6, 0)
  if spec.placeholder then dropdown:SetDefaultText(spec.placeholder) end
  UI.SetTooltip(dropdown, spec.name, spec.desc)

  dropdown:SetupMenu(function(_, rootDescription)
    rootDescription:SetScrollMode(MENU_MAX_HEIGHT)
    local values = Resolve(spec.values) or {}
    for _, key in ipairs(SortedKeys(values)) do
      local radio = rootDescription:CreateRadio(tostring(values[key]),
        function() return spec.get() == key end,
        function()
          spec.set(key)
          return MenuResponse.Close
        end)
      local preview = spec.preview and spec.preview(key)
      if preview then
        radio:AddInitializer(function(button) ApplyPreview(button, preview) end)
      end
    end
  end)

  cell.dropdown = dropdown
  -- Rebuilding the menu also re-evaluates the selection text.
  cell.Refresh = function() dropdown:GenerateMenu() end
  return cell
end

-- Color swatch plus name; opens Blizzard's color picker (strata DIALOG, above
-- the HIGH window). get() returns r, g, b, a; set(r, g, b, a).
function Form:Color(spec)
  local cell = NewCell(self, spec, 1)

  local button = CreateFrame("Button", nil, cell.frame)
  button:SetPoint("LEFT", cell.frame, "TOPLEFT", 0, CONTROL_CENTER)
  button:SetSize(cell.width, CONTROL_HEIGHT)

  local swatch = CreateFrame("Frame", nil, button, "ColorSwatchTemplate")
  swatch:SetScale(1.4)
  swatch:SetPoint("LEFT", 2, 0)
  swatch:EnableMouse(false)

  local label = UI.NewFS(button, "GameFontHighlight")
  label:SetPoint("LEFT", swatch, "RIGHT", 6, 0)
  label:SetPoint("RIGHT", button, "RIGHT")
  label:SetJustifyH("LEFT")
  label:SetWordWrap(false)
  label:SetText(spec.name or "")

  button:SetScript("OnEnter", function() swatch:OnEnter() end)
  button:SetScript("OnLeave", function() swatch:OnLeave() end)
  UI.SetTooltip(button, spec.name, spec.desc)

  local function Paint()
    local r, g, b, a = spec.get()
    swatch.Color:SetVertexColor(r, g, b, spec.hasAlpha and a or 1)
  end

  button:SetScript("OnClick", function()
    local r, g, b, a = spec.get()
    local function Picked()
      local nr, ng, nb = ColorPickerFrame:GetColorRGB()
      local na = spec.hasAlpha and ColorPickerFrame:GetColorAlpha() or a
      spec.set(nr, ng, nb, na)
      Paint()
    end
    ColorPickerFrame:SetupColorPickerAndShow({
      r = r, g = g, b = b, opacity = a, hasOpacity = spec.hasAlpha,
      swatchFunc = Picked,
      opacityFunc = Picked,
      cancelFunc = function(previous)
        spec.set(previous.r, previous.g, previous.b, previous.a or a)
        Paint()
      end,
    })
  end)

  cell.Refresh = Paint
  return cell
end

function Form:Toggle(spec)
  local cell = NewCell(self, spec, 1)

  local check = CreateFrame("CheckButton", nil, cell.frame, "UICheckButtonArtTemplate")
  check:SetSize(CONTROL_HEIGHT, CONTROL_HEIGHT)
  check:SetPoint("LEFT", cell.frame, "TOPLEFT", 0, CONTROL_CENTER)

  local label = UI.NewFS(check, "GameFontHighlight")
  label:SetPoint("LEFT", check, "RIGHT", 2, 0)
  label:SetText(spec.name or "")
  -- the label is part of the clickable area, like Blizzard's own checkboxes
  check:SetHitRectInsets(0, -math.min(label:GetStringWidth() + 4, cell.width - CONTROL_HEIGHT), 0, 0)
  UI.SetTooltip(check, spec.name, spec.desc)

  check:SetScript("OnClick", function()
    local checked = check:GetChecked() and true or false
    PlaySound(checked and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
    spec.set(checked)
  end)

  cell.Refresh = function() check:SetChecked(spec.get() and true or false) end
  return cell
end

-- Gold row caption ("Rake:"), level with the controls next to it.
function Form:Label(spec)
  local cell = NewCell(self, spec, 1)
  local label = UI.NewFS(cell.frame, "GameFontNormal")
  label:SetPoint("LEFT", cell.frame, "TOPLEFT", 2, CONTROL_CENTER)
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
-- every refresh. The cell grows with the wrapped text.
function Form:Text(spec)
  local cell = NewCell(self, spec, COLUMNS, 20)
  local fs = UI.NewFS(cell.frame, "GameFontHighlight", spec.color)
  fs:SetPoint("TOPLEFT", 2, -2)
  fs:SetWidth(cell.width - 2)
  fs:SetJustifyH("LEFT")
  fs:SetSpacing(2)
  cell.Refresh = function()
    fs:SetText(Resolve(spec.text) or "")
    cell.frame:SetHeight(fs:GetStringHeight() + 6)
  end
  return cell
end

function Form:Button(spec)
  local cell = NewCell(self, spec, 1)
  local button = UI.Button(cell.frame, spec.name, math.min(spec.width or cell.width, cell.width), 22)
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

  local button = UI.Button(cell.frame, spec.button or OKAY, 90, 22)
  button:SetPoint("RIGHT", cell.frame, "TOPRIGHT", -6, CONTROL_CENTER)

  local box = CreateFrame("EditBox", nil, cell.frame, "InputBoxTemplate")
  box:SetHeight(20)
  box:SetPoint("LEFT", cell.frame, "TOPLEFT", 8, CONTROL_CENTER)
  box:SetPoint("RIGHT", button, "LEFT", -10, 0)
  box:SetAutoFocus(false)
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

function Form:Section(title)
  local header = UI.NewFS(self.frame, "GameFontNormalLarge")
  header:SetText(title)
  local divider = self.frame:CreateTexture(nil, "ARTWORK")
  divider:SetAtlas("Options_HorizontalDivider", true)
  self.rows[#self.rows + 1] = { header = header, divider = divider }
end

-- controls: cells created by the methods above; hidden() hides the whole row.
function Form:Row(controls, hidden)
  self.rows[#self.rows + 1] = { cells = controls, hidden = hidden }
end

function Form:Layout()
  local y = 0
  for _, row in ipairs(self.rows) do
    if row.header then
      y = y + (y > 0 and 6 or 0)
      row.header:ClearAllPoints()
      row.header:SetPoint("TOPLEFT", self.frame, "TOPLEFT", PAGE_PADDING, -y - 4)
      row.divider:ClearAllPoints()
      row.divider:SetPoint("TOPLEFT", self.frame, "TOPLEFT", PAGE_PADDING - 4, -y - 24)
      row.divider:SetWidth(self.width - PAGE_PADDING)
      y = y + SECTION_HEIGHT
    else
      local rowHidden = row.hidden and row.hidden()
      local x, height = PAGE_PADDING, 0
      for _, cell in ipairs(row.cells) do
        local shown = not rowHidden and not (cell.spec.hidden and cell.spec.hidden())
        cell.frame:SetShown(shown)
        if shown then
          cell.frame:ClearAllPoints()
          cell.frame:SetPoint("TOPLEFT", self.frame, "TOPLEFT", x, -y)
          x = x + cell.span * self.colWidth
          height = math.max(height, cell:GetHeight())
        end
      end
      if height > 0 then y = y + height + ROW_SPACING end
    end
  end
  self.frame:SetHeight(math.max(y, 1))
end

function Form:Refresh()
  for _, cell in ipairs(self.cells) do cell.Refresh() end
  self:Layout()
end

function Form:CloseMenus()
  for _, cell in ipairs(self.cells) do
    if cell.dropdown and cell.dropdown:IsMenuOpen() then cell.dropdown:CloseMenu() end
  end
end

-- A scrollable page holding one Form; width is the usable content width.
function UI.FormPage(parent, width)
  local page = CreateFrame("ScrollFrame", nil, parent, "ScrollFrameTemplate")
  page:SetPoint("TOPLEFT", 4, -6)
  page:SetPoint("BOTTOMRIGHT", -22, 6)
  page.ScrollBar:SetHideIfUnscrollable(true)

  local content = CreateFrame("Frame", nil, page)
  content:SetSize(width, 1)
  page:SetScrollChild(content)

  page.form = setmetatable({
    frame = content,
    width = width,
    colWidth = (width - PAGE_PADDING) / COLUMNS,
    rows = {},
    cells = {},
  }, Form)
  page:HookScript("OnHide", function() page.form:CloseMenus() end)
  return page
end

-- ── Window ──────────────────────────────────────────────────────────────────

local Window = {}
Window.__index = Window

-- opts: name (global frame name, registered in UISpecialFrames), title,
-- subtitle, portrait (texture), width, height.
function UI.Window(opts)
  local frame = CreateFrame("Frame", opts.name, UIParent, "ButtonFrameTemplate")
  frame:SetSize(opts.width, opts.height)
  frame:SetPoint("CENTER")
  -- HIGH: Blizzard's ColorPickerFrame is DIALOG and must open on top.
  frame:SetFrameStrata("HIGH")
  frame:SetToplevel(true)
  frame:SetClampedToScreen(true)
  frame:SetMovable(true)
  frame:EnableMouse(true)
  frame:Hide()
  -- The header (between title bar and inset) holds the tabs, so the subtitle
  -- and any extra buttons (win.buttonBar) go to the bar along the bottom edge.
  ButtonFrameTemplate_ShowButtonBar(frame)
  frame:SetTitle(opts.title or "")
  if opts.portrait then frame:SetPortraitToAsset(opts.portrait) end
  tinsert(UISpecialFrames, opts.name)

  -- moved by the title bar
  local titleBar = frame.TitleContainer
  titleBar:EnableMouse(true)
  titleBar:RegisterForDrag("LeftButton")
  titleBar:SetScript("OnDragStart", function() frame:StartMoving() end)
  titleBar:SetScript("OnDragStop", function() frame:StopMovingOrSizing() end)

  if opts.subtitle then
    local subtitle = UI.NewFS(frame, "GameFontHighlightSmall", UI.HINT)
    subtitle:SetPoint("LEFT", frame, "BOTTOMLEFT", 14, BUTTON_BAR_CENTER)
    subtitle:SetText(opts.subtitle)
  end

  local win = setmetatable({
    frame = frame,
    close = frame.CloseButton,
    content = frame.Inset,
    -- Inset spans the frame minus 10px of border; the page keeps room for its scroll bar
    pageWidth = opts.width - 10 - 4 - 22 - 8,
    order = {},
    builders = {},
    pages = {},
  }, Window)

  frame:HookScript("OnShow", function() PlaySound(SOUNDKIT.IG_CHARACTER_INFO_OPEN) end)
  frame:HookScript("OnHide", function()
    PlaySound(SOUNDKIT.IG_CHARACTER_INFO_CLOSE)
    UI.HideConfirm()
  end)
  return win
end

-- build(parent, width) returns a page from UI.FormPage; it runs on first open.
function Window:AddTab(key, label, build)
  local index = #self.order + 1
  local tab = CreateFrame("Button", nil, self.frame, "PanelTopTabButtonTemplate")
  tab:SetID(index)
  tab:SetText(label)
  if index == 1 then
    tab:SetPoint("TOPLEFT", self.frame, "TOPLEFT", TOP_TAB_X, TOP_TAB_Y)
  end
  tab:SetScript("OnClick", function()
    PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
    self:Select(key)
  end)
  self.order[index] = key
  self.builders[key] = build
  -- anchors tab 2..n to their left neighbour (frame.Tabs is filled by the template)
  PanelTemplates_SetNumTabs(self.frame, index)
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
  page:Show()
  page.form:Refresh()
  for index, tabKey in ipairs(self.order) do
    if tabKey == key then PanelTemplates_SetTab(self.frame, index) end
  end
end

-- Re-reads every value on the visible page (and runs onRefresh for extra controls like the button bar).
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
