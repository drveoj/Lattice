--[[--------------------------------------------------------------------------
	Lattice :: Combat Focus (3.0)

	EVERYTHING A FIGHT ASKS OF YOU, IN ONE PLACE. The mob, your character,
	threat or the party, who you are assisting and your cooldowns, in one block
	680 by 203 at 1080p - in place of the player, target, pet, focus and party
	capsules, the aura trays, the resource tray and the spine.

	IT STANDS IN FOR THEM, IT DOES NOT REPLACE THEM (Joe, 2027-01-02: "Leave
	the old concept there"). `show` says when: off, always, or while you are in
	a party. The modules it covers for are HELD (A:HoldModule) - their own
	settings are never written - and come back the moment the block goes.

	Three layouts, chosen out of combat:
	  list    tank and damage: threat bars by name, sorted, with each person's
	          health, power and debuffs on the same row
	  boxes   healer: the party in fixed boxes, the tank's the biggest
	  solo    the left half and the cooldowns

	WHAT MAY MOVE IN A FIGHT. The core frame carries secure click buttons, so
	it and they are placed only out of combat. The threat rows carry none:
	their click buttons are shown only out of combat (a state driver's job),
	when the rows stand in their fixed order, so a sorted row never targets
	somebody else.

	WHAT IS SECRET ON WOW FOREVER IS DRAWN AND NEVER READ: health, power, casts
	and auras go straight to the widget. Threat is asked about "target" alone,
	the one unit the client answers for. Where threat itself is secret the bars
	still fill; only the sort and the warnings stop.
----------------------------------------------------------------------------]]

local ADDON, A = ...

local CF = A:NewModule("combatfocus")
local L = A.L
local W, Palette, Media, Glass = A.Widgets, A.Palette, A.Media, A.Glass

local function cfg() return A.Config:Module("combatfocus") end

local BY = "combatfocus"
-- Everything this does the job of while it is up.
local STANDS_IN_FOR = { "unitframes", "partyframes", "resources", "auras" }

-- The design's own numbers (v14), in pixels at 1080p.
local FULL_W, FULL_H = 680, 203
-- BuildSelf's own numbers: its icons stand on this line, and it ends at that.
local ICONS, SELF_END = 141, 195
-- The one line over your bars: buffs to the left of it, debuffs to the right.
local BUFF_W, DEBUFF_W = 200, 111
local LINE_GAP = 3
local HOME_Y = 190          -- above the bottom of the screen, at the rest's scale
local SOLO_W   = 344
local LEFT_X, LEFT_W   = 12, 320
local RIGHT_X, RIGHT_W = 352, 316
local MOB_W = 228              -- the target's health with its own target beside it
local COMBO_W = 208            -- the power bar with combo points beside it
local RULE_X   = 341
local SHORT    = 60            -- a buff this long or less is a big one
local COOLDOWN_MIN = 10        -- seconds: what counts as a cooldown worth a slot
local LOW      = 0.35          -- a healer's box turns red under this

local RED    = { 1.00, 0.29, 0.23, 1 }
local ORANGE = { 1.00, 0.57, 0.12, 1 }
local WHITE  = { 1, 1, 1, 1 }
local GOLD   = { 1.00, 0.82, 0.28, 1 }
local CYAN   = { 0.50, 0.91, 1.00, 1 }
local PURPLE = { 0.64, 0.42, 1.00, 1 }
local GREEN  = { 0.34, 0.72, 0.48, 1 }
local CAST   = { 0.77, 0.37, 0.55, 1 }
local SWING  = { 0.56, 0.49, 0.77, 1 }
local LOCKED = { 0.48, 0.47, 0.52, 1 }
local PET    = { 0.72, 0.54, 0.36, 1 }
local CLEAR  = { 0, 0, 0, 0 }
local HEALTH_STOPS = { { 0, RED }, { LOW, GREEN } }

local PARTY = { "party1", "party2", "party3", "party4" }
-- Every unit a threat row can be for, in the order the rows rest in.
local ROWS = { "player", "pet", "party1", "party2", "party3", "party4" }

-- ---------------------------------------------------------------------------
-- small drawing
-- ---------------------------------------------------------------------------

--- Place by the design's own coordinates: from the parent's top left, down.
local function At(f, parent, x, y, w, h)
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
	if w then f:SetSize(w, h) end
	return f
end

--- A bar with its name on it, on a track of its own, and an outline behind
--  that lights when it has something to say. `square` for a box: the rounding
--  is a bar's, and stretched over something tall it is a lozenge.
local function NamedBar(parent, w, h, size, square)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(w, h)
	local function plate(layer, out, c)
		local t = f:CreateTexture(nil, "BACKGROUND", nil, layer)
		t:SetTexture(Media.texture.flat)
		t:SetPoint("TOPLEFT", f, "TOPLEFT", -out, out)
		t:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", out, -out)
		t:SetVertexColor(c[1], c[2], c[3], c[4])
		if not square then W.AddCaps(f, h + out * 2, t, t) end
		return t
	end
	f.outline = plate(-3, 2, WHITE)
	f.outline:Hide()
	f.track = plate(-2, 0, { 0.13, 0.12, 0.15, 1 })
	local bar = W.CreateBar(f, { height = h, smooth = false, rounded = false, caps = not square })
	bar:SetAllPoints(f)
	bar:SetValue(0)
	f.bar = bar
	-- Above the bar, which is a frame of its own and would draw over it.
	local top = CreateFrame("Frame", nil, f)
	top:SetAllPoints(f)
	top:SetFrameLevel(bar:GetFrameLevel() + 3)
	f.top = top
	if size then
		f.name = W.Text(top, "unitName", "LEFT", nil, size)
		f.name:SetPoint("LEFT", top, "LEFT", 7, 0)
		f.name:SetWordWrap(false)
		f.value = W.Text(top, "unitName", "RIGHT", nil, size)
		f.value:SetPoint("RIGHT", top, "RIGHT", -6, 0)
		f.name:SetTextColor(1, 1, 1)
		f.value:SetTextColor(1, 1, 1)
	end
	return f
end

local function Outline(f, c)
	if f.lit == c then return end
	f.lit = c
	f.outline:SetShown(c ~= nil)
	if c then f.outline:SetVertexColor(c[1], c[2], c[3], 1) end
end

--- A word on a coloured chip: STEAL, AGGRO, DISPEL.
local function Chip(parent, text, c, ink)
	local f = CreateFrame("Frame", nil, parent)
	local fs = W.Text(f, "unitName", "CENTER", nil, 9)
	fs:SetPoint("CENTER", f, "CENTER", 0, 0)
	fs:SetText(text)
	fs:SetTextColor(ink, ink, ink)
	local bg = f:CreateTexture(nil, "BACKGROUND")
	bg:SetTexture(Media.texture.flat)
	bg:SetAllPoints(f)
	bg:SetVertexColor(c[1], c[2], c[3], 1)
	f:SetSize(#text * 7 + 4, 13)
	f.text = fs
	return f
end

local function Title(parent, text)
	local fs = W.Text(parent, "unitSub", "LEFT")
	W.Color(fs, Palette.c.textDim)
	fs:SetText(text)
	return fs
end

-- ---------------------------------------------------------------------------
-- who somebody is
-- ---------------------------------------------------------------------------

local classOf = {}

--- A player's class colour, whatever the client will say. In an instance the
--  class is secret: the last plain answer for that unit is used, and failing
--  one, the client's own lookup, whose colour may be drawn and not read.
local function ClassColour(unit)
	local c = Palette:ClassColor(unit)
	if c then
		classOf[unit] = c
		return c
	end
	local _, class = UnitClass(unit)
	if A.IsSecret(class) then
		if classOf[unit] then return classOf[unit] end
		if C_ClassColor and C_ClassColor.GetClassColor then
			local col = C_ClassColor.GetClassColor(class)
			if col and col.GetRGB then
				local r, g, b = col:GetRGB()
				return { r, g, b, 1 }
			end
		end
	end
	return PET
end

local function Dead(unit)
	local d = UnitIsDeadOrGhost(unit)
	return not A.IsSecret(d) and d and true or false
end

local function Offline(unit)
	if not UnitIsConnected or unit == "pet" then return false end
	local on = UnitIsConnected(unit)
	return not A.IsSecret(on) and not on
end

--- Health or power onto a bar: written, never read.
local function Fill(bar, cur, max)
	if type(max) == "nil" or type(cur) == "nil" then return end
	if not A.IsSecret(max) and max <= 0 then cur, max = 0, 1 end
	bar:SetMinMaxValues(0, max)
	bar:SetValue(cur)
end

local function FillHealth(bar, unit)
	if Dead(unit) then return Fill(bar, 0, 1) end
	Fill(bar, UnitHealth(unit), UnitHealthMax(unit))
end

--- Shown only where there is a pool at all. A secret maximum is one.
local function FillPower(bar, unit)
	local max = UnitPowerMax(unit)
	local has = A.IsSecret(max) or (max or 0) > 0
	bar:SetShown(has)
	if not has then return end
	Fill(bar, Dead(unit) and 0 or UnitPower(unit), max)
	bar:SetColors(Palette:PowerColor(unit))
end

local poolCurve
--- The target's, which has to earn its place. The client keeps its pool secret,
--  nothing included, so whether there is one cannot be asked: how full it is
--  goes through a curve that is clear at nothing and solid from there, and the
--  client fades the bar by it. A pool run dry looks like none.
local function FillTargetPower(bar)
	local max = UnitPowerMax("target")
	FillPower(bar, "target")
	if not (UnitPowerPercent and C_CurveUtil and C_CurveUtil.CreateCurve) then return end
	local _, token = UnitPowerType("target")
	if not A.IsSecret(max, token) and token == "MANA" then
		bar:SetAlpha(1)
		return
	end
	if not poolCurve then
		poolCurve = C_CurveUtil.CreateCurve()
		poolCurve:SetType(Enum.LuaCurveType.Linear)
		poolCurve:AddPoint(0, 0)
		poolCurve:AddPoint(0.005, 1)
		poolCurve:AddPoint(1, 1)
	end
	bar:SetAlpha(UnitPowerPercent("target", nil, false, poolCurve))
end

local function Grouped()
	return (IsInGroup and IsInGroup()) and true or false
end

local function InRaid()
	return (IsInRaid and IsInRaid()) and true or false
end

--- Points in each talent tab, on a client that has tabs. The two orders the
--  client has used differ in where the name sits.
local function TalentPoints(tab)
	if not GetTalentTabInfo then return 0 end
	local a, _, c, _, e = GetTalentTabInfo(tab)
	local n = type(a) == "number" and e or c
	if A.IsSecret(n) then return 0 end
	return tonumber(n) or 0
end

local HEALING_TABS = {
	PRIEST = { true, true }, PALADIN = { true },
	DRUID = { [3] = true }, SHAMAN = { [3] = true },
}

--- tank, healer or damage. The setting wins, then the role the group gave,
--  then a stance, then where the talents are.
function CF:Role()
	local want = cfg().role
	if want == "tank" or want == "damage" or want == "healer" then return want end
	local role = UnitGroupRolesAssigned and UnitGroupRolesAssigned("player")
	if A.IsSecret(role) then role = nil end
	if role == "HEALER" then return "healer" end
	if role == "TANK" then return "tank" end
	local TH = A:GetModule("threat")
	-- The stance and not RoleOf: whoever has held one fight is not a tank by
	-- trade, and the layout must not turn on it.
	if TH and TH:WearsTankAura("player") then return "tank" end
	local _, class = UnitClass("player")
	local heals = HEALING_TABS[class]
	if heals and role ~= "DAMAGER" then
		local best, most = nil, 0
		for tab = 1, 3 do
			local n = TalentPoints(tab)
			if n > most then best, most = tab, n end
		end
		if best and heals[best] then return "healer" end
	end
	return "damage"
end

--- Who the group's tank is. In a fight, a clear answer is kept for the
--  layout, which is only ever drawn after one.
function CF:Tank()
	local TH = A:GetModule("threat")
	if not TH then return nil end
	if not Grouped() then return UnitExists("pet") and "pet" or nil end
	for _, unit in ipairs(ROWS) do
		if unit ~= "pet" and UnitExists(unit) then
			if unit == "player" then
				if self.role == "tank" then return unit end
			elseif TH:RoleOf(unit) == "tank" then
				self.lastTank = unit
				return unit
			end
		end
	end
	local was = self.lastTank
	return was and UnitExists(was) and was or nil
end

-- ---------------------------------------------------------------------------
-- rows of auras
--
-- One description, two clients. On Forever the client fills and sorts them
-- and our only say is the group's filters and how a button looks when it is
-- made. On Era they are plain reads, put through the same groups.
-- ---------------------------------------------------------------------------

local words
--- The countdown, nothing from a minute up, and a stack from two.
local function Words()
	if words then return words end
	words = {}
	if C_StringUtil and C_StringUtil.CreateNumericRuleFormatter then
		local R = Enum.NumericRuleFormatRounding
		local function rules(p)
			local f = C_StringUtil.CreateNumericRuleFormatter()
			f:SetBreakpoints(p)
			return f
		end
		local timer = rules({
			{ threshold = 0, format = "%d", step = 1, rounding = R and R.Up },
			{ threshold = SHORT + 0.001, format = "" },
		})
		words.stack = { formatter = rules({
			{ threshold = 0, format = "" },
			{ threshold = 2, format = "%d", step = 1, rounding = R and R.Down },
		}) }
		if C_DurationUtil and C_DurationUtil.CreateDurationTextBinding then
			local b = C_DurationUtil.CreateDurationTextBinding()
			b:SetFormatter(timer)
			b:SetZeroDurationText("")
			b:SetExpiredText("")
			words.timer = { binding = b }
		else
			words.timer = { textFormatter = timer }
		end
	end
	return words
end

local function DebuffColour(kind)
	local t = _G.DebuffTypeColor
	local c = t and (t[kind or "none"] or t.none)
	if c then return c.r, c.g, c.b end
	return RED[1], RED[2], RED[3]
end

--- The picture, its edge and its two numbers, on a button of `size`.
local function Dress(button, g, size)
	local edge = button:CreateTexture(nil, "BACKGROUND")
	edge:SetTexture(Media.texture.slotMask)
	edge:SetAllPoints(button)
	local c = g.edge or { 0, 0, 0, 0.6 }
	edge:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
	local in_ = (g.edge or g.typed) and 2 or 1
	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetPoint("TOPLEFT", button, "TOPLEFT", in_, -in_)
	icon:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -in_, in_)
	icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	W.AddMask(icon, button, Media.texture.slotMask, icon)
	local top = CreateFrame("Frame", nil, button)
	top:SetAllPoints(button)
	local timer = W.Text(top, "unitName", "CENTER", nil, math.max(8, math.floor(size * 0.5)))
	-- In the middle on a cooldown, as the client's own count is beside it.
	local spot = g.middle and "CENTER" or "BOTTOM"
	timer:SetPoint(spot, button, spot, 0, 0)
	timer:SetTextColor(1, 1, 1)
	if g.gold then timer:SetTextColor(GOLD[1], GOLD[2], GOLD[3]) end
	local stack = W.Text(top, "unitName", "RIGHT", nil, math.max(8, math.floor(size * 0.4)))
	stack:SetPoint("TOPRIGHT", button, "TOPRIGHT", 0, 0)
	stack:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
	if g.bare then
		icon:SetAlpha(0) edge:SetAlpha(0) timer:SetAlpha(0) stack:SetAlpha(0)
	end
	if g.chip then
		local chip = Chip(top, g.chip.text, g.chip.colour, g.chip.ink or 1)
		if g.chip.on then
			chip:SetPoint("TOPRIGHT", g.chip.on, "TOPRIGHT", -4, -(g.chip.y or 4))
			-- The whole box is outlined with it: four edges, so the button
			-- coming and going is all it takes to light the box.
			local on = g.chip.on
			for _, e in ipairs({ { "TOPLEFT", "TOPRIGHT", 0, 2 }, { "BOTTOMLEFT", "BOTTOMRIGHT", 0, 2 },
				{ "TOPLEFT", "BOTTOMLEFT", 2, 0 }, { "TOPRIGHT", "BOTTOMRIGHT", 2, 0 } }) do
				local t = top:CreateTexture(nil, "OVERLAY")
				t:SetTexture(Media.texture.flat)
				t:SetVertexColor(g.chip.colour[1], g.chip.colour[2], g.chip.colour[3], 1)
				t:SetPoint(e[1], on, e[1])
				t:SetPoint(e[2], on, e[2])
				if e[3] > 0 then t:SetWidth(e[3]) else t:SetHeight(e[4]) end
			end
		else
			chip:SetPoint("LEFT", button, "RIGHT", 3, 0)
		end
	end
	return icon, timer, stack, edge
end

local function Initializer(g, cancel)
	return function(button)
		local ok, err = xpcall(function()
			local icon, timer, stack, edge = Dress(button, g, g.size)
			button:SetIcon(icon)
			local say = Words()
			button:SetDurationText(timer, say.timer or {})
			button:SetApplicationCount(stack, say.stack or {})
			if g.typed and button.AddDispelTypeTexture then
				local S = Enum.CustomAuraButtonDispelTypeTextureStyle
				button:AddDispelTypeTexture(edge, { showWithoutDispelType = true,
					style = S and S.PreserveAsset or 3 })
			end
			if cancel then
				button:SetCancelAuraButtons("RightButtonUp")
			else
				button:SetMouseClickEnabled(false)
			end
			button:SetTooltipAnchorPoint("ANCHOR_TOP")
		end, A.Trace)
		if not ok then CF.initError = A:Caught("combat focus aura", err) end
	end
end

--- Read one unit's auras the plain way, Era's, into `out`.
local function ReadAuras(unit, base, out)
	local get = A:GetModule("auras").GetAura
	local n = 0
	for i = 1, 40 do
		local name, icon, count, kind, dur, exp, mine = get(unit, i, base)
		if not name then break end
		n = n + 1
		local a = out[n] or {}
		out[n] = a
		a.index, a.icon, a.count, a.kind, a.dur, a.exp, a.mine =
			i, icon, count or 0, kind, dur or 0, exp or 0, mine and true or false
		a.used, a.yours = nil, nil
	end
	for i = n + 1, #out do out[i] = nil end
	-- Whose dispel it is, by asking the client for the ones that are yours.
	if base == "HARMFUL" and n > 0 then
		for i = 1, 40 do
			local name, icon = get(unit, i, "HARMFUL|RAID")
			if not name then break end
			for _, a in ipairs(out) do
				if a.icon == icon then a.yours = true end
			end
		end
	end
	return out
end

local function EndsFirst(a, b)
	local x = a.exp > 0 and a.exp or math.huge
	local y = b.exp > 0 and b.exp or math.huge
	if x ~= y then return x < y end
	return a.index < b.index
end

local WRAP = 40         -- between lines, so a wrapped one is out of sight

local Row = {}
Row.__index = Row

--- How many icons of the first group's size fit, and no more: the client has
--  a cap per group and none across them. Past the line's end an icon wraps to
--  a second line, which the host cuts off. Out of combat only.
function Row:Clip(n)
	local size, gap = self.spec.groups[1].size, self.spec.gap or 3
	local w = math.max(1, n * (size + gap) - gap)
	self.fits = n
	self.host:SetClipsChildren(true)
	self.host:SetSize(w, size + 1)
	if self.container then self.container:SetFlowLayoutMaximumLineSize(w) end
	return self
end

--- spec: { unit, right = grows leftward from the right edge, cancel, gap,
--          groups = { { key, filter, size, max, edge, typed, gold, chip,
--                       candidates, sort, test = fn(aura) for Era, room } } }
local function AuraRow(parent, spec)
	local r = setmetatable({ spec = spec, unit = spec.unit, parent = parent }, Row)
	local host = CreateFrame("Frame", nil, parent)
	host:SetSize(1, 1)
	r.host = host
	local corner = spec.right and "BOTTOMRIGHT" or "BOTTOMLEFT"
	local gap = spec.gap or 3
	if W.AuraContainersAvailable() then
		local FD = AnchorUtil.FlowDirection
		local groups = {}
		for i, g in ipairs(spec.groups) do
			groups[i] = { key = g.key, filter = g.filter, maxFrameCount = g.max,
				size = g.size, candidates = g.candidates, sort = g.sort,
				init = Initializer(g, spec.cancel),
				layout = { elementSpacing = gap, groupSpacing = i > 1 and gap or 0,
					lineSpacing = spec.line and LINE_GAP or WRAP,
					groupLineSpacing = spec.line and LINE_GAP or WRAP,
					elementWidth = g.room and (g.size + g.room) or nil, layoutIndex = i } }
		end
		r.container, r.failed = W.CreateAuraContainer(host, {
			size = spec.groups[1].size,
			point = { corner, host, corner, 0, 0 },
			anchor = corner,
			growth = { spec.right and FD.Left or FD.Right, FD.Up },
			groups = groups,
			unit = spec.unit,
		})
	else
		r.icons, r.read = {}, {}
	end
	CF.auraRows[#CF.auraRows + 1] = r
	return r
end

--- A line `w` wide, and what does not fit goes on one over it.
function Row:Line(w)
	if self.line == w then return self end
	self.line = w
	if self.container then self.container:SetFlowLayoutMaximumLineSize(w) end
	return self
end

function Row:Place(x, y)
	self.host:ClearAllPoints()
	self.host:SetPoint(self.spec.right and "BOTTOMRIGHT" or "BOTTOMLEFT",
		self.parent, "TOPLEFT", x, -y)
end

--- Ask again: a token that names somebody new fires no aura event of its own.
function Row:Renew()
	if self.container then self.container:UpdateAllAuras() else self:Update() end
end

--- Era's tooltip and its right-click, which Forever's buttons bring along.
local function EraIcon(row, g)
	local b = CreateFrame("Frame", nil, row.host)
	b:SetSize(g.size, g.size)
	b.g = g
	b.icon, b.timer, b.stack, b.edge = Dress(b, g, g.size)
	b:EnableMouse(true)
	b:SetScript("OnEnter", function(self)
		if not (GameTooltip and self.index) then return end
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetUnitAura(row.unit, self.index, self.base)
	end)
	b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
	if row.spec.cancel then
		b:SetScript("OnMouseUp", function(self, button)
			if button == "RightButton" and self.index and CancelUnitBuff
				and not InCombatLockdown() then
				CancelUnitBuff(row.unit, self.index, self.base)
			end
		end)
	end
	return b
end

function Row:Update()
	if self.container then return end
	local x, n, gap = 0, 0, self.spec.gap or 3
	local y, tall = 0, 0
	local now = GetTime()
	local base = self.spec.groups[1].filter:match("^%u+")
	local list = UnitExists(self.unit) and ReadAuras(self.unit, base, self.read) or {}
	if base == "HELPFUL" then table.sort(list, EndsFirst) end
	for _, g in ipairs(self.spec.groups) do
		local shown = 0
		self.icons[g.key] = self.icons[g.key] or {}
		local pool = self.icons[g.key]
		for _, a in ipairs(list) do
			if not a.used and shown < g.max and n < (self.fits or 40) and (not g.test or g.test(a)) then
				a.used = true
				shown, n = shown + 1, n + 1
				local b = pool[shown] or EraIcon(self, g)
				pool[shown] = b
				b.index, b.base = a.index, base
				b.icon:SetTexture(a.icon)
				local left = a.exp > 0 and a.exp - now or 0
				b.timer:SetText(left > 0 and left <= SHORT and tostring(math.ceil(left)) or "")
				b.stack:SetText(a.count > 1 and tostring(a.count) or "")
				if g.typed then b.edge:SetVertexColor(DebuffColour(a.kind)) end
				if self.line and x > 0 and x + g.size > self.line then
					x, y, tall = 0, y + tall + LINE_GAP, 0
				end
				tall = math.max(tall, g.size)
				b:ClearAllPoints()
				if self.spec.right then
					b:SetPoint("BOTTOMRIGHT", self.host, "BOTTOMRIGHT", -x, y)
				else
					b:SetPoint("BOTTOMLEFT", self.host, "BOTTOMLEFT", x, y)
				end
				b:Show()
				x = x + g.size + (g.room or 0) + gap
			end
		end
		for i = shown + 1, #pool do pool[i].index = nil pool[i]:Hide() end
	end
	self.count = n
end

local function Mine(a) return a.mine end
local function IsShort(a) return a.dur > 0 and a.dur <= SHORT end
local function Yours(a) return a.yours end

-- The word on a mob's buff this class can take off, and nothing for the rest.
local TAKES = { MAGE = L.combat_focus.steal, PRIEST = L.combat_focus.dispel,
	SHAMAN = L.combat_focus.purge }

-- ---------------------------------------------------------------------------
-- casts
-- ---------------------------------------------------------------------------

local function CastTick(f)
	local now = GetTime() * 1000
	if now >= f.ends then
		f:SetScript("OnUpdate", nil)
		f:Hide()
		return
	end
	local done = (now - f.starts) / (f.ends - f.starts)
	f.bar:SetValue(f.channel and 1 - done or done)
	if f.time then f.time:SetText(string.format("%.1f", (f.ends - now) / 1000)) end
end

local function CastBar(parent, unit, w, h, colour)
	local f = NamedBar(parent, w, h, h > 14 and 12 or 10)
	f.unit = unit
	f.bar:SetColors(colour)
	if unit == "player" then
		f.time = f.value
	else
		f.value:SetText(L.combat_focus.interrupt)
		-- A cast that can't be interrupted: the same fill in grey, and no
		-- word. Which one shows is the client's flag to say.
		local g = f.bar:CreateTexture(nil, "ARTWORK", nil, 2)
		g:SetTexture(Media.texture.flat)
		g:SetAllPoints(f.bar:GetStatusBarTexture())
		g:SetVertexColor(LOCKED[1], LOCKED[2], LOCKED[3], 1)
		f.locked = g
	end
	f:Hide()
	return f
end

local function CastStop(f)
	f:SetScript("OnUpdate", nil)
	if f.binding then f.binding:SetEnabled(false) end
	f:Hide()
end

--- Whatever this unit is casting now, drawn; or nothing. Every cast event
--  comes here, so a failed press mid-cast re-reads the cast still going.
local function CastRead(f)
	local UF = A:GetModule("unitframes")
	local unit = f.unit
	if not UnitExists(unit) then return CastStop(f) end
	local channel = false
	local name, _, _, starts, ends, _, r7, r8 = UF.CastInfo(unit, false)
	local locked = r8
	if type(name) == "nil" then
		channel = true
		name, _, _, starts, ends, _, r7 = UF.CastInfo(unit, true)
		locked = r7
	end
	if type(name) == "nil" then return CastStop(f) end

	f.channel = channel
	if unit == "focus" then
		f.name:SetFormattedText(L.combat_focus.focus_cast, name)
	else
		f.name:SetText(name)
	end
	if f.locked then
		UF.AlphaByFlag(f.locked, locked, 1, 0)
		UF.AlphaByFlag(f.value, locked, 0, 1)
		f.value:SetShown(UnitCanAttack("player", unit) and true or false)
	end

	f:SetScript("OnUpdate", nil)
	if f.binding then f.binding:SetEnabled(false) end
	local durationOf = channel and UnitChannelDuration or UnitCastingDuration
	local duration = durationOf and durationOf(unit)
	if type(duration) ~= "nil" and f.bar.SetTimerDuration then
		local dir = Enum.StatusBarTimerDirection
		f.bar:SetTimerDuration(duration, nil, channel and dir.RemainingTime or dir.ElapsedTime)
		if f.time then UF.Countdown(f, duration) end
	elseif type(starts) == "nil" or type(ends) == "nil" then
		return CastStop(f)
	elseif A.IsSecret(starts, ends) then
		-- No object and no numbers: the name and the word still stand.
		f.bar:SetMinMaxValues(0, 1)
		f.bar:SetValue(1)
		if f.time then f.time:SetText("") end
	elseif ends <= starts then
		return CastStop(f)
	else
		f.starts, f.ends = starts, ends
		f.bar:SetMinMaxValues(0, 1)
		f:SetScript("OnUpdate", CastTick)
		f:Show()
		return CastTick(f)
	end
	f:Show()
end

local CAST_EVENTS = {
	"UNIT_SPELLCAST_START", "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_STOP",
	"UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED",
	"UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_UPDATE",
	"UNIT_SPELLCAST_CHANNEL_STOP",
}

function CF:Cast(unit)
	local f = self.casts and self.casts[unit]
	if f and self.up then CastRead(f) end
end

--- What gives way to a cast: the swing to yours, and the focus's to the
--  target's, which share one place. On the bars' own coming and going, so it
--  holds however a cast ends.
function CF:HookCasts()
	local function swing()
		local SW = A:GetModule("swing")
		if SW and SW.adopted then SW:UpdateShown() end
	end
	self.casts.player:HookScript("OnShow", swing)
	self.casts.player:HookScript("OnHide", swing)
	local focus = self.casts.focus
	if not focus then return end
	self.casts.target:HookScript("OnShow", function() focus:SetAlpha(0) end)
	self.casts.target:HookScript("OnHide", function() focus:SetAlpha(1) end)
end

-- ---------------------------------------------------------------------------
-- building
-- ---------------------------------------------------------------------------

--- A secure button over `over`, for targeting and the unit's own menu.
local function Click(core, unit, tag)
	local b = CreateFrame("Button", ADDON .. "Focus" .. tag, core, "SecureUnitButtonTemplate")
	b:SetAttribute("unit", unit)
	b:SetAttribute("*type1", "target")
	b:SetAttribute("*type2", "togglemenu")
	b:RegisterForClicks("AnyUp")
	b:EnableMouse(true)
	-- Under everything drawn. Nothing drawn here takes a click but a buff of
	-- your own, so the rest falls through to this.
	b:SetFrameLevel(core:GetFrameLevel() + 1)
	b.unit = unit
	b:Hide()
	_G.ClickCastFrames = _G.ClickCastFrames or {}
	_G.ClickCastFrames[b] = true
	return b
end

function CF:BuildMob(host)
	local m = CreateFrame("Frame", nil, host)
	m:SetAllPoints(host)
	self.mob = m
	-- Where each of these goes is PlaceMob's: it depends on which end it is at.
	self.mobHealth = NamedBar(m, LEFT_W, 20, 13)
	self.pill = NamedBar(m, 86, 20, 12)
	self.pill.name:ClearAllPoints()
	self.pill.name:SetPoint("CENTER", self.pill.top, "CENTER", 0, 0)
	self.pill.name:SetJustifyH("CENTER")
	self.pill.name:SetWidth(80)
	self.pill.bar:SetMinMaxValues(0, 1)
	self.pill.bar:SetValue(1)
	self.mobPower = W.CreateBar(m, { height = 4, smooth = false, caps = true })
	self:SizeMob(false)
	self.casts.target = CastBar(m, "target", LEFT_W, 18, GOLD)

	local _, class = UnitClass("player")
	local word = TAKES[class]
	local buffs = {}
	if word and A.isCamelot then
		buffs[1] = { key = "take", filter = "HELPFUL", size = 24, max = 1, edge = CYAN,
			candidates = { isStealable = true }, room = #word * 7 + 8,
			chip = { text = word, colour = CYAN, ink = 0.05 } }
		buffs[2] = { key = "buffs", filter = "HELPFUL", size = 18, max = 4,
			candidates = { isStealable = false } }
	else
		buffs[1] = { key = "buffs", filter = "HELPFUL", size = 18, max = 6 }
	end
	self.mobBuffs = AuraRow(m, { unit = "target", groups = buffs })
	self.mobDebuffs = AuraRow(m, { unit = "target", right = true, groups = {
		{ key = "theirs", filter = "HARMFUL|!PLAYER", size = 19, max = 3, typed = true,
		  test = function(a) return not a.mine end },
		{ key = "mine", filter = "HARMFUL|PLAYER", size = 24, max = 4, typed = true, test = Mine },
	} })
end

--- Every height in the block, for the way it is being shown. Your part, the
--  cooldowns when you are alone, then the target's health; and furthest out
--  its buffs and debuffs and then its cast, which come and go.
--
--  Nobody may ask in a fight whether the target HAS a debuff, so their place
--  cannot be taken away when it is empty. On your own they are outside the
--  glass instead: nothing there is nothing drawn (Joe, 2027-01-02: "big block
--  of nothing around the health and mana bars"). In a group the other half
--  needs that height anyway, and they are inside.
function CF:Heights(solo, cooldowns, below, two)
	local g = {}
	local row = solo and cooldowns and 30 or 0
	local tall = SELF_END - ICONS + 24 + (two and 17 + LINE_GAP or 0)
	g.tall = tall
	if below then
		g.self = 8
		local y = g.self + tall
		g.cooldowns = y + 4
		y = y + row
		g.rest = y + 6
		-- In a group the height is the other half's, and the target keeps to
		-- the bottom of it.
		g.mob = solo and y + 8 or 117
		g.full = g.mob + 34
		g.auras = g.mob + 26 + (solo and 13 or 4) + 24
		g.cast = g.auras + 5
		g.height = g.cast + 18 + (solo and 0 or 9)
	else
		g.cast = solo and 0 or 8
		g.auras = g.cast + 18 + 5 + 24
		g.mob = g.auras + (solo and 13 or 5)
		g.self = solo and g.mob + 34 or SELF_END - tall
		local y = g.self + tall
		g.cooldowns = y + 4
		g.height = y + row + 8
		g.full = g.height - g.mob + 8
		g.rest = g.height - g.self + 6
	end
	if not solo then g.full, g.rest = g.height, g.height end
	return g
end

--- As wide as yours, until the mob has a target of its own to name beside it
--  (Joe, 2027-01-02: "ugly otherwise").
function CF:SizeMob(beside)
	if self.mobBeside == beside then return end
	self.mobBeside = beside
	local w = beside and MOB_W or LEFT_W
	self.mobHealth:SetWidth(w)
	self.mobHealth.name:SetWidth(w - 14)
	self.mobPower:SetWidth(w)
end

function CF:PlaceMob(g)
	local m = self.mob
	At(self.mobHealth, m, LEFT_X, g.mob)
	At(self.pill, m, 246, g.mob, 86, 20)
	At(self.mobPower, m, LEFT_X, g.mob + 22)
	self.mobBuffs:Place(LEFT_X, g.auras)
	self.mobDebuffs:Place(LEFT_X + LEFT_W, g.auras)
	At(self.casts.target, m, LEFT_X, g.cast, LEFT_W, 18)
	if self.casts.focus then At(self.casts.focus, self.art, LEFT_X, g.cast, LEFT_W, 18) end
end

--- Spells already known to be short buffs, left out of the small row so that
--  none is shown twice: the client has a filter for "a minute or less" and
--  none for "more than".
function CF:ShortBuffs()
	A.db.char.shortBuffs = A.db.char.shortBuffs or {}
	return A.db.char.shortBuffs
end

function CF:LearnShortBuffs()
	local row = self.small
	if not (row and row.container) or not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return end
	if A:GetModule("auras").AurasRestricted() then return end
	local known, new = self:ShortBuffs(), false
	local hidden = C_Secrets and C_Secrets.ShouldUnitAuraIndexBeSecret
	for i = 1, 40 do
		if hidden and hidden("player", i, "HELPFUL") then break end
		local d = C_UnitAuras.GetAuraDataByIndex("player", i, "HELPFUL")
		if not d or A.IsSecret(d.spellId, d.duration) then break end
		if d.spellId and d.duration and d.duration > 0 and d.duration <= SHORT
			and not known[d.spellId] then
			known[d.spellId], new = true, true
		end
	end
	if new and row.container.SetAuraGroupCandidateFilters then
		row.container:SetAuraGroupCandidateFilters("rest", { excludeSpellIDs = known })
	end
end

function CF:BuildSelf(host)
	local S = AuraContainerSortMethod
	-- One line (Joe, 2027-01-02). The minute-or-less ones come first and big;
	-- the rest after them, small.
	self.small = AuraRow(host, { unit = "player", cancel = true, gap = 4, line = true, groups = {
		{ key = "short", filter = "HELPFUL", size = 24, max = 5,
		  candidates = { maxDuration = SHORT }, sort = S and S.Expiration, test = IsShort },
		{ key = "rest", filter = "HELPFUL", size = 17, max = 18, gold = true,
		  candidates = { excludeSpellIDs = self:ShortBuffs() }, sort = S and S.Expiration,
		  test = function(a) return not IsShort(a) end } } })
	AuraRow(host, { unit = "player", right = true, gap = 5, line = true, groups = {
		{ key = "yours", filter = "HARMFUL|RAID", size = 24, max = 5, typed = true, test = Yours },
		{ key = "others", filter = "HARMFUL|!RAID", size = 24, max = 5, typed = true } } })
		:Line(DEBUFF_W):Place(LEFT_X + LEFT_W, ICONS)

	-- Poisons, stones and imbues: at the front of the line. Never a secure
	-- button, so free to come and go in a fight; the buffs beside them are
	-- moved up after it.
	self.enchants = { read = { {}, {} } }
	for i = 1, 2 do
		local b = CreateFrame("Frame", nil, host)
		b:SetSize(17, 17)
		b.icon, b.timer, b.stack = Dress(b, { gold = true }, 17)
		b:EnableMouse(true)
		b:SetScript("OnEnter", A:GetModule("auras").EnchantEnter)
		b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
		b:Hide()
		self.enchants[i] = b
	end

	self.health = At(NamedBar(host, LEFT_W, 20, 13), host, LEFT_X, 145, LEFT_W, 20)
	self.health.bar:AddAbsorb(false)
	self.power = At(NamedBar(host, LEFT_W, 13, 10), host, LEFT_X, 167, LEFT_W, 13)
	self.combo = {}
	for i = 1, 5 do
		local d = W.Diamond(self.health.top, 13)
		d.fill:SetPoint("CENTER", host, "TOPLEFT", LEFT_X + 228 + (i - 1) * 21, -173.5)
		self.combo[i] = d
	end

	-- The swing, or the cast that takes its place.
	local under = At(NamedBar(host, LEFT_W, 13), host, LEFT_X, 182, LEFT_W, 13)
	self.swingTrack = under
	local sw = CreateFrame("Frame", nil, host)
	At(sw, host, LEFT_X, 182, LEFT_W, 13)
	self.swingHost = sw
	local function hand(label)
		local f = NamedBar(sw, LEFT_W, 13, 10)
		f.track:Hide()
		f.bar:SetColors(SWING)
		f.name:SetText(label)
		-- The swing module's own idea of a line: a bar with its name and time.
		f.bar.plain, f.bar.name, f.bar.time, f.bar.box = true, f.name, f.value, f
		f.bar:Hide()
		return f
	end
	self.mainHand, self.offHand = hand(L.combat_focus.main_hand), hand(L.combat_focus.off_hand)
	self.casts.player = At(CastBar(host, "player", LEFT_W, 13, CAST), host, LEFT_X, 182, LEFT_W, 13)
end

--- What is on each weapon. Nothing fires when one runs out, so it is asked.
function CF:UpdateEnchants()
	local E = self.enchants
	local read = A:GetModule("auras").ReadEnchants(E.read)
	local n = 0
	for hand = 1, 2 do
		local b, r = E[hand], E.read[hand]
		local on = read and r.has and true or false
		if on then
			b.slot = hand == 1 and 16 or 17
			b.icon:SetTexture(GetInventoryItemTexture and GetInventoryItemTexture("player", b.slot))
			b.timer:SetText(r.left > 0 and r.left <= SHORT and tostring(math.ceil(r.left)) or "")
			b.stack:SetText(r.charges > 1 and tostring(r.charges) or "")
			At(b, self.selfSide, LEFT_X + n * 21, ICONS - 17, 17, 17)
			n = n + 1
		end
		b:SetShown(on)
	end
	E.count = n
end

--- Whether your buffs need a second line. Asked out of a fight only, when the
--  client will say what they are; in one it stays as it was.
function CF:NeedsTwoLines(width)
	local AU = A:GetModule("auras")
	if InCombatLockdown() or (A.isCamelot and AU.AurasRestricted()) then return self.two end
	local hidden = C_Secrets and C_Secrets.ShouldUnitAuraIndexBeSecret
	local x = 0
	for i = 1, 40 do
		if hidden and hidden("player", i, "HELPFUL") then return self.two end
		local name, _, _, _, dur = AU.GetAura("player", i, "HELPFUL")
		if not name then break end
		if A.IsSecret(dur) then return self.two end
		local big = dur and dur > 0 and dur <= SHORT
		x = x + (big and 24 or 17) + 4
	end
	return x - 4 > width
end

--- Two hands side by side, one across. By what is in the hands and not by
--  which is swinging, or the bars would jump on every blow.
function CF:LayoutSwing()
	if not self.mainHand then return end
	local two = (OffhandHasWeapon and OffhandHasWeapon()) and true or false
	if self.twoHands ~= two then
		self.twoHands = two
		local w = two and (LEFT_W - 6) / 2 or LEFT_W
		At(self.mainHand, self.swingHost, 0, 0, w, 13)
		At(self.offHand, self.swingHost, w + 6, 0, w, 13)
		self.offHand:SetShown(two)
	end
	for _, f in ipairs({ self.mainHand, self.offHand }) do
		local on = f.bar:IsShown()
		f.name:SetShown(on)
		f.value:SetShown(on)
	end
end

--- One person's line: threat, health, power, debuffs.
function CF:BuildRow(host, unit)
	local r = CreateFrame("Frame", nil, host)
	r:SetSize(RIGHT_W, 20)
	r.unit = unit
	r.threat = At(NamedBar(r, 140, 18, 12), r, 0, 0, 140, 18)
	r.threat.bar:SetMinMaxValues(0, 100)
	r.threat.name:SetWidth(84)
	r.shield = r.threat.top:CreateTexture(nil, "OVERLAY")
	r.shield:SetSize(12, 12)
	r.shield:SetPoint("LEFT", r.threat.top, "LEFT", 6, 0)
	Media:SetIcon(r.shield, "guild")
	r.shield:Hide()
	if unit ~= "player" then
		r.health = At(NamedBar(r, 66, 13), r, 150, 0, 66, 13)
		r.power = At(W.CreateBar(r, { height = 4, smooth = false, caps = true }), r, 150, 14, 66, 4)
		AuraRow(r, { unit = unit, right = false, groups = {
			{ key = "yours", filter = "HARMFUL|RAID", size = 19, max = 4, typed = true, test = Yours },
			{ key = "others", filter = "HARMFUL|!RAID", size = 19, max = 4, typed = true } } })
			:Clip(4):Place(224, 19)
	end
	return r
end

--- One person's box, for the one who heals them.
function CF:BuildBox(host, unit)
	local b = CreateFrame("Frame", nil, host)
	b:SetSize(100, 62)
	b.unit = unit
	local box = NamedBar(b, 100, 58, nil, true)
	box:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
	box:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 5)
	box.bar:AddAbsorb(false)
	b.box = box
	b.power = W.CreateBar(b, { height = 3, smooth = false, caps = true })
	b.power:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 0)
	b.power:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 0)
	b.shield = box.top:CreateTexture(nil, "OVERLAY")
	b.shield:SetSize(13, 13)
	b.shield:SetPoint("TOPLEFT", box.top, "TOPLEFT", 6, -6)
	Media:SetIcon(b.shield, "guild")
	b.shield:Hide()
	b.name = W.Text(box.top, "unitName", "LEFT", nil, 13)
	b.name:SetPoint("TOPLEFT", box.top, "TOPLEFT", 6, -5)
	b.name:SetWordWrap(false)
	b.name:SetTextColor(1, 1, 1)
	b.aggro = Chip(box.top, L.combat_focus.aggro, RED, 1)
	b.aggro:SetPoint("TOPRIGHT", box.top, "TOPRIGHT", -4, -4)
	b.aggro:Hide()
	b.buffs = AuraRow(box.top, { unit = unit, gap = 2, groups = {
		{ key = "mine", filter = "HELPFUL|PLAYER", size = 19, max = 2, test = Mine } } })
	b.debuffs = AuraRow(box.top, { unit = unit, right = true, gap = 2, groups = {
		{ key = "yours", filter = "HARMFUL|RAID", size = 19, max = 4, typed = true, test = Yours },
		{ key = "others", filter = "HARMFUL|!RAID", size = 19, max = 4, typed = true } } })
	-- The word and the purple edge, on an aura square too small to see: they
	-- reach outside it, where the row above is cut off.
	AuraRow(box.top, { unit = unit, groups = {
		{ key = "chip", filter = "HARMFUL|RAID", size = 1, max = 1, test = Yours, bare = true,
		  chip = { text = L.combat_focus.dispel, colour = PURPLE, on = box.top, y = 19 } } } })
		:Place(1, 2)
	return b
end

function CF:BuildAssist(host)
	local f = CreateFrame("Frame", nil, host)
	At(f, host, RIGHT_X, 148, RIGHT_W, 18)
	local t = Title(f, L.combat_focus.assist)
	t:SetPoint("LEFT", f, "LEFT", 2, 0)
	f.who = At(NamedBar(f, 76, 17, 12), f, 36, 0, 76, 17)
	f.who.name:SetWidth(66)
	f.who.bar:SetMinMaxValues(0, 1)
	f.who.bar:SetValue(1)
	f.same = CreateFrame("Frame", nil, f)
	At(f.same, f, 120, 0, 120, 18)
	local s = Title(f.same, L.combat_focus.same_target)
	s:SetPoint("LEFT", f.same, "LEFT", 0, 0)
	f.other = At(NamedBar(f, 190, 17, 12), f, 120, 0, 190, 17)
	f.other.name:SetWidth(176)
	Outline(f.other, WHITE)
	self.assist = f
end

function CF:Build()
	if self.core then return end
	self.auraRows, self.casts, self.rows, self.boxes, self.clicks = {}, {}, {}, {}, {}
	local core = CreateFrame("Frame", ADDON .. "CombatFocus", UIParent)
	core:SetSize(FULL_W, FULL_H)
	core:Hide()
	self.core = core

	-- The glass is not the core: it shrinks when nothing is targeted, in a
	-- fight too, and the core carries the secure buttons and may not.
	local glass = Glass.CreatePanel(core, { corner = 14, fill = "glassStrong",
		shadow = A.db.profile.glass.shadow })
	glass:SetHeight(FULL_H)
	glass:SetFrameLevel(core:GetFrameLevel())
	self.glass = glass

	local art = CreateFrame("Frame", nil, core)
	art:SetAllPoints(core)
	art:SetFrameLevel(core:GetFrameLevel() + 3)
	self.art = art

	self:BuildMob(art)
	-- The focus's cast sits where the target's does, and needs no target.
	if A.isCamelot then
		self.casts.focus = CastBar(art, "focus", LEFT_W, 18, GOLD)
	end
	-- Your part is on a frame of its own, which slides as one.
	self.selfSide = CreateFrame("Frame", nil, art)
	self:BuildSelf(self.selfSide)
	self:HookCasts()

	local rule = art:CreateTexture(nil, "ARTWORK")
	rule:SetTexture(Media.texture.flat)
	rule:SetVertexColor(1, 1, 1, 0.14)
	rule:SetWidth(1)
	rule:SetPoint("TOP", self.glass, "TOPLEFT", RULE_X, -10)
	rule:SetPoint("BOTTOM", self.glass, "BOTTOMLEFT", RULE_X, 10)
	self.rule = rule

	local list = CreateFrame("Frame", nil, art)
	list:SetAllPoints(art)
	self.list = list
	Title(list, L.combat_focus.threat):SetPoint("TOPLEFT", list, "TOPLEFT", RIGHT_X + 2, -5)
	Title(list, L.combat_focus.health):SetPoint("TOPLEFT", list, "TOPLEFT", RIGHT_X + 150, -5)
	for _, unit in ipairs(ROWS) do self.rows[unit] = self:BuildRow(list, unit) end
	self:BuildAssist(list)

	local heal = CreateFrame("Frame", nil, art)
	heal:SetAllPoints(art)
	self.heal = heal
	Title(heal, L.combat_focus.party):SetPoint("TOPLEFT", heal, "TOPLEFT", RIGHT_X + 2, -5)
	for _, unit in ipairs({ "pet", "party1", "party2", "party3", "party4" }) do
		self.boxes[unit] = self:BuildBox(heal, unit)
	end

	self.cdTitle = Title(art, L.combat_focus.cooldowns)
	self.cooldowns = {}

	self.clicks.player = Click(core, "player", "Player")
	self.clicks.target = Click(core, "target", "Target")
	for _, unit in ipairs({ "pet", "party1", "party2", "party3", "party4" }) do
		self.clicks[unit] = Click(core, unit, unit:gsub("^%l", string.upper))
	end
end

-- ---------------------------------------------------------------------------
-- cooldowns
-- ---------------------------------------------------------------------------

local function SpellNameIcon(id)
	if C_Spell and C_Spell.GetSpellInfo then
		local s = C_Spell.GetSpellInfo(id)
		if s then return s.name, s.iconID end
		return nil
	end
	local name, _, icon = GetSpellInfo(id)
	return name, icon
end

local function CooldownOf(id)
	if C_Spell and C_Spell.GetSpellCooldown then
		local c = C_Spell.GetSpellCooldown(id)
		if c then return c.startTime, c.duration, c end
		return nil
	end
	if GetSpellCooldown then return GetSpellCooldown(id) end
end

--- Cooldowns of ten seconds or more, seen out of combat. Only needed on a
--  client that will not say a spell's cooldown until it is running.
function CF:Seen()
	A.db.char.seenCooldowns = A.db.char.seenCooldowns or {}
	return A.db.char.seenCooldowns
end

--- Blizzard's own cooldown tracker, as the player has arranged it: Essential
--  first and then Utility, in their order, what they hid left out. Nil where
--  there is no tracker to ask, and then the list below does.
--
--  The player's arrangement is not in C_CooldownViewer, only the stock one is.
--  It lives in the settings window's layout, and is READ here, field by field.
--  Never through that window's own methods: they build their tables on demand
--  (CooldownViewerSettingsDataProvider.lua, CheckBuildDisplayData), and built
--  on our call they would be ours, and the tracker would trip over them in the
--  next fight.
function CF:TrackerCooldowns()
	local api, K = C_CooldownViewer, Enum and Enum.CooldownViewerCategory
	if not (A.isCamelot and api and api.GetCooldownViewerCategorySet and K) then return nil end
	if api.IsCooldownViewerAvailable and not api.IsCooldownViewerAvailable() then return nil end

	local infos, order = {}, {}
	for _, kind in ipairs({ K.Essential, K.Utility, K.TrackedBuff, K.TrackedBar,
		K.EquipSlotEssential, K.EquipSlotTracked }) do
		for _, id in ipairs(api.GetCooldownViewerCategorySet(kind, true) or {}) do
			local info = api.GetCooldownViewerCooldownInfo(id)
			if info and not infos[id] then
				-- Flag 2 is HideByDefault: there, but off until it is put on.
				local hidden = bit.band(info.flags or 0, 2) ~= 0
				infos[id] = { info = info, kind = not hidden and info.category or nil }
				order[#order + 1] = id
			end
		end
	end
	if #order == 0 then return nil end

	local settings = _G.CooldownViewerSettings
	local manager = settings and settings.dataProvider and settings.dataProvider.layoutManager
	local layout = manager and manager.layouts and manager.activeLayoutID
		and manager.layouts[manager.activeLayoutID]
	local tag = CooldownViewerUtil and CooldownViewerUtil.GetCurrentClassAndSpecTag
		and CooldownViewerUtil.GetCurrentClassAndSpecTag()
	if layout and tag and layout.classAndSpecTag == tag then
		for id, saved in pairs(layout.cooldownInfo or {}) do
			if infos[id] and saved.category then infos[id].kind = tonumber(saved.category) end
		end
		if layout.orderedCooldownIDs then
			local theirs, have = {}, {}
			for _, list in ipairs({ layout.orderedCooldownIDs, order }) do
				for _, id in ipairs(list) do
					if infos[id] and not have[id] then
						have[id] = true
						theirs[#theirs + 1] = id
					end
				end
			end
			order = theirs
		end
	end

	-- The tracker names one rank; what is cast is the best one known.
	local best, ranks = {}, {}
	for _, id in ipairs(A.KnownSpells()) do
		local name = SpellNameIcon(id)
		if type(name) == "string" and not A.IsSecret(name) then
			best[name] = id
			ranks[name] = ranks[name] or {}
			table.insert(ranks[name], id)
		end
	end
	-- ONE SLOT FOR SEVERAL SPELLS: Seals is one entry, and its linked spells
	-- are the seals. The tracker shows whichever is on you (Joe, 2027-01-02).
	-- By every rank known, as the entry may name only one.
	local function Linked(info)
		local set
		for _, id in ipairs(info.linkedSpellIDs or {}) do
			set = set or {}
			set[id] = true
			for _, rank in ipairs(ranks[SpellNameIcon(id) or ""] or {}) do set[rank] = true end
		end
		return set
	end
	local out = {}
	for _, kind in ipairs({ K.Essential, K.Utility }) do
		for _, id in ipairs(order) do
			local e = infos[id]
			local info = e.info
			if e.kind == kind and info.isKnown and not info.isInvisible then
				local spell = info.overrideSpellID or info.spellID
				if info.equipSlot then
					out[#out + 1] = { slot = info.equipSlot,
						icon = GetInventoryItemTexture("player", info.equipSlot) }
				elseif spell then
					local name, icon = SpellNameIcon(spell)
					if name then
						out[#out + 1] = { name = name, id = best[name] or spell, icon = icon,
							linked = Linked(info) }
					end
				end
			end
		end
	end
	return out
end

--- What goes on the row: the tracker's, unless the player would rather pick.
function CF:RowCooldowns()
	return cfg().cooldownsFrom ~= "list" and self:TrackerCooldowns() or self:CooldownSpells()
end

--- Every spell you have with a cooldown worth a slot: name, id and icon, in
--  the player's order and then the spellbook's, the highest rank standing for
--  the rest. `all` keeps the
--  ones switched off, for the settings page.
function CF:CooldownSpells(all)
	local out, at = {}, {}
	local off, seen = cfg().cooldowns or {}, self:Seen()
	for _, id in ipairs(A.KnownSpells()) do
		local name, icon = SpellNameIcon(id)
		if type(name) == "string" and not A.IsSecret(name) then
			local base = GetSpellBaseCooldown and GetSpellBaseCooldown(id)
			if A.IsSecret(base) then base = nil end
			if (base and base >= COOLDOWN_MIN * 1000) or seen[name] then
				if at[name] then
					at[name].id, at[name].icon = id, icon
				elseif all or off[name] ~= false then
					local s = { name = name, id = id, icon = icon }
					at[name] = s
					out[#out + 1] = s
				end
			end
		end
	end
	local place, book = {}, {}
	for i, name in ipairs(cfg().order or {}) do place[name] = i end
	for i, s in ipairs(out) do book[s] = i end
	table.sort(out, function(a, b)
		local x, y = place[a.name] or math.huge, place[b.name] or math.huge
		if x ~= y then return x < y end
		return book[a] < book[b]
	end)
	return out
end

--- Move a cooldown `by` places. The whole order is written, this character's
--  first: a profile can be shared, and another's spells keep theirs behind.
function CF:MoveCooldown(name, by)
	local order, have, at = {}, {}, nil
	for i, s in ipairs(self:CooldownSpells(true)) do
		order[i], have[s.name] = s.name, true
		if s.name == name then at = i end
	end
	if not at or not order[at + by] then return false end
	order[at], order[at + by] = order[at + by], order[at]
	for _, other in ipairs(cfg().order or {}) do
		if not have[other] then order[#order + 1] = other end
	end
	cfg().order = order
	self:OnConfigChanged()
	return true
end

--- On or off the row; `name` nil for every one of them.
function CF:ShowCooldown(name, on)
	local off = cfg().cooldowns
	for _, s in ipairs(self:CooldownSpells(true)) do
		if name == nil or s.name == name then
			if on then off[s.name] = nil else off[s.name] = false end
		end
	end
	self:OnConfigChanged()
end

function CF:LearnCooldowns()
	if InCombatLockdown() then return end
	local seen, new = self:Seen(), false
	for _, id in ipairs(A.KnownSpells()) do
		local _, dur = CooldownOf(id)
		if not A.IsSecret(dur) and dur and dur >= COOLDOWN_MIN then
			local name = SpellNameIcon(id)
			if type(name) == "string" and not A.IsSecret(name) and not seen[name] then
				seen[name], new = true, true
			end
		end
	end
	return new
end

local CD = 26

local function CooldownIcon(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(CD, CD)
	f.icon = f:CreateTexture(nil, "ARTWORK")
	f.icon:SetAllPoints(f)
	f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	W.AddMask(f.icon, f, Media.texture.slotMask, f.icon)
	local cd = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
	cd:SetAllPoints(f)
	if cd.SetDrawEdge then cd:SetDrawEdge(false) end
	if cd.SetDrawBling then cd:SetDrawBling(false) end
	if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(false) end
	-- The client's count in our type, the size of the seal's beside it, and its
	-- shade in the icon's shape: both were the game's own (Joe, 2027-01-02).
	if cd.SetSwipeTexture then
		cd:SetSwipeTexture(Media.texture.slotMask)
		cd:SetSwipeColor(0.02, 0.01, 0.06, 0.72)
	end
	local count = cd.GetCountdownFontString and cd:GetCountdownFontString()
	if count then
		Media:SetFont(count, "unitName", math.floor(CD * 0.5))
		count:SetTextColor(1, 1, 1)
		count:ClearAllPoints()
		count:SetPoint("CENTER", cd, "CENTER", 0, 0)
	end
	f.cd = cd
	return f
end

--- The one of a slot's linked spells that is on you, laid over its picture: the
--  seal you are running, over Seals. Filled by the client, so it follows a
--  change of seal in a fight, which we may not read. None on, and the slot's
--  own picture shows.
local function ShowLinked(f, linked)
	if not (linked or f.live) or not W.AuraContainersAvailable() then return end
	if f.live then
		f.live.container:SetAuraGroupCandidateFilters("live", { includeSpellIDs = linked or {} })
		return
	end
	local r = AuraRow(f, { unit = "player", groups = {
		{ key = "live", filter = "HELPFUL|PLAYER", size = CD, max = 1, middle = true,
		  candidates = { includeSpellIDs = linked } } } })
	if not r.container then return end
	r.host:SetFrameLevel(f.cd:GetFrameLevel() + 2)
	r:Place(0, CD)
	f.live = r
end

--- One icon: grey with the client's own count while it is away. The global
--  cooldown is not a cooldown.
local function UpdateCooldown(f)
	local start, dur, info, gcd
	if f.slot then
		start, dur, info, gcd = GetInventoryItemCooldown("player", f.slot)
		info = nil
		if A.IsSecret(gcd) then gcd = nil end
	else
		start, dur, info = CooldownOf(f.id)
	end
	local away
	if gcd then
		away = false
	elseif info and type(info.isActive) ~= "nil" then
		away = info.isActive and not info.isOnGCD and true or false
	elseif A.IsSecret(dur) then
		away = false
	else
		away = (dur or 0) > 1.5 and (start or 0) > 0
	end
	f.icon:SetDesaturated(away)
	local v = away and 0.45 or 1
	f.icon:SetVertexColor(v, v, v)
	f.away = away
	if not away then
		f.cd:Hide()
		f.start = nil
		return
	end
	local durationOf = C_Spell and C_Spell.GetSpellCooldownDuration
	local d = durationOf and f.id and durationOf(f.id, true)
	if type(d) ~= "nil" and f.cd.SetCooldownFromDurationObject then
		f.cd:SetCooldownFromDurationObject(d)
		f.cd:Show()
	elseif not A.IsSecret(start, dur) then
		if f.start ~= start or f.dur ~= dur then
			f.start, f.dur = start, dur
			f.cd:SetCooldown(start, dur)
		end
		f.cd:Show()
	end
end

function CF:UpdateCooldowns()
	for i = 1, self.cdCount or 0 do UpdateCooldown(self.cooldowns[i]) end
end

--- Which spells, and how many: one row of eight, in a group or alone.
function CF:PickCooldowns()
	local spells = self:RowCooldowns()
	local n = math.min(#spells, 8)
	self.cdCount = n
	self.cdTitle:SetShown(n > 0)
	for i = 1, n do
		local f = self.cooldowns[i] or CooldownIcon(self.art)
		self.cooldowns[i] = f
		f.id, f.slot, f.start = spells[i].id, spells[i].slot, nil
		f.icon:SetTexture(spells[i].icon)
		ShowLinked(f, spells[i].linked)
		f:Show()
	end
	for i = n + 1, #self.cooldowns do self.cooldowns[i]:Hide() end
	self:UpdateCooldowns()
	return n
end

--- And where: along the bottom right, or on your own under your bars.
function CF:PlaceCooldowns(x, y)
	self.cdTitle:ClearAllPoints()
	self.cdTitle:SetPoint("TOPLEFT", self.art, "TOPLEFT", x + 2, -(y + 7))
	for i = 1, self.cdCount do
		At(self.cooldowns[i], self.art, x + 66 + (i - 1) * 31, y)
	end
end

-- ---------------------------------------------------------------------------
-- layout: out of combat only
-- ---------------------------------------------------------------------------

--- Hand a click button to the client: shown while its unit exists, and for a
--  threat row only out of a fight, when the row is where it rests.
local function Watch(b, how)
	if b.how == how then return end
	if b.how == "unit" and UnregisterUnitWatch then UnregisterUnitWatch(b) end
	if b.how == "rest" and UnregisterStateDriver then UnregisterStateDriver(b, "visibility") end
	b.how = how
	if how == "unit" and RegisterUnitWatch then
		RegisterUnitWatch(b)
	elseif how == "rest" and RegisterStateDriver then
		RegisterStateDriver(b, "visibility", "[combat] hide; [@" .. b.unit .. ",exists] show; hide")
	else
		b:Hide()
	end
end

--- What the layout depends on, as one string: when it changes, lay out again.
function CF:Signature()
	self.role = self:Role()
	local grouped = Grouped()
	local mode = "solo"
	if grouped or UnitExists("pet") then
		mode = (self.role == "healer" and grouped) and "boxes" or "list"
	end
	local tank = self:Tank()
	self.two = self:NeedsTwoLines(BUFF_W - (self.enchants.count or 0) * 21)
	local s = mode .. self.role .. tostring(tank) .. tostring(self.two) .. tostring(self.enchants.count)
	for _, unit in ipairs(ROWS) do
		if UnitExists(unit) then s = s .. unit end
	end
	return s, mode, tank
end

--- Its own size, and not a share of everything else's. Until it is given one
--  it is the size of the rest.
function CF:Size()
	return cfg().size or A.db.profile.scale or 1
end

--- Size it, growing and shrinking about where it hangs: a mover keeps its
--  place in the frame's own units, which have just changed.
function CF:Resize()
	local size, was = self:Size(), self.sized
	self.core:SetScale(size)
	self.sized = size
	local entry = A.Movers.registry.combatfocus
	if not entry or was == size then return end
	entry.default.y = HOME_Y * (A.db.profile.scale or 1) / size
	local saved = A.db.profile.anchors.combatfocus
	if was and saved and saved.x then
		saved.x, saved.y = saved.x * was / size, saved.y * was / size
	end
	A.Movers:Restore("combatfocus")
end

function CF:Layout()
	if not self.up then return end
	self:UpdateEnchants()
	-- In a fight it waits, and the tick asks again after it.
	self.stale = InCombatLockdown() and true or nil
	if self.stale then return end
	local sig, mode, tank = self:Signature()
	self.signature, self.mode, self.tank, self.tankNow = sig, mode, tank, tank
	wipe(classOf)
	local core = self.core
	self:Resize()
	local solo = mode == "solo"
	local past = (self.enchants.count or 0) * 21
	self.small:Line(BUFF_W - past):Place(LEFT_X + past, ICONS)
	local below = cfg().target ~= "top"
	local g = self:Heights(solo, self:PickCooldowns() > 0, below, self.two)
	self.heights = g
	At(self.selfSide, self.art, 0, g.self + g.tall - SELF_END, FULL_W, FULL_H)
	self:PlaceMob(g)
	self:PlaceCooldowns(solo and LEFT_X or RIGHT_X, solo and g.cooldowns or 171)
	self.rule:SetShown(not solo)
	-- Which end the target is at is which end the glass shortens from, so your
	-- own bars stay put either way.
	self.glass:ClearAllPoints()
	local end_ = below and "TOP" or "BOTTOM"
	self.glass:SetPoint(end_ .. "LEFT", core, end_ .. "LEFT", 0, 0)
	self.glass:SetPoint(end_ .. "RIGHT", core, end_ .. "RIGHT", 0, 0)
	self.list:SetShown(mode == "list")
	self.heal:SetShown(mode == "boxes")

	core:SetSize(solo and SOLO_W or FULL_W, g.height)

	local C = self.clicks
	At(C.player, core, LEFT_X, g.self + g.tall - 52, LEFT_W, 54)
	At(C.target, core, LEFT_X, g.mob - 2, LEFT_W, 30)
	Watch(C.player, "unit")
	Watch(C.target, "unit")

	-- The rows at rest, and their buttons under them.
	self:ArrangeRows(true)
	self:LayoutBoxes()
	for unit, b in pairs(C) do
		if unit ~= "player" and unit ~= "target" then
			if mode == "list" then
				local r = self.rows[unit]
				At(b, core, RIGHT_X, r.y or 20, RIGHT_W, 20)
				Watch(b, "rest")
			elseif mode == "boxes" and self.boxes[unit].at then
				local p = self.boxes[unit].at
				At(b, core, p[1], p[2], p[3], p[4])
				Watch(b, "unit")
			else
				Watch(b, nil)
			end
		end
	end
	for _, r in ipairs(self.auraRows) do r:Renew() end
	self:LayoutSwing()
	self:Refresh()
	self:MoveTimers()
end

--- What the breath bar stands over: the glass, or all of the block when the
--  target's debuffs and cast are above the glass.
function CF:Top()
	return self.mode == "solo" and cfg().target == "top" and self.core or self.glass
end

function CF:LayoutBoxes()
	local others = {}
	local tank = self.tank
	if tank == "player" or not self.boxes[tank or ""] then tank = nil end
	for unit, b in pairs(self.boxes) do b.at = nil b:Hide() end
	if self.mode ~= "boxes" then return end
	for _, unit in ipairs({ "party1", "party2", "party3", "party4", "pet" }) do
		if UnitExists(unit) and unit ~= tank then others[#others + 1] = unit end
	end
	local function put(unit, x, y, w, h)
		local b = self.boxes[unit]
		b.at = { x, y, w, h }
		At(b, self.heal, x, y, w, h)
		local big = unit == tank
		b.shield:SetShown(big)
		b.name:SetPoint("TOPLEFT", b.box.top, "TOPLEFT", big and 22 or 6, -5)
		b.name:SetWidth(big and 180 or (w - 12))
		-- Two debuffs at the very least, and always room for a buff of yours.
		local slots = math.max(2, math.min(4, math.floor((w - 31) / 21)))
		b.debuffs:Clip(slots)
		b.buffs:Clip(math.max(1, math.min(2, math.floor((w - 8 - slots * 21) / 21))))
		b.buffs:Place(4, h - 9)
		b.debuffs:Place(w - 4, h - 9)
		b:Show()
	end
	if tank then put(tank, RIGHT_X, 20, RIGHT_W, 66) end
	local n = #others
	-- No tank known: the others take both lines, two and two.
	local per = (tank or n <= 2) and math.max(n, 1) or 2
	if not tank and n > 4 then per = 3 end
	local w = math.min(tank and 101 or 155, (RIGHT_W - (per - 1) * 6) / per)
	for i, unit in ipairs(others) do
		local col, row = (i - 1) % per, math.floor((i - 1) / per)
		put(unit, RIGHT_X + col * (w + 6), (tank and 92 or 20) + row * 72, w, 66)
	end
end

-- ---------------------------------------------------------------------------
-- threat
-- ---------------------------------------------------------------------------

local read = {}      -- unit -> { holding, share, raw, secret }, reused

--- Every row's threat on the current target. Target and nothing else: the
--  client keeps any other unit's table to itself.
function CF:ReadThreat()
	local mob = UnitExists("target") and UnitCanAttack("player", "target")
	local holder, secret = nil, false
	for _, unit in ipairs(ROWS) do
		local r = read[unit] or {}
		read[unit] = r
		r.on, r.holding, r.share, r.raw = false, false, nil, nil
		if mob and UnitDetailedThreatSituation and UnitExists(unit) then
			local holding, _, share, raw = UnitDetailedThreatSituation(unit, "target")
			if type(share) ~= "nil" then
				r.on, r.share = true, share
				if A.IsSecret(holding, share, raw) then
					secret = true
				else
					r.holding, r.raw = holding and true or false, raw or 0
					if holding then holder = unit end
				end
			end
		end
	end
	self.holder, self.threatSecret = holder, secret
end

local rank = {}
local function ByThreat(a, b)
	local x, y = read[a], read[b]
	if x.on ~= y.on then return x.on end
	if x.on then
		if x.holding ~= y.holding then return x.holding end
		if x.share ~= y.share then return x.share > y.share end
		if x.raw ~= y.raw then return x.raw > y.raw end
	end
	return rank[a] < rank[b]
end

local order = {}
--- Put the rows in order: threat's in a fight, their fixed one out of it.
function CF:ArrangeRows(force)
	wipe(order)
	for i, unit in ipairs(ROWS) do
		rank[unit] = i
		if UnitExists(unit) then order[#order + 1] = unit end
	end
	if InCombatLockdown() and not self.threatSecret then table.sort(order, ByThreat) end
	local step = #order > 5 and 20 or 24
	local now = table.concat(order, " ")
	if now == self.arranged and not force then return end
	self.arranged = now
	for _, unit in ipairs(ROWS) do self.rows[unit]:Hide() self.rows[unit].y = nil end
	for i, unit in ipairs(order) do
		local r = self.rows[unit]
		r.y = 20 + (i - 1) * step
		At(r, self.list, RIGHT_X, r.y)
		r:Show()
	end
end

--- Has it gone wrong, or is it about to, and whose row says so. The judging
--  is the threat module's: one place decides, and the screen flash and the
--  nameplates agree with this.
function CF:Judge()
	self.state, self.warnRow, self.wrongRow = nil, nil, nil
	local TH = A:GetModule("threat")
	if not (TH and TH.enabled) then return end
	local mine = TH:For("player")
	-- Measured against some other mob, it says nothing about this one.
	if mine and mine.mob ~= "target" then mine = nil end
	local holder, tank = self.holder, self.tankNow
	if holder and tank and holder ~= tank then self.wrongRow = holder end
	if not mine then return end
	if mine.tier == TH.TIER.FAIL then
		self.state = RED
		self.wrongRow = holder
	elseif mine.tier == TH.TIER.WARN then
		self.state = ORANGE
		if mine.reason == "losing" then
			local best, most = nil, 0
			for _, unit in ipairs(ROWS) do
				local r = read[unit]
				if unit ~= "player" and r.on and (r.raw or 0) > most then best, most = unit, r.raw end
			end
			self.warnRow = best
		else
			self.warnRow = "player"
		end
	end
end

-- ---------------------------------------------------------------------------
-- drawing, ten times a second
-- ---------------------------------------------------------------------------

local function UpdateRow(r, tank)
	local unit = r.unit
	local t, v = r.threat, read[unit]
	t.bar:SetColors(unit == "pet" and PET or ClassColour(unit))
	t.name:SetText((UnitName(unit)))
	local shield = unit == tank
	r.shield:SetShown(shield)
	t.name:SetPoint("LEFT", t.top, "LEFT", shield and 21 or 7, 0)
	if v.on then
		t.bar:SetValue(v.share)
		t.value:SetFormattedText("%d%%", v.share)
	else
		t.bar:SetValue(0)
		t.value:SetText("")
	end
	Outline(t, (CF.wrongRow == unit and RED) or (CF.warnRow == unit and ORANGE)
		or (unit == "player" and WHITE) or nil)
	if r.health then
		FillHealth(r.health.bar, unit)
		W.HealthColor(r.health.bar:GetStatusBarTexture(), unit, HEALTH_STOPS)
		FillPower(r.power, unit)
	end
	if Offline(unit) or Dead(unit) then r:SetAlpha(0.4)
	elseif unit == "player" then r:SetAlpha(1)
	else W.RangeAlpha(r, unit, 0.55) end
end

local function UpdateBox(b, tank)
	local unit = b.unit
	if not b.at then return end
	b.name:SetText((UnitName(unit)))
	FillHealth(b.box.bar, unit)
	W.HealthColor(b.box.bar:GetStatusBarTexture(), unit, HEALTH_STOPS)
	b.box.bar:UpdateAbsorb(unit)
	FillPower(b.power, unit)
	-- Any mob at all, which the client will say of somebody in your group.
	local s = UnitThreatSituation and UnitThreatSituation(unit)
	if A.IsSecret(s) then s = nil end
	local aggro = s and s >= 2 and unit ~= tank and unit ~= "pet"
	b.aggro:SetShown(aggro and true or false)
	Outline(b.box, aggro and RED or nil)
	if Offline(unit) or Dead(unit) then b:SetAlpha(0.35)
	else W.RangeAlpha(b, unit, 0.4) end
end

--- Who to follow: a friend on focus, else the group's main assist, else the
--  tank. Never yourself.
function CF:AssistUnit()
	if self.role ~= "damage" or not Grouped() then return nil end
	if A.isCamelot and UnitExists("focus") and UnitCanAssist("player", "focus") then
		local me = UnitIsUnit("focus", "player")
		if A.IsSecret(me) or not me then return "focus" end
	end
	if GetPartyAssignment then
		for _, unit in ipairs(PARTY) do
			if UnitExists(unit) and GetPartyAssignment("MAINASSIST", unit) then return unit end
		end
	end
	local tank = self.tankNow
	return tank ~= "player" and tank or nil
end

function CF:UpdateAssist()
	local f, unit = self.assist, self:AssistUnit()
	f:SetShown(unit ~= nil)
	if not unit then return end
	f.who.name:SetText((UnitName(unit)))
	f.who.bar:SetColors(ClassColour(unit))
	local theirs = unit .. "target"
	local has = UnitExists(theirs)
	if not has then
		f.same:Hide()
		f.other:Hide()
		return
	end
	local same = false
	-- Passed on as it comes: it can be secret, and a secret has no truth.
	if UnitExists("target") then same = UnitIsUnit(theirs, "target") end
	if type(same) == "nil" then same = false end
	W.ShowFromBoolean(f.same, same)
	f.other:Show()
	A:GetModule("unitframes").AlphaByFlag(f.other, same, 0, 1)
	f.other.name:SetText((UnitName(theirs)))
	f.other.bar:SetColors(Palette:HealthColor(theirs))
	FillHealth(f.other.bar, theirs)
end

function CF:UpdateMob()
	local on = UnitExists("target") and true or false
	if self.mobOn ~= on then
		self.mobOn = on
		self.mob:SetShown(on)
	end
	-- Only on your own does the block shorten: in a group the right half still
	-- wants its height.
	local h = self.heights and (on and self.heights.full or self.heights.rest) or FULL_H
	if self.glassH ~= h then
		self.glassH = h
		self.glass:SetHeight(h)
	end
	if not on then return end
	local m = self.mobHealth
	m.name:SetText((UnitName("target")))
	FillHealth(m.bar, "target")
	m.bar:SetColors(Palette:HealthColor("target"))
	FillTargetPower(self.mobPower)

	local who = "targettarget"
	local has = UnitExists(who) and true or false
	self.pill:SetShown(has)
	self:SizeMob(has)
	if has then
		self.pill.name:SetFormattedText(L.combat_focus.on_who, (UnitName(who)))
		local player = UnitIsPlayer(who)
		if A.IsSecret(player) or player then self.pill.bar:SetColors(ClassColour(who))
		else self.pill.bar:SetColors(PET) end
		Outline(self.pill, self.wrongRow and RED or nil)
	end
end

local function PowerLabel(unit)
	local _, token = UnitPowerType(unit)
	if A.IsSecret(token) then return "" end
	return _G[token or "MANA"] or ""
end

function CF:UpdateSelf()
	local h = self.health
	h.name:SetText((UnitName("player")))
	h.bar:SetColors(ClassColour("player"))
	FillHealth(h.bar, "player")
	h.bar:UpdateAbsorb("player")

	-- The swing's track is for a fight. Out of one it is an empty bar.
	local SW = A:GetModule("swing")
	local swinging = InCombatLockdown() and SW and SW.on and true or false
	self.swingTrack:SetShown(swinging)
	self.swingHost:SetAlpha(swinging and 1 or 0)

	local p = self.power
	Fill(p.bar, UnitPower("player"), UnitPowerMax("player"))
	p.bar:SetColors(Palette:PowerColor("player"))
	p.name:SetText(PowerLabel("player"))

	local _, class = UnitClass("player")
	local _, token = UnitPowerType("player")
	local combo = class == "ROGUE" or (class == "DRUID" and token == "ENERGY")
	if self.comboOn ~= combo then
		self.comboOn = combo
		self.comboAt = nil
		p:SetWidth(combo and COMBO_W or LEFT_W)
		for _, d in ipairs(self.combo) do
			d.fill:SetShown(combo)
			d.rim:SetShown(combo)
			if not combo then d.glow:Hide() end
		end
	end
	if not combo then return end
	local n = GetComboPoints and GetComboPoints("player", "target") or 0
	if A.IsSecret(n) then n = 0 end
	if self.comboAt == n then return end
	self.comboAt = n
	local c = n >= 5 and GOLD or { 1, 0.54, 0.40, 1 }
	for i, d in ipairs(self.combo) do
		local lit = i <= n
		d.fill:SetVertexColor(c[1], c[2], c[3], lit and 1 or 0)
		d.rim:SetVertexColor(lit and c[1] or 0.6, lit and c[2] or 0.6, lit and c[3] or 0.6, 1)
		d.glow:SetVertexColor(c[1], c[2], c[3], 0.6)
		d.glow:SetShown(lit and n >= 5)
	end
end

function CF:UpdateEdge()
	local s = self.state
	if self.edge == s and self.edged then return end
	self.edge, self.edged = s, true
	self.glass:SetEdgeColor(s or Palette.c.glassEdge)
	self.glass:SetRimGlow(s)
end

-- ---------------------------------------------------------------------------
-- the settings page's preview
--
-- The block in a group, from the same pieces and the same heights, with a
-- made-up fight in it: who you are and your cooldowns are real. Nothing here
-- asks the client about a unit in a fight, so nothing can be secret.
-- ---------------------------------------------------------------------------

local ICON = "Interface\\Icons\\"
local SAMPLE_BUFFS = { { "Spell_Holy_PowerWordShield", 24, "18" }, { "Spell_Holy_WordFortitude", 17 },
	{ "Spell_Nature_Regeneration", 17 }, { "Spell_Holy_MagicalSentry", 17 } }
local SAMPLE_PARTY = {
	{ class = "WARRIOR", power = "rage", health = 0.72, full = 0.45, threat = 100 },
	{ class = "MAGE", power = "power", health = 1, full = 0.6, threat = 64, debuff = "Spell_Shadow_ShadowWordPain" },
	{ class = "ROGUE", power = "energy", health = 0.85, full = 0.8, threat = 51 },
	{ class = "PRIEST", power = "power", health = 0.3, full = 0.35, threat = 22 },
}

local function SampleIcon(parent, file, size, edge, say)
	local b = CreateFrame("Frame", nil, parent)
	b:SetSize(size, size)
	local icon, timer = Dress(b, { edge = edge }, size)
	icon:SetTexture(ICON .. file)
	timer:SetText(say or "")
	return b
end

local function SampleBar(f, share, colour)
	f:SetMinMaxValues(0, 1)
	f:SetValue(share)
	f:SetColors(colour)
end

local function BuildSample(strip)
	local p = CreateFrame("Frame", nil, strip)
	p:SetSize(FULL_W, FULL_H)
	p.glass = Glass.CreatePanel(p, { corner = 14, fill = "glassStrong" })
	p.glass:SetAllPoints(p)
	p.glass:SetFrameLevel(p:GetFrameLevel())
	local art = CreateFrame("Frame", nil, p)
	art:SetAllPoints(p)
	art:SetFrameLevel(p:GetFrameLevel() + 2)
	p.art = art
	local names = {}
	local myName = UnitName("player")
	for n in tostring(L.options.raid_frames.preview_names):gmatch("[^,]+") do
		if n ~= myName then names[#names + 1] = n end
	end

	-- Yours, in BuildSelf's own coordinates.
	local me = CreateFrame("Frame", nil, art)
	p.me = me
	p.health = At(NamedBar(me, LEFT_W, 20, 13), me, LEFT_X, 145, LEFT_W, 20)
	p.power = At(NamedBar(me, LEFT_W, 13, 10), me, LEFT_X, 167, LEFT_W, 13)
	p.cast = At(NamedBar(me, LEFT_W, 13), me, LEFT_X, 182, LEFT_W, 13)
	SampleBar(p.cast.bar, 0.55, CAST)
	local x = LEFT_X
	for _, b in ipairs(SAMPLE_BUFFS) do
		At(SampleIcon(me, b[1], b[2], nil, b[3]), me, x, ICONS - b[2])
		x = x + b[2] + 4
	end
	At(SampleIcon(me, "Spell_Shadow_CurseOfTounges", 24, PURPLE, "9"), me, LEFT_X + LEFT_W - 24, ICONS - 24)

	-- The target.
	p.mob = NamedBar(art, MOB_W, 20, 13)
	p.pill = NamedBar(art, 86, 20, 12)
	p.pill.name:ClearAllPoints()
	p.pill.name:SetPoint("CENTER", p.pill.top, "CENTER", 0, 0)
	p.pill.name:SetJustifyH("CENTER")
	p.pill.name:SetWidth(80)
	p.mob.name:SetText(L.options.combat_focus.target.name)
	p.mobPower = W.CreateBar(art, { height = 4, smooth = false, caps = true })
	p.mobCast = NamedBar(art, LEFT_W, 18, 12)
	SampleBar(p.mobCast.bar, 0.6, GOLD)
	p.mobCast.value:SetText(L.combat_focus.interrupt)
	p.mobBuff = SampleIcon(art, "Spell_Holy_Renew", 18)
	p.mobDebuff = SampleIcon(art, "Ability_Warrior_Sunder", 24, RED, "12")

	-- The other half: threat and health, or the healer's boxes.
	local line = art:CreateTexture(nil, "ARTWORK")
	line:SetTexture(Media.texture.flat)
	line:SetWidth(1)
	line:SetPoint("TOP", art, "TOPLEFT", RULE_X, -10)
	line:SetPoint("BOTTOM", art, "BOTTOMLEFT", RULE_X, 10)
	p.rule = line
	p.list = CreateFrame("Frame", nil, art)
	p.list:SetAllPoints(art)
	Title(p.list, L.combat_focus.threat):SetPoint("TOPLEFT", p.list, "TOPLEFT", RIGHT_X + 2, -5)
	Title(p.list, L.combat_focus.health):SetPoint("TOPLEFT", p.list, "TOPLEFT", RIGHT_X + 150, -5)
	p.rows = {}
	for i = 1, 5 do
		local r = CreateFrame("Frame", nil, p.list)
		At(r, p.list, RIGHT_X, 20 + (i - 1) * 24, RIGHT_W, 20)
		r.threat = At(NamedBar(r, 140, 18, 12), r, 0, 0, 140, 18)
		r.health = At(NamedBar(r, 66, 13), r, 150, 0, 66, 13)
		r.power = At(W.CreateBar(r, { height = 4, smooth = false, caps = true }), r, 150, 14, 66, 4)
		r.debuff = At(SampleIcon(r, "Spell_Shadow_ShadowWordPain", 19, PURPLE), r, 224, 0)
		p.rows[i] = r
	end
	p.heal = CreateFrame("Frame", nil, art)
	p.heal:SetAllPoints(art)
	Title(p.heal, L.combat_focus.party):SetPoint("TOPLEFT", p.heal, "TOPLEFT", RIGHT_X + 2, -5)
	for i, s in ipairs(SAMPLE_PARTY) do
		s.name = names[i] or ""
		local w = i == 1 and RIGHT_W or 101
		local b = NamedBar(p.heal, w, 61, 13, true)
		At(b, p.heal, RIGHT_X + math.max(0, i - 2) * 107, i == 1 and 20 or 92, w, 61)
		b.name:ClearAllPoints()
		b.name:SetPoint("TOPLEFT", b.top, "TOPLEFT", 6, -5)
		b.name:SetText(s.name)
		SampleBar(b.bar, s.health, s.health <= LOW and RED or GREEN)
		if s.debuff then
			At(SampleIcon(b.top, s.debuff, 19, PURPLE), b.top, w - 23, 38)
			Outline(b, PURPLE)
		end
		local pw = At(W.CreateBar(p.heal, { height = 3, smooth = false, caps = true }), b, 0, 63, w, 3)
		SampleBar(pw, s.full, Palette.c[s.power])
	end

	p.assist = CreateFrame("Frame", nil, art)
	At(p.assist, art, RIGHT_X, 148, RIGHT_W, 18)
	Title(p.assist, L.combat_focus.assist):SetPoint("LEFT", p.assist, "LEFT", 2, 0)
	local who = At(NamedBar(p.assist, 76, 17, 12), p.assist, 36, 0, 76, 17)
	who.name:SetWidth(66)
	who.name:SetText(names[1] or "")
	SampleBar(who.bar, 1, Palette:ClassColorOf("WARRIOR") or PET)
	Title(p.assist, L.combat_focus.same_target):SetPoint("LEFT", p.assist, "LEFT", 120, 0)

	p.cdTitle = Title(art, L.combat_focus.cooldowns)
	p.cdTitle:SetPoint("TOPLEFT", art, "TOPLEFT", RIGHT_X + 2, -178)
	p.cds = {}
	strip.focus = p
	return p
end

--- Drawn in the options window's strip, `w` by `h` at x, y. By the settings:
--  the role, which end the target is at, the size, the cooldowns; and faint
--  when it is switched off.
function CF:PaintPreview(strip, x, y, w, h)
	local p = strip.focus or BuildSample(strip)
	p:Show()
	p:SetAlpha(cfg().show == "off" and 0.35 or 1)
	-- Its size against the strip's most, which is as large as there is room for.
	local k = math.min(w / FULL_W, h / FULL_H)
	k = k * math.max(0.5, math.min(1, self:Size() / 1.2))
	p:SetScale(k)
	p:ClearAllPoints()
	p:SetPoint("CENTER", strip, "TOPLEFT", (x + w / 2) / k, -(y + h / 2) / k)
	local edge = Palette.c.glassEdge
	p.rule:SetVertexColor(edge[1], edge[2], edge[3], edge[4] or 1)

	local g = self:Heights(false, true, cfg().target ~= "top", false)
	At(p.me, p.art, 0, g.self + g.tall - SELF_END, FULL_W, FULL_H)
	At(p.mob, p.art, LEFT_X, g.mob, MOB_W, 20)
	At(p.pill, p.art, 246, g.mob, 86, 20)
	At(p.mobPower, p.art, LEFT_X, g.mob + 22, MOB_W, 4)
	At(p.mobBuff, p.art, LEFT_X, g.auras - 18)
	At(p.mobDebuff, p.art, LEFT_X + LEFT_W - 24, g.auras - 24)
	At(p.mobCast, p.art, LEFT_X, g.cast, LEFT_W, 18)
	local mine = ClassColour("player")
	p.health.name:SetText((UnitName("player")))
	SampleBar(p.health.bar, 0.8, mine)
	p.power.name:SetText(PowerLabel("player"))
	SampleBar(p.power.bar, 0.7, Palette:PowerColor("player"))
	SampleBar(p.mob.bar, 0.65, Palette.c.danger)
	SampleBar(p.mobPower, 0.5, Palette.c.power)

	local role = self:Role()
	p.list:SetShown(role ~= "healer")
	p.heal:SetShown(role == "healer")
	p.assist:SetShown(role == "damage")
	p.pill.name:SetFormattedText(L.combat_focus.on_who,
		role == "tank" and (UnitName("player")) or SAMPLE_PARTY[1].name)
	SampleBar(p.pill.bar, 1, role == "tank" and mine or Palette:ClassColorOf("WARRIOR") or PET)
	local you = { name = (UnitName("player")), threat = role == "tank" and 100 or 78, you = true }
	local rows = {}
	for i, s in ipairs(SAMPLE_PARTY) do
		-- With you the tank, theirs is the second warrior's.
		if i == 1 and role == "tank" then rows[1] = you end
		if i == 2 and role ~= "tank" then rows[#rows + 1] = you end
		rows[#rows + 1] = s
	end
	for i, r in ipairs(p.rows) do
		local s = rows[i]
		local share = (role == "tank" and i == 2) and 71 or s.threat
		r.threat.name:SetText(s.name)
		r.threat.value:SetFormattedText("%d%%", share)
		SampleBar(r.threat.bar, share / 100, s.you and mine or Palette:ClassColorOf(s.class) or PET)
		Outline(r.threat, s.you and WHITE or nil)
		r.health:SetShown(not s.you)
		r.power:SetShown(not s.you)
		r.debuff:SetShown(s.debuff ~= nil)
		if not s.you then
			SampleBar(r.health.bar, s.health, s.health <= LOW and RED or GREEN)
			SampleBar(r.power, s.full, Palette.c[s.power])
		end
	end

	local spells = self:RowCooldowns()
	local n = math.min(#spells, 8)
	p.cdTitle:SetShown(n > 0)
	for i = 1, math.max(n, #p.cds) do
		local f = p.cds[i] or CooldownIcon(p.art)
		p.cds[i] = f
		f:SetShown(i <= n)
		if i <= n then
			At(f, p.art, RIGHT_X + 66 + (i - 1) * 31, 171)
			f.icon:SetTexture(spells[i].icon)
			f.cd:Hide()
		end
	end
	p.fit = k
end

function CF:HidePreview(strip)
	if strip.focus then strip.focus:Hide() end
end

function CF:Refresh()
	if not self.up then return end
	self:ReadThreat()
	self:Judge()
	self:UpdateMob()
	self:UpdateSelf()
	self:UpdateEdge()
	if self.mode == "list" then
		self:ArrangeRows()
		local tank = self.tankNow
		for _, unit in ipairs(order) do UpdateRow(self.rows[unit], tank) end
		self:UpdateAssist()
	elseif self.mode == "boxes" then
		for unit, b in pairs(self.boxes) do
			if UnitExists(unit) then UpdateBox(b, self.tank) end
		end
	end
end

local function Tick(_, dt)
	if not CF.up then return end
	-- The group, the role or the tank changed: placed again once the fight
	-- lets us. Asked here rather than of six events that each miss a case.
	CF.slow = (CF.slow or 0) + (dt or 0.1)
	local slow = CF.slow >= 0.5
	if slow then
		CF.slow = 0
		if not InCombatLockdown() and (CF.stale or CF:Signature() ~= CF.signature) then CF:Layout() end
		CF.tankNow = CF:Tank()
	end
	CF:Refresh()
	if not slow then return end
	CF:UpdateCooldowns()
	for _, r in ipairs(CF.auraRows) do r:Update() end
	CF:UpdateEnchants()
	if not InCombatLockdown() then
		CF:LearnShortBuffs()
		if not GetSpellBaseCooldown and CF:LearnCooldowns() then CF:Layout() end
	end
end

-- ---------------------------------------------------------------------------
-- up and down
-- ---------------------------------------------------------------------------

--- Should the block be up right now?
function CF:Wanted()
	if not self.enabled then return false end
	local show = cfg().show
	if show == "always" then return true end
	if show == "party" then return Grouped() and not InRaid() end
	return false
end

--- Blizzard's own, kept away: the modules that hide them are held, and the
--  party frames give theirs back as they go.
function CF:HideBlizzard()
	for _, name in ipairs({ "unitframes", "partyframes", "auras" }) do
		local m = A:GetModule(name)
		if m and m.HideBlizzard then m:HideBlizzard() end
	end
end

function CF:RegisterEvents()
	for _, e in ipairs(CAST_EVENTS) do
		A:RegisterEvent(self, e, function(_, _, unit)
			if unit == "player" or unit == "target" or unit == "focus" then CF:Cast(unit) end
		end)
	end
	-- Era's casts for a target come from the library as well as the client.
	local lib = LibStub and LibStub("LibClassicCasterino", true)
	if lib and not self.hooked then
		self.hooked = true
		for _, e in ipairs(CAST_EVENTS) do
			lib.RegisterCallback(self, e, function(_, unit)
				if unit == "target" then CF:Cast("target") end
			end)
		end
	end
	local function renew(unit)
		for _, r in ipairs(CF.auraRows) do
			if r.unit == unit then r:Renew() end
		end
	end
	A:RegisterEvent(self, "PLAYER_TARGET_CHANGED", function()
		-- Shown first: a hidden container is not listening.
		CF:Refresh()
		renew("target")
		CF:Cast("target")
	end)
	if A.isCamelot then
		A:RegisterEvent(self, "PLAYER_FOCUS_CHANGED", function() CF:Cast("focus") end)
		-- The tracker's settings changed. The tick reads them, once Blizzard's
		-- own listeners are done.
		if EventRegistry and EventRegistry.RegisterCallback and not self.tracking then
			self.tracking = true
			EventRegistry:RegisterCallback("CooldownViewerSettings.OnDataChanged",
				function() CF.stale = true end, self)
		end
	else
		A:RegisterEvent(self, "UNIT_AURA", function(_, _, unit)
			for _, r in ipairs(CF.auraRows) do
				if r.unit == unit then r:Update() end
			end
		end)
	end
	A:RegisterEvent(self, "SPELL_UPDATE_COOLDOWN", function() CF:UpdateCooldowns() end)
	A:RegisterEvent(self, "SPELLS_CHANGED", function() CF:Layout() end)
	A:RegisterEvent(self, "UNIT_INVENTORY_CHANGED", function(_, _, unit)
		if unit == "player" then CF:LayoutSwing() end
	end)
end

local OWN_EVENTS = { "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED", "UNIT_AURA",
	"SPELL_UPDATE_COOLDOWN", "SPELLS_CHANGED", "UNIT_INVENTORY_CHANGED" }

function CF:Up()
	if self.up then return self:Layout() end
	self:Build()
	self.up = true
	for _, name in ipairs(STANDS_IN_FOR) do A:HoldModule(name, BY) end
	self:HideBlizzard()
	self.core:Show()
	A.Movers:Register("combatfocus", self.core,
		{ point = "BOTTOM", relPoint = "BOTTOM", x = 0, y = HOME_Y }, L.movers.name.combatfocus)
	A.Fader:Register(self.core, {})
	A.Fader:Refresh()
	self:RegisterEvents()
	A:RegisterTicker(self, Tick)
	self:Layout()
	local SW = A:GetModule("swing")
	if SW then
		SW:Adopt({ host = self.swingHost, main = self.mainHand.bar, off = self.offHand.bar,
			layout = function() CF:LayoutSwing() end,
			casting = function() return CF.casts.player:IsShown() end,
			ranged = function(ranged)
				CF.mainHand.name:SetText(ranged and L.combat_focus.auto_shot or L.combat_focus.main_hand)
			end })
	end
	for unit in pairs(self.casts) do self:Cast(unit) end
	self:MoveTimers()
end

--- Breath, fatigue and feign death hang off the player's capsule, or off the
--  block while it has the capsule's place.
function CF:MoveTimers()
	local TM = A:GetModule("timers")
	if TM and TM.enabled then TM:Anchor() end
end

function CF:Down()
	if not self.up then return end
	self.up = false
	A:UnregisterTicker(self)
	for _, e in ipairs(CAST_EVENTS) do A:UnregisterEvent(self, e) end
	for _, e in ipairs(OWN_EVENTS) do A:UnregisterEvent(self, e) end
	for _, b in pairs(self.clicks) do Watch(b, nil) end
	for _, f in pairs(self.casts) do CastStop(f) end
	A.Fader:Unregister(self.core)
	A.Movers:Unregister("combatfocus")
	self.core:Hide()
	for _, name in ipairs(STANDS_IN_FOR) do A:ReleaseModule(name, BY) end
	-- After the unit frames, whose spine the swing goes back to.
	local SW = A:GetModule("swing")
	if SW then SW:Adopt(nil) end
	-- Lattice's own party frames are switched off: Blizzard's go back.
	local PF = A:GetModule("partyframes")
	if PF and not PF.enabled then PF:ShowBlizzard() end
	self:MoveTimers()
end

--- Put the screen where the setting says. Secure frames change hands here,
--  so in a fight it waits for the end of it.
local waiter = {}
function CF:Apply()
	if InCombatLockdown() then
		A:RegisterEvent(waiter, "PLAYER_REGEN_ENABLED", function()
			A:UnregisterEvent(waiter, "PLAYER_REGEN_ENABLED")
			CF:Apply()
		end)
		return
	end
	if self:Wanted() then self:Up() else self:Down() end
end

--- Before any module comes up: at login the frames this stands in for are
--  held rather than built and put away.
function CF:OnInitialize()
	local c = cfg()
	if c.enabled == false then return end
	if c.show == "always" or (c.show == "party" and Grouped() and not InRaid()) then
		for _, name in ipairs(STANDS_IN_FOR) do A.modules[name].heldBy = BY end
	end
end

function CF:OnEnable()
	A:RegisterEvent(self, "GROUP_ROSTER_UPDATE", function() CF:Apply() end)
	A:RegisterEvent(self, "PLAYER_ENTERING_WORLD", function()
		CF:Apply()
		if CF.up then CF:HideBlizzard() end
	end)
	self:Apply()
end

function CF:OnDisable() self:Apply() end

function CF:OnConfigChanged()
	self:Apply()
	if self.up then self.glass:SetShadow(A.db.profile.glass.shadow) end
end

function CF:OnSkinChanged()
	if not self.up then return end
	self.edged = nil
	self:Refresh()
end
