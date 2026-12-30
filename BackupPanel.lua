-- The window to copy the journal out and to bring one back, see Backup.lua.
local _, ns = ...
local Look, ui = ns.Look, ns.ui
local Color = Look.Color

local WIDTH, HEIGHT = 520, 336
local INNER = WIDTH - 24

local panel
local pages = {} -- by name; one is shown at a time

local function Text(parent, font, y, text, color)
	local line = Look.Text(parent, font, true)
	line:SetPoint("TOPLEFT", 0, y)
	line:SetWidth(INNER)
	line:SetSpacing(3)
	line:SetText(color and Color(color, text) or text)
	return line
end

local function Button(parent, width, text, onClick, isMain)
	local b = Look.Button(parent, width, 25, isMain and Color(Look.GOLD, text) or text, onClick)
	if isMain then b:SetOn(true, "7c1a10", "b0813a") end
	return b
end

local function Page(name, title)
	local page = CreateFrame("Frame", nil, panel)
	page:SetPoint("TOPLEFT", 12, -42)
	page:SetPoint("BOTTOMRIGHT", -12, 12)
	page:Hide()
	page.title = title
	pages[name] = page
	return page
end

local function Show(name)
	for key, page in pairs(pages) do page:SetShown(key == name) end
	panel.title:SetText(pages[name].title)
	if pages[name].Open then pages[name]:Open() end
end

-- The game stands still while a large journal is read or written, which nobody wants in a fight.
local function Busy()
	if not InCombatLockdown() then return false end
	ns.Print("Not during a fight. Try again when it is over.")
	return true
end

-- Says that it is at work before it is: the game draws nothing while an addon runs.
local function Work(line, fn)
	line:SetText(Color(Look.GRAY, "One moment..."))
	C_Timer.After(0.05, fn)
end

local function People(n) return ns.Count(n, "person", "people") end
local function Entries(n) return ns.Count(n, "entry", "entries") end

local function CountPeople()
	local n = 0
	for _ in pairs(ns.db.players) do n = n + 1 end
	return n
end

-- A box for a long text. It is made for copying and pasting, not for typing.
local function CreateTextBox(page, y, height)
	local box = CreateFrame("ScrollFrame", nil, page, "InputScrollFrameTemplate")
	box:SetPoint("TOPLEFT", 6, y - 5)
	box:SetSize(INNER - 12, height)
	box.CharCount:Hide()
	box.EditBox:SetWidth(INNER - 32)
	box.EditBox:SetFontObject("GameFontHighlightSmall")
	return box
end

-- The start ----------------------------------------------------------------------------

local function BuildStart()
	local page = Page("start", "Back up or import")
	Text(page, "GameFontNormal", 0, "Copy your journal")
	Text(page, "GameFontHighlightSmall", -18, "People, notes, runs, paths and saved messages as one long text. Keep it in a text file, or take it to another computer.", Look.GRAY)
	page.copy = Button(page, 170, "Copy my journal", function() if not Busy() then Show("copy") end end, true)
	page.copy:SetPoint("TOPLEFT", 0, -52)
	Text(page, "GameFontNormal", -98, "Bring a journal back")
	Text(page, "GameFontHighlightSmall", -116, "Paste a backup to add it to this journal. Nothing you have here is deleted or replaced. You see what is in it before you decide.", Look.GRAY)
	page.import = Button(page, 170, "Import a backup", function() if not Busy() then Show("paste") end end)
	page.import:SetPoint("TOPLEFT", 0, -150)
	function page.import:Block(blocked)
		self:SetEnabled(not blocked)
		self.text:SetText(blocked and Color("8f887a", "Import a backup") or "Import a backup")
	end
	page.before = Text(page, "GameFontHighlightSmall", -194, "")
	page.undo = Button(page, 170, "", function()
		ns.db.undo = not ns.db.undo or nil
		page:Open()
	end)
	page.undo:SetPoint("BOTTOMLEFT")
	page.last = Look.Text(page, "GameFontHighlightSmall")
	page.last:SetPoint("LEFT", page.undo, "RIGHT", 12, 0)
	function page:Open()
		local before, undo = ns.db.before, ns.db.undo
		self.undo:SetShown(before ~= nil and not before.failed) -- half an import is not worth keeping
		self.import:Block(undo)
		self.last:SetText("")
		if not before then return self.before:SetText("") end
		self.before:SetText(undo and Color(Look.UNANSWERED.ink, "Type /reload now to undo the import. The journal then goes back to how it was at " .. ns.When(before.time)
			.. ", without what was saved since.")
			or Color(Look.GRAY, "Last import: " .. ns.When(before.time) .. ". You can undo it for a week. The journal then goes back to how it was before, and what was saved since is lost."))
		self.undo.text:SetText(undo and "Keep the import" or "Undo the import")
	end
