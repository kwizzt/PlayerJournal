-- Mail to and from other players.
local _, ns = ...
local Plain, isSecret = ns.Plain, ns.isSecret

local function MailExtras(items, money, cod)
	local out = {}
	if items and items > 0 then out[#out + 1] = ns.Count(items, "item") end
	if money and money > 0 then out[#out + 1] = ns.Money(money) end
	if cod and cod > 0 then out[#out + 1] = "COD " .. ns.Money(cod) end
	return #out > 0 and " (" .. table.concat(out, ", ") .. ")" or ""
end

-- What a subject is remembered by, so that mail that was not saved, or was deleted, leaves
-- no words behind. Records from older versions have the subject itself.
local function Sum(text)
	local sum = #text
	for i = 1, #text do sum = (sum * 31 + text:byte(i)) % 2 ^ 32 end
	return sum
end
function ns.MailKey(m) return m.h or Sum(m.s) end

-- Mails carry no id. The expiry date tells two with the same sender and subject
-- apart; it can only get shorter, when the mail is read.
local function FindMail(mails, id, key, expiry, taken)
	for _, m in ipairs(mails) do
		if not taken[m] and m.p == id and ns.MailKey(m) == key and expiry <= m.x + 600 then
			taken[m] = true
			return m
		end
	end
end

local function ReadBody(index, m)
	if m.b or not m.r or not ns.db.settings.words then return end
	-- Only for the mail that is open: asking for a body marks the mail as read.
	local body = Plain((GetInboxText(index)))
	if not body then return end
	m.b = true
	local row = m.r .. ns.Escape("\n" .. body)
	if ns.ReplaceRow(m.r, row) then m.r = row end
end

local function ScanInbox()
	if not InboxFrame or not InboxFrame:IsVisible() then return end
	local all = ns.db.mail
	local mails = all[ns.charId] or {}
	all[ns.charId] = mails
	local now = time()
	for i = #mails, 1, -1 do
		if mails[i].x < now - 86400 then table.remove(mails, i) end
	end
	local taken = {}
	for i = 1, (GetInboxNumItems()) do
		local _, _, sender, subject, money, cod, daysLeft, items, _, returned, _, canReply, isGM = GetInboxHeaderInfo(i)
		-- Auctions, vendors and system mail cannot be replied to.
		local name = canReply and not isGM and not returned and ns.CanonName(sender)
		subject = Plain(subject) or "(no subject)"
		local key = Sum(subject)
		local expiry = math.floor(now + (daysLeft or 30) * 86400)
		-- Mail that was saved with a profile you deleted since goes by the name, and stays gone.
		local gone = name and FindMail(mails, name, key, expiry, taken)
		local id = name and not gone and ns.GetPlayer(name, nil, "mail")
		if id then
			local m = FindMail(mails, id, key, expiry, taken)
			if not m then
				m = { p = id, h = key, x = expiry }
				ns.Touch(id, nil, true)
				m.r = ns.LogWords("m", id, subject .. MailExtras(Plain(items), Plain(money), Plain(cod)))
				mails[#mails + 1] = m
				taken[m] = true
			end
			if InboxFrame.openMailID == i and OpenMailFrame and OpenMailFrame:IsVisible() then
				ReadBody(i, m)
			end
		end
	end
end

local scanSoon = ns.Throttle(0.3, ScanInbox)
ns.On("MAIL_INBOX_UPDATE", scanSoon)

local outgoing

local function OnSendMail(name, subject, body)
	if isSecret(name) or type(name) ~= "string" then return end
	local items = 0
	for i = 1, (ATTACHMENTS_MAX_SEND or 12) do
		if Plain((GetSendMailItem(i))) then items = items + 1 end
	end
	outgoing = {
		name = name, items = items, money = Plain(GetSendMailMoney()), cod = Plain(GetSendMailCOD()),
		subject = Plain(subject) or "(no subject)", body = Plain(body),
	}
end

ns.On("MAIL_SEND_SUCCESS", function()
	local o = outgoing
	outgoing = nil
	if not o then return end
	local name = ns.CanonName(strtrim(o.name))
	if not name or ns.IsMine(name) then return end
	local id = ns.FindPlayerTyped(name) or ns.GetPlayer(name, nil, "mail")
	if id then
		ns.Touch(id, nil, true)
		ns.LogWords("M", id, o.subject .. MailExtras(o.items, o.money, o.cod) .. (o.body and "\n" .. o.body or ""))
	end
end)
ns.On("MAIL_FAILED", function() outgoing = nil end)

ns.On("PLAYER_LOGIN", function()
	if SendMail then hooksecurefunc("SendMail", OnSendMail) end
	if InboxFrame_OnClick then hooksecurefunc("InboxFrame_OnClick", scanSoon) end
end)
