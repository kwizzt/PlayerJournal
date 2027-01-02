-- Minimal fake game. SECRET values raise on any use, like the real ones.
W = { now = 1766784000, clock = 0, timers = {}, frames = {}, prints = {}, units = {}, lines = {}, locked = false, inst = {"Elwynn Forest","none",0,"",0,0,false,0} }
local smt = {}
for _, m in ipairs{"__index","__newindex","__concat","__lt","__le","__add","__call","__tostring","__len"} do smt[m] = function() error("touched a secret value", 2) end end
smt.__eq = function() error("compared a secret value", 2) end
SECRETS = setmetatable({}, {__mode="k"})
function Secret() local s = setmetatable({}, smt) SECRETS[s] = true return s end
function issecretvalue(v) return type(v) == "table" and rawget(SECRETS, v) == true end
function time(t) if t then return os.time(t) end return math.floor(W.now) end
date = os.date
function GetTime() return W.clock end
local dbg = os.clock
function debugprofilestop() return dbg() * 1000 end
C_Timer = {
 After = function(d, f) table.insert(W.timers, {at = W.clock + d, f = f}) end,
 NewTicker = function(d, f) local t = {} t.Cancel = function() t.dead = true end
  local function go() if t.dead then return end f() if not t.dead then C_Timer.After(d, go) end end
  C_Timer.After(d, go) return t end }
function Advance(s)
 local stop = W.clock + s
 while true do
  local bi for i, t in ipairs(W.timers) do if t.at <= stop and (not bi or t.at < W.timers[bi].at) then bi = i end end
  if not bi then break end
  local t = table.remove(W.timers, bi) 
  if t.at > W.clock then W.now = W.now + (t.at - W.clock) W.clock = t.at end
  t.f()
 end
 W.now = W.now + (stop - W.clock) W.clock = stop W.now = math.floor(W.now)
end
strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
-- frames
local fmt
local function New(kind, name, parent, tpl)
 local f = {__kind = kind, __tpl = tpl, __scripts = {}, __shown = true, __text = "", __parent = parent}
 if kind == "EditBox" or tpl == "SearchBoxTemplate" then f.Instructions = New2() end
 setmetatable(f, fmt) if name then _G[name] = f end
 if tpl == "PanelTabButtonTemplate" then parent.Tabs = rawget(parent, "Tabs") or {} table.insert(parent.Tabs, f) end
 if tpl == "InputScrollFrameTemplate" then f.EditBox, f.CharCount = New("EditBox", nil, f), New("FontString", nil, f) f.EditBox.__edit = true f.EditBox.Instructions = New("FontString", nil, f.EditBox) end
 if parent and rawget(parent, "__kids") == nil then parent.__kids = {} end if parent then table.insert(parent.__kids, f) end
 table.insert(W.frames, f)
 if tpl == "PortraitFrameTemplate" then f.TitleContainer = New("Frame", nil, f) f.TitleContainer.__h = 20 f.TitleContainer:SetPoint("TOPLEFT", 58, -1) f.TitleContainer:SetPoint("TOPRIGHT", -24, -1) end
 return f
end
local M = {}
fmt = {__index = function(t, k) if M[k] then return M[k] end if type(k) == "string" and k:match("^[A-Z]") and KNOWN[k] then return function() return t end end end}
function New2() return New("FontString") end
KNOWN = {}
for w in ([[SetHyperlink EnableMouse SetSpacing SetMaxLetters SetAutoFocus SetCursorPosition SetTitle SetTexCoord SetMaxLines SetVerticalScroll SetDesaturated SetAlpha SetFrameStrata SetPortraitToAsset RegisterForClicks HighlightText GenerateMenu SetFrameLevel SetMovable SetClampedToScreen EnableMouse RegisterForDrag SetID StartMoving StopMovingOrSizing OverrideText]]):gmatch("%S+") do KNOWN[w] = true end
function M:RegisterEvent(e) W.events = W.events or {} W.events[e] = W.events[e] or {} table.insert(W.events[e], self) end
function M:UnregisterAllEvents() for _, l in pairs(W.events) do for i = #l, 1, -1 do if l[i] == self then table.remove(l, i) end end end end
function M:RegisterUnitEvent(e, u) self:RegisterEvent(e) self.__unit = u end
function M:SetAttribute(k, v) assert(not W.combat, "protected") self.__attr = rawget(self, "__attr") or {} self.__attr[k] = v end
function M:SetScript(n, f) self.__scripts[n] = f end
function M:HookScript(n, f) local o = self.__scripts[n] self.__scripts[n] = function(...) if o then o(...) end f(...) end end
function M:CreateTexture(_, layer) local t = New("Texture", nil, self) t.__layer = layer return t end
function M:CreateFontString(_, layer, font) local t = New("FontString", nil, self) t.__layer, t.__font = layer, font return t end
function M:SetPoint(p, a, b, c, d) local pt
 if type(a) == "table" then if type(b) == "string" then pt = {p, a, b, c or 0, d or 0} else pt = {p, a, p, b or 0, c or 0} end
 elseif type(a) == "string" then error("relative point without frame") else pt = {p, self.__parent, p, a or 0, b or 0} end
 self.__points = self.__points or {} self.__points[p] = pt end