end

-- Copying ------------------------------------------------------------------------------

local function BuildCopy()
	local page = Page("copy", "Copy your journal")
	page.about = Text(page, "GameFontHighlightSmall", 0, "")
	local box = CreateTextBox(page, -42, 126)
	page.box = box
	local edit = box.EditBox
	edit:SetMaxLetters(0)
	page.hint = Text(page, "GameFontHighlightSmall", -188, "")
	page.next = Button(page, 130, "", function() page:ShowPart(page.part % #page.parts + 1) end, true)
	page.next:SetPoint("BOTTOMLEFT")
	page.back = Button(page, 80, "Back", function() Show("start") end)
	page.back:SetPoint("BOTTOMRIGHT")

	-- What is typed into it does not stay, and a click selects all of it again.
	local function Select()
		edit:SetFocus()
		edit:HighlightText()
	end
	edit:HookScript("OnTextChanged", function(_, byUser)
		if not byUser or not page.parts then return end
		edit:SetText(page.parts[page.part])
		Select()
	end)
	edit:HookScript("OnMouseUp", Select)

	function page:ShowPart(i)
		self.part = i
		local many = #self.parts > 1
		edit:SetText(self.parts[i])
		Select()
		self.hint:SetText(Color(Look.ANSWERED.ink, (many and "Part " .. i .. " of " .. #self.parts .. " is" or "The whole text is") .. " selected. Press "
			.. (IsMacClient() and "Cmd+C" or "Ctrl+C") .. ", then paste it into a text file and save that."
			.. (many and " Do this for every part. They can all go into the same file." or "")))
		self.next:SetShown(many)
		self.next.text:SetText(Color(Look.GOLD, "Show part " .. i % #self.parts + 1))
	end
	function page:Open()
		self.parts = nil
		edit:SetText("")
		self.about:SetText("")
		self.next:Hide()
		Work(self.hint, function()
			local parts = ns.MakeBackup()
			local size = 0
			for _, part in ipairs(parts) do size = size + #part end
			self.parts = parts
			self.about:SetText(Color(Look.TEXT, People(CountPeople()) .. ", " .. Entries(ns.CountEntries()) .. ", " .. ns.Number(math.ceil(size / 1024)) .. " KB. ")
				.. Color(Look.GRAY, "Anyone who has the text can read all of it, including your notes and saved messages. Don't post it anywhere."))
			if self:IsVisible() then self:ShowPart(1) end
		end)
	end
end

-- Pasting --------------------------------------------------------------------------------

local function BuildPaste()
	local page = Page("paste", "Import a backup")
	page.about = Text(page, "GameFontHighlightSmall", 0, "Copy the whole text of your backup, click into the box and press "
		.. (IsMacClient() and "Cmd+V" or "Ctrl+V") .. ". If it has several parts, paste them one after another or all at once.", Look.GRAY)
	local box = CreateTextBox(page, -38, 40)
	page.box = box
	local edit = box.EditBox
	page.status = Text(page, "GameFontHighlight", -100, "")
	page.add = Button(page, 170, "Add to my journal", function()
		if Busy() then return end
		page.add:Hide()
		Work(page.status, function()
			pages.done.result = ns.ImportBackup(page.backup)
			page.backup = nil
			ns.JournalChanged()
			Show("done")
		end)
	end, true)
	page.add:SetPoint("BOTTOMLEFT")
	page.back = Button(page, 80, "Back", function() Show("start") end)
	page.back:SetPoint("BOTTOMRIGHT")

	local found
	local function Good(text) page.status:SetText(Color(Look.ANSWERED.ink, text)) end
	local function Bad(text) page.status:SetText(Color(Look.UNANSWERED.ink, text)) end

	local function Preview(backup)
		local new, known, yours = ns.CompareBackup(backup)
		page.backup = backup
		page.add:Show()
		page.status:SetText(Color(Look.TEXT, "A backup of " .. ns.When(backup.time) .. ", made on " .. backup.by .. ": " .. People(new + known) .. ", " .. Entries(#backup.rows) .. ".")
			.. "\n\n" .. (new == 0 and "Everyone in it is in this journal already." or People(new) .. " " .. (new == 1 and "is" or "are") .. " not in this journal yet"
				.. (known > 0 and ", " .. ns.Number(known) .. " already " .. (known == 1 and "is" or "are") or "") .. ". People you deleted since come back.")
			.. " Tags, favorites and notes you removed since come back too."
			.. (yours and "" or "\n\n" .. Color(Look.MARK.avoid.hex, "None of its characters is one you have played here. Only add it if the backup is yours: its characters will count as your own.")))
	end

	local function Take(text)
		page.backup = nil
		page.add:Hide()
		local parts, problem = ns.ReadParts(text, found)
		if not parts then return Bad(problem) end
		found = parts
		local missing = ns.MissingParts(found)
		if missing then return Good(ns.Count(found.n, "part") .. " of " .. found.count .. " read. Now paste " .. missing .. ".") end
		local backup
		backup, problem = ns.OpenBackup(found)
		found = nil
		if backup then Preview(backup) else Bad(problem) end
	end

	-- A paste arrives letter by letter. The box itself takes only the first few, because
	-- showing hundreds of thousands would make the game stand still.
	local letters, n, at
	local function Clear()
		edit:SetText("")
		edit:ClearFocus()
	end
	local function Arrived()
		edit:SetScript("OnUpdate", nil)
		local text = table.concat(letters)
		letters = nil
		Clear()
		Work(page.status, function() Take(text) end)
	end
	edit:SetMaxLetters(0)
	edit:SetMaxBytes(2500)
	edit:HookScript("OnChar", function(_, letter)
		if not letters or at ~= GetTime() then
			letters, n, at = {}, 0, GetTime()
			edit:SetScript("OnUpdate", Arrived)
		end
		n = n + 1
		letters[n] = letter
	end)
	function page:Open()
		found, self.backup = nil, nil
		self.status:SetText("")
		self.add:Hide()
		edit:SetText("")
		edit:SetFocus()
	end
end

-- Afterwards --------------------------------------------------------------------------------

local function BuildDone()
	local page = Page("done", "Import a backup")
	page.text = Text(page, "GameFontHighlight", 0, "")
	page.back = Button(page, 80, "Back", function() Show("start") end)
	page.back:SetPoint("BOTTOMRIGHT")
	function page:Open()
		local r = self.result
		if not r then
			self.text:SetText(Color(Look.UNANSWERED.ink, "Something went wrong halfway. Type /reload now: your journal then goes back to how it was before the import. The backup itself is unharmed."))
			return
		end
		local lines = {}
		local function Add(text) lines[#lines + 1] = text end
		if r.people + r.entries + r.runs == 0 then
			Add(Color(Look.ANSWERED.ink, "Done. Everyone and every entry in the backup was here already."))
		else
			Add(Color(Look.ANSWERED.ink, "Added: " .. People(r.people) .. ", " .. Entries(r.entries) .. " and " .. ns.Count(r.runs, "shared run") .. "."))
		end
		if r.options then Add("Your options came along too.") end
		if r.words and not ns.db.settings.words then Add("The backup has messages in it. New ones are still not saved: \"What people say\" is off under Options.") end
		if r.notesJoined > 0 then Add(ns.Count(r.notesJoined, "note") .. " differed. Both texts are now in the note, yours first.") end
		if #r.notesLeft > 0 then
			local names = table.concat(r.notesLeft, ", ", 1, math.min(5, #r.notesLeft)) .. (#r.notesLeft > 5 and " and " .. #r.notesLeft - 5 .. " more" or "")
			Add("The notes on these people are too long to join, so yours stayed and the one in the backup was not added: " .. names .. ".")
		end
		if r.unreadable > 0 then Add(Entries(r.unreadable) .. " in the backup could not be read and " .. (r.unreadable == 1 and "was" or "were") .. " left out.") end
		Add(Color(Look.GRAY, "The game saves this when you log out or type /reload. You can undo the import for a week, on the page before this one."))
		self.text:SetText(table.concat(lines, "\n\n"))
	end
end

-- Opening ------------------------------------------------------------------------------------

local function Build()
	panel = Look.CreateBox("PlayerJournalBackup", WIDTH, HEIGHT, -120)
	ns.backupPanel, panel.pages = panel, pages
	Look.Fill(panel, "191714", 0.97)
	Look.Border(panel, 0, 2):Paint("8a6a3a")
	panel.title = Look.Text(panel, "GameFontNormalLarge")
	panel.title:SetPoint("TOPLEFT", 12, -14)
	local close = Look.Button(panel, 20, 20, "x", function() panel:Hide() end)
	close:SetPoint("TOPRIGHT", -8, -8)
	table.insert(UISpecialFrames, "PlayerJournalBackup") -- closes with Escape
	BuildStart()
	BuildCopy()
	BuildPaste()
	BuildDone()
end

function ns.ShowBackup()
	if not panel then Build() end
	panel:Show()
	panel:Raise()
	Show("start")
end
