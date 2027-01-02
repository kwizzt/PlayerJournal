-- Saying thanks: a small box that offers it after someone outside your group buffed or
-- revived you, or a mage gave you water or food, what its button sends, and telling whether a message says thanks to you.
local _, ns = ...
local Look = ns.Look
local Color = Look.Color

-- Words ------------------------------------------------------------------------

-- Whole words in small letters, and beginnings of words, in the languages of the game.
local WORDS, STARTS = {}, { "thank", "thanx", "thx", "obrigad", "bedank", "appreciat", "agrade", "te\197\159ekk" }
for word in ([[ty tyy tyyy tyvm tysm tyty tks tnx thnx thnks cheers danke dankesch\195\182n dank merci
	mci gracias grax grazie grz obg vlw valeu tack takk bedankt dzieki dzi\196\153ki dzi\196\153kuj\196\153
	sa\196\159ol spasibo arigato kiitos 3q]]):gsub("\\(%d+)", function(n) return string.char(n) end):gmatch("%S+") do
	WORDS[word] = true
end
-- Found anywhere: these are written without spaces, or start with a letter whose
-- capital this game's Lua does not know.
local PARTS = {
	"\208\191\208\176\209\129\208\184\208\177", "\208\161\208\191\209\129", "\209\129\208\191\209\129", -- Russian
	"\208\177\208\187\208\176\208\179\208\190\208\180\208\176\209\128",
	"\232\176\162", "\232\172\157", "\234\176\144\236\130\172", "\234\179\160\235\167\136", "\227\132\177\227\133\133", -- Chinese, Korean
	"\227\129\130\227\130\138\227\129\140\227\129\168", "\230\132\159\232\172\157", -- Japanese
}

