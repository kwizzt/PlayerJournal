-- Trades: what each side gave, and what was enchanted or unlocked.
local _, ns = ...
local Plain = ns.Plain

local trade

local function TradeSide(link, info, money)
	local out = {}
	for i = 1, 6 do
		local l = Plain(link(i))
		if l then
			local _, _, count = info(i)
			count = Plain(count) or 1
			out[#out + 1] = count > 1 and (l .. " x" .. count) or l
		end
	end
	money = Plain(money) or 0
	if money > 0 then out[#out + 1] = ns.Money(money) end
	return #out > 0 and table.concat(out, ", ") or nil
end

-- The slot that is not traded, where an item goes to be enchanted or unlocked. The
-- owner keeps the item, and what was done to it comes from the other side.
local WORK_SLOT = 7

local function Work(link, enchant, done, whose)
	local item = Plain(link(WORK_SLOT))
	if not item then return nil end
	enchant = Plain(enchant)
	if enchant then return done .. enchant .. " on " .. whose .. " " .. item end
	return "had " .. whose .. " " .. item .. " in the slot for enchanting and unlocking"
end

local function ReadTrade()
	local gave = TradeSide(GetTradePlayerItemLink, GetTradePlayerItemInfo, GetPlayerTradeMoney())
	local got = TradeSide(GetTradeTargetItemLink, GetTradeTargetItemInfo, GetTargetTradeMoney())
	local parts = {
		Work(GetTradePlayerItemLink, (select(5, GetTradePlayerItemInfo(WORK_SLOT))), "they put ", "your"),
	}
	parts[#parts + 1] = Work(GetTradeTargetItemLink, (select(6, GetTradeTargetItemInfo(WORK_SLOT))), "you put ", "their")
	-- Work without a payment is common, and "nothing" would only be in the way.
	local worked = #parts > 0
	if gave or not worked then parts[#parts + 1] = "gave " .. (gave or "nothing") end
	if got or not worked then parts[#parts + 1] = "received " .. (got or "nothing") end
	trade.text = ns.Capital(table.concat(parts, "; "))
end

ns.On("TRADE_SHOW", function()
	-- "npc" is the game's unit for whoever the open window belongs to.
	local id = ns.Snapshot("npc", "trade")
	trade = id and { id = id } or nil
end)

-- A change takes back both sides' yes, so what was there at the last yes is the deal.
ns.On("TRADE_ACCEPT_UPDATE", function(_, mine, theirs)
	if trade and (mine == 1 or theirs == 1) then ReadTrade() end
end)

ns.On("UI_INFO_MESSAGE", function(_, _, msg)
	if not trade or Plain(msg) ~= ERR_TRADE_COMPLETE then return end
	local p = ns.db.players[trade.id] or {} -- deleted meanwhile
	local water, food = p.water or 0, p.food or 0
	ns.Log("t", trade.id, trade.text or "Traded")
	water, food = (p.water or 0) - water, (p.food or 0) - food
	local got = ns.AmountsText({ water = water > 0 and water or nil, food = food > 0 and food or nil })
	if got then ns.OfferThanks(trade.id, "f", got, GetTime()) end
	trade = nil
end)
