--[[--------------------------------------------------------------------------
	AetherUI :: Changelog

	What changed, newest first. This file is the source of two things that were
	previously written by hand in two places and drifted:

	  * the What's new card in the Toolbox, which showed a paragraph somebody
	    remembered to edit, marked read against a version number somebody else
	    remembered to bump;
	  * the full history behind the card's Notes link, which did not exist.

	The version is NOT written here. `## Version` in Lattice.toc is the single
	source of truth - it is what the client shows in its own addon list, what
	CurseForge reads, and what A.version already carries - so an entry here
	claiming a different one would be a second answer to a question that has
	one. What this file does is name the version each entry BELONGS to, and the
	harness refuses a build whose newest entry does not match the .toc. That is
	the check that makes "remember to write the notes" not a thing to remember.

	Numbering is major.minor.build:

	  major   a release with new features in it
	  minor   accumulated fixes and small enhancements
	  build   hotfixes between the two

	Use `addon-release bump` (see release.toml) rather than editing by hand - it
	writes the .toc and this file together, which is the whole point of them
	being one step.

	Style: each line is a sentence, present tense, about what the PLAYER can now
	do or now sees. Not "refactored LayoutContent" - that is what the commit
	message is for, and nobody reading a drawer wants it.
----------------------------------------------------------------------------]]

local ADDON, A = ...

