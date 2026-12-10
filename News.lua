-- DotWatch: the "What's new" window after an update.
-- A feature release adds one entry at the top of NEWS (its texts go into Strings_*.lua);
-- the window then opens once. /dw news opens it again.
-- Same background, border and header as the options window (ns.dialogLook, DotWatch.lua).

local _, ns = ...
local L = ns.L
local TEMPLATE = BackdropTemplateMixin and "BackdropTemplate" or nil

-- newest first; the first entry's "ver" decides whether the window opens again
local NEWS = {
  { ver = "0.26", title = "Row order", where = { "Display", "Row order" }, demo = "order",
    text = "Sort the DoT rows your way: your own fixed order, or the least time left first." },
  { ver = "0.23", title = "Out of range", where = { "Display" }, demo = "range",
    text = "A DoT or a whole enemy turns pale when your spell can't reach it." },
  { ver = "0.22", title = "Resist flash", where = { "Timers" }, demo = "flash",
    text = "A resisted DoT or an immune enemy makes that enemy's block flash." },
}

---------------------------------------------------------------------------
-- Animations: small DoT bars with game icons
---------------------------------------------------------------------------
local CORRUPTION = { "Spell_Shadow_AbominationExplosion", 0.58, 0.35, 0.85 }
local MOONFIRE = { "Spell_Nature_StarFall", 0.25, 0.55, 0.95 }
local STING = { "Ability_Hunter_Quickshot", 0.3, 0.75, 0.3 }

local function makeBar(box, spell, y)
  local row = CreateFrame("Frame", nil, box)
  row:SetSize(134, 16)
  row:SetPoint("TOPLEFT", box, "TOPLEFT", 8, y)
  local icon = row:CreateTexture(nil, "ARTWORK")
  icon:SetSize(16, 16)
  icon:SetPoint("LEFT")
  icon:SetTexture("Interface\\Icons\\" .. spell[1])
  local bar = CreateFrame("StatusBar", nil, row)
  bar:SetSize(116, 14)
  bar:SetPoint("LEFT", icon, "RIGHT", 2, 0)
  bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
  bar:SetStatusBarColor(spell[2], spell[3], spell[4])
  bar:SetMinMaxValues(0, 1)
  row.bar = bar
  return row
end

local function drain(row, t, length) row.bar:SetValue(1 - (t / length) % 1) end

local DEMOS = {}

function DEMOS.order(box)
  local rows = { makeBar(box, CORRUPTION, -10), makeBar(box, MOONFIRE, -29), makeBar(box, STING, -48) }
  local length, offset = { 7, 5, 9 }, { 0, 3.5, 2 }
  local order, left, y = { 1, 2, 3 }, { 0, 0, 0 }, {}
  local function sooner(a, b) return left[a] < left[b] end
  return function(t, elapsed)
    for i = 1, 3 do
      local share = 1 - ((t + offset[i]) / length[i]) % 1
      left[i] = share * length[i]
      rows[i].bar:SetValue(share)
    end
    table.sort(order, sooner)
    for pos, i in ipairs(order) do
      local goal = -10 - (pos - 1) * 19
      y[i] = (y[i] or goal) + (goal - (y[i] or goal)) * math.min(1, elapsed * 10)
      rows[i]:ClearAllPoints()
      rows[i]:SetPoint("TOPLEFT", box, "TOPLEFT", 8, y[i])
    end
  end
end

function DEMOS.range(box)
  local near, far = makeBar(box, CORRUPTION, -18), makeBar(box, MOONFIRE, -38)
  local alpha = 1
  return function(t, elapsed)
    drain(near, t, 8)
    drain(far, t + 3, 10)
    local goal = t % 4 < 2 and 1 or 0.3
    alpha = alpha + (goal - alpha) * math.min(1, elapsed * 6)
    far:SetAlpha(alpha)
  end
end

