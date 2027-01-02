-- The Options page: opens over the tab, goes back to it, and every option works and keeps its value.
local n = 0
local function eq(a, b, what) n = n + 1 if a ~= b then error(("FAIL %s: got %s, want %s"):format(what, tostring(a), tostring(b)), 2) end end
local function has(text, part, what) n = n + 1 if not text:find(part, 1, true) then error(("FAIL %s: no %q in: %s"):format(what, part, text), 2) end end
local function Boot(login) W.events, W.timers = {}, {} Load("", FILES, SRC) Fire("PLAYER_LOGIN") Fire("PLAYER_ENTERING_WORLD", login, not login) Advance(3) end
local function Click(b) if not b.IsEnabled or b:IsEnabled() then b.__scripts.OnClick(b, "LeftButton") end end
W.units.player = {"Hero", "Bright", "Player-1-ME", "PRIEST", "Human", "Alliance", 24}
W.units.target = {"Roland", "Ironvale", "Player-1-A", "WARRIOR", "Human", "Alliance", 24}
local selected PanelTemplates_SetTab = function(_, i) selected = i end

Boot(true) local ui = NS.ui PlayerJournal_Toggle() local page = ui.options
local function Shown() local out for i, p in ipairs(ui.pages) do if p:IsShown() then eq(out, nil, "one page at a time") out = i end end return out end
eq(page:IsShown(), false, "closed at first") eq(Shown(), 1, "on People")

-- In and out: the gear, the button, a tab, and closing the window.
Click(ui.gear) eq(page:IsShown(), true, "the gear opens it") eq(Shown(), nil, "in place of the tab") eq(selected, 0, "no tab is lit") eq(page.back.text.__text, "Back to People", "says where back is")
ui.gear.__scripts.OnEnter(ui.gear) eq(GameTooltip.lines[1], "Back to People", "so does the gear") Click(ui.gear) eq(page:IsShown(), false, "the gear closes it") eq(Shown(), 1, "back on People") eq(selected, 1, "lit again")
ui.gear.__scripts.OnEnter(ui.gear) eq(GameTooltip.lines[1], "Options", "the gear's name")
for i, tab in ipairs(ui.frame.Tabs) do Click(tab) Advance(1) Click(ui.gear) eq(page.back.text.__text, "Back to " .. tab.__text, "from each tab") Click(page.back) Advance(1) eq(Shown(), i, "and back to it") eq(selected, i, "lit") end
Click(ui.frame.Tabs[3]) Click(ui.gear) Click(ui.frame.Tabs[3]) eq(Shown(), 3, "the tab it came from works too") Click(ui.gear) Click(ui.frame.Tabs[2]) eq(Shown(), 2, "and any other") eq(page:IsShown(), false, "closed by it")
Click(ui.gear) PlayerJournal_Toggle() PlayerJournal_Toggle() eq(page:IsShown(), false, "the journal opens on its tab") eq(Shown(), 2, "the last one")
Click(ui.frame.Tabs[2]) Advance(1) local filled = 0 local fill = ui.search.list.Fill ui.search.list.Fill = function(...) filled = filled + 1 return fill(...) end Click(ui.gear) eq(ui.gear.lit:IsShown(), true, "the gear is lit") Click(page.back) Advance(1) eq(filled, 0, "the results stay where they were scrolled to") eq(ui.gear.lit:IsShown(), false, "and dark") Click(ui.frame.Tabs[1]) Click(ui.frame.Tabs[2]) Advance(1) eq(filled, 1, "another tab still brings it up to date")
-- What opens a profile leaves the page, also the key for the person already open.
local id = NS.Snapshot("target", "target") NS.OpenPerson(id) Click(ui.gear) NS.PersonChanged() PlayerJournal_OpenTarget() eq(ui.frame:IsShown(), true, "the key does not close it") eq(page:IsShown(), false, "it leaves the options") eq(Shown(), 1, "for the profile") eq(ui.personId, id, "of them")
Click(ui.gear) Click(page.back) eq(ui.personId, id, "the profile is still open") Click(ui.gear) NS.OpenPerson(id) eq(Shown(), 1, "a link too")