--- Newest first. The harness enforces both that order and the match with the
--  .toc, so a hand-edit that puts an entry in the wrong place fails the build
--  rather than showing yesterday's news as today's.
A.CHANGELOG = {
	{
		version = "2.8.0",
		date    = "2026-12-30",
		lines   = {
			"New: Your target's frame shows how far away they are, like 20-25 yd. It's exact for people in your group, outside dungeons and raids. You can turn it off in the Unit frames settings.",
			"New: Pick the buffs you want to keep up, and their buttons glow gold when you don't have them. Choose them in the Action bars settings. On WoW Forever they don't glow for most buffs until a fight ends.",
			"New: Timed quests show their countdown in the quest tracker.",
			"Fixed (WoW Forever): a repeating error the first time you cast a dot in a fight after logging in.",
			"Fixed (WoW Forever): an error when you mouse over an elite.",
		},
	},
	{
		version = "2.7.0",
		date    = "2026-12-09",
		lines   = {
			"New: The in-flight console has a Back Issues button when the Back Issues addon is installed. It opens the magazine rack, and when you land it puts the magazine away and keeps your page. While you read, the console folds down to a strip at the bottom of the screen, with play/pause.",
			"Changed: Magazines have moved to the Back Issues addon. The console's Gossip tab, its magazine reader and the Magazine size setting are gone.",
			"Changed: Back Issues stays over Zen. Browsing the rack or reading a magazine keeps you in Zen, and Zen doesn't start just because you've been reading a page for a while.",
			"Fixed: The game menu and Spoken now show over the hidden interface in flight and in Zen.",
		},
	},
	{
		version = "2.6.2",
		date    = "2026-12-07",
		lines   = {
			"Fixed: Make room's Delete works again: the item goes as soon as you confirm.",
			"Fixed: Make room now asks when your bags fill during a fight, as soon as the fight ends.",
		},
	},
	{
		version = "2.6.1",
		date    = "2026-12-05",
		lines   = {
			"Fixed: Edit Mode no longer errors when you drag the chat window. Lattice moves and sizes the chat window itself now: /lattice unlock to move it, the corner to resize it.",
			"Fixed: No more blank lines in chat after some system messages.",
			"Changed: /aether and /aetherui are gone. Use /lattice.",
		},
	},
	{
		version = "2.6.0",
		date    = "2026-12-05",
		lines   = {
			"New (WoW Forever): Lattice now shows your swing timer on the line between your frame and your target's. The off hand gets its own thinner line. It hides while you cast and replaces Blizzard's swing bars. You can turn it off in the Unit Frames settings.",
			"Also turn on Blizzard's swing timer setting (Options > Advanced > Enable Swing Timer). Without it, Lattice misses the odd swing. Lattice can't turn this setting on for you without breaking Edit Mode.",
			"Fixed: Cyrillic, Greek, Chinese and Korean names and text showed as squares. Lattice's new font, Mimir Sans, has all of them.",
			"New: cast bars fade out when a cast finishes instead of vanishing.",
		},
	},
	{
		version = "2.5.0",
		date    = "2026-12-02",
		lines   = {
			"New: combo points can sit under the target's frame instead of yours (Settings > Class resources: Combo points). They only show on targets you can attack.",
			"New: target markers in a strip next to Party on the Toolbox during fights. You can turn it off under Settings > Toolbox: Target markers in fights.",
			"Fixed: target markers in the party panel didn't work.",
			"Fixed: bind mode bound the wrong button and could lose your keybinds. It now binds the button under the cursor, replaces the old key, and closes when a fight starts.",
			"Fixed (WoW Forever): combo points were wrong after switching targets.",
			"Fixed (WoW Forever): errors and stuck previews after closing Edit Mode.",
			"Fixed (WoW Forever): chat lines lost in dungeons, and errors in chat at the start of a boss fight.",
			"Fixed (WoW Forever): Make room's delete was blocked in a fight. It now asks again once the fight ends.",
			"Fixed (WoW Forever): errors from idle fade in dungeons.",
			"Fixed: an error from the flight console when logging out.",
		},
	},
	{
		version = "2.4.1",
		date    = "2026-11-25",
		lines   = {
			"New: Make room. When your bags are full, one press (bin button on the bags, or a key binding) deletes your cheapest safe item, or sells it at a merchant. Settings are under Conveniences.",
			"New: shift-click a quest in the quest log or tracker to link it in chat.",
			"Fixed: errors in chat from nameplates during dungeon boss fights.",
			"Errors Lattice catches are now kept between sessions in /lattice errors, and show up in BugSack.",
		},
	},
	{
		version = "2.4.0",
		date    = "2026-11-22",
		lines   = {
			"New: bags, talents and other windows you open during a flight now show over the hidden interface. You can turn this off under Settings > In-flight Entertainment Console: Show windows in flight.",
		},
	},
	{
		version = "2.3.2",
		date    = "2026-11-18",
		lines   = {
			"Fixed: errors from the chat window during boss fights in dungeons and raids. Chat messages which are protected (e.g. during boss fights in dungeons) are not styled anymore.",
		},
	},
	{
		version = "2.3.1",
		date    = "2026-11-14",
		lines   = {
			"Fixed: in dungeons and raids, friendly nameplates came back in Blizzard's style, and Shift-V couldn't turn them off.",
			"New setting under Settings > Nameplates: Friendlies in dungeons and raids. The game doesn't let addons draw friendly plates there, so you can choose names only in Lattice's font (the default), no friendly plates, or Blizzard's.",
			"Fixed: the arrow on the flight console pointed the wrong way.",
		},
	},
	{
		version = "2.3.0",
		date    = "2026-11-12",
		lines   = {
			"Selling junk at a vendor is now under Settings > Conveniences, and works with Blizzard's bags too.",
			"Fixed (WoW Forever): errors when using Blizzard's damage meter. Right-click menus now have a plain background in your theme's colour.",
			"Zen and Idle fade have moved to Settings > Conveniences.",
			"Fixed: profiles couldn't be deleted, and the profile list didn't always show them all.",
			"Fixed (WoW Forever): with Questie or TomTom installed, a character could forget its profile and show the tour again.",
			"Fixed: your imp or other demon could show another warlock's name on its nameplate.",
			"Fixed: text and sliders were cut off at the left edge of the settings window.",
			"Fixed: the page list in the settings window ran off the bottom.",
		},
	},
	{
		version = "2.2.0",
		date    = "2026-11-09",
		lines   = {
			"A loot window of Lattice's own, which opens wherever you put it in unlock mode.",
			"Bags can show one bag at a time.",
			"The XP bar shows your rested percentage and whether you are resting.",
			"Unit frames can face away from the centre of the screen.",
			"Lattice tells you once when someone in your guild or group has a newer version.",
			"WoW Forever: a Shaman's level disc is blue, as the client colours it.",
		},
	},
	{
		version = "2.1.4",
		date    = "2026-11-08",
		lines   = {
			"Fixed a stream of errors in instances on WoW Forever when another player's class or name was hidden from addons.",
		},
	},
	{
		version = "2.1.3",
		date    = "2026-11-07",
		lines   = {
			"Fixed (WoW Forever): opening Party on the Toolbox in a group could throw an error instead of opening the panel.",
		},
	},
	{
		version = "2.1.2",
		date    = "2026-11-07",
		lines   = {
			"Gap between player and target in Settings > Unit frames now works: it stretches the spine straight away and shows the gap you have, including one set by Ctrl-drag.",
			"While unlocked, Ctrl + mouse wheel over your frame or your target's stretches the spine. The unlock bar and a tooltip on both frames now mention Ctrl.",
			"Fixed (WoW Forever): changing a guild member's rank could be blocked with an error after you opened the Guild window from the Toolbox.",
			"Fixed (WoW Forever): some tooltips could throw an error during a fight.",
		},
	},
	{
		version = "2.1.1",
		date    = "2026-10-30",
		lines   = {
			"Your buffs no longer fall off the end of the row. Above your player frame they now take rows of eight, two rows by default, so world buffs past the first eight still show. Out of combat up to 16 show; in a fight every row fills.",
			"Choose how many rows you get (one to three) and how many buffs show out of combat under Settings > Auras > Buffs.",
			"Fixed: right-clicking an empty spot in your buff row could cancel one of your buffs. One gap remains: a spot that empties during a fight can still do it until the fight ends, because the game locks those buttons in combat.",
		},
	},
	{
		version = "2.1.0",
		date    = "2026-10-24",
		lines   = {
			"Raid frames. Everyone in your raid shows as a glass cell, group by group, with their class, name and health, and a number when they drop below 40%. Dead and offline players are struck through, and players out of your spells' range fade.",
			"Raid cells show every debuff, the ones you can dispel first, and the buffs you cast. A tank shows a shield and a healer a cross, as on your party frames.",
			"Click a cell to target that player, right-click for their menu. Your target and anyone pulling threat get an outline.",
			"Tanks are pinned above the raid as full frames. You can pin the healers and the boss's target too, and right-click anyone in the raid to pin or unpin them by name, up to five in all.",
			"Settings > Raid has the pins, groups as rows or columns, cell size, range fade and raid marks, with a live preview. The raid hangs from your player frame; move it in unlock mode.",
			"When your party becomes a raid, the party frames slide into it, and back out when it drops to five.",
			"Running the group lives on the Toolbox. Its Party node reads Raid in a raid. Assistants get the marks, ready check, countdown and role check, the raid leader gets Everyone is Assistant, and the heading counts who is alive in each role.",
			"Switch off Lattice's party or raid frames and Blizzard's come back. Switch off the Toolbox and Blizzard's raid tab comes back.",
			"Settings is always second to last on the Toolbox, above What's new.",
			"Fixed: the target of target frame stayed on screen after you left a dungeon.",
			"Fixed: tooltips for some addon buttons on the Toolbox, Leatrix Plus for one, were the wrong size.",
			"Fixed: action bars 1 and 2 had a thinner border than your other bars.",
		},
	},
	{
		version = "2.0.2",
		date    = "2026-10-14",
		lines   = {
			"Weapon enchants show again: Rockbiter, poisons, sharpening stones, oils and fishing lures each appear as a square at the right-hand end of your buff row, one per weapon. Hover it for the weapon's tooltip, which names the enchant and how long is left.",
			"On WoW Forever, a Focus frame. Use /focus, or Set Focus from a unit's right-click menu, and a smaller frame in the target's look appears below and to the right of your target, with its buffs, debuffs and casts. Switch it off or resize it under Settings > Unit frames.",
			"In unlock mode, a frame dropped on top of another can be picked up again. The smaller one sits on top, and Alt-click sends one behind so you can reach the one underneath.",
			"Opening a chest, a node or a door reads OPENING on the cast bar, not \"OPENING - NO TEXT\".",
			"Error reports (/lattice errors) list your other addons and their versions, so a report says what else was running.",
			"Fixed: in the Toolbox's Addons branch, some addons showed their folder name instead of their own name.",
		},
	},
	{
		version = "2.0.1",
		date    = "2026-10-12",
		lines   = {
			"The Toolbox can sit on the right. Pick Left or Right under Settings > Toolbox, or in unlock mode drag the Lattice glyph at the top of the Toolbox to the other half of the screen. The minimap and the World trunk move to the other side. While you drag, the screen shows where each one will land.",
			"The side is saved with your profile, so every character on it shares it, and a layout you copy or paste keeps it.",
			"On WoW Forever, the Toolbox Menu has the same buttons as the game's own menu, in the same order. A button the game greys out is greyed out here too, and says why.",
			"Buttons look the same everywhere. The main action is filled, the others are outlined, and on/off switches are the diamond from the settings window.",
			"Enter presses the main button in the tour, the bank bag confirmation and the layout window.",
			"Panel titles are all one size, and the settings, layout and error windows have the same border as the rest.",
			"Every piece of text a player sees can now be translated.",
			"Fixed on WoW Forever: opening Edit Mode from the game menu showed errors, and dragging a frame in Edit Mode near Lattice's frames could show hundreds of them. The frames Lattice replaces no longer appear in Edit Mode.",
			"Fixed on WoW Forever: the preview under Settings > Unit frames showed an error.",
			"Fixed: picking a countdown time in the Party branch did nothing and closed the branch.",
			"Fixed: some addons' minimap buttons (SmartBuff, for one) came back on the minimap instead of staying in the Toolbox's Addons branch.",
			"Fixed: after a full restart of the game, some button labels could come up blank until a /reload.",
		},
	},
	{
		version = "2.0.0",
		date    = "2026-10-11",
		lines   = {
			"AetherUI is now called Lattice. Same addon, new name. Your settings start fresh, and /lattice tour sets everything up again in about a minute.",
			"Full support for WoW Forever as it launches on November 4th, alongside Classic Era.",
			"The flight console now works on WoW Forever, including the new routes in Riverglades and Mount Hyjal.",
			"A new first-run tour. Your screen starts with just your own frame, and each stop adds the next piece and asks one thing about it. Run it again from Settings > Take the tour.",
			"The settings window is a map of your own screen: point at the thing you want to change, or search with /.",
			"Frames hang from each other now: the target from the player, your bars from the line between you and your target. Move one and what hangs from it comes too.",
			"Unlock mode shows how things connect: a dot field to snap to, the lines between frames, and an inspector. Drop a frame on another's junction to hang it from that one.",
			"Every action bar can be reshaped from its corner in unlock: any number of rows or columns, uneven shapes, wrapping down instead of across. Drag a bar's edge against another's to join them into one block.",
			"Each bar has its own opacity at rest and in a fight, can show only on hover, and can show its keybinds on its buttons. Hide a bar by dragging it to the row along the bottom in unlock; click it there to bring it back.",
			"Your whole layout is one line of text you can copy, share and paste back. Three starting layouts come with it: Rows, Block and Split.",
			"The quest tracker is now the World trunk under the minimap: your quests with their item buttons, and Mail, Tracking, Calendar and the music player as nodes. In a fight it draws up out of the way and leaves your active quest showing.",
			"On Classic Era, the Tracking node lists the tracking spells you know - click one to cast it - and wears the one that is on.",
			"The Toolbox is now the left trunk: Menu, Widgets, Addons, Settings, What's new, and Party while you're in a group.",
			"A branch off either trunk closes when you click anywhere else, like the game's own menus.",
			"Eight new skins: Amethyst, Sapphire, Emerald and Ruby, and Winter, Spring, Summer and Autumn, alongside Midnight, Dawn, Noon and Dusk. Pick one under Theme or in the tour.",
			"Cast bars are lanes on the line between you and your target, and breath and fatigue run along it too. Combo points and other class resources sit in a tray under your frame.",
			"Shields such as Power Word: Shield now show on your unit and party health bars, with a switch and a colour picker under Unit frames.",
			"On WoW Forever, an extra action button that appears mid-fight now shows. The taxi or vehicle leave button and the extra action share one slot.",
			"/lattice is the command now. /aether still works for this version.",
			"Fixed: with the game's chat timestamps on, \"Keep Blizzard's [1. General]\" switched off did nothing. The channel name now comes off as it should.",
			"Fixed: several settings descriptions showed a stray \"\\n\\n\" instead of a paragraph break.",
			"Fixed: scrolling the minimap past its furthest zoom out showed an error on Classic Era.",
			"Fixed: switching off the stance or extra bar did not stick; they came back on a form change or a taxi.",
			"Fixed: unlocking frames during a fight caused \"action blocked\" errors. It is now refused until the fight ends.",
			"Fixed: switching unit frames off left an invisible patch where your frames were that still targeted on a click.",
		},
	},
	{
		version = "1.1.0",
		date    = "2026-10-05",
		lines   = {
			"AetherUI now runs on the WoW Forever beta as well as Classic Era, and will support the full release when it launches on November 4th.",
			"AetherUI no longer restyles the game's own windows. The character sheet, spellbook, talents, vendors, mail and the rest are back to Blizzard's look. The work now goes into the HUD, bags, quest log, Toolbox, Zen and the flight console.",
			"The flight console isn't available on WoW Forever yet.",
			"Settings have a window of their own. Options > AddOns > AetherUI has a button that opens it.",
			"Action bars now use the game's own button size. If you never picked a slot size yourself, yours moves with it; one you chose is kept.",
			"The quest tracker no longer empties itself when a zone is folded in the quest log, and says so when quests are hidden behind one.",
			"Scrolling a list no longer throws an error.",
			"The Talents button is hidden below level 10 rather than offered and doing nothing, and appears the moment you reach it.",
			"Menu glyphs shrink with their row instead of overlapping each other on a narrow dock.",
			"Right-clicking the minimap cancels your tracking again.",
			"Turning a module off and on again puts its look back properly, rather than leaving Blizzard's art on top of ours.",
			"Numpad keybinds read as symbols - the numpad plus shows as N+ rather than NPLUS.",
			"Bug reports now carry the interface version they were taken on.",
		},
	},
	{
		version = "1.0.0",
		date    = "2026-08-25",
		lines   = {
			"Initial public release",
		},
	},
}