function DEMOS.flash(box)
  local glow = box:CreateTexture(nil, "BORDER")
  glow:SetColorTexture(1, 0.15, 0.15, 1)
  glow:SetPoint("TOPLEFT", 4, -4)
  glow:SetPoint("BOTTOMRIGHT", -4, 4)
  glow:SetAlpha(0)
  local top, bottom = makeBar(box, CORRUPTION, -12), makeBar(box, STING, -31)
  local word = box:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  word:SetPoint("BOTTOM", 0, 8)
  word:SetTextColor(1, 0.3, 0.3)
  word:SetText(L["Resisted"])
  return function(t)
    drain(top, t, 9)
    drain(bottom, t + 4, 12)
    local p = t % 2.5
    glow:SetAlpha(p < 0.9 and 0.8 * (1 - p / 0.9) or 0)
    word:SetAlpha(p < 1.6 and 1 or 0)
  end
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local db, win

local function build()
  local f = CreateFrame("Frame", "DotWatchNews", UIParent, TEMPLATE)
  f:SetSize(480, 406)
  f:SetPoint("CENTER", 0, 40)
  f:SetFrameStrata("DIALOG")
  f:SetToplevel(true)
  f:EnableMouse(true)
  f:SetMovable(true)
  f:SetClampedToScreen(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  ns.dialogLook(f)
  local sub = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  sub:SetPoint("TOP", 0, -30)
  sub:SetText(L["What's new"])

  local demos = {}
  for i, e in ipairs(NEWS) do
    local top = -52 - (i - 1) * 100
    local box = CreateFrame("Frame", nil, f, TEMPLATE)
    box:SetSize(150, 76)
    box:SetPoint("TOPLEFT", 24, top - 2)
    if box.SetBackdrop then
      box:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 } })
      box:SetBackdropColor(0.08, 0.06, 0.04, 0.9)
      box:SetBackdropBorderColor(0.6, 0.5, 0.3, 1)
    end
    demos[i] = DEMOS[e.demo](box)
    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", 186, top - 4)
    title:SetText(L[e.title] .. "  |cff888888v" .. e.ver .. "|r")
    local text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    text:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -5)
    text:SetWidth(270)
    text:SetJustifyH("LEFT")
    local path = {}
    for k, word in ipairs(e.where) do path[k] = L[word] end
    text:SetText(L[e.text] .. "\n|cffffd100" .. table.concat(path, " > ") .. "|r")
  end

  local ok, x = pcall(CreateFrame, "Button", nil, f, "UIPanelCloseButton")
  if ok and x then
    x:SetPoint("TOPRIGHT", -6, -6)
    x:SetScript("OnClick", function() f:Hide() end)
  end
  local close = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  close:SetSize(120, 22)
  close:SetPoint("BOTTOM", 0, 18)
  close:SetText(L["Close"])
  close:SetScript("OnClick", function() f:Hide() end)

  f:SetScript("OnUpdate", function(_, elapsed)
    local t = GetTime()
    for _, step in ipairs(demos) do step(t, elapsed) end
  end)
  -- Escape closes it, handled like the options window (no UISpecialFrames; not in combat)
  f:SetScript("OnKeyDown", function(self, key)
    if InCombatLockdown() then return end
    self:SetPropagateKeyboardInput(key ~= "ESCAPE")
    if key == "ESCAPE" then self:Hide() end
  end)
  f:RegisterEvent("PLAYER_REGEN_DISABLED")
  f:RegisterEvent("PLAYER_REGEN_ENABLED")
  local function keys(self, on)
    self:EnableKeyboard(on)
    if on then self:SetPropagateKeyboardInput(true) end
  end
  f:SetScript("OnEvent", function(self, event)
    if event == "PLAYER_REGEN_DISABLED" then keys(self, false)
    elseif self:IsShown() then keys(self, true) end
  end)
  f:SetScript("OnShow", function(self)
    db.newsSeen = NEWS[1].ver
    keys(self, not InCombatLockdown())
  end)
  f:Hide()
  return f
end

local wait = CreateFrame("Frame")
local function open()
  if InCombatLockdown() then wait:RegisterEvent("PLAYER_REGEN_ENABLED") return end
  local ok, err = pcall(function()
    win = win or build()
    win:Show()
  end)
  if not ok then geterrorhandler()(err) end
end
wait:SetScript("OnEvent", function(self)
  self:UnregisterAllEvents()
  open()
end)

ns.news = { show = open }
-- fresh = first install: nothing was updated, so nothing to show
function ns.news.init(saved, fresh)
  db = saved
  if fresh then db.newsSeen = NEWS[1].ver end
end
function ns.news.auto()
  if db and db.newsSeen ~= NEWS[1].ver then open() end
end
