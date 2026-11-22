-------------------------------------------------------------------------------
-- Blood in the Water — Options window (built with LibEclipseOptions-1.0)
-------------------------------------------------------------------------------
-- Split out of BloodInTheWater.lua for size/maintainability. This file is its
-- own chunk (separate Lua locals from BloodInTheWater.lua), so it re-fetches
-- the addon object via AceAddon-3.0's registry instead of sharing a local, and
-- re-declares LSM — both cheap, idempotent LibStub lookups. previewModeActive
-- lives on Addon itself (not a file-local) for the same cross-file-visibility
-- reason; see BloodInTheWater.lua's own comment on that field. Loaded after
-- BloodInTheWater.lua (see .toc) so LibStub("AceAddon-3.0"):GetAddon(...)
-- below finds it already registered; the UI library (Libs\LibEclipseOptions-1.0,
-- embedded via Libs\embeds.xml) loads before both.
--
-- The window is built the first time it opens (Addon:OpenConfig). Each tab is
-- a Form (rows of controls on a 4-column grid, see LibEclipseOptions-1.0): every
-- control reads its value through get() whenever the tab is shown or
-- Addon:RefreshOptions() runs (profile switch/copy/reset), and writes it
-- through set().

-- Every text in Cabin (Media/Cabin.ttf, also the bars' default font) while it
-- has all the text's glyphs, else in WoW's default font. Cabin has only
-- Latin-1 and a little punctuation — these ranges are read from its cmap
-- (226 code points, no Cyrillic, Hangul or Han).
local CABIN_GLYPHS = {
  { 0x20, 0x7E }, { 0xA1, 0xAE }, { 0xB0, 0xFF }, { 0x131, 0x131 }, { 0x152, 0x153 }, { 0x160, 0x161 },
  { 0x178, 0x178 }, { 0x17D, 0x17E }, { 0x192, 0x192 }, { 0x237, 0x237 }, { 0x2C6, 0x2C7 }, { 0x2DA, 0x2DA },
  { 0x2DC, 0x2DC }, { 0x2013, 0x2014 }, { 0x2018, 0x201A }, { 0x201C, 0x201E }, { 0x2020, 0x2022 },
  { 0x2026, 0x2026 }, { 0x2030, 0x2030 }, { 0x2039, 0x203A }, { 0x2084, 0x2089 }, { 0x20AC, 0x20AC },
  { 0x2122, 0x2122 },
}

local UI = LibStub("LibEclipseOptions-1.0"):New({
  prefix = "BloodInTheWater", -- font objects: BloodInTheWaterFont_<role>
  font = [[Interface\AddOns\BloodInTheWater\Media\Cabin.ttf]],
  glyphs = CABIN_GLYPHS,
})
local Addon = LibStub("AceAddon-3.0"):GetAddon("BloodInTheWater")
local LSM = LibStub("LibSharedMedia-3.0", true)

local WINDOW_NAME = "BloodInTheWaterOptions"
-- Left of the window's title: the logo in several pixel sizes, from
-- Media/bitw_logo.png (Lanczos, the red rim redrawn ~1.6 px wide). The window
-- draws the one closest to 32 units pixel for pixel (LibEclipseOptions-1.0, FitLogo):
-- the 512 px original scaled down, or one copy scaled up, looks jagged.
local LOGO = {
  file = [[Interface\AddOns\BloodInTheWater\Media\bitw_logo_%d.png]],
  sizes = { 32, 40, 48, 56, 64, 80, 96, 128 },
}
local OptionsWindow -- built on first open

-- ── get/set helpers ─────────────────────────────────────────────────────────

local function UpdateBar() Addon:UpdateBar() end
local function RefreshComboPoints() Addon:RefreshComboPoints() end
local function ReapplyIconColors()
  Addon:ReapplyLiveAuraButtonSettings()
  Addon:ReapplyLiveIconFrameFonts()
end
local function ReapplyAuraButtons() Addon:ReapplyLiveAuraButtonSettings() end
local function ReapplyCooldownBars()
  Addon:ReapplyLiveAuraButtonSettings()
  Addon:ReapplyPreviewCooldownBuffBarSettings()
end

-- Adds get/set for db.profile[key] to a control spec; after() runs on every change.
local function Value(key, after, spec)
  spec.get = function() return Addon.db.profile[key] end
  spec.set = function(v)
    Addon.db.profile[key] = v
    after()
  end
  return spec
end

-- Same for a color stored as {r, g, b[, a]}; tbl() returns that table. Without
-- hasAlpha the stored alpha is left alone.
local function Color(tbl, after, spec)
  spec.get = function()
    local c = tbl()
    return c[1], c[2], c[3], c[4] or 1
  end
  spec.set = function(r, g, b, a)
    local c = tbl()
    c[1], c[2], c[3] = r, g, b
    if spec.hasAlpha then c[4] = a end
    after()
  end
  return spec
end

local function ProfileColor(key)
  return function() return Addon.db.profile[key] end
end

-- X/Y offset of one entry in a list of {x=, y=} (icon slot positions).
local function Offset(list, i, axis, min, max)
  return {
    name = axis == "x" and "X Offset" or "Y Offset",
    min = min, max = max, step = 1,
    get = function() return Addon.db.profile[list][i][axis] end,
    set = function(v)
      Addon.db.profile[list][i][axis] = v
      Addon:UpdateBar()
    end,
  }
end

-- LibSharedMedia list for a Select: values (key -> name) and a preview per entry.
local function MediaValues(kind)
  return function()
    local t = {}
    if LSM then
      for _, name in ipairs(LSM:List(kind)) do
        t[name] = name
      end
    end
    return t
  end
end

local function MediaPreview(kind)
  if not LSM then return nil end
  return function(key)
    local path = LSM:Fetch(kind, key, true)
    if not path then return nil end
    if kind == "font" then return { font = path } end
    if kind == "statusbar" then return { texture = path } end
  end
end

local function MediaSelect(kind, key, after, spec)
  spec.values = MediaValues(kind)
  spec.preview = MediaPreview(kind)
  return Value(key, after, spec)
end

-- ── Tabs ────────────────────────────────────────────────────────────────────

local function BuildResourceTab(parent, width)
  local page = UI.FormPage(parent, width)
  local f = page.form

  f:Section("Appearance")
  f:Row({
    f:Select(MediaSelect("statusbar", "barTexture", UpdateBar, {
      name = "Bar Texture", desc = "Fill texture of the resource bar (LibSharedMedia)",
    })),
    f:Color(Color(ProfileColor("barColor"), UpdateBar, {
      name = "Energy Color", desc = "Fill color and opacity of the bar in Cat Form (energy)", hasAlpha = true,
    })),
    f:Color(Color(ProfileColor("barRageColor"), UpdateBar, {
      name = "Rage Color", desc = "Fill color and opacity of the bar in Bear Form (rage)", hasAlpha = true,
    })),
    f:Color(Color(ProfileColor("barBackgroundColor"), UpdateBar, {
      name = "Background Color", hasAlpha = true,
      desc = "Color and opacity of the bar's background panel, behind the fill and visible through the border",
    })),
  })
  f:Row({
    f:Select(MediaSelect("border", "barBorderTexture", UpdateBar, {
      name = "Border Texture", desc = "Border texture drawn around the resource bar (LibSharedMedia)",
    })),
    f:Color(Color(ProfileColor("barBorderColor"), UpdateBar, {
      name = "Border Color", desc = "Color and opacity of the border", hasAlpha = true,
    })),
    f:Range(Value("barBorderSize", UpdateBar, {
      name = "Border Thickness", desc = "Edge thickness of the border texture (pixels)",
      min = 1, max = 32, step = 1,
    })),
    f:Range(Value("barBorderInset", UpdateBar, {
      name = "Border Position (Inset)", min = -20, max = 20, step = 1,
      desc = "Offset of the border from the bar's own outer edge (pixels) — negative expands the border outward, positive pulls it inward",
    })),
  })
  f:Row({
    f:Range(Value("barFontSize", UpdateBar, {
      name = "Font Size", desc = "Font size of the energy or rage value number (points)",
      min = 8, max = 72, step = 1, span = 2,
    })),
  })

  f:Section("Layout")
  f:Row({
    f:Range(Value("width", UpdateBar, {
      name = "Width", desc = "Width of the resource bar (pixels)", min = 50, max = 800, step = 1, span = 2,
    })),
    f:Range(Value("height", UpdateBar, {
      name = "Height", desc = "Height of the resource bar (pixels)", min = 10, max = 100, step = 1, span = 2,
    })),
  })
  f:Row({
    f:Range(Value("posX", UpdateBar, {
      name = "X Offset", desc = "Horizontal offset from the center of the screen (pixels)",
      min = -500, max = 500, step = 1, span = 2,
    })),
    f:Range(Value("posY", UpdateBar, {
      name = "Y Offset", desc = "Vertical offset from the center of the screen (pixels)",
      min = -400, max = 400, step = 1, span = 2,
    })),
  })
  return page
end

local function BuildComboPointsTab(parent, width)
  local page = UI.FormPage(parent, width)
  local f = page.form
  -- No combo point overflow buffer on WoW Forever.
  local noBuffer = function() return not Addon:HasComboPointBuffer() end

  f:Section("Colors")
  f:Row({
    f:Color(Color(ProfileColor("cpColor0"), RefreshComboPoints, {
      name = "0 Points", desc = "Color when no combo points are active",
    })),
    f:Color(Color(ProfileColor("cpColor1"), RefreshComboPoints, {
      name = "1-3 Points", desc = "Color for 1 to 3 combo points",
    })),
    f:Color(Color(ProfileColor("cpColor4"), RefreshComboPoints, {
      name = "4 Points", desc = "Color for 4 combo points",
    })),
    f:Color(Color(ProfileColor("cpColor5"), RefreshComboPoints, {
      name = "5 Points", desc = "Color for 5 combo points",
    })),
  })

  f:Section("Font Size")
  f:Row({
    f:Range(Value("cpFontSize", UpdateBar, {
      name = "Combo Points", desc = "Font size of the combo point counter (points)",
      min = 8, max = 72, step = 1, span = 2,
    })),
    f:Range(Value("cpBufferFontSize", UpdateBar, {
      name = "Overflow Points", desc = "Font size of the overflow buffer indicator (points)",
      min = 8, max = 72, step = 1, span = 2, hidden = noBuffer,
    })),
  })

  f:Section("Layout")
  f:Row({
    f:Label({ text = "Combo Points:", desc = "Offset from the resource bar center (pixels)" }),
    f:Range(Value("cpPosX", UpdateBar, { name = "X Offset", min = -500, max = 500, step = 1 })),
    f:Range(Value("cpPosY", UpdateBar, { name = "Y Offset", min = -300, max = 300, step = 1 })),
  })
  f:Row({
    f:Label({ text = "Overflow Buffer:", desc = "Offset from the resource bar center (pixels)" }),
    f:Range(Value("cpBufferPosX", UpdateBar, { name = "X Offset", min = -500, max = 500, step = 1 })),
    f:Range(Value("cpBufferPosY", UpdateBar, { name = "Y Offset", min = -300, max = 300, step = 1 })),
  }, noBuffer)
  return page
end

local function BuildIconsTab(parent, width)
  local page = UI.FormPage(parent, width)
  local f = page.form

  f:Section("Appearance")
  f:Row({ f:Text({ text = "Shared by every icon-based row: Debuffs, Proccs, Cooldowns.", color = UI.HINT }) })
  f:Row({
    f:Range(Value("appearanceIconSize", UpdateBar, {
      name = "Size", min = 12, max = 64, step = 1, span = 2,
      desc = "Icon width/height, shared everywhere (pixels). Applies live to already-shown icons while out of combat; in combat it applies as soon as combat ends.",
    })),
  })
  f:Row({
    f:Select(MediaSelect("font", "appearanceFont", UpdateBar, {
      name = "Typeface", span = 2,
      desc = "One shared typeface for every text string in the addon (energy/rage value, combo points, and every icon's countdown number). Individual per-row fonts are not configurable — this is the only Font setting. Requires LibSharedMedia. Applies live to already-shown icons while out of combat; in combat it applies as soon as combat ends.",
    })),
    f:Range(Value("appearanceFontScale", UpdateBar, {
      name = "Font Size", min = 0.1, max = 1.0, step = 0.05, isPercent = true, span = 2,
      desc = "Countdown-number font size as a percentage of the Icon Size above, instead of its own absolute point size — e.g. 50% on a 32px icon gives a 16pt countdown number. Applies live to already-shown icons while out of combat; in combat it applies as soon as combat ends.",
    })),
  })
  return page
end

local function BuildDebuffsTab(parent, width)
  local page = UI.FormPage(parent, width)
  local f = page.form
  -- Vanilla rules have no pandemic (early-refresh) mechanic — confirmed in-game
  -- the glow never triggers on Forever.
  local noPandemic = function() return Addon.IS_FOREVER end

  f:Section("Appearance")
  f:Row({
    f:Label({ text = "Duration:" }),
    f:Color(Color(ProfileColor("debuffNormalColor"), ReapplyIconColors, {
      name = "Color",
      desc = "Color of the countdown number on each debuff icon. Applies live to already-shown icons while out of combat; in combat it applies as soon as combat ends.",
    })),
  })
  f:Row({
    f:Label({
      text = "Pandemic Glow:",
      desc = "Highlights a debuff icon while it's inside its pandemic (early-refresh) window.",
    }),
    f:Color(Color(ProfileColor("pandemicColor"), function()
      Addon:ReapplyLiveAuraButtonSettings()
      Addon:ReapplyPandemicPreviewGlowSettings()
    end, {
      name = "Color", hasAlpha = true,
      desc = "Glow color for the pandemic (early-refresh) window. Simple Border style only — WoW Border is a fixed green for now. Applies live to already-shown icons while out of combat; in combat it applies as soon as combat ends.",
    })),
    f:Select(Value("pandemicStyle", function() Addon:ReapplyPandemicPreviewGlow() end, {
      name = "Style",
      desc = "Simple Border: a plain outset border in the Color above. WoW Border: Blizzard's own animated Assisted-Combat highlight ring (fixed green for now). Creation-time only — already-pooled icons need /reload to switch.",
      values = { custom = "Simple Border", wow = "WoW Border" },
    })),
  }, noPandemic)

  local slotDesc = "Offset relative to the resource bar's center (pixels)"
  -- Row layout: Show | Label | X | Y. Rake/Rip/Lacerate are core to the
  -- rotation and always shown, so their Show column is an empty label that
  -- keeps the names and offsets aligned with the optional slots.
  local function ShowToggle(i, spellName)
    return f:Toggle({
      name = "Show",
      desc = "Show the " .. spellName .. " debuff icon on the target.",
      get = function() return Addon.db.profile.debuffEnabled[i] end,
      set = function(v)
        Addon.db.profile.debuffEnabled[i] = v
        Addon:UpdateBar()
      end,
    })
  end
  -- One row per slot; hidden when the slot is unused on this client (see
  -- Addon:IsSlotUsed): Moonfire on WoW Forever, Faerie Fire and every Bear
  -- Form slot on Retail.
  local function SlotRow(i, spellName, optional)
    f:Row({
      optional and ShowToggle(i, spellName) or f:Label({ text = "" }),
      f:Label({ text = spellName .. ":", desc = slotDesc }),
      f:Range(Offset("debuffOffsets", i, "x", -500, 500)),
      f:Range(Offset("debuffOffsets", i, "y", -500, 500)),
    }, function() return not Addon:IsSlotUsed("debuff", i) end)
  end

  f:Section("Cat Form")
  SlotRow(1, "Rake")
  SlotRow(2, "Rip")
  SlotRow(3, "Moonfire", true)
  SlotRow(4, "Faerie Fire", true)

  -- Bear Form debuffs are tracked on WoW Forever only; the whole section
  -- hides on Retail, where all its rows are unused.
  f:Section("Bear Form")
  SlotRow(5, "Lacerate")
  -- Lacerate stacks up to 5; its stack count replaces the countdown number
  -- (shown from 2 stacks up, the swipe still shows the remaining time).
  f:Row({
    f:Label({ text = "" }),
    f:Label({
      text = "Lacerate Stacks:",
      desc = "Lacerate shows its stack count instead of the countdown number (from 2 stacks; the swipe still shows the remaining time). Offset from the icon's center (pixels).",
    }),
    f:Range(Value("debuffStacksPosX", function() Addon:UpdateBar() end, { name = "X Offset", min = -30, max = 30, step = 1 })),
    f:Range(Value("debuffStacksPosY", function() Addon:UpdateBar() end, { name = "Y Offset", min = -30, max = 30, step = 1 })),
  }, function() return not Addon:IsSlotUsed("debuff", 5) end)
  SlotRow(6, "Demoralizing Roar", true)
  SlotRow(7, "Faerie Fire", true)
  return page
end

local function BuildProccsTab(parent, width)
  local page = UI.FormPage(parent, width)
  local f = page.form

  f:Section("Appearance")
  f:Row({
    f:Label({ text = "Duration:" }),
    f:Color(Color(ProfileColor("buffNormalColor"), ReapplyIconColors, {
      name = "Color",
      desc = "Color of the countdown number on each buff icon. Applies live to already-shown icons while out of combat; in combat it applies as soon as combat ends.",
    })),
  })
  f:Row({
    f:Label({ text = "Animation:" }),
    f:Toggle(Value("buffProcAnimation", ReapplyAuraButtons, {
      name = "Proc Animation",
      desc = "Plays a short animation when a proc appears. Requires WoW 12.1.5 or later, no effect on older clients. Applies live to already-created icons while out of combat; in combat it applies as soon as combat ends.",
    })),
  })

  f:Section("Layout")
  local slotDesc = "Offset relative to the resource bar's center (pixels)"
  f:Row({
    f:Label({ text = "Clearcasting:", desc = slotDesc }),
    f:Range(Offset("buffOffsets", 1, "x", -500, 500)),
    f:Range(Offset("buffOffsets", 1, "y", -500, 500)),
  })
  -- Predatory Swiftness doesn't exist on WoW Forever (unused slot, see Addon:IsSlotUsed).
  f:Row({
    f:Label({ text = "Predatory Swiftness:", desc = slotDesc }),
    f:Range(Offset("buffOffsets", 2, "x", -500, 500)),
    f:Range(Offset("buffOffsets", 2, "y", -500, 500)),
  }, function() return not Addon:IsSlotUsed("buff", 2) end)
  -- Forever's Clearcasting (Omen of Clarity) never stacks, so there's nothing to position.
  f:Row({
    f:Label({ text = "Stacks:", desc = "Stack-count text offset from the icon's bottom-right corner (pixels)" }),
    f:Range(Value("buffStacksPosX", ReapplyAuraButtons, { name = "X Offset", min = -30, max = 30, step = 1 })),
    f:Range(Value("buffStacksPosY", ReapplyAuraButtons, { name = "Y Offset", min = -30, max = 30, step = 1 })),
  }, function() return Addon.IS_FOREVER end)
  return page
end

local function BuildCooldownsTab(parent, width)
  local page = UI.FormPage(parent, width)
  local f = page.form

  f:Section("Information")
  f:Row({
    f:Text({
      text = Addon.IS_FOREVER
        and "Tracks Frenzied Regeneration in Bear Form."
        or "Tracks Tiger's Fury and Berserk/Incarnation (a talent choice — they share one slot).",
    }),
  })

  f:Section("Appearance")
  f:Row({
    f:Toggle(Value("cooldownBuffShowIcon", ReapplyCooldownBars, {
      name = "Show Icon",
      desc = "Shows the icon (art, cooldown swipe and countdown number) for each cooldown-buff slot.",
    })),
    f:Toggle(Value("cooldownBuffShowBar", ReapplyCooldownBars, {
      name = "Show Bar",
      desc = "Shows the fill bar (plus its border and name label) for each cooldown-buff slot.",
    })),
  })
  f:Row({
    f:Label({ text = "Duration:" }),
    f:Color(Color(ProfileColor("cooldownBuffNormalColor"), ReapplyCooldownBars, {
      name = "Color",
      desc = "Color of the countdown number on each cooldown-buff icon. Applies live to already-shown icons while out of combat; in combat it applies as soon as combat ends.",
    })),
  })
  f:Row({
    f:Label({
      text = "Bar Colors:",
      desc = "WoW addons can't sample a spell icon's actual pixel data, so these are hand-picked to approximate each icon's most striking color — override either of them if they're off.",
    }),
    -- Each color only for a slot this client tracks (see Addon:IsSlotUsed):
    -- Tiger's Fury and Berserk on Retail, Frenzied Regeneration on WoW Forever.
    f:Color(Color(function() return Addon.db.profile.cooldownBuffBarColors[1] end, ReapplyCooldownBars, {
      name = "Tiger's Fury", hasAlpha = true,
      hidden = function() return not Addon:IsSlotUsed("cooldown", 1) end,
    })),
    f:Color(Color(function() return Addon.db.profile.cooldownBuffBarColors[2] end, ReapplyCooldownBars, {
      -- Long names get 2 columns (a 1-column label truncates). Hidden cells
      -- take no space, so Retail fills 1+1+2 and Forever 1+2 of the 4 columns.
      name = "Berserk / Incarnation", hasAlpha = true, span = 2,
      hidden = function() return not Addon:IsSlotUsed("cooldown", 2) end,
    })),
    f:Color(Color(function() return Addon.db.profile.cooldownBuffBarColors[3] end, ReapplyCooldownBars, {
      name = "Frenzied Regeneration", hasAlpha = true, span = 2,
      hidden = function() return not Addon:IsSlotUsed("cooldown", 3) end,
    })),
  })
  f:Row({
    f:Select(MediaSelect("statusbar", "cooldownBuffBarTexture", ReapplyCooldownBars, {
      name = "Bar Texture", desc = "Fill texture of each cooldown-buff bar (LibSharedMedia)",
    })),
    f:Color(Color(ProfileColor("cooldownBuffBarBackgroundColor"), ReapplyCooldownBars, {
      name = "Bar Background Color", hasAlpha = true, span = 2,
      desc = "Color and opacity of each fill bar's background panel, behind the fill",
    })),
  })
  f:Row({
    f:Select(MediaSelect("border", "cooldownBuffBarBorderTexture", ReapplyCooldownBars, {
      name = "Border Texture",
      desc = "Border texture drawn around each fill bar (LibSharedMedia). Applies live to the Config Mode preview; already-shown real bars need /reload.",
    })),
    f:Color(Color(ProfileColor("cooldownBuffBarBorderColor"), ReapplyCooldownBars, {
      name = "Border Color", desc = "Color and opacity of the border", hasAlpha = true,
    })),
    f:Range(Value("cooldownBuffBarBorderSize", ReapplyCooldownBars, {
      name = "Border Thickness", min = 1, max = 32, step = 1,
      desc = "Edge thickness of the border texture (pixels). Applies live to the Config Mode preview; already-shown real bars need /reload.",
    })),
    f:Range(Value("cooldownBuffBarBorderInset", ReapplyCooldownBars, {
      name = "Border Position (Inset)", min = -20, max = 20, step = 1,
      desc = "Offset of the border from the bar's own outer edge (pixels) — negative expands the border outward, positive pulls it inward. Applies live to the Config Mode preview; already-shown real bars need /reload.",
    })),
  })

  f:Section("Layout")
  f:Row({
    f:Range(Value("cooldownBuffPosX", UpdateBar, {
      name = "X Offset", min = -1000, max = 1000, step = 1,
      desc = "Horizontal offset of the cooldown-buff icon column from the resource bar center (pixels)",
    })),
    f:Range(Value("cooldownBuffPosY", UpdateBar, {
      name = "Y Offset", min = -600, max = 600, step = 1,
      desc = "Vertical distance below the resource bar bottom edge (pixels) — top of the vertical stack",
    })),
    f:Range(Value("cooldownBuffSpacing", UpdateBar, {
      name = "Row Spacing", min = 0, max = 25, step = 1,
      desc = "Vertical spacing between stacked cooldown-buff rows (pixels) — stacked top-to-bottom, not a horizontal row",
    })),
  })
  f:Row({
    f:Range(Value("cooldownBuffBarWidth", UpdateBar, {
      name = "Bar Width", min = 20, max = 300, step = 1,
      desc = "Width of the fill bar next to each cooldown-buff icon (pixels)",
    })),
    f:Range(Value("cooldownBuffBarHeight", UpdateBar, {
      name = "Bar Height", min = 8, max = 60, step = 1,
      desc = "Height of the fill bar next to each cooldown-buff icon (pixels)",
    })),
    f:Range(Value("cooldownBuffIconGap", UpdateBar, {
      name = "Bar Spacing", min = 0, max = 40, step = 1,
      desc = "Horizontal spacing between the icon and the fill bar (pixels)",
    })),
  })
  f:Row({
    f:Toggle(Value("cooldownBuffIconOnRight", UpdateBar, {
      name = "Icon on Right", desc = "Shows the icon to the right of the fill bar instead of to the left",
    })),
  })
  return page
end

-- Profiles: every character starts on the shared "Default" profile
-- (AceDB:New(..., true) in OnInitialize) and all profiles are available to all
-- characters. Switch/copy/reset fire AceDB's callbacks (-> OnProfileRefresh ->
-- RefreshOptions); deleting doesn't, so it refreshes the window itself.
local function BuildProfilesTab(parent, width)
  local page = UI.FormPage(parent, width)
  local f = page.form
  local db = Addon.db

  -- profile names (name -> name), optionally without the active one
  local function Profiles(withoutCurrent)
    return function()
      local t, current = {}, db:GetCurrentProfile()
      for _, name in ipairs((db:GetProfiles())) do
        if not (withoutCurrent and name == current) then t[name] = name end
      end
      return t
    end
  end

  f:Section("Profiles")
  f:Row({
    f:Text({
      text = function()
        return "Settings are saved in profiles. Every character starts on the shared \"Default\" profile — "
          .. "create a new one to give a character its own settings, or copy one to start from it.\n"
          .. "Current profile: |cffffd100" .. db:GetCurrentProfile() .. "|r"
      end,
    }),
  })
  f:Row({
    f:Select({
      name = "Active Profile", span = 2, values = Profiles(false),
      desc = "Switches this character to another existing profile.",
      get = function() return db:GetCurrentProfile() end,
      set = function(name) db:SetProfile(name) end,
    }),
    f:Input({
      name = "New Profile", span = 2, button = "Create",
      desc = "Creates a new profile with the default settings and switches this character to it.",
      func = function(name) db:SetProfile(name) end,
    }),
  })
  f:Row({
    f:Select({
      name = "Copy From", span = 2, values = Profiles(true), placeholder = "Choose a profile...",
      desc = "Copies all settings of another profile into the current one.",
      get = function() return nil end,
      set = function(name)
        UI.Confirm(("Copy all settings from \"%s\" into the current profile \"%s\"?"):format(name, db:GetCurrentProfile()),
          function() db:CopyProfile(name) end, "Copy")
      end,
    }),
    f:Select({
      name = "Delete a Profile", span = 2, values = Profiles(true), placeholder = "Choose a profile...",
      desc = "Deletes a profile you no longer need. The active profile can't be deleted.",
      get = function() return nil end,
      set = function(name)
        UI.Confirm(("Delete the profile \"%s\"?"):format(name), function()
          db:DeleteProfile(name)
          Addon:RefreshOptions()
        end, "Delete", true)
      end,
    }),
  })
  f:Row({
    f:Button({
      name = "Reset Profile", width = 160, style = "Danger",
      desc = "Resets the current profile to the default settings.",
      func = function()
        UI.Confirm(("Reset the profile \"%s\" to the default settings?"):format(db:GetCurrentProfile()),
          function() db:ResetProfile() end, "Reset", true)
      end,
    }),
  })
  return page
