local _, ns = ...

ns.locales.en = {
	-- Shared words
	ON = "on", OFF = "off", MORE = "More", CLOSE = "Close", CANCEL = "Cancel", SAVE = "Save", CLEAR = "Clear", BACK = "Back", OPEN = "Open Overseer",
	COPY = "Copy", COPY_TIP = "Send this text to the addon's author.", COPY_HOW = "The text is already selected. Press Ctrl+C.", FPS = "FPS", MS = "%s ms", SIZE = "Size %d%%",
	UNKNOWN = "Unknown addon", GAME = "The game itself", NOT_IN_COMBAT = "Not during combat. Try again after the fight.",
	JUST_NOW = "just now", MINUTES_AGO = "%d min ago", HOURS_AGO = "%d h ago",
	BUTTONS = "button/buttons", LINES = "line/lines", PARTS = "more part/more parts", TIMES = "time/times", ADDONS_ = "addon/addons",
	CHANGES = "change/changes", ERRORS = "error/errors", SETTINGS = "setting/settings", PLACES = "place/places", SUSPECTS = "suspect/suspects",

	-- Keys and the minimap button
	BIND_POINT = "Which addon is this?", BIND_WINDOW = "Open Overseer", BIND_DRAWER = "Open the addon buttons", BIND_METER = "Show or hide the FPS meter",
	BUTTON_HELP = "Click: open Overseer.\nRight click: quick menu.\nDrag it anywhere you like.",
	BUTTON_HELP_DRAWER = "Click: your addon buttons.\nRight click: quick menu.\nDrag it anywhere you like.",

	-- Welcome
	HELLO = "Overseer is watching your addons",
	HELLO_TEXT = "You have %s turned on. See what they do and how many frames they take.",
	HELLO_BUTTONS = "Your minimap buttons are now in one menu (%s). The button with the blocks opens it. To put them back, open the Minimap page.",

	-- Pages
	PAGE_OVERVIEW = "Overview", PAGE_ADDONS = "Addons", PAGE_JOURNAL = "What happened", PAGE_GRAPHICS = "Graphics", PAGE_MINIMAP = "Minimap",
	NOTE_OVERVIEW = "The essentials: FPS, buttons, graphics and errors.",
	NOTE_ADDONS = "Turn addons on and off and see which ones slow you down.",
	NOTE_JOURNAL = "What your addons did since you logged in, and how to undo it.",
	NOTE_GRAPHICS = "More frames where you run short of them. Your own settings are one click away.",
	NOTE_MINIMAP = "Keep the minimap clean: put addon buttons into one menu.",
	LANGUAGE = "Language", LANG_AUTO = "Game language",
	FONT = "Font", FONT_TIP = "Each language keeps its own font. Only fonts that have all its letters are offered.",

	-- Overview
	WHO_TITLE = "Which addon did that?",
	WHO_TEXT = "Point at any window, button or tooltip. Overseer names the addon behind it and lets you hide it or open its settings.",
	WHO_BUTTON = "Pick on screen",
	FPS_NOW = "FPS now", COST_SHARE = "Addons: %s of %s ms per frame (%d%%)", COST_WAIT = "Measuring the load from addons...",
	COST_OFF = "The game's addon profiler is off, so their load is hidden.", COST_BUTTON = "See what slows the game",
	MAP_TEXT = "Gather the addon buttons around the minimap into one menu. They keep working as before.",
	MAP_TAKEN = "%s already gathers the buttons. Turn its collecting off if you want Overseer to do it.",
	MAP_BUTTON = "Put into a menu", MAP_DONE = "Buttons gathered", MAP_DONE_TEXT = "%s in one menu by the minimap. Hover over its button to open it.", SET_UP = "Set up",
	GRAPHICS_TITLE = "Smooth graphics", GRAPHICS_ON = "Graphics are set up",
	GRAPHICS_TEXT = "Auto finds the places where your frames drop and lowers detail only there.", GRAPHICS_BUTTON = "Turn on Auto",
	JOURNAL_TITLE = "Since you logged in", JOURNAL_BUTTON = "Show",
	ALL_CALM = "No errors, no changed settings.", CHANGED_BY_ADDONS = "Addons changed %s",

	-- Addons
	SEARCH = "Search", NOTHING_FOUND = "Nothing found.", CHOOSE_ADDON = "Choose an addon on the left to see what it does.",
	SORT_NAME = "By name", SORT_COST = "Heaviest first", SORT_ON = "Only turned on", SORT_OFF = "Only turned off",
	WITH_PARTS = "and %s", VERSION = "Version %s",
	COSTS = "Takes %s per frame, %s%% of your frame time.", COSTS_NOTHING = "Hardly any load on the game.",
	HITCHES = "It froze the picture %s since you logged in.", IS_OFF = "This addon is turned off.",
	NEEDED_BY = "Needed by: %s", AND_MORE = " and %d more", SEEN_DOING = "What it did:",
	ITS_SETTINGS = "Its settings", OPEN_ADDON = "Open the addon", SHOW_ON_SCREEN = "Show it on screen", NOTHING_ON_SCREEN = "It has nothing on your screen right now.",
	SETS = "Addon sets", SETS_HELP = "Saved sets of addons", SET_USE = "Turn on exactly these", SET_SAVE = "Save what is on now", SET_SAVE_TEXT = "Give this set a name, for example Raid or Leveling.", SET_DELETE = "Delete %s",
	SCOPE = "Who the switches are for", SCOPE_ONE = "For this character", SCOPE_ALL = "For all characters", SCOPE_TIP = "Turn addons on and off for this character only, or for every character.",
	APPLY = "Apply and reload", UNDO = "Undo",

	-- The search for the culprit
	HUNT = "Find the culprit", HUNT_TITLE = "Something broken?", HUNT_FEW = "There is nothing to choose from: fewer than two addons are on.", HUNT_TIP = "Not sure which addon is to blame? Overseer finds it in a few reloads and a few simple questions.",
	HUNT_TEXT = "%s to check. Reloads needed: about %d. Each time half of the suspects is turned off and you answer one question. Your addons come back as they were at the end.",
	HUNT_GO = "Start and reload", HUNT_ASK = "Is the problem still there?", HUNT_STEP = "Step %d of %d. Check whether the problem still happens, then answer. %s left. The interface reloads after your answer.",
	HUNT_YES = "Yes, still there", HUNT_NO = "No, it is gone", HUNT_STOP = "Stop", HUNT_STOP_TIP = "Turns your addons back on as they were and reloads.",
	HUNT_FOUND = "Found it: %s", HUNT_FOUND_TEXT = "Your other addons come back after the reload. If the problem stays without this one, addons are not the cause.", HUNT_TURN_OFF = "Turn it off", HUNT_LEAVE = "Leave it on",

	-- What happened
	TAB_ALL = "All", TAB_ERROR = "Errors", TAB_SETTING = "Settings", TAB_SOUND = "Sounds", TAB_CHAT = "Chat",
	SAY_SETTING = "Changed \"%s\" from %s to %s", SAY_SOUND = "Played the sound %s", SAY_CHAT = "Wrote in chat: %s", SAY_BLOCKED = "The game stopped it from doing this: %s",
	KEEP_MINE = "Put back and hold", KEEP_TIP = "Puts it back to %s and holds it there, even if the addon changes it again.", STOP_KEEPING = "Stop holding",
	KEEPING = "Holding \"%s\" at %s", LOST_FIGHT = "This addon keeps changing the setting back. Look for it in the addon's own settings.",
	MUTE = "Mute", UNMUTE = "Unmute", MUTED = "Muted: %s", LISTEN = "Listen again", COPY_ERROR = "Error in %s",
	MY_RULES = "My rules: %d", CLICK_TO_END = "Click to end this",
	JOURNAL_EMPTY = "Nothing here yet.\nErrors, changed settings, sounds and chat lines from your addons will show up on this page.",

	-- Pointing
	POINT_START = "Point at something", POINT_START_NOTE = "A window, a button or a tooltip", POINT_HINT = "Don't click: Ctrl picks it, Esc leaves",
	KIND_INVISIBLE = "Invisible, but it catches your clicks", KIND_BUTTON = "Button", KIND_WINDOW = "Window or panel", KIND_GUESS = "Most likely this addon",
	TIP_LINES = "Tooltip lines from: %s", ABOUT_NAMED = "About %s", HIDE_WINDOW = "Hide it",
	HIDDEN = "%s is hidden", HIDDEN_NOTE = "Until you reload. To bring it back sooner, open the page What happened.", BRING_BACK = "Bring back",

	-- Graphics
	KIND_world = "Open world", KIND_town = "Small town", KIND_city = "Capitals", KIND_dungeon = "Dungeons", KIND_raid = "Raids", KIND_pvp = "Battlegrounds",
	LEVEL_own = "your settings", LEVEL_half = "slightly lighter", LEVEL_light = "lightest graphics", LEVEL_custom = "set by hand",
	STATUS = "%s: %s", NOW = "Now: %s",
	WHY_enough = "You reach %d FPS here. Nothing to change.", WHY_trying = "Trying out lighter graphics.", WHY_helps = "Lighter graphics give more frames here.", WHY_short = "%d FPS is out of reach here, about %d is realistic.",
	WHY_useless = "Lighter graphics hardly help here, so your settings stay.", WHY_new = "Still learning. Just play.",
	LEARNED = "Learned: %s",
	READY_TITLE = "Choose what suits you", READY_auto = "Auto", READY_looks = "Strong PC", READY_balance = "Average PC", READY_frames = "Weak PC",
	READY_NOTE_auto = "Measures each place while you play. Lowers detail only where you fall below %d FPS and only if it helps.",
	READY_NOTE_looks = "Your settings almost everywhere, slightly lighter in raids and battlegrounds.",
	READY_NOTE_balance = "Your settings outdoors, slightly lighter in capitals and dungeons, lightest in raids and battlegrounds.",
	READY_NOTE_frames = "Lightest graphics everywhere. In the open world and capitals, shadows, water, lighting and view distance stay yours: lower them under By hand.",
	READY_NOTE_own = "Overseer changes nothing. Your graphics are exactly as you set them.",
	READY_NOTE_mix = "Different places have different choices: see below and under Learned places.",
	GOAL = "Goal: %d FPS", GOAL_TITLE = "How many frames are enough?", GOAL_TIP = "Auto leaves your settings alone in places that reach this number. Elsewhere it lowers detail, but not every computer can reach every goal. Resolution, render scale and textures are never touched.", GOAL_SHORT_OPEN = "Auto can't reach %d FPS here: about %d is its best. For more, choose By hand and lower shadows, water, lighting and view distance.", GOAL_SHORT = "%d FPS is out of reach here: about %d is the most this place gives. Overseer keeps the picture decent and lowers neither resolution, render scale nor textures.", GOAL_CAPPED = "Your goal is %d FPS, but the game's own options limit it to %d. Raise that limit, or Auto will aim for it instead.", GOAL_ABOVE = "You get up to %d so far",
	MODE_auto = "Auto", MODE_own = "My settings", MODE_half = "Slightly lighter", MODE_light = "Lightest", MODE_custom = "By hand",
	MODE_NOTE_auto = "Measured for you", MODE_NOTE_own = "Nothing is changed", MODE_NOTE_half = "Between yours and the lightest", MODE_NOTE_light = "Most frames", MODE_NOTE_custom = "You choose each setting",
	TEST_PLACE = "Test this place", TEST_TIP = "The test compares your settings with the lightest graphics for %d seconds. The picture will change for a moment.", TEST_STOP = "Stop the test",
	TEST_RUNNING = "Measuring. Stand still and look at the busiest spot.",
	TEST_CAPPED = "Already %d FPS. That is your frame limit, there is nothing to gain here.", TEST_BOTH = "Now: %d FPS. With the lightest graphics: %d FPS.",
	TEST_HELPS = "That is %d%% more.",
	TEST_USELESS = "Hardly any difference. The limit may be the processor, addons or vertical sync.", TEST_OPEN = "The test does not change shadows, water, lighting or view distance here.",
	TEST_ADDONS = "Addons take %s of %s ms per frame.",
	RIVAL = "%s changes graphics too", RIVAL_NOTE = "%s changes the same graphics settings, so Overseer stepped aside. Turn that off there, then choose here again.",
	RESTORE = "Copy of my settings", RESTORE_TIP = "Commands that bring back your graphics without Overseer. Save them in a file and paste them into chat one line at a time.",
	HAND_TITLE = "By hand: %s", HAND_NOTE = "Pick a value for each setting in this kind of place. It can only be lower than your own.",
	HAND_OWN = "My value (%d)", HAND_LOWER = "Lower to %d", HAND_BLINKS = "The picture may blink for a moment when this changes outdoors, so Overseer waits until you stand still.",
	SET_ShadowQuality = "Shadows", SET_LiquidDetail = "Water", SET_LightMode = "Lighting", SET_ViewDistance = "View distance", SET_EnvironmentDetail = "Distant objects",
	SET_GroundClutter = "Grass", SET_ParticleDensity = "Particles", SET_SpellDensity = "Spell effects of others", SET_SSAO = "Soft shading in corners", SET_DepthEffects = "Depth effects", SET_ComputeEffects = "Fog and light effects",
	PLACES_BUTTON = "Learned places: %d", PLACES_TITLE = "Learned places", PLACES_NOTE = "Frames measured in each place. Give a place its own rule, or forget it to measure again.",
	PLACE_FOLLOW = "Same as the others", FORGET = "Forget this place", FPS_AT = "%s: %d FPS",
	LOOK_TITLE = "Your graphics are lower than before", LOOK_TEXT = "They were higher when you last logged out. If the game crashed, put them back. If you lowered them yourself, just close this.", LOOK_BACK = "Put them back",
	TEST_AWAY = "The game looked minimised, so the test was stopped. Keep it on screen and move the mouse now and then.",

	-- FPS meter
	METER = "FPS meter on screen", METER_LOW = "dips to %d", METER_ADDONS = "addons %s ms", METER_GRAPH = "Show the graph",
	METER_LOCK = "Lock and click through", METER_LOCK_NOTE = "Unlock it on the Settings page",
	METER_HIDE = "Hide the meter", METER_HELP = "The last minute and a half. Thin line: your goal. White line: a change of graphics. \"Dips\" shows your worst FPS.\nDrag to move, right click for options.",
	MARK = "Graphics: %s",

	-- Minimap
	COLLECT = "Gather addon buttons into one menu", COLLECT_HOVER = "Open the menu by hovering", DRAWER_NAMES = "Show names next to the buttons", OWN_BUTTON = "Overseer button on the minimap",
	OWN_BUTTON_TIP = "Without it, open Overseer with a key or by typing /overseer.",
	STATE_drawer = "In the menu", STATE_front = "Favorite, on top", FAVORITES_HINT = "Drag your favorites here", STATE_map = "On the minimap", STATE_hidden = "Hidden",
	MAP_NOTE_ON = "Where to keep each button:", MAP_NOTE_OFF = "Turn on gathering above, then choose a place for each button.",
	TAKEN_NOTE = "%s already holds some buttons. Overseer leaves those alone.", BUTTON_LOST = "Its addon keeps putting it back", NO_BUTTONS = "Your addons have no buttons on the minimap.",
	DRAWER_EMPTY = "No buttons here. Choose them on the Minimap page.",

	-- Settings page
	OPEN_TIP = "Everything else lives in the Overseer window.",
	WATCH_SOUND = "Log addon sounds", WATCH_SOUND_TIP = "Lets you find and mute a sound on the page What happened.",
	WATCH_CHAT = "Log what addons write in chat", WATCH_CHAT_TIP = "Shows which addon wrote a line in your chat.",
	MOTION = "Animations", MOTION_TIP = "Smooth movement in Overseer windows. They also turn off by themselves when frames are very low.",

	-- Settings that addons change most often
	CVAR_autolootdefault = "Auto loot", CVAR_nameplateshowenemies = "Enemy nameplates", CVAR_nameplateshowfriends = "Friendly nameplates",
	CVAR_nameplateshowall = "Always show nameplates", CVAR_nameplatemaxdistance = "Nameplate distance", CVAR_nameplateglobalscale = "Nameplate size",
	CVAR_nameplateselectedscale = "Size of the target's nameplate", CVAR_nameplateminalpha = "Nameplate transparency", CVAR_nameplatemotion = "Nameplate stacking",
	CVAR_cameradistancemaxzoomfactor = "Camera distance", CVAR_camerasmoothstyle = "Camera following", CVAR_uiscale = "Interface scale", CVAR_useuiscale = "Own interface scale",
	CVAR_scripterrors = "Show Lua errors", CVAR_chatstyle = "Chat style", CVAR_whispermode = "Whispers in a separate tab", CVAR_floatingcombattextcombatdamage = "Damage numbers",
	CVAR_floatingcombattextcombathealing = "Healing numbers", CVAR_enablefloatingcombattext = "Combat text", CVAR_actionbuttonusekeydown = "Cast on key press",
	CVAR_countdownforcooldowns = "Numbers on cooldowns", CVAR_sound_mastervolume = "Master volume", CVAR_sound_enableallsound = "Sound", CVAR_sound_enablesfx = "Sound effects",
	CVAR_sound_enablemusic = "Music", CVAR_sound_musicvolume = "Music volume", CVAR_sound_sfxvolume = "Effects volume", CVAR_sound_ambiencevolume = "Ambience volume", CVAR_sound_dialogvolume = "Dialog volume",
	CVAR_maxfps = "Frame limit", CVAR_maxfpsbk = "Frame limit in the background", CVAR_usemaxfps = "Use the frame limit", CVAR_renderscale = "Render scale", CVAR_gxvsync = "Vertical sync",
	CVAR_graphicsshadowquality = "Shadows", CVAR_graphicsviewdistance = "View distance", CVAR_graphicsgroundclutter = "Grass", CVAR_spellqueuewindow = "Spell queue window",
	CVAR_showtutorials = "Tutorials", CVAR_instantquesttext = "Instant quest text", CVAR_minimaptrackingshowall = "All minimap tracking", CVAR_rotateminimap = "Rotating minimap",
	CVAR_taintlog = "Taint log", CVAR_autoselfcast = "Self cast", CVAR_deselectonclick = "Keep the target when clicking the ground", CVAR_showtargetoftarget = "Target of target",
	CVAR_alwaysshowactionbars = "Always show action bars", CVAR_lockactionbars = "Locked action bars", CVAR_buffdurations = "Buff durations", CVAR_xpbartext = "Text on the experience bar",
	CVAR_softtargetinteract = "Interact key target", CVAR_softtargetenemy = "Automatic enemy target", CVAR_worldpreloadnoncritical = "World loading order",

	SAY_ERROR = "Error: %s",
	TURN_OFF = "Turn this addon off",
	TURNS_OFF = "Turns off after a reload.",
	TURNS_ON = "Turns on after a reload.",
	WITHOUT_IT = "Without it you would have about %d FPS more.",
	KEEP_LIGHT = "Keep it light here",
	MAP_CLEAN = "The minimap is clean",
	MAP_DONE_CLICK = "%s in one menu by the minimap. Click its button to open it.",
	JOURNAL_SOUNDS = "Sounds: %d",
	JOURNAL_CHAT = "Chat lines: %d",

	-- The settings page, the menu and the folded window
	PAGE_SETTINGS = "Settings", NOTE_SETTINGS = "How Overseer looks and behaves. Every change applies at once.", GROUP_LOOK = "Look",
	GROUP_SCREEN = "On your screen", WINDOW_SIZE = "Window size", BADGE = "Number on the button",
	BADGE_TIP = "It counts what is new on the page What happened.", BADGE_all = "Errors and settings", BADGE_error = "Only errors",
	BADGE_never = "Never", FIGHT_CLOSE = "Close the window in combat", PUT_BACK = "Reset positions",
	PUT_BACK_TIP = "The window, both buttons and the FPS meter return to their first places.", METER_ON = "Show the meter", METER_SIZE = "Meter size",
	NO_KEY = "Set a key", KEY_PRESS = "Press a key", KEY_TIP = "Click, then press the key you want. Esc cancels, right click removes the key.",
	KEY_TAKEN = "%s already does this: %s. Use it for Overseer instead?", KEY_HOW = "The other Overseer keys are in the game menu: Options, Keybindings, AddOns.", DOCK_BACK = "Click here to go back",
	POINT_AGAIN = "Ctrl: pick something else", COLLECT_OTHERS = "Also show addons that have no button", LAUNCH_TIP = "Click: open it.\nRight click: see it in Overseer.",
	NEWS = "What happened: %d new",
	BAG_BUTTON = "Addon menu button", BAG_TIP = "The one with the blocks. Without it, the Overseer button opens the menu.", BAG_HELP = "Click: your addon menu.\nRight click: choose what goes in.\nDrag it anywhere you like.",
	UPDATE_TITLE = "A new version is out", UPDATE_TEXT = "Overseer %s is here. You have %s.", UPDATE_LINK = "Get the link", UPDATE_BUTTON = "Version %s is out",
	UPDATE_WATCH = "Tell me about new versions", UPDATE_TIP = "Overseer cannot go online. It hears about a new version from guild and group members who already have it. All it sends them is the number of your version.",
}