-- Every option of the saved data has a row and works; nothing else changes with it.
local settings, on = NS.db.settings, {} for k, v in pairs(settings) do if type(v) == "boolean" and k ~= "meterHint" and k ~= "roomyHover" then on[k] = v end end
Click(ui.gear) local rows = 0
for key, row in pairs(page.rows) do rows = rows + 1 eq(type(on[key]), "boolean", key .. " exists") eq(row.box:GetChecked(), on[key], key .. " shows its state") assert(#row.label.__text > 5 and #row.text.__text > 10)
 Click(row) eq(settings[key], not on[key], key .. " switches") eq(row.box:GetChecked(), not on[key], key .. " is seen") for k, v in pairs(on) do if k ~= key then eq(settings[k], v, k .. " untouched by " .. key) end end Click(row) eq(settings[key], on[key], key .. " and back") end
local all = 0 for key in pairs(on) do all = all + 1 end eq(rows, all, "all of them are there") eq(rows, 22, "twenty-two")

-- The sections: one word each, one open at a time, and it stays open until you leave the game.
do local names, seen = {}, {} for i, entry in ipairs(page.entries) do Click(entry) names[i] = NS.Plain(entry.text.__text):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") eq(names[i]:find("%W"), nil, "a single word")
  for j, section in ipairs(page.sections) do eq(section:IsShown(), i == j, "only its own section") end
  for key, row in pairs(page.rows) do if row:IsVisible() then eq(seen[key], nil, key .. " once") seen[key] = true end end
  eq(page.sections[i].used <= 515, true, names[i] .. " fits") end
 eq(table.concat(names, " "), "Profiles Saving Display Alerts Favors Journal", "the names") for key in pairs(page.rows) do eq(seen[key], true, key .. " is in a section") end
 Click(page.entries[4]) Click(page.back) Click(ui.gear) eq(page.sections[4]:IsShown(), true, "the last one again") Click(page.entries[1]) end
-- What is chosen on the pages behind it, and the way there and back.
do local own, thanks, ask = NS.db.thankYou, page.rows.thanks, page.rows.askButton has(thanks.now.__text, "/thank emote", "the usual") has(ask.now.__text, "asks for 40 water and 20 food.", "the usual amounts")
 Click(thanks.button) own.text = "Thanks {name}!" Click(page.thankYou.back) eq(page.main:IsShown(), true, "back") has(thanks.now.__text, "Whisper: Thanks {name}!", "the new message") own.byWho = true page:Refresh() has(thanks.now.__text, "by class", "several") own.byWho, own.text = false, ""
 Click(ask.button) eq(page.ask:IsShown(), true, "the amounts") eq(page.ask.back.text.__text, "Back to Options", "says where") NS.SetAskMode("food") Click(page.ask.back) eq(page.main:IsShown(), true, "the options again") has(ask.now.__text, "asks for 20 food.", "only food") NS.SetAskAmount("food", 0) page:Refresh() has(ask.now.__text, "asks for nothing.", "nothing") NS.SetAskAmount("food", nil) NS.SetAskMode(nil)
 NS.OpenAskPage() eq(page.ask.back.text.__text, "Back to the journal", "from elsewhere") Click(page.ask.back) eq(page:IsShown(), false, "leaves the options") Click(ui.gear) end

-- The sound needs the warning: gray without it, and its own value stays.
local sound = page.rows.warnSound Click(page.rows.warn) eq(sound:IsEnabled(), false, "gray") eq(sound.box:IsEnabled(), false, "its box too") eq(sound.box:GetChecked(), true, "still ticked") has(sound.text.__text, "which is off", "says why") Click(sound) eq(settings.warnSound, true, "no click") Click(page.rows.warn) eq(sound:IsEnabled(), true, "usable again") has(sound.text.__text, "Played once", "its own words")
-- The debug switch starts and stops it.
Click(page.rows.debug) eq(NS.debugPanel:IsShown(), true, "the panel opens") eq(ui.debugButton:IsShown(), true, "and its button") Click(page.rows.debug) eq(NS.db.debug, nil, "the log is gone")
-- Automatic tags are gone from the list on the way back.
W.friends = {{name = "Roland Ironvale", guid = "Player-1-A"}} C_FriendList.ShowFriends() Advance(3) eq(NS.TagOf(id), "friend", "tagged by itself") local signs = 0 Click(page.back) Advance(1) for _, r in ipairs(ui.peopleList.__rows) do for _, part in ipairs(r.__kids) do if tostring(part.__text):find("groupfinder-icon-friend", 1, true) then signs = signs + 1 end end end eq(signs, 1, "with its sign") Click(ui.gear) Click(page.rows.autoTag) Click(page.back) Advance(1) for _, r in ipairs(ui.peopleList.__rows) do for _, part in ipairs(r.__kids) do eq(tostring(part.__text):find("groupfinder-icon-friend", 1, true), nil, "no sign in the list") end end
-- Choices last, also ones from before the page.
settings.nearby, settings.recap = true, false Boot(false) PlayerJournal_Toggle() Click(NS.ui.gear) eq(NS.ui.options.rows.nearby.box:GetChecked(), true, "kept on") eq(NS.ui.options.rows.recap.box:GetChecked(), false, "kept off") eq(NS.ui.options.rows.autoTag.box:GetChecked(), false, "kept off too")
-- A font so wide that the texts would leave the window: the section shrinks to fit.
do local p = NS.ui.options for i, section in ipairs(p.sections) do Click(p.entries[i]) eq(section.__scale, 1, "full size") end
 for _, row in pairs(p.rows) do row.text.GetStringHeight = function() return 90 end end for i, section in ipairs(p.sections) do Click(p.entries[i]) eq(section.__scale <= 1 and section.used * section.__scale <= 515.01, true, "fits") end eq(p.sections[2].__scale < 0.9, true, "smaller") end
-- Letters are drawn in whole pixels, so at another size a text can take more lines: the rows have room for those.
do Boot(true) PlayerJournal_Toggle() Click(NS.ui.gear) local p = NS.ui.options local section, wide = p.sections[2], 1 Click(p.entries[2])
 for _, row in pairs(p.rows) do row.text.GetStringHeight = function() return (section.__scale < 1 and 72 or 60) * wide end end
 local function Fits(what) local sum = 38 for _, key in ipairs({"words", "general", "guild", "buffs", "lootAll", "paths"}) do local row = p.rows[key] eq(row.__h >= 9 + 12 + 3 + row.text:GetStringHeight() + 9, true, key .. " in its row " .. what) sum = sum + row.__h end eq(sum * section.__scale <= 515, true, "all in the box " .. what) end
 p:Refresh() eq(section.__scale < 1, true, "it shrinks") Fits("at once") Click(p.entries[1]) Click(p.entries[2]) Fits("after another section")
 wide = 1.5 Fire("UI_SCALE_CHANGED") Advance(0.1) Fits("at another UI scale") wide = 2 Fire("DISPLAY_SIZE_CHANGED") Advance(0.1) Fits("at another window size") PlayerJournal_Toggle() end
-- From the game's own Options, before the journal was ever opened in this session, and in a fight.
W.categories = {} Boot(true) eq(NS.ui.frame, nil, "not opened yet") eq(#W.categories, 1, "one entry") eq(W.categories[1].name, "Player Journal", "its name") local entry = W.categories[1].frame eq(entry:IsShown(), false, "hidden until the game shows it")
Click(entry.open) ui = NS.ui eq(ui.frame:IsShown(), true, "opens the journal") eq(ui.options:IsShown(), true, "on Options") eq(W.front, ui.frame, "in front") eq(SettingsPanel:IsShown(), false, "and the game's window goes") eq(ui.options.back.text.__text, "Back to People", "a way on")
Click(entry.open) eq(ui.options:IsShown(), true, "again: still there") Click(ui.options.back) eq(ui.pages[1]:IsShown(), true, "back to People") Click(ui.frame.Tabs[6]) Click(entry.open) eq(ui.options:IsShown(), true, "over an open journal") eq(ui.options.back.text.__text, "Back to Stats", "back to that tab")
PlayerJournal_Toggle()
SettingsPanel:Show() W.combat = true Click(entry.open) eq(ui.options:IsShown(), true, "in a fight too") eq(SettingsPanel:IsShown(), true, "with the game's window behind it") W.combat = false W.unapplied = true Click(entry.open) eq(SettingsPanel:IsShown(), true, "changes there are not lost") W.unapplied = false
Click(ui.options.rows.debug) eq(W.front, NS.debugPanel, "the debug panel comes in front") Click(ui.options.rows.debug)
print(n .. " checks passed (options page)")
