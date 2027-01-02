--[[--------------------------------------------------------------------------
	Lattice :: Swing - the swing timer on the spine (#27)

	WoW Forever only: Era has no swing API. Your upper hairline fills from your
	capsule toward the target on each swing and empties when it lands. Main
	hand and ranged share the stroke; the off hand has a thinner line of its
	own just above, so you can see each hand come back. Each line's name and
	countdown sit above them. While you cast, the swing hides and your cast
	lane takes the space. Out of reach, both dim.

	The client reports each swing as PLAYER_SWING (length, hand). A plain
	length runs our own tick. A secret one can't be timed by us, so the fill
	copies Blizzard's own bar instead: its secure code does the arithmetic and
	SetValue takes the secret as it is. Method from BetterSwingTimer
	(BlizzardTimer.lua:98-155). /lattice diag counts each kind.

	So Blizzard's three bars keep running, made invisible. Their fields and
	visibility are Edit Mode's, and writing them taints it
	(BlizzardTimer.lua:175-177). That includes the showSwingTimer CVar: its
	callback re-shows the bars in our call (Blizzard_SwingTimer.lua:42-50),
	so we never set it. With it off, a secret swing isn't drawn.
----------------------------------------------------------------------------]]

local ADDON, A = ...

local SW = A:NewModule("swing")
SW.alphaWas = {}   -- Blizzard bar -> its alpha before we hid it

local W, Palette = A.Widgets, A.Palette

local MAIN_H = 4      -- main hand / ranged: a cast lane's stroke
local OFF_H  = 2      -- off hand, on its own line
local OFF_Y  = 6      -- the off hand's line, above the main one
local SPINE_OFF = 4   -- your hairline, above the centre line (UnitFrames)
local OUT_OF_RANGE = 0.4
local LABEL_GAP = 3   -- the label row above the off hand's line
local PAIR_GAP = 10   -- between the main hand's label and the off hand's
local L = A.L

local BLIZZARD = { "SwingTimerMainHandFrame", "SwingTimerOffHandFrame", "SwingTimerRangedFrame" }

A.swingSource = { plain = 0, secret = 0, mirrored = 0 }

local function cfg() return A.Config:Module("unitframes") end

local function Fill(host, h, token, y)
	local bar = W.CreateBar(host, { height = h, smooth = false, rounded = false })
	bar:SetPoint("LEFT", host, "LEFT", 0, y)
	bar:SetPoint("RIGHT", host, "RIGHT", 0, y)
	bar:SetHeight(h)
	bar.bg:Hide()
	bar:SetMinMaxValues(0, 1)
	bar:SetValue(0)
	-- A cast lane's round tip and glow, so it reads as one (UnitFrames).
	local UF = A:GetModule("unitframes")
	local col = Palette.c[token]
	bar:SetColors(col)
	bar.cap = UF.LaneCap(bar, h, 0)
	bar.cap:SetVertexColor(col[1], col[2], col[3], col[4] or 1)
	bar.glow = UF.LaneGlow(bar, bar)
	bar.glow:SetVertexColor(col[1], col[2], col[3], 0.55)
	bar.fromRight = true   -- so the first Face places the cap
	bar:Hide()
	return bar
end

--- The label row: each shown line's name and countdown, the main hand's
--  nearest the origin, read in the fill's direction like a cast lane's.
function SW:Layout()
	if self.adopted then return self.adopted.layout() end
	if not self.label then return end
	local fromRight = self.main.fromRight
	local origin = fromRight and "RIGHT" or "LEFT"
	local lead = fromRight and "LEFT" or "RIGHT"
	local toward = fromRight and -4 or 4
	local prev
	for _, bar in ipairs(self.pair) do
		local on = bar:IsShown()
		bar.name:SetShown(on)
		bar.time:SetShown(on)
		if on then
			local first, second = bar.name, bar.time
			if fromRight then first, second = bar.time, bar.name end
			first:ClearAllPoints()
			second:ClearAllPoints()
			if prev then
				first:SetPoint("BOTTOM" .. origin, prev, "BOTTOM" .. lead,
					fromRight and -PAIR_GAP or PAIR_GAP, 0)
			else
				first:SetPoint("BOTTOM" .. origin, self.label, "BOTTOM" .. origin, 0, 0)
			end
			second:SetPoint("BOTTOM" .. origin, first, "BOTTOM" .. lead, toward, 0)
			prev = second
		end
	end
end

--- The countdown, written only when the tenth changes.
local function SetTime(bar, secs)
	local s = string.format("%.1f", secs)
	if bar.timeText ~= s then
		bar.timeText = s
		bar.time:SetText(s)
	end
end

local function Face(bar)
	if bar.plain then return end
	local UF = A:GetModule("unitframes")
	local fromRight = UF and UF.spine and UF.spine.playerRight or false
	if bar.fromRight ~= fromRight then
		bar.fromRight = fromRight
		bar:SetReverseFill(fromRight)
		bar.cap:ClearAllPoints()
		bar.cap:SetPoint("CENTER", bar:GetStatusBarTexture(), fromRight and "LEFT" or "RIGHT", 0, 0)
	end
end

--- A landed swing's full line fades out under the next one, so it doesn't
--  just vanish. Its own frame: the next swing's timing is untouched.
local function Land(bar)
	if bar.plain then return end
	local ghost = bar.ghost
	Face(ghost)
	W.StopFade(ghost)
	ghost.__aetherWant, ghost.__aetherFadeSecs = 0, W.LAND_SECS
	ghost:Show()
	W.DriveFade(ghost)
end

local function Tick(bar)
	local elapsed = GetTime() - bar.start
	if elapsed >= bar.dur then
		bar:SetScript("OnUpdate", nil)
		bar:Hide()
		Land(bar)
		SW:Layout()
		return
	end
	bar:SetValue(elapsed / bar.dur)
	SetTime(bar, bar.dur - elapsed)
end

local function Start(bar, dur)
	Face(bar)
	bar.mirror = nil
	bar.start, bar.dur = GetTime(), dur
	bar:SetValue(0)
	SetTime(bar, dur)
	bar:Show()
	bar:SetScript("OnUpdate", Tick)
	SW:Layout()
end

local function Stop(bar)
	bar.mirror = nil
	bar:SetScript("OnUpdate", nil)
	bar:Hide()
	if bar.ghost then
		W.StopFade(bar.ghost)
		bar.ghost:Hide()
	end
	SW:Layout()
end

function SW:Build(spine)
	local host = CreateFrame("Frame", nil, spine)
	host:SetPoint("LEFT", spine, "LEFT", 0, SPINE_OFF)
	host:SetPoint("RIGHT", spine, "RIGHT", 0, SPINE_OFF)
	host:SetHeight(MAIN_H)
	-- Under the cast lanes, which sit a level above the spine.
	host:SetFrameLevel(spine:GetFrameLevel())
	self.host = host
	self.main = Fill(host, MAIN_H, "laneSwing", 0)
	self.off = Fill(host, OFF_H, "laneSwingOff", OFF_Y)
	self.pair = { self.main, self.off }
	for bar, spec in pairs({ [self.main] = { MAIN_H, "laneSwing", 0 },
			[self.off] = { OFF_H, "laneSwingOff", OFF_Y } }) do
		Face(bar)
		-- The landed line, full and under the next swing's fill.
		bar.ghost = Fill(host, spec[1], spec[2], spec[3])
		bar.ghost:SetValue(1)
		bar.ghost:SetFrameLevel(bar:GetFrameLevel())
		bar:SetFrameLevel(bar.ghost:GetFrameLevel() + 1)
	end

	-- The label row, above the off hand's line, where your cast name goes:
	-- a cast hides the swing (see UpdateShown), so the two never meet.
	local label = CreateFrame("Frame", nil, host)
	local y = OFF_Y + OFF_H / 2 + LABEL_GAP
	label:SetPoint("BOTTOMLEFT", host, "LEFT", 0, y)
	label:SetPoint("BOTTOMRIGHT", host, "RIGHT", 0, y)
	label:SetHeight(1)
	self.label = label
	for bar, token in pairs({ [self.main] = "laneSwing", [self.off] = "laneSwingOff" }) do
		bar.name = W.Text(label, "laneLabel", "LEFT")
		bar.time = W.Text(label, "laneLabel", "LEFT")
		W.Color(bar.name, Palette.c[token])
		W.Color(bar.time, Palette.c[token])
	end
	self.main.name:SetText(string.upper(L.swing.main_hand))
	self.off.name:SetText(string.upper(L.swing.off_hand))
	self:Layout()

	-- YOUR CAST SUPERSEDES THE SWING: while your lane is up, the swing lines
	-- and their labels go. The swing keeps its time underneath.
	local UF = A:GetModule("unitframes")
	if UF.cast then
		UF.cast:HookScript("OnShow", function() SW:UpdateShown() end)
		UF.cast:HookScript("OnHide", function() SW:UpdateShown() end)
	end
end

--- Shown while on, unless you're casting.
function SW:UpdateShown()
	if not self.host then return end
	local UF = A:GetModule("unitframes")
	local casting
	if self.adopted then casting = self.adopted.casting()
	else casting = UF.cast and UF.cast:IsShown() end
	self.host:SetShown(self.on and not casting)
end

--- Dim out of reach. nil from the client means it couldn't check, which is
--  not out of range (SwingTimerDocumentation.lua:35).
function SW:UpdateRange()
	if not self.host then return end
	local inRange = C_SwingTimer.IsTargetWithinSwingRange(self.last or Enum.PlayerSwingType.MainHand)
	if A.IsSecret(inRange) then inRange = nil end
	self.host:SetAlpha(inRange == false and OUT_OF_RANGE or 1)
end

function SW:OnSwing(dur, hand)
	if A.IsSecret(dur, hand) then
		A.swingSource.secret = A.swingSource.secret + 1
		return
	end
	if type(dur) ~= "number" or dur <= 0 or dur ~= dur or dur == math.huge then return end
	local s = A.swingSource
	s.plain = s.plain + 1
	-- For diag: the length the client gave, and the time to the next swing of
	-- that hand. A fill that never reaches the target means the first is longer.
	local key = (hand == Enum.PlayerSwingType.OffHand) and "off" or "main"
	local now = GetTime()
	if s[key .. "At"] then s[key .. "Gap"] = now - s[key .. "At"] end
	s[key .. "At"], s[key .. "Len"] = now, dur
	Start(self:FillFor(hand), dur)
end

--- The fill a hand draws on. A ranged shot and a melee swing share the main
--  stroke: the last one wins, and its range is the one that dims the line.
function SW:FillFor(hand)
	if hand == Enum.PlayerSwingType.OffHand then return self.off end
	if self.last ~= hand then
		self.last = hand
		self:UpdateRange()
		local ranged = (hand == Enum.PlayerSwingType.Ranged)
		if self.adopted then self.adopted.ranged(ranged)
		else self.main.name:SetText(string.upper(ranged and L.swing.ranged or L.swing.main_hand)) end
	end
	return self.main
end

--- Blizzard's bar started a swing. If its length is secret our tick can't
--  run, so the fill copies that bar until it clears.
local function OnBlizzardReset(frame)
	if not SW.on or not SW.host then return end
	if not A.IsSecret(frame.swingDuration) then return end
	local bar = SW:FillFor(frame.swingType)
	A.swingSource.mirrored = A.swingSource.mirrored + 1
	Face(bar)
	bar:SetScript("OnUpdate", nil)
	bar.mirror = frame
	bar:SetValue(0)
	bar:Show()
	SW:Layout()
end

-- Every frame of a swing, so no table per call.
local function OnBlizzardValue(frame, value)
	if not SW.host then return end
	if SW.main.mirror == frame then SW.main:SetValue(value) end
	if SW.off.mirror == frame then SW.off:SetValue(value) end
end

--- Blizzard's countdown, passed on as it is: it may be secret.
local function OnBlizzardTime(frame, fs)
	if not SW.host then return end
	for _, bar in ipairs(SW.pair) do
		if bar.mirror == frame then
			bar.timeText = nil
			bar.time:SetText(fs:GetText())
		end
	end
end

local function OnBlizzardClear(frame)
	if not SW.host then return end
	for _, bar in ipairs(SW.pair) do
		if bar.mirror == frame then
			Stop(bar)
			Land(bar)
		end
	end
end

--- Hooked once per bar: the copy for a secret swing, and alpha 0 whenever
--  Edit Mode sets the bar's opacity.
local function Hook(f)
	if f._latticeSwing then return end
	f._latticeSwing = true
	if f.ResetSwingTimer then hooksecurefunc(f, "ResetSwingTimer", OnBlizzardReset) end
	if f.ClearSwingTimer then hooksecurefunc(f, "ClearSwingTimer", OnBlizzardClear) end
	local sb = f.GetStatusBar and f:GetStatusBar()
	if sb then
		hooksecurefunc(sb, "SetValue", function(_, value) OnBlizzardValue(f, value) end)
	end
	local fs = f.GetTimeLabel and f:GetTimeLabel()
	if fs then
		hooksecurefunc(fs, "SetFormattedText", function() OnBlizzardTime(f, fs) end)
		hooksecurefunc(fs, "SetText", function() OnBlizzardTime(f, fs) end)
	end
	if f.UpdateSystemSettingOpacity then
		hooksecurefunc(f, "UpdateSystemSettingOpacity", function(self)
			if SW.blizzardHidden then
				SW.alphaWas[self] = self:GetAlpha()
				self:SetAlpha(0)
			end
		end)
	end
end

--- Blizzard's bars kept running for the copy, at alpha 0 unless the player
--  wants the client's frames left alone.
function SW:HideBlizzard()
	for _, name in ipairs(BLIZZARD) do
		local f = _G[name]
		if f then
			Hook(f)
			if cfg().hideBlizzard ~= false then
				if self.alphaWas[f] == nil then self.alphaWas[f] = f:GetAlpha() end
				f:SetAlpha(0)
				self.blizzardHidden = true
			end
		end
	end
end

--- Blizzard's bars back, at the opacity Edit Mode gave them.
--  Put back as we found them: calling Edit Mode's own opacity update from here
--  would run its code under our taint.
function SW:ShowBlizzard()
	if not self.blizzardHidden then return end
	self.blizzardHidden = nil
	for f, alpha in pairs(self.alphaWas) do
		f:SetAlpha(alpha)
		self.alphaWas[f] = nil
	end
end

local function EnableRangeChecks()
	local types = Enum.PlayerSwingType
	C_SwingTimer.EnableRangeCheck(types.MainHand, true)
	C_SwingTimer.EnableRangeCheck(types.Ranged, true)
end

--- The options toggle. Live both ways.
function SW:SetOn(on)
	on = on and true or false
	if on and not (self.enabled and A.isCamelot and C_SwingTimer) then return false end
	if on == (self.on or false) then return true end
	if on then
		local UF = A:GetModule("unitframes")
		if not self.adopted then
			if not (UF and UF.spine) then return false end
			if not self.host then self:Build(UF.spine) end
		end
		self.on = true
		self:UpdateShown()
		A:RegisterEvent(self, "PLAYER_SWING", function(_, _, dur, hand) SW:OnSwing(dur, hand) end)
		A:RegisterEvent(self, "PLAYER_SWING_RANGE_UPDATE", function(_, _, hand, inRange, checks)
			if A.IsSecret(hand, inRange, checks) or hand ~= SW.last then return end
			SW.host:SetAlpha((checks and not inRange) and OUT_OF_RANGE or 1)
		end)
		A:RegisterEvent(self, "PLAYER_TARGET_CHANGED", function() SW:UpdateRange() end)
		A:RegisterEvent(self, "PLAYER_ENTERING_WORLD", function()
			EnableRangeChecks()
			SW:HideBlizzard()
		end)
		EnableRangeChecks()
		self:HideBlizzard()
		self:UpdateRange()
	else
		self.on = false
		A:UnregisterEvent(self, "PLAYER_SWING")
		A:UnregisterEvent(self, "PLAYER_SWING_RANGE_UPDATE")
		A:UnregisterEvent(self, "PLAYER_TARGET_CHANGED")
		A:UnregisterEvent(self, "PLAYER_ENTERING_WORLD")
		if self.host then
			Stop(self.main)
			Stop(self.off)
			self.host:Hide()
		end
		self:ShowBlizzard()
	end
	return true
end

--- Draw on somebody else's bars instead of the spine's: Combat Focus has a
--  place for the swing and no spine. `a` is { host, main, off, layout(),
--  casting(), ranged(isRanged) }, its two bars marked `plain`; nil hands the
--  swing back to the spine. The timing, and the copying of a secret swing,
--  stay here.
function SW:Adopt(a)
	self:SetOn(false)
	if a then
		if not self.adopted then
			self.spined = { host = self.host, main = self.main, off = self.off, pair = self.pair }
		end
		self.host, self.main, self.off, self.pair = a.host, a.main, a.off, { a.main, a.off }
	elseif self.adopted then
		local s = self.spined or {}
		self.host, self.main, self.off, self.pair = s.host, s.main, s.off, s.pair
		self.spined = nil
	end
	self.adopted, self.last = a, nil
	if self.enabled then self:OnEnable() end
end

function SW:OnEnable()
	if not (A.isCamelot and C_SwingTimer and Enum.PlayerSwingType) then return end
	if cfg().showSwing == false then return end
	self:SetOn(true)
end

function SW:OnDisable()
	self:SetOn(false)
end
