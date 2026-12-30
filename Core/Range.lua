--[[--------------------------------------------------------------------------
	Lattice :: Range

	How far away a unit is, in yards (#43).

	SOMEONE IN YOUR GROUP, IN THE OPEN WORLD: exact. The client gives their
	position there and nowhere else (GoodRange 0.13.0, GoodRange.lua:807).

	ANYONE ELSE: a pair, near and far. The client will only say whether a given
	item or spell would reach, so a ladder of things with known ranges is asked
	from the shortest up: the first that reaches is the far end, and the last
	that didn't is the near one. The method, and the item ids, are from
	LibRangeCheck-3.0 (MIT; Plater/libs/LibRangeCheck-3.0.lua:2113, :4004). You
	don't need to own the items.

	IN A FIGHT THE ITEM CHECK IS REFUSED ON ANYONE YOU CAN'T ATTACK (the same
	library, :61), so there only your spells are asked.
----------------------------------------------------------------------------]]

local ADDON, A = ...

local Range = {}
A.Range = Range

-- Past this a number is no use to anybody.
Range.MAX = 100

-- yards -> items. The first the client has is used, and a rung with none is
-- left out: many of these are from later games, which WoW Forever may or may
-- not have (the same fallback as GoodRange.lua:100).
local HARM = {
	[3]   = { 42732, 200469 },
	[5]   = { 8149, 15826, 16308, 17117 },
	[7]   = { 61323, 62899, 63350 },
	[8]   = { 33278, 34368, 35943, 37932 },
	[10]  = { 9606, 9618, 9619, 17626 },
	[15]  = { 30651, 30652, 30653, 30654 },
	[20]  = { 1191, 4388, 10645, 13892 },
	[25]  = { 13289, 24268, 31463 },
	[30]  = { 835, 1404, 1434, 5079 },
	[35]  = { 18904, 24269, 24501 },
	[40]  = { 4945, 8348, 28767 },
	[45]  = { 23836, 28369, 32698 },
	[60]  = { 32825, 34111, 34121 },
	[80]  = { 35278, 35506, 42769 },
	[100] = { 33119, 41058, 44212 },
}
local HELP = {
	[3]   = { 42732, 200469 },
	[5]   = { 1970, 8149, 15826, 16991 },
	[7]   = { 61323, 62899, 63350 },
	[8]   = { 33278, 34368, 35943, 37932 },
	[10]  = { 17626, 17689, 21267 },
	[15]  = { 1251, 2581, 3530, 3531 },
	[20]  = { 17757, 21519, 22473 },
	[25]  = { 13289, 31463, 34979 },
	[30]  = { 954, 955, 1180, 1181 },
	[35]  = { 18904, 24501, 35121 },
	[40]  = { 1713, 5323, 8346 },
	[45]  = { 28369, 32698, 34691 },
	[60]  = { 32825, 34111, 34121 },
	[80]  = { 35278, 35506, 42769 },
	[100] = { 41058, 44212 },
}

local ladders        -- { harm = {...}, help = {...} }
local stale = true   -- they need building; a flag, because an item can load mid-build
local asked = {}     -- item -> true once the client has been asked to load it

--- The first of these the client has loaded. The rest are asked for, and one
--  that arrives rebuilds the ladders.
local function PickItem(ids)
	for _, id in ipairs(ids) do
		if C_Item.IsItemDataCachedByID(id) then return id end
		if not asked[id] then
			asked[id] = true
			C_Item.RequestLoadItemDataByID(id)
		end
	end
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

--- One ladder, shortest first: { yards, item, spells }.
local function Ladder(items, spells)
	local at, out = {}, {}
	local function rung(yards)
		if not at[yards] then
			at[yards] = { yards = yards, spells = {} }
			out[#out + 1] = at[yards]
		end
		return at[yards]
	end
	for yards, ids in pairs(items) do
		local item = PickItem(ids)
		if item then rung(yards).item = item end
	end
	for _, spell in ipairs(spells) do
		local r = rung(spell.yards)
		r.spells[#r.spells + 1] = spell.id
	end
	table.sort(out, function(a, b) return a.yards < b.yards end)
	return out
end

local function Build()
	stale = false
	local spells = {}
	for _, id in ipairs(KnownSpells()) do
		local info = C_Spell.GetSpellInfo(id)
		local far = info and math.floor(info.maxRange + 0.5) or 0
		-- Not one with a minimum range: its "no" could mean too close.
		if far > 0 and far <= Range.MAX and info.minRange == 0 then
			spells[#spells + 1] = { id = id, yards = far }
		end
	end
	ladders = { harm = Ladder(HARM, spells), help = Ladder(HELP, spells) }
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

--- The unit is at least `near` yards away and at most `far`; the two are the
--  same when the distance is exact. `far` is nil when nothing reaches, and both
--  are nil when the client won't say at all.
function Range:Of(unit)
	if not UnitExists(unit) then return nil end
	local d = Exact(unit)
	if d then
		if d >= Range.MAX then return Range.MAX end
		d = math.floor(d + 0.5)
		return d, d
	end

	if stale then Build() end
	local harm = UnitCanAttack("player", unit)
	if A.IsSecret(harm) then harm = false end
	local useItems = harm or not InCombatLockdown()
	local near, silent
	for _, rung in ipairs(harm and ladders.harm or ladders.help) do
		local yes, byItem = Reaches(rung, unit, useItems)
		-- Both libraries read an item's nil as "out of reach". Here that is only
		-- believed when a longer item reaches and nothing said no outright, so
		-- something the items can't be used on isn't called far away.
		if yes then return near or (byItem and silent) or 0, rung.yards end
		if yes == false then
			near = rung.yards
		elseif useItems and rung.item then
			silent = rung.yards
		end
	end
	return near
end

local function Forget() stale = true end
A:RegisterEvent(Range, "SPELLS_CHANGED", Forget)
A:RegisterEvent(Range, "PLAYER_ENTERING_WORLD", Forget)
A:RegisterEvent(Range, "ITEM_DATA_LOAD_RESULT", function(_, _, id, ok)
	if ok and asked[id] then Forget() end
end)