function M:SetFontObject(o) self.__fontobj = o end function M:GetFontObject() return self.__fontobj end
function M:SetTextColor(r, g, b) assert(r and g and b) self.__rgb = {r, g, b} end function M:SetFont(f, z, how) assert(f and z > 0) self.__outline = how == "OUTLINE" self.__size = z end function M:GetFont() return "f", 16, "" end
function M:SetGradient(o, a, b) assert(o == "HORIZONTAL" and a[1] and b[1]) self.__grad = {a, b} end
function M:ClearAllPoints() self.__points = nil end
function M:SetChecked(b) assert(self.__kind == "CheckButton") self.__checked = b and true or false end function M:GetChecked() return rawget(self, "__checked") or false end function M:SetEnabled(b) self.__off = not b end function M:IsEnabled() return not rawget(self, "__off") end
function M:HasFocus() return self.__focus or false end
function M:GetParent() return self.__parent end
function M:IsMouseOver() return W.over ~= nil and W.over[self] or false end
function M:SetAllPoints(o) self.__all = o or self.__parent end
function M:SetSize(w, h) self.__w, self.__h = w, h end
function M:SetWidth(w) assert(type(w) == "number") self.__w = w end
function M:SetHeight(h) assert(type(h) == "number") self.__h = h end
function M:SetColorTexture(r, g, b, a) assert(r and g and b) self.__color = {r, g, b, a or 1} self.__atlas = nil end
function M:SetAtlas(a) assert(type(a) == "string") self.__atlas = a end
function M:SetTexture(a) assert(type(a) == "string") self.__atlas = a end
function M:SetJustifyH(j) self.__justify = j end
function M:SetWordWrap(b) self.__wrap = b end
local function Seen(t) return tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|A.-|a", "xx"):gsub("|T.-|t", "xx") end
-- Sizes are hidden when the region hangs, however indirectly, on text the game hides.
local function OnSecret(f) if issecretvalue(rawget(f, "__text")) then return true end
 for _, pt in pairs(rawget(f, "__points") or {}) do if OnSecret(pt[2]) then return true end end return false end
