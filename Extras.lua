-- Peer Review: invite banner and nameplate ratings. Display only; nothing here sends anything.
local ADDON, ns = ...
local X = {}
ns.Extras = X

---------------------------------------------------------------- shared text
-- Short form for tight places: "87%" coloured, or my own vote when there is no score yet.
function ns.ShortScore(key)
  if not key then return nil end
  local up, down, mine = ns.Score(key)
  local total = up + down
  if total >= ns.MIN_RATERS then
    local pct = math.floor(up / total * 100 + 0.5)
    local col = pct >= 75 and "61d97a" or pct >= 50 and "ffd140" or "ff6154"
    return ("|cff%s%d%%|r"):format(col, pct)
  end
  if mine == 1 then return "|cff61d97a+|r" end
  if mine == -1 then return "|cffff6154-|r" end
  return nil
end

---------------------------------------------------------------- invite banner
local banner
local function Banner()
  if banner then return banner end
  local f = CreateFrame("Frame", "PeerReviewInviteBanner", UIParent, "BackdropTemplate")
  f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
  f:SetBackdropColor(.06, .045, .03, 1)
  f:SetBackdropBorderColor(.80, .63, .28, 1)
  f:SetFrameStrata("DIALOG")
  f:SetSize(420, 44)
  f.icon = f:CreateTexture(nil, "ARTWORK")
  f.icon:SetSize(22, 22)
  f.icon:SetPoint("LEFT", 10, 0)
  f.icon:SetTexture("Interface\\AddOns\\PeerReview\\logo")
  f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.text:SetPoint("LEFT", f.icon, "RIGHT", 8, 0)
  f.text:SetPoint("RIGHT", -10, 0)
  f.text:SetJustifyH("LEFT")
  f.text:SetWordWrap(true)
  f:Hide()
  banner = f
  X.banner = f
  return f
end

function X.HideInvite()
  if banner then banner:Hide() end
end

function X.OnInvite(name)
  if not ns.db or not ns.db.settings.invite then return end
  local full, key = ns.Full(name)
  if not key then return end
  local summary = ns.Summary(key)
  if not summary then return end -- nothing known: stay out of the way
  local why = ns.TagLine(key)
  local f = Banner()
  f.text:SetText(("|cffffffff%s|r  %s%s"):format(ns.Short(full), summary, why and ("\n" .. why) or ""))
  f:SetHeight(why and 56 or 44)
  f:ClearAllPoints()
  local popup
  if StaticPopup_FindVisible then
    local ok, p = pcall(StaticPopup_FindVisible, "PARTY_INVITE")
    if ok then popup = p end
  end
  if popup then f:SetPoint("BOTTOM", popup, "TOP", 0, 4) else f:SetPoint("TOP", UIParent, "TOP", 0, -120) end
  f:Show()
  X.inviteAt = GetTime()
  C_Timer.After(60, function() if X.inviteAt and GetTime() - X.inviteAt >= 59 then X.HideInvite() end end)
end

---------------------------------------------------------------- nameplates
local function PlateFor(unit)
  if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return nil end
  local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
  if not ok or not plate then return nil end
  if plate.IsForbidden and plate:IsForbidden() then return nil end
  return plate
end

function X.UpdatePlate(unit)
  local plate = PlateFor(unit)
  if not plate then return end
  local fs = plate.PeerReviewText
  local text
  if ns.db and ns.db.settings.plates then
    local okp, isPlayer = pcall(UnitIsPlayer, unit)
    if okp and not ns.IsSecret(isPlayer) and isPlayer then
      local _, key = ns.UnitFull(unit)
      text = ns.ShortScore(key)
    end
  end
  if not text then
    if fs then fs:Hide() end
    return
  end
  if not fs then
    fs = plate:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetPoint("BOTTOM", plate, "TOP", 0, 2)
    plate.PeerReviewText = fs
  end
  fs:SetText(text)
  fs:Show()
end

function X.ClearPlate(unit)
  local plate = PlateFor(unit)
  if plate and plate.PeerReviewText then plate.PeerReviewText:Hide() end
end

function X.RefreshPlates()
  if not (C_NamePlate and C_NamePlate.GetNamePlates) then return end
  local ok, list = pcall(C_NamePlate.GetNamePlates)
  if not ok or type(list) ~= "table" then return end
  for _, plate in ipairs(list) do
    local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
    if unit then pcall(X.UpdatePlate, unit) end
  end
end

---------------------------------------------------------------- events
local frame = CreateFrame("Frame")
for _, ev in ipairs({ "PARTY_INVITE_REQUEST", "PARTY_INVITE_CANCEL", "GROUP_ROSTER_UPDATE",
  "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED" }) do
  pcall(frame.RegisterEvent, frame, ev)
end
frame:SetScript("OnEvent", function(_, event, a)
  if event == "PARTY_INVITE_REQUEST" then pcall(X.OnInvite, a)
  elseif event == "PARTY_INVITE_CANCEL" or event == "GROUP_ROSTER_UPDATE" then X.HideInvite()
  elseif event == "NAME_PLATE_UNIT_ADDED" then pcall(X.UpdatePlate, a)
  elseif event == "NAME_PLATE_UNIT_REMOVED" then pcall(X.ClearPlate, a)
  end
end)
X.frame = frame