--- The entry the running build belongs to.
--
--  Matched by VERSION rather than assumed to be the first: the .toc is the
--  source of truth, and a build shipped from a working tree whose changelog was
--  not bumped should show the notes for what is actually running - which is the
--  older entry - rather than the notes for a version nobody has.
--
--  Falls back to the newest entry, because the alternative is a card with
--  nothing in it, and an empty card is a worse answer than a slightly early one.
function A:Notes(version)
	local list = A.CHANGELOG
	if not list or #list == 0 then return nil end
	version = version or A.version
	for _, entry in ipairs(list) do
		if entry.version == version then return entry end
	end
	return list[1]
end

--- Every entry, newest first. A function rather than the table itself so
--  callers cannot sort it out from under the harness's ordering check.
function A:NotesHistory()
	local out = {}
	for i, entry in ipairs(A.CHANGELOG or {}) do out[i] = entry end
	return out
end

--- "1.2.3" -> 1, 2, 3. Anything unparseable is zero, which sorts below every
--  real version rather than throwing.
function A:ParseVersion(s)
	if type(s) ~= "string" then return 0, 0, 0 end
	local a, b, c = s:match("^(%d+)%.(%d+)%.(%d+)")
	if not a then
		a, b = s:match("^(%d+)%.(%d+)")
		c = 0
	end
	return tonumber(a) or 0, tonumber(b) or 0, tonumber(c) or 0
end

--- Is `a` a later version than `b`? Component-wise, so 0.10.0 beats 0.9.9 -
--  a string compare gets that backwards and is the classic way this goes wrong.
function A:VersionNewer(a, b)
	local a1, a2, a3 = A:ParseVersion(a)
	local b1, b2, b3 = A:ParseVersion(b)
	if a1 ~= b1 then return a1 > b1 end
	if a2 ~= b2 then return a2 > b2 end
	return a3 > b3
end