function M:GetStringWidth() if OnSecret(self) then return Secret() end return #Seen(self.__text) * 6 end
function M:GetWidth() return rawget(self, "__w") or self:GetStringWidth() end function M:GetHeight() return self.__h or 0 end
function M:GetStringHeight() return (self.__w and math.ceil(#Seen(self.__text) * 6 / self.__w) or 1) * 12 end
function M:IsTruncated() local w = rawget(self, "__w") return w ~= nil and w > 0 and self.__wrap == false and self:GetStringWidth() > w + 1 end
function M:SetText(t) assert(type(t) == "string" or type(t) == "number", "SetText " .. type(t)) self.__text = t if self.__scripts.OnTextChanged then self.__scripts.OnTextChanged(self) end end
function M:GetText() return self.__text end
function M:Show() local w = self.__shown self.__shown = true if not w and self.__scripts.OnShow then self.__scripts.OnShow(self) end end
function M:Hide() local w = self.__shown self.__shown = false if w and self.__scripts.OnHide then self.__scripts.OnHide(self) end end
function M:SetShown(b) if b then self:Show() else self:Hide() end end
function M:IsShown() return self.__shown end
function M:IsVisible() local f = self while f do if f.__shown == false then return false end f = f.__parent end return true end
function M:SetFocus() if not self.__focus then self.__focus = true if self.__scripts.OnEditFocusGained then self.__scripts.OnEditFocusGained(self) end end end
function M:ClearFocus() if self.__focus then self.__focus = false if self.__scripts.OnEditFocusLost then self.__scripts.OnEditFocusLost(self) end end end
function M:SetupMenu(g) self.__menu = g self:Menu() end
function M:Menu()
 local items = {}
 local root = {SetScrollMode = function() end, CreateTitle = function(_, t) table.insert(items, {t}) end}
 function root:CreateRadio(t, is, set, d) is(d) items[t] = function() set(d) end table.insert(items, {t, is(d)}) end
 root.CreateCheckbox = root.CreateRadio
 self.__menu(self, root) return items
end
function M:SetDataProvider(d) self.__data = d self.__rows = {}
 self.__heights = {} for i, x in ipairs(d) do self.__heights[i] = self.__view.height(i, x) end
 for i, x in ipairs(d) do if i > 30 then break end local r = New("Button", nil, self) self.__view.init(r, x) self.__rows[i] = r end end
function M:ScrollToElementDataByPredicate(f) self.__scrolled = nil for i, d in ipairs(self.__data) do if f(d) then self.__scrolled = i return d end end end
function M:ForEachFrame(f) for _, r in ipairs(rawget(self, "__rows") or {}) do f(r) end end
CreateFrame = New
UIParent = New("Frame")
DEFAULT_CHAT_FRAME = {AddMessage = function(_, m) table.insert(W.prints, m) end}
local function NewTooltip(name) local GameTooltip = New("GameTooltip", name) GameTooltip.lines, GameTooltip.fonts, GameTooltip.rights, GameTooltip.rightFonts = {}, {}, {}, {} GameTooltip.__scripts.OnTooltipCleared = function() end
-- Rows are made once and used again, as in the game: a font set on one stays until it is set back.
GameTooltip.GetLeftLine = function(s, n) assert(s.lines[n], "no such line") local f = s.fonts[n]
 if not f then f = New("FontString", nil, s) f.__fontobj = GameTooltipText s.fonts[n] = f if n == 1 then f:SetPoint("TOPLEFT", s, "TOPLEFT", 10, -10) else f:SetPoint("TOPLEFT", s.fonts[n - 1] or s:GetLeftLine(n - 1), "BOTTOMLEFT", 0, -2) end end f.__text = s.lines[n] return f end
GameTooltip.SetOwner = function(s, o) s.__scripts.OnTooltipCleared() s.owner, s.lines, s.rights, s.up = o, {}, {}, true for _, f in pairs(s.rightFonts) do f:Hide() end end GameTooltip.IsOwned = function(s, o) return rawget(s, "owner") == o end GameTooltip.Hide = function(s) s.up = false end GameTooltip.Show = function() end
GameTooltip.AddDoubleLine = function(s, l, r) assert(type(l) == "string" and type(r) == "string") table.insert(s.lines, l) s.rights[#s.lines] = r s:GetRightLine(#s.lines):Show() end
GameTooltip.GetRightLine = function(s, n) local f = s.rightFonts[n] if not f then f = New("FontString", nil, s) f.__fontobj = GameTooltipText s.rightFonts[n] = f f:SetPoint("TOPRIGHT", s:GetLeftLine(n), "TOPRIGHT", 0, 0) end f.__text = s.rights[n] or "" return f end
GameTooltip.NumLines = function(s) return #s.lines end GameTooltip.AddLine = function(s, t) assert(type(t) == "string") table.insert(s.lines, t) end return GameTooltip end
GameTooltip = NewTooltip("GameTooltip")
tContains = function(t, v) for i, x in ipairs(t) do if x == v then return i end end return false end
CreateFont = function(n) assert(not n:find(" ")) return {SetFont = function(s, f, z) assert(f and z > 0) s.size = z end, GetFont = function(s) return "f", s.size, "" end} end
GameTooltipText = CreateFont("GameTooltipText") GameTooltipText:SetFont("f", 12, "") GameFontHighlight = CreateFont("GameFontHighlight") GameFontHighlight:SetFont("f", 12, "") STANDARD_TEXT_FONT = "f"
CreateColor = function(r, g, b, a) assert(r and g and b and a) return {r, g, b, a} end PixelUtil = {SetHeight = function(r, h) r:SetHeight(h) end}
C_AddOns = {IsAddOnLoaded = function(n) return W.addons and W.addons[n] or false end} wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
CreateDataProvider = function(t) return t end
CreateScrollBoxListLinearView = function() local v = {} v.SetElementExtent = function(_, h) v.height = function() return h end end v.SetElementExtentCalculator = function(_, f) v.height = f end v.SetElementInitializer = function(_, _, f) v.init = f end return v end
ScrollUtil = {InitScrollBoxListWithScrollBar = function(b, _, v) b.__view = v end}
ScrollBoxConstants = {RetainScrollPosition = true}
W.errors = {} securecallfunction = function(f, ...) local ok, e = pcall(f, ...) if ok then return e end table.insert(W.errors, e) end
PanelTemplates_SetNumTabs = function() end PanelTemplates_SetTab = function() end
UISpecialFrames, StaticPopupDialogs, SlashCmdList, SOUNDKIT = {}, {}, {}, {}
PlaySound = function(s) if s == "alarm" then W.alarms = (W.alarms or 0) + 1 end end SOUNDKIT.RAID_WARNING = "alarm"
StaticPopup_Show = function(w, a, _, d) local s = StaticPopupDialogs[w] assert(select(2, s.text:gsub("%%s", "")) == (a and 1 or 0)) local dialog = New("Frame") local e = New("EditBox", nil, dialog) dialog.GetEditBox = function() return e end
 if s.OnShow then s.OnShow(dialog, d) end if s.hasEditBox then e:SetText(W.typed) s.EditBoxOnEnterPressed(e, d) else s.OnAccept(dialog, d) end end
StaticPopup_Visible = function() return W.popup or false end
Menu = {ModifyMenu = function(tag, f) W.menus = W.menus or {} W.menus[tag] = function(c) local items = {} f(nil, {CreateDivider = function() end, CreateButton = function(_, t, g) items[#items + 1] = {t, g} end}, c) return items end W.chatMenu = W.menus.MENU_UNIT_FRIEND end, GetManager = function() return {GetOpenMenu = function() return W.menu end} end}
MenuUtil = {CreateContextMenu = function(o, g) local items = {} W.context = items g(o, {CreateTitle = function(_, t) end, CreateDivider = function() end, CreateRadio = function(_, t, is, set, d) items[t] = function() set(d) end if is(d) then items.on = t end end, CreateButton = function(_, t, f) items[t] = f end}) end}
ACCEPT, DELETE, CANCEL = "Accept", "Delete", "Cancel"
RAID_CLASS_COLORS = {MAGE = {colorStr = "ff3fc7eb"}, WARRIOR = {colorStr = "ffc69b6d"}}
LOCALIZED_CLASS_NAMES_MALE = {MAGE = "Mage", WARRIOR = "Warrior", PRIEST = "Priest", ROGUE = "Rogue", HUNTER = "Hunter", DRUID = "Druid", PALADIN = "Paladin", SHAMAN = "Shaman", WARLOCK = "Warlock"}
PLAYER_DIFFICULTY1 = "Normal"
DUEL_WINNER_KNOCKOUT = "%1$s has defeated %2$s in a duel"
DUEL_WINNER_RETREAT = "%2$s has fled from %1$s in a duel"
INSTANCE_RESET_SUCCESS = "%s has been reset."
LOOT_ITEM = "%s receives loot: %s." LOOT_ITEM_MULTIPLE = "%s receives loot: %sx%d."
LOOT_ITEM_SELF = "You receive loot: %s." LOOT_ITEM_SELF_MULTIPLE = "You receive loot: %sx%d."
C_Item = {GetItemMaxStackSizeByID = function(i) assert(i:find("^item:%d+$")) return W.stackSize end, GetItemQualityByID = function(l) return W.quality end}
ERR_TRADE_COMPLETE = "Trade complete."
LE_PARTY_CATEGORY_HOME, LE_PARTY_CATEGORY_INSTANCE = 1, 2
RegionalUniqueNamesEnabled = function() return true end
GetNormalizedRealmName = function() return "Forever" end
-- units: {first, sur, guid, class, race, faction, level, guild, sex = 1 to 3, raceKey}
local function U(u) return W.units[u] end
UnitExists = function(u) return U(u) ~= nil end
UnitIsPlayer = function(u) return U(u) ~= nil and not U(u).npc end
UnitName = function(u) local x = U(u) if x then return x[1], x[2] end end
UnitNameUnmodified = UnitName
UnitGUID = function(u) local x = U(u) return x and x[3] end
UnitClass = function(u) local x = U(u) return x[4], x[4] end
UnitRace = function(u) return U(u)[5], U(u).raceKey or U(u)[5] end
UnitSex = function(u) return U(u).sex end
UnitFactionGroup = function(u) return U(u)[6] end
UnitLevel = function(u) return U(u)[7] end
UnitIsEnemy = function(a, b) return U(a) ~= nil and U(b) ~= nil and U(a)[6] ~= U(b)[6] end
UnitIsDeadOrGhost = function(u) if u ~= "player" then return U(u) ~= nil and U(u).dead or false end return W.dead or false end UnitIsConnected = function(u) return not U(u).offline end
UnitIsFeignDeath = function() return false end
UnitIsVisible = function(u) return not (W.faraway and W.faraway[u]) end
function tostringall(...) local out = {} for i = 1, select("#", ...) do out[i] = tostring((select(i, ...))) end return unpack(out) end
function strjoin(sep, ...) return table.concat({...}, sep) end
-- Your guild: W.guild = { { name, guid, classID, level, rank, order, zone, note, presence, {y, m, d, h} }, ... }. W.noClub: only the older list gives it.
IsInGuild = function() return W.units.player ~= nil and W.units.player[8] ~= nil end W.guild, W.asked = {}, 0
C_GuildInfo = {GuildRoster = function() W.asked = W.asked + 1 end}
GetClassInfo = function(i) return ({"Warrior", "Paladin", "Hunter", "Rogue", "Priest", nil, "Shaman", "Mage", "Warlock", nil, "Druid"})[i], ({"WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", nil, "SHAMAN", "MAGE", "WARLOCK", nil, "DRUID"})[i], i end
C_CreatureInfo = {GetClassInfo = function(i) local n, f = GetClassInfo(i) return {className = n, classFile = f, classID = i} end}
C_Club = {AreMembersReady = function() return W.ready ~= false end, FocusMembers = function() W.ready = true end, GetGuildClubId = function() return IsInGuild() and "club" or nil end,
 GetClubMembers = function() if W.locked then return Secret() end if W.noClub then return {} end local t = {} for i in ipairs(W.guild) do t[i] = i end return t end,
 GetMemberInfo = function(_, i) if W.locked then return Secret() end local m = W.guild[i] local o = m[10] or {} return {name = m[1], guid = m[2], classID = m[3], level = m[4], guildRank = m[5], guildRankOrder = m[6], zone = m[7], memberNote = m[8], presence = m[9], lastOnlineYear = o[1], lastOnlineMonth = o[2], lastOnlineDay = o[3], lastOnlineHour = o[4]} end}
GetNumGuildMembers = function() return #W.guild end
GetGuildRosterInfo = function(i) if W.locked then return Secret() end local m = W.guild[i] local n, f = GetClassInfo(m[3]) return m[1], m[5], m[6], m[4], n, m[7], m[8], "", m[9] ~= 3, 0, f, 0, 0, false, false, 4, m[2] end
GetGuildRosterLastOnline = function(i) return unpack(W.guild[i][10] or {}, 1, 4) end
ERR_FRIEND_ONLINE_SS = "|Hplayer:%s|h[%s]|h has come online." ERR_GUILD_JOIN_S = "%s has joined the guild."
GetGuildInfo = function(u) return U(u)[8] end
UnitTokenFromGUID = function(g) for k, x in pairs(W.units) do if x[3] == g then return k end end end
GetPlayerInfoByGUID = function(g) local x = W.known and W.known[g] if x then return x[4], x[4], x[5], x.raceKey or x[5], x.sex or 2, x[1], "", x[7] end end
GetRealZoneText = function() return W.inst[2] ~= "none" and W.inst[1] or W.zone or "Elwynn Forest" end
GetZoneText = GetRealZoneText
GetSubZoneText = function() return W.sub or "Goldshire" end
-- W.at[unit] = {x, y, continent} in yards; a map is 10,000 yards wide. Hidden: W.at[unit] = "hidden".
W.at, W.ghost, W.taxi = {}, {}, {}
local function XY(x, y) return {GetXY = function() return x, y end} end
C_Map = {GetBestMapForUnit = function() return 37 end, GetPlayerMapPosition = function(_, u) if W.inst[2] ~= "none" then return nil end local a = W.at[u] if a == "hidden" then return XY(Secret(), Secret()) end if a then return XY(a[1] / 10000, a[2] / 10000) end return u == "player" and XY(0.452, 0.613) or nil end,
 GetWorldPosFromMapPos = function(_, p) local x, y = p:GetXY() return W.at.player and W.at.player[3] or 0, XY(x * 10000, y * 10000) end}
-- Told in raids too. W.noPosition: this function does not work.
UnitPosition = function(u) local a = W.at[u] if W.noPosition or not a or W.inst[2] ~= "none" then return nil end if a == "hidden" then return Secret(), Secret(), Secret(), Secret() end return a[1], a[2], 0, a[3] end
GetUnitSpeed = function(u) return W.speed or 14 end C_SummonInfo = {ConfirmSummon = function() end}
UnitIsGhost = function(u) return W.ghost[u] or false end UnitOnTaxi = function(u) return W.taxi[u] or false end
IsInInstance = function() return W.inst[2] ~= "none", W.inst[2] end
GetInstanceInfo = function() return unpack(W.inst) end
IsInGroup = function(c) return c == 2 and W.igroup or c == 1 and W.group or false end
IsInRaid = function() return W.raid or false end
GetNumGroupMembers = function() return W.members or 0 end
CLASS_SORT_ORDER = {"WARRIOR", "PALADIN", "PRIEST", "SHAMAN", "DRUID", "ROGUE", "MAGE", "WARLOCK", "HUNTER"}
tDeleteItem = function(t, v) for i = #t, 1, -1 do if t[i] == v then table.remove(t, i) end end end
function M:Insert(t) self:SetText(self.__text .. t) end
W.sent = {} -- what the addon sent to chat
C_ChatInfo = {SendChatMessage = function(text, how, _, to) assert(#text <= 255) table.insert(W.sent, how .. (to and " " .. to or "") .. ": " .. text) end,
 InChatMessagingLockdown = function() return W.locked end,
 GetChatLineText = function(l) if W.locked then return Secret() end return W.lines[l] and W.lines[l][1] end,
 GetChatLineSenderName = function(l) if W.locked then return Secret() end return W.lines[l] and W.lines[l][2] end,
 GetChatLineSenderGUID = function(l) if W.locked then return Secret() end return W.lines[l] and W.lines[l][3] end}
W.friends, W.bnet, W.atlas = {}, {}, true
C_FriendList = {GetNumFriends = function() return #W.friends end, GetFriendInfoByIndex = function(i) return W.friends[i] end, ShowFriends = function() Fire("FRIENDLIST_UPDATE") end}
BNGetNumFriends = function() return #W.bnet end
C_Texture = {GetAtlasInfo = function(a) return W.atlas and {} or nil end}
GetClassAtlas = function(c) return "classicon-" .. c end
UnitIsUnit = function(a, b) return W.units[a] ~= nil and W.units[a] == W.units[b] end
TooltipDataProcessor = {AddTooltipPostCall = function(t, f) assert(t == 2) W.tooltip = f end}
EventRegistry = {UnregisterCallback = function(_, e, o) assert(e and o) W[e] = nil end, RegisterCallback = function(_, e, f, o) if e == "SetItemRef" then W.link = function(l) f(o, l) end return end
 if e == "BugGrabber.BugGrabbed" then W[e] = function(...) f(o, ...) end return end
 assert(o and (e == "ChatFrame.OnHyperlinkEnter" or e == "ChatFrame.OnHyperlinkLeave")) W[e] = function(...) f(o, ...) end end}
ChatFrameUtil = {AddSenderNameFilter = function(f) W.senderName = function(name) local shown = type(name) == "string" and "<" .. name .. ">" or "?" return f("CHAT_MSG_SAY", shown, "text", name) or shown end end}
FACTION_ALLIANCE, FACTION_HORDE = "Alliance", "Horde"
C_BattleNet = {GetFriendAccountInfo = function(i) return W.bnet[i] end, GetFriendNumGameAccounts = function(i) return #W.bnet[i].games end, GetFriendGameAccountInfo = function(i, j) return W.bnet[i].games[j] end,
 GetAccountInfoByID = function() return {gameAccountInfo = W.bnetGame} end}
WOW_PROJECT_MAINLINE, WOW_PROJECT_CLASSIC, WOW_PROJECT_ID = 1, 2, 18
W.bnetGame = {characterName = "Bnet Friend", playerGuid = "Player-1-BN", wowProjectID = 18}
W.scores = {}
C_PvP = {GetScoreInfo = function(i) return W.scores[i] end, IsMatchFactional = function() return true end}
GetNumBattlefieldScores = function() return #W.scores end
GetBattlefieldArenaFaction = function() return 1 end
RequestBattlefieldScoreData = function() Fire("UPDATE_BATTLEFIELD_SCORE") end
W.gave, W.got = {}, {}
GetTradePlayerItemLink = function(i) return W.gave[i] end GetTradeTargetItemLink = function(i) return W.got[i] end
GetTradePlayerItemInfo = function(i) return W.gave[i] and "x", 1, 5, 2, i == 7 and W.work or nil, false, false, 1 end GetTradeTargetItemInfo = function(i) return W.got[i] and "x", 1, 1, 2, true, i == 7 and W.work or nil, 1 end
GetPlayerTradeMoney = function() return 0 end GetTargetTradeMoney = function() return W.money or 12345 end
W.inbox = {}
InboxFrame = New("Frame") InboxFrame.openMailID = 0 OpenMailFrame = New("Frame") OpenMailFrame:Hide()
GetInboxNumItems = function() return #W.inbox, #W.inbox end
GetInboxHeaderInfo = function(i) return unpack(W.inbox[i], 1, 13) end
GetInboxText = function(i) return W.inbox[i].body end
GetSendMailItem = function() end GetSendMailMoney = function() return 0 end GetSendMailCOD = function() return 0 end
SendMail = function() end StartDuel = function() end InboxFrame_OnClick = function() end
hooksecurefunc = function(t, n, f) if type(t) == "string" then t, n, f = _G, t, n end local o = t[n] assert(o, n) t[n] = function(...) o(...) f(...) end end
COMBATLOG_HONORGAIN = "%s dies, honorable kill Rank: %s (Estimated Honor Points: %d)" COMBATLOG_HONORGAIN_NO_RANK = "%s dies, honorable kill (%d Honor Points)" UNKNOWN = "Unknown"
Enum = {ClubMemberPresence = {Unknown = 0, Online = 1, OnlineMobile = 2, Offline = 3, Away = 4, Busy = 5}, TooltipDataType = {Unit = 2}, DamageMeterType = {DamageDone = 0, DamageTaken = 7, Deaths = 9}}
W.cvar, W.fights = false, {}
InCombatLockdown = function() return W.combat or false end
C_CVar = {GetCVarBool = function() return W.cvar end, SetCVar = function(_, v) W.cvar = v == "1" end}
W.recaps, W.deaths = {}, {}
C_DeathRecap = {HasRecapEvents = function(i) if i then return W.recaps[i] ~= nil end return W.recap ~= nil end, GetRecapEvents = function(i) if i then return W.recaps[i] end return W.recap end}
C_DamageMeter = {IsDamageMeterAvailable = function() return true, "" end, GetCombatSessionFromID = function(i, t) assert(t == 9) if W.combat then return Secret() end return {combatSources = W.deaths[i] or {}} end, GetCombatSessionSourceFromID = function(i, t, g) assert(t == 7 and g == "Player-1-ME") if W.combat then return Secret() end return W.fights[i] end}
C_Spell = {GetSpellName = function(i) return ({"Frostbolt", "Fire Blast"})[i] end}
-- auras: unit -> list of {name, spellId, caster GUID, duration, expirationTime, id}. Hidden in a fight.
W.auras, W.helpful = {player = {}}, {}
local function Aura(a) return a and {name = a[1], spellId = a[2], duration = a[4], expirationTime = a[5], auraInstanceID = a[6]} end
C_Secrets = {ShouldAurasBeSecret = function() return W.combat or false end}
C_UnitAuras = {GetBuffDataByIndex = function(u, i) if W.combat then return Secret() end return Aura(W.auras[u][i]) end,
 GetAuraCasterGUID = function(u, n) for _, a in ipairs(W.auras[u]) do if a[6] == n then return a[3] end end end,
 GetAuraDataBySpellName = function(u, n, f) assert(f == "HELPFUL") if W.combat then return Secret() end for _, a in ipairs(W.auras[u] or {}) do if a[1] == n then return Aura(a) end end end}
W.spells = {[21562] = "Fortitude", [1126] = "Mark of the Wild", [1459] = "Arcane Intellect", [139] = "Renew"}
C_Spell.IsSpellHelpful = function(i) return W.spells[i] ~= nil end local oldName = C_Spell.GetSpellName C_Spell.GetSpellName = function(i) return W.spells[i] or oldName(i) end
AcceptResurrect = function() end MAXEMOTEINDEX, EMOTE1_TOKEN, EMOTE1_CMD1, EMOTE2_TOKEN, EMOTE2_CMD1 = 2, "WAVE", "/wave", "THANK", "/thank"
-- The group finder: W.listings[id] = {leaderName, numMembers, members = {names}, hasSelf}
W.listings = {}
C_LFGList = {GetSearchResultInfo = function(i) if W.locked then return Secret() end local l = W.listings[i] return l and {leaderName = l[1], numMembers = l[2], hasSelf = l.hasSelf or false} end,
 GetSearchResultPlayerInfo = function(i, n) if W.locked then return Secret() end return {name = W.listings[i].members and W.listings[i].members[n]} end}
function OpenFinder()
 LFGBrowseSearchEntry_Update = function(e) if W.locked then return end e.Name:SetText(W.listings[e.resultID][1]) e.Name:SetWidth(100) end
 LFGBrowseSearchEntryTooltip_UpdateAndShow = function(t) t:SetWidth(200) t:SetHeight(100) t:Show() end
 Fire("ADDON_LOADED", "Blizzard_GroupFinder_VanillaStyle")
 local tip = New("Frame") tip.Comment = New("FontString", nil, tip) tip.Comment:Hide() tip.Comment:SetHeight(0) return tip end
function FinderEntry(i) local e = New("Button") e.resultID, e.NameMaxWidth, e.Name, e.NewPlayerFriendlyIcon = i, 176, New("FontString", nil, e), New("Texture", nil, e) e.NewPlayerFriendlyIcon:Hide() e.NewPlayerFriendlyIcon:SetWidth(16) return e end
-- Total RP 3: fills its own tooltip for the unit under the mouse and hides the game's.
function AddTRP3() TRP3_CharacterTooltip = NewTooltip("TRP3_CharacterTooltip") TRP3_CharacterTooltip:Hide() TRP3_CharacterTooltip.IsShown = function(s) return s.up or false end W.trpHides = true
 AddOn_TotalRP3 = {Enums = {UNIT_TYPE = {CHARACTER = "CHARACTER"}}} TRP3_API = {ui = {tooltip = {shouldHideGameTooltip = function() return W.trpHides end}}} TRP3_CharacterTooltip.Show = function(s) s.up = true s.shows = (s.shows or 0) + 1 end end
function ShowTRP3(unit) local t = TRP3_CharacterTooltip t:Hide() t:SetOwner(GameTooltip) t.targetType, t.targetMode, t.isFading = unit, "CHARACTER", false t:AddLine("RP name") t:Show() if W.trpHides then GameTooltip:Hide() end end
function Fire(e, ...) for _, f in ipairs(W.events[e] or {}) do if not rawget(f, "__unit") or f.__unit == ... then f.__scripts.OnEvent(f, e, ...) end end end
LINE = 100
function Chat(e, text, name, guid, zone, base)
 LINE = LINE + 1 W.lines[LINE] = {text, name, guid}
 if W.locked then text, name, guid = Secret(), Secret(), Secret() end
 Fire("CHAT_MSG_" .. e, text, name, "", base or "", "", "", zone or 0, 0, base or "", 0, LINE, guid, 0)
end
function Load(dir, files, src) local ns = {} for i, f in ipairs(files) do assert(loadstring(src[i], "@" .. f))("PlayerJournal", ns) end NS = ns Fire("ADDON_LOADED", "PlayerJournal") if not W.asks and ns.db.ask then ns.SetChoice("everyone") ns.db.settings.words = not W.quiet ns.Chosen() end return ns end
-- The Journey tab: scaled frames, lines and masks. Each region counts how often it is set, for the benches.
for w in ([[SetFrameLevel AddMaskTexture SetBlendMode EnableMouseWheel SetDesaturation SetClipsChildren]]):gmatch("%S+") do KNOWN[w] = nil end
function M:SetFrameLevel(n) self.__level = n end function M:GetFrameLevel() return rawget(self, "__level") or self.__parent and self.__parent:GetFrameLevel() + 1 or 1 end
function M:SetScale(s) assert(s > 0) self.__scale = s end function M:SetClipsChildren() self.__clips = true end function M:SetParent(p) self.__parent = p table.insert(p.__kids, self) for i, k in ipairs(p.__kids) do if k == self and i < #p.__kids then table.remove(p.__kids, i) end end end
function M:GetEffectiveScale() return 1 end function M:GetLeft() return 0 end function M:GetTop() return 0 end
function M:EnableMouseWheel() end
function M:CreateLine(_, layer, _, sub) assert(self.__kind == "Frame") local t = New("Line", nil, self) t.__layer, t.__sub = layer, sub return t end
function M:CreateMaskTexture() local t = New("Mask", nil, self) return t end function M:AddMaskTexture(m) assert(m.__kind == "Mask") self.__mask = m end
local texture = M.CreateTexture function M:CreateTexture(n, layer, tpl, sub) local t = texture(self, n, layer) t.__sub = sub return t end
function M:SetStartPoint(p, to, x, y) assert(p == "TOPLEFT" and to and x == x and y == y) self.__from = {to, x, y} end
function M:SetEndPoint(p, to, x, y) assert(p == "TOPLEFT" and to and x == x and y == y) self.__to = {to, x, y} end
function M:SetThickness(t) assert(t > 0) self.__thick = t end
function M:SetVertexColor(r, g, b, a) assert(r and g and b) self.__tint = {r, g, b, a or 1} end
function M:SetBlendMode(b) assert(b == "ADD" or b == "BLEND") self.__blend = b end
function M:SetRotation(r) self.__turn = r end function M:SetDesaturation(d) self.__dull = d end
function M:SetAlpha(a) assert(type(a) == "number") self.__alpha = a end
function M:SetTexCoord(a, b, c, d) self.__coord = {a, b, c, d} end
function M:SetTexture(a) assert(type(a) == "string" or type(a) == "number") self.__atlas = a return not (W.missing and tostring(a):find(W.missing)) end
function GetLocale() return "enUS" end
W.cursor = {0, 0} function GetCursorPosition() return W.cursor[1], -W.cursor[2] end
function CreateVector2D(x, y) return {GetXY = function() return x, y end} end
Enum.UIMapType = {Cosmic = 0, World = 1, Continent = 2, Zone = 3}
-- Two continents (maps 1000 and 1001), 20,000 yards wide, with the zones of W.zones: {map, name, left, right, top, bottom}, as parts of the continent's map.
W.wide, W.high, W.west, W.north = 20000, 20000 * 490 / 912, 10000, 5400
W.zones = {{1010, "Elwynn Forest", 0.3, 0.6, 0.2, 0.5}, {1011, "Westfall", 0.05, 0.35, 0.35, 0.7}, {1012, "Duskwood", 0.45, 0.8, 0.5, 0.75}, {1013, "Stranglethorn Vale", 0.4, 0.75, 0.72, 1}, {1014, "Redridge Mountains", 0.6, 0.95, 0.1, 0.35}}
local function ZoneOf(x, y) for _, z in ipairs(W.zones) do if x >= z[3] and x <= z[4] and y >= z[5] and y <= z[6] then return z end end end
C_Map.GetMapPosFromWorldPos = function(c, p) local x, y = p:GetXY() if c > 1 then return nil end local z = ZoneOf((W.west - y) / W.wide, (W.north - x) / W.high) return z and z[1] or 1000 + c, p end
C_Map.GetMapInfo = function(m) if m == 1000 or m == 1001 then return {mapID = m, mapType = 2, parentMapID = 947, name = m == 1000 and "Eastern Kingdoms" or "Kalimdor"} end for _, z in ipairs(W.zones) do if z[1] == m then return {mapID = m, mapType = 3, parentMapID = 1000, name = z[2]} end end end
local before = C_Map.GetWorldPosFromMapPos
C_Map.GetWorldPosFromMapPos = function(m, p) if m ~= 1000 and m ~= 1001 then return before(m, p) end local x, y = p:GetXY() return m - 1000, CreateVector2D(W.north - y * W.high, W.west - x * W.wide) end
C_Map.GetMapArtLayers = function(m) if m == 947 then return {{layerWidth = 1002, layerHeight = 668}} end if m < 1010 then return {{layerWidth = 912, layerHeight = 490, tileWidth = 256, tileHeight = 256}} end return {{layerWidth = 1002, layerHeight = 668, tileWidth = 256, tileHeight = 256}} end
C_Map.GetMapArtLayerTextures = function(m) local t = {} for i = 1, 8 do t[i] = m * 100 + i end return t end
C_Map.GetMapChildrenInfo = function(m, kind) assert(kind == 3) local out = {} if m == 1000 then for i, z in ipairs(W.zones) do out[i] = {mapID = z[1], name = z[2]} end end return out end
W.onWorld = {0.35, 1.175, 0.064, 0.89} -- where the continent is on the map of the world
C_Map.GetMapRectOnMap = function(z, on) if on == 947 then return unpack(W.onWorld) end for _, a in ipairs(W.zones) do if a[1] == z then return a[3], a[4], a[5], a[6] end end end
C_Map.GetMapInfoAtPosition = function(m, x, y) local z = m == 1000 and ZoneOf(x, y) return z and C_Map.GetMapInfo(z[1]) or C_Map.GetMapInfo(m) end
C_MapExplorationInfo = {GetExploredMapTextures = function(m) return {{textureWidth = 300, textureHeight = 200, offsetX = 100, offsetY = 50, fileDataIDs = {m * 100 + 1, m * 100 + 2}}, {textureWidth = 100, textureHeight = 100, offsetX = 0, offsetY = 0, fileDataIDs = {1}, isShownByMouseOver = true}} end}
-- For the debug panel. LuaError(text, stack) is what the game does with an error of any addon.
debugstack = function() return "stack" end
ScriptErrorsFrame = {errorData = {}, DisplayMessageInternal = function() W.shownErrors = (W.shownErrors or 0) + 1 end}
function LuaError(text, stack) pcall(function() ScriptErrorsFrame:DisplayMessageInternal(text, 0, stack, "locals") end) end
GetBuildInfo = function() return "1.60.1", "71619", "Dec 1 2026", 16001 end IsMacClient = function() return false end
UpdateAddOnMemoryUsage = function() end GetAddOnMemoryUsage = function() return 1234.5 end
C_AddOns.GetNumAddOns = function() return 3 end C_AddOns.GetAddOnMetadata = function(n) return "1.0" end

-- The game's own Options, with the AddOns list in W.categories.
function M:Raise() W.front = self end
W.categories = {} SettingsPanel = New("Frame") SettingsPanel.HasUnappliedSettings = function() return W.unapplied or false end
HideUIPanel = function(f) assert(not W.combat, "blocked in a fight") f:Hide() end
Settings = {RegisterCanvasLayoutCategory = function(frame, name) assert(frame and name) return {frame = frame, name = name} end, RegisterAddOnCategory = function(c) assert(c.name) table.insert(W.categories, c) end}

-- Compressing: here only a checksum before the text. Like the game, damaged data raises an error. tests/backupbench.py puts the real thing in place.
Enum.CompressionMethod = {Deflate = 0, Zlib = 1, Gzip = 2}
local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/" local OF = {} for i = 1, 64 do OF[B64:byte(i)] = i - 1 end
local function Sum(s) local a, b = 1, 0 for i = 1, #s do a = (a + s:byte(i)) % 65521 b = (b + a) % 65521 end return ("%05d%05d"):format(a, b) end
C_EncodingUtil = {CompressString = function(s, m) assert(m == 1) return Sum(s) .. s end, DecompressString = function(s, m) assert(m == 1) local t = s:sub(11) assert(Sum(t) == s:sub(1, 10), "invalid data") return t end,
 EncodeBase64 = function(s) local out = {} for i = 1, #s, 3 do local a, b, c = s:byte(i, i + 2) local n = a * 65536 + (b or 0) * 256 + (c or 0) local function D(d) local x = math.floor(n / d) % 64 return B64:sub(x + 1, x + 1) end out[#out + 1] = D(262144) .. D(4096) .. (b and D(64) or "=") .. (c and D(1) or "=") end return table.concat(out) end,
 DecodeBase64 = function(s) local out = {} for i = 1, #s, 4 do local a, b, c, d = s:byte(i, i + 3) local n = OF[a] * 262144 + OF[b] * 4096 + (OF[c] or 0) * 64 + (OF[d] or 0) local t = string.char(math.floor(n / 65536), math.floor(n / 256) % 256, n % 256) out[#out + 1] = t:sub(1, c == 61 and 1 or d == 61 and 2 or 3) end return table.concat(out) end}
KNOWN.SetMaxBytes = true function M:HasScript() return true end
-- Pastes into a box as the game does: a letter at a time, the box itself keeping only the first few.
function Paste(edit, text) edit.__text = text:sub(1, 2500) for i = 1, #text do edit.__scripts.OnChar(edit, text:sub(i, i)) end local up = edit.__scripts.OnUpdate if up then up(edit, 0.01) end Advance(0.2) end

-- The minimap, in the middle of a screen of 1000 by 600.
Minimap = New("Frame") Minimap:SetSize(140, 140) function M:GetCenter() return 500, 300 end KNOWN.SetHighlightTexture = true

-- Bags: W.bags = { { link, count }, ... }, all in the first. The chat box, as the game opens it for a whisper.
W.bags, NUM_BAG_SLOTS = {}, 4 KNOWN.SetNumeric = true
C_Container = {GetContainerNumSlots = function(b) return b == 0 and 16 or 0 end, GetContainerItemInfo = function(b, i) local s = b == 0 and W.bags[i] return s and {hyperlink = s[1], stackCount = s[2], itemID = 1} or nil end}
ChatFrameUtil.SendTell = function(name) W.chatBox = New("EditBox") W.chatBox.__text = "" C_Timer.After(0, function() W.chatBox:SetText("/w " .. name .. " ") end) end ChatFrameUtil.GetActiveWindow = function() return W.chatBox end
TargetFrame = New("Frame") TargetFrame:SetSize(232, 100) TargetFrame:SetPoint("TOPLEFT", 250, -4)