function ns.IsThanks(text)
	for word in text:lower():gmatch("[%w\128-\255]+") do
		if WORDS[word] then return true end
		for _, start in ipairs(STARTS) do
			if word:sub(1, #start) == start then return true end
		end
	end
	for _, part in ipairs(PARTS) do
		if text:find(part, 1, true) then return true end
	end
	return false
end

-- Your own message ---------------------------------------------------------------

-- ns.db.thankYou: `text` for everyone, `how` it is sent, and with `byWho` also `lines`:
-- { class, race, gender, text }, where what is left out fits anyone.

-- How a message can be sent: as the game calls it, and the kind of entry it comes back as.
ns.THANK_BY = {
	whisper = { chat = "WHISPER", kind = "W", label = "Whisper", color = "ff80ff", failed = "They may be offline." },
	say = { chat = "SAY", kind = "s", label = "Say", color = "ffffff", failed = "Try again in a moment." },
	emote = { chat = "EMOTE", kind = "e", label = "Emote", color = "ff8040", failed = "Try again in a moment." },
}

-- The more a line asks for, the higher it stands. Then class counts before race before gender.
local function Rank(line)
	local class, race, gender = line.class and 1 or 0, line.race and 1 or 0, line.gender and 1 or 0
	return (class + race + gender) * 8 + class * 4 + race * 2 + gender
end

function ns.SortThankYou()
	local lines, place = ns.db.thankYou.lines, {}
	for i, line in ipairs(lines) do place[line] = i end
	table.sort(lines, function(a, b)
		local x, y = Rank(a), Rank(b)
		if x ~= y then return x > y end
		return place[a] < place[b]
	end)
end

-- Whether a line is for someone like them.
function ns.IsLineFor(line, p)
	return (not line.class or line.class == p.class) and (not line.race or line.race == p.raceKey)
		and (not line.gender or line.gender == p.gender)
end

-- Why a line is not finished and never sent, or nil. One left on any class, race and gender is for everyone.
function ns.LineLacks(line)
	if strtrim(line.text) == "" then return "This line has no message yet, so it is not used." end
end

local function Fits(line, p) return not ns.LineLacks(line) and ns.IsLineFor(line, p) end

-- The message with their name in it, or nil if there is none.
function ns.FillThankYou(text, p)
	text = strtrim(text):gsub("{[Nn][Aa][Mm][Ee]}", function() return p.name:match("^%S+") end)
	return text ~= "" and text or nil
end

-- A message to someone as you would see it in chat; without one, the game's emote.
function ns.InChat(message, how, name)
	if not message then return Color(ns.THANK_BY.emote.color, "You thank " .. name:match("^%S+") .. ".") end
	local start = how == "whisper" and "To [" .. name .. "]: " or how == "say" and "[" .. ns.me .. "] says: " or ns.me .. " "
	return Color(ns.THANK_BY[how].color, start .. message)
end

-- What you send, as a line for Options.
function ns.ThankYouText()
	local own = ns.db.thankYou
	if own.byWho then return "Your messages by class, race or gender." end
	local text = strtrim(own.text)
	return text == "" and "Sends the game's own /thank emote." or ns.THANK_BY[own.how].label .. ": " .. text
end

-- What the button sends to a player, or nil for the game's emote. Also the line it is from,
-- and how many lines fit them.
function ns.ThankYouFor(p)
	local own = ns.db.thankYou
	local text, from, fitting = own.text, nil, 0
	for _, line in ipairs(own.byWho and own.lines or {}) do
		if Fits(line, p) then
			fitting = fitting + 1
			if not from then text, from = line.text, line end
		end
	end
	return ns.FillThankYou(text, p), from, fitting
end

-- The emote --------------------------------------------------------------------

-- "/thank" in the game's language.
local function ThankCommand()
	for i = 1, MAXEMOTEINDEX or 0 do
		if _G["EMOTE" .. i .. "_TOKEN"] == "THANK" then return _G["EMOTE" .. i .. "_CMD1"] or "/thank" end
	end
	return "/thank"
end

local thanked = {}  -- player id -> when you last emoted at them or thanked them
local offeredAt = {} -- player id -> when the box last offered it
local awaited       -- the player id whose thank-you was just clicked
local awaitedKind   -- the kind of entry your own message comes back as; nil for the emote

-- The one you just thanked with the button, if this line of yours, of that kind, is it.
-- The game's line about its emote names them.
function ns.ThankedIn(kind, text)
	local p = ns.db.players[awaited or 0]
	if not p then return nil end
	if awaitedKind then return kind == awaitedKind and awaited or nil end
	return kind == "e" and text:find(p.name:match("^[^ %-]+"), 1, true) and awaited or nil
end

-- The box ----------------------------------------------------------------------

local STAYS = 30           -- seconds
local TOO_LATE = 5 * 60    -- seconds after which thanks would only puzzle them
local AGAIN = 10 * 60      -- seconds before someone is offered again
local MOST = 3             -- people waiting for their turn
local DONE = { b = "buffed you", u = "revived you", f = "gave you" }

local box
local queue = {}           -- { id, kind, text, at }; the first one is on screen
local trying = false

local ShowNext

-- Takes someone off, when they were thanked, or the first one.
local function Drop(id)
	for i = #queue, 1, -1 do
		if queue[i].id == id then table.remove(queue, i) end
	end
	ShowNext()
end

local function Clicked()
	local id, by = box.id, box.message and ns.THANK_BY[box.how]
	awaited, awaitedKind = id, by and by.kind
	if by then C_ChatInfo.SendChatMessage(box.message, by.chat, nil, box.how == "whisper" and box.to or nil) end
	C_Timer.After(3, function()
		if awaited ~= id then return end
		awaited = nil
		ns.db.stats.thanksFailed = ns.db.stats.thanksFailed + 1
		ns.Print("The game showed no thank-you for " .. ns.ColorName(id) .. ". " .. (by and by.failed or "They may be too far away."))
	end)
	Drop(id)
end

local function Build()
	box = Look.CreateBox("PlayerJournalThanks", 330, 84, -280)
	ns.thanksBox = box
	Look.Fill(box, "17150f", 0.96)
	Look.Border(box, 0, 2):Paint("b0813a")
	box.icon = Look.Picture(box, 28, "TOPLEFT", 12, -11)
	box.title = Look.Text(box, "GameFontHighlight")
	box.title:SetPoint("TOPLEFT", 48, -11)
	box.title:SetPoint("TOPRIGHT", -34, -11)
	box.text = Look.Text(box, "GameFontHighlightSmall")
	box.text:SetPoint("TOPLEFT", 48, -28)
	box.text:SetPoint("TOPRIGHT", -12, -28)
	box.says = Look.Text(box, "GameFontHighlightSmall", true)
	box.says:SetPoint("TOPLEFT", 12, -49)
	box.says:SetWidth(306)
	box.says:SetSpacing(2)
	local close = Look.Button(box, 20, 20, "x", function() Drop(box.id) end)
	close:SetPoint("TOPRIGHT", -8, -8)
	-- For the emote, the game runs this button's command as if you typed it. An addon may not
	-- show, hide or change such a button during a fight, so the box is only there outside of one.
	box.thank = Look.Button(box, 96, 24, Color(Look.GOLD, "Say thanks"), Clicked, "SecureActionButtonTemplate")
	box.thank:SetOn(true, "7c1a10", "b0813a")
	box.thank:SetPoint("BOTTOMLEFT", 12, 11)
	box.thank:RegisterForClicks("LeftButtonUp")
	box.thank:SetAttribute("useOnKeyDown", false)
	box.more = Look.Text(box, "GameFontHighlightSmall")
	box.more:SetPoint("LEFT", box.thank, "RIGHT", 12, 0)
end

-- Puts what the button sends in the box. What you read there is what is sent.
local function FillMessage(p)
	box.to, box.how, box.message = p.name, ns.db.thankYou.how, (ns.ThankYouFor(p))
	local by = ns.THANK_BY[box.how]
	box.says:SetText(box.message and Color(by.color, by.label .. ": " .. box.message) or "")
	box:SetHeight(84 + (box.message and math.ceil(box.says:GetStringHeight()) + 10 or 0))
	box.thank:SetAttribute("type", not box.message and "macro" or nil)
	box.thank:SetAttribute("macrotext", ThankCommand() .. " " .. p.name)
end

-- Your message changed, or what is known about `id` did: a box on screen follows.
function ns.UpdateThanks(id)
	if not box or not box:IsShown() or id and id ~= box.id or InCombatLockdown() then return end
	local p = ns.db.players[box.id]
	if p then FillMessage(p) end
end

-- Shows the first one. During a fight that has to wait, and so it does while you are dead.
function ShowNext()
	if InCombatLockdown() then return end
	while queue[1] and (not ns.db.players[queue[1].id] or GetTime() - queue[1].at > TOO_LATE) do table.remove(queue, 1) end
	local item = queue[1]
	if not item then
		if box then box:Hide() end
		return
	end
	if UnitIsDeadOrGhost("player") then
		if not trying then
			trying = true
			C_Timer.After(3, function()
				trying = false
				ShowNext()
			end)
		end
		return
	end
	if not box then Build() end
	local p = ns.db.players[item.id]
	box.id = item.id
	ns.FillIn(item.id)
	Look.SetClassIcon(box.icon, p)
	local what = item.kind == "f" and " " .. item.text:gsub("[%d,]+ ", "") or ""
	box.title:SetText(ns.ColorName(item.id) .. " " .. DONE[item.kind] .. what)
	box.text:SetText(Color(Look.GRAY, item.kind == "u" and "You were not in a group together" or item.text))
	box.more:SetText(Color(Look.GRAY, #queue > 1 and #queue - 1 .. " more after this" or "Goes away after " .. STAYS .. " seconds"))
	FillMessage(p)
	box:Show()
	local showing = {}
	box.showing = showing
	C_Timer.After(STAYS, function()
		if box.showing == showing and box:IsShown() and not InCombatLockdown() then Drop(item.id) end
	end)
end

-- The last moment at which the box may still be hidden.
ns.On("PLAYER_REGEN_DISABLED", function()
	if box then box:Hide() end
end)
ns.On("PLAYER_REGEN_ENABLED", function() ShowNext() end)

-- You emoted at someone or thanked them in a whisper.
function ns.Thanked(id)
	thanked[id] = GetTime()
	if awaited == id then
		awaited = nil
		ns.db.stats.thanksSent = ns.db.stats.thanksSent + 1
	end
	Drop(id)
end

function ns.OfferThanks(id, kind, text, at)
	if not ns.db.settings.thanks or thanked[id] and thanked[id] > at then return end
	for _, item in ipairs(queue) do
		if item.id == id then
			if item.kind == "b" and kind == "b" and not item.text:find(text, 1, true) then item.text = item.text .. ", " .. text end
			if kind == "f" then item.kind, item.text = kind, text end
			return ShowNext()
		end
	end
	if #queue >= MOST or offeredAt[id] and GetTime() - offeredAt[id] < AGAIN then return end
	offeredAt[id] = GetTime()
	queue[#queue + 1] = { id = id, kind = kind, text = text, at = at }
	ShowNext()
end