end

-- ── Window ──────────────────────────────────────────────────────────────────

local CONFIG_MODE_DESC = "Shows every icon row (debuffs, procs, cooldowns) at its real screen position with real spell art and a random 1-15s dummy countdown, regardless of combat/target/buff state — and force-shows the Bar outside Cat Form and combat too. In Bear Form it shows the Bear Form icons instead of the Cat Form ones. Real AuraContainers are suppressed while this is on to avoid double icons. Click again to turn it back off when done positioning things. Not saved — always off again after a UI reload/relog."

local function AddonVersion()
  local getMetadata = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
  local version = getMetadata and getMetadata("BloodInTheWater", "Version")
  -- unpackaged checkout: the packager's token is still in the TOC
  if not version or version:find("@", 1, true) then return "Development version" end
  return "Version " .. version
end

local function CreateOptionsWindow()
  local win = UI.Window({
    name = WINDOW_NAME,
    title = "Blood in the Water",
    subtitle = AddonVersion() .. "  ·  Feral Cat Form",
    logo = LOGO,
    width = 960,
    height = 680,
  })

  -- Config Mode toggle in the footer, under the page
  local configMode = UI.Button(win.footer, "", 170, 26, "Primary")
  configMode:SetPoint("RIGHT", win.footer, "RIGHT", 0, 0)
  configMode:SetScript("OnClick", function()
    Addon:SetPreviewMode(not Addon.previewModeActive)
    win:Refresh()
  end)
  UI.SetTooltip(configMode, "Config Mode", CONFIG_MODE_DESC)
  win.onRefresh = function()
    configMode:SetText(Addon.previewModeActive and "Disable Config Mode" or "Enable Config Mode")
  end

  win:AddTab("resource", "Resource Bar", BuildResourceTab, "The bar's look, size and position: energy in Cat Form, rage in Bear Form.")
  win:AddTab("comboPoints", "Combo Points", BuildComboPointsTab, "Colors and placement of the combo point count.")
  win:AddTab("icons", "Icons", BuildIconsTab, "Size and countdown font shared by every icon row.")
  win:AddTab("debuffs", "Debuffs", BuildDebuffsTab, "Your bleeds and debuffs on the target.")
  win:AddTab("proccs", "Proccs", BuildProccsTab, "Proc buffs on you, and their animation.")
  win:AddTab("cooldowns", "Cooldowns", BuildCooldownsTab, "Cooldown buffs shown as icons with a duration bar.")
  win:AddTab("profiles", "Profiles", BuildProfilesTab, "Profiles are shared by all your characters.")
  return win
end

-- Opens the configuration window, or closes it when it is already open
-- (slash command /bitw, Addon Compartment).
function Addon:OpenConfig()
  OptionsWindow = OptionsWindow or CreateOptionsWindow()
  OptionsWindow:Toggle()
end

-- Re-reads every value in the open window (profile switch/copy/reset).
function Addon:RefreshOptions()
  if OptionsWindow and OptionsWindow:IsShown() then
    OptionsWindow:Refresh()
  end
end
