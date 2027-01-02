--[[--------------------------------------------------------------------------
	Lattice :: Range

	How far away a unit is, in yards (#43).

	SOMEONE IN YOUR GROUP, IN THE OPEN WORLD: exact. The client gives their
	position there and nowhere else (GoodRange 0.13.0, GoodRange.lua:807).

	ANYONE ELSE: a pair, near and far. The client will only say whether a given
	item or spell would reach, so a ladder of things with known ranges is asked
	from the shortest up: the first that reaches is the far end, and the last
	that didn't is the near one. The method, and the item ids, are from
	LibRangeCheck-3.0 (MIT; Gnosis/Libs/LibRangeCheck-3.0.lua:389, :2115,
	:4004). You don't need to own the items.

	IN A FIGHT THE ITEM CHECK IS REFUSED ON ANYONE YOU CAN'T ATTACK (the same
	library, :61), so there only your spells are asked.

	THIS RUNS TEN TIMES A SECOND, SO IT HAS TO BE CHEAP. 2.8.0 asked the server
	for some seventy items at once, half of which WoW Forever doesn't have, and
	rebuilt everything as they landed. So: items from the original game only, one
	request at a time (the library's own pace, :4520), nothing rebuilt from an
	event, and the whole ladder walked only when the answer changes.
----------------------------------------------------------------------------]]

local ADDON, A = ...

local Range = {}
A.Range = Range

-- Past this a number is no use to anybody.
Range.MAX = 100

local ASK_GAP, ASK_TIMEOUT = 0.5, 10   -- seconds between items, and to wait for one
local SPELLS_GAP = 2                   -- seconds between readings of the spellbook

-- yards, then items to try in order. The original game's only: WoW Forever's
-- server answers "deleted" to every later one.
local ITEMS = {
	harm = {
		{ 5, 8149, 15826 }, { 10, 9606, 9618 }, { 15, 4559 }, { 20, 1191, 4388 },
		{ 25, 13289 }, { 30, 835, 1434 }, { 35, 18904, 1399 }, { 40, 4945, 8348 },
	},
	help = {
		{ 5, 8149, 15826 }, { 10, 17626, 17689 }, { 15, 1251, 2581 }, { 20, 21519, 12450 },
		{ 25, 13289 }, { 30, 1180, 954 }, { 35, 18904 }, { 40, 1713, 8346 },
	},
}

local have = { harm = {}, help = {} }   -- yards -> the item that answers for it
local queue = {}                        -- rungs still without one
for side, list in pairs(ITEMS) do
	for _, rung in ipairs(list) do
		queue[#queue + 1] = { side = side, rung = rung, try = 2 }
	end
end

local asked = {}
local waiting            -- the item the server has been asked for
local askAt = 0          -- not before this

local ladders            -- { harm = {...}, help = {...} }
local spells             -- { harm = {...}, help = {...} }, each { id, yards }
local spellsStale, spellsAt = true, 0
-- Where the last answer was: the ladder, and the rungs either side of the unit.
local last = {}

--- Take the items the client has, and ask for one it hasn't. True when the
--  ladders have something new to use.
local function NextItem()
	local now = GetTime()
	if now < askAt then return false end
	local found = false
	while queue[1] do
		local q = queue[1]
		local id = q.rung[q.try]
		if not id then
			table.remove(queue, 1)
		elseif C_Item.IsItemDataCachedByID(id) then
			have[q.side][q.rung[1]] = id
			found = true
			table.remove(queue, 1)
		elseif asked[id] or not C_Item.DoesItemExistByID(id) then
			q.try = q.try + 1
		else
			-- Set first: the answer can arrive inside the call.
			asked[id], waiting, askAt = true, id, now + ASK_TIMEOUT
			C_Item.RequestLoadItemDataByID(id)
			return found
		end
	end
	return found
end

--- Every spell in your spellbook. WoW Forever has only the C_SpellBook calls
--  and Classic Era only the flat ones.
local function KnownSpells()
	local out = {}
	if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines then
		local bank = Enum.SpellBookSpellBank.Player
		for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
			local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
			local first = info and info.itemIndexOffset or 0
			for i = first + 1, first + (info and info.numSpellBookItems or 0) do
				local item = C_SpellBook.GetSpellBookItemInfo(i, bank)
				if item and item.itemType == Enum.SpellBookItemType.Spell and item.spellID then
					out[#out + 1] = item.spellID
				end
			end
		end
	else
		for tab = 1, GetNumSpellTabs() do
			local _, _, offset, count = GetSpellTabInfo(tab)
			for i = offset + 1, offset + count do
				local kind, id = GetSpellBookItemInfo(i, "spell")
				if kind == "SPELL" and id then out[#out + 1] = id end
			end
		end
	end
	return out
end

A.KnownSpells = KnownSpells

local AUTO_ATTACK = 6603

--- Your ranged spells by who they go on, one per name and range, so the ranks
--  of a spell are one check. `short` and `long` are the ranges of the shortest
--  and the longest.
local function ReadSpells()
	spells = { harm = {}, help = {} }
	local seen = {}
	for _, id in ipairs(KnownSpells()) do
		local info = id ~= AUTO_ATTACK and C_Spell.GetSpellInfo(id)
		local far = info and math.floor(info.maxRange + 0.5) or 0
		local key = info and info.name .. far
		if far > 0 and far <= Range.MAX and not seen[key] then
			seen[key] = true
			for side, list in pairs(spells) do
				local fits
				if side == "harm" then fits = C_Spell.IsSpellHarmful(id)
				else fits = C_Spell.IsSpellHelpful(id) end
				if fits then
					list.short = math.min(list.short or far, far)
					list.long = math.max(list.long or far, far)
					-- One with a minimum range can't be asked: its "no" could
					-- mean too close.
					if info.minRange == 0 then list[#list + 1] = { id = id, yards = far } end
				end
			end
		end
	end
end

--- One ladder, shortest first: { yards, item, spells }.
local function Ladder(side)
	local at, out = {}, { short = spells[side].short, long = spells[side].long }
	local function rung(yards)
		if not at[yards] then
			at[yards] = { yards = yards, spells = {} }
			out[#out + 1] = at[yards]
		end
		return at[yards]
	end
	for yards, item in pairs(have[side]) do rung(yards).item = item end
	for _, spell in ipairs(spells[side]) do
		local r = rung(spell.yards)
		r.spells[#r.spells + 1] = spell.id
	end
	table.sort(out, function(a, b) return a.yards < b.yards end)
	return out
end

local function Refresh()
	local new = NextItem()
	local now = GetTime()
	if spellsStale and now >= spellsAt then
		spellsStale, spellsAt, new = false, now + SPELLS_GAP, true
		ReadSpells()
	end
	if new then
		ladders = { harm = Ladder("harm"), help = Ladder("help") }
		last.ladder = nil
	end
end

--- Does this rung reach? True, false, or nil when nothing on it can say; and
--  true after it when an item was what answered.
local function Reaches(rung, unit, useItems)
	if useItems and rung.item then
		local yes = C_Item.IsItemInRange(rung.item, unit)
		if not A.IsSecret(yes) and yes ~= nil then return yes, true end
	end
	for _, id in ipairs(rung.spells) do
		local yes = C_Spell.IsSpellInRange(id, unit)
		if not A.IsSecret(yes) and yes ~= nil then return yes end
	end
	return nil
end

--- Yards to someone whose position the client gives, or nil.
local function Exact(unit)
	if not UnitPosition then return nil end
	local y, x, _, map = UnitPosition(unit)
	if A.IsSecret(y, x, map) or not (y and x) then return nil end
	local py, px, _, mine = UnitPosition("player")
	if A.IsSecret(py, px, mine) or not (py and px) or map ~= mine then return nil end
	return math.sqrt((x - px) ^ 2 + (y - py) ^ 2)
end

--- Near and far, from the ladder.
local function Walk(ladder, unit, useItems)
	-- Still between the same two rungs? Two checks rather than all of them.
	if last.ladder == ladder and last.items == useItems then
		local near, far = last.near, last.far
		if (not near or Reaches(near, unit, useItems) == false)
			and (not far or Reaches(far, unit, useItems)) then
			return near and near.yards or 0, far and far.yards
		end
	end
	last.ladder = nil

	local near, silent
	for i, rung in ipairs(ladder) do
		local yes, byItem = Reaches(rung, unit, useItems)
		if yes then
			-- Both libraries read an item's nil as "out of reach". Here that is
			-- only believed when a longer item reaches and nothing said no
			-- outright, so something the items can't be used on isn't called
			-- far away.
			if near or i == 1 then
				last.ladder, last.items, last.near, last.far = ladder, useItems, near, rung
			end
			return near and near.yards or (byItem and silent) or 0, rung.yards
		end
		if yes == false then
			near = rung
		elseif useItems and rung.item then
			silent = rung.yards
		end
	end
	if near then
		last.ladder, last.items, last.near, last.far = ladder, useItems, near, nil
	end
	return near and near.yards
end

--- The unit is at least `near` yards away and at most `far`; the two are the
--  same when the distance is exact. `far` is nil when nothing reaches, and both
--  are nil when the client won't say at all.
--
--  Third, how much of what you can cast on them reaches that far: "all",
--  "some", "none", or nil when you have nothing with a range.
function Range:Of(unit)
	if not UnitExists(unit) then return nil end
	Refresh()
	local harm = UnitCanAttack("player", unit)
	if A.IsSecret(harm) then harm = false end
	local ladder = harm and ladders.harm or ladders.help

	local near, far
	local d = Exact(unit)
	if d then
		near = math.min(math.floor(d + 0.5), Range.MAX)
		far = near < Range.MAX and near or nil
	else
		near, far = Walk(ladder, unit, harm or not InCombatLockdown())
	end
	if not near or not ladder.long then return near, far end

	local out = near >= ladder.long
	if near == far then out = near > ladder.long end
	if out then return near, far, "none" end
	return near, far, far and far <= ladder.short and "all" or "some"
end

local function Respell() spellsStale = true end
A:RegisterEvent(Range, "SPELLS_CHANGED", Respell)
A:RegisterEvent(Range, "PLAYER_ENTERING_WORLD", Respell)
A:RegisterEvent(Range, "PLAYER_TARGET_CHANGED", function() last.ladder = nil end)
A:RegisterEvent(Range, "ITEM_DATA_LOAD_RESULT", function(_, _, id)
	if id == waiting then waiting, askAt = nil, GetTime() + ASK_GAP end
end)
