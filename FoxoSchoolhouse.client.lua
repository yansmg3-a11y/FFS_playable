-- Fan-made Foxo's Fun Schoolhouse style game. LocalScript in StarterPlayer > StarterPlayerScripts
-- PC: WASD, Shift run, 1-5/scroll pick slot, click item to grab, E or right-click use, Q look back, M music, F spawn/remove Foxo
-- Mobile: normal thumbstick and jump, tap items to grab, tap slots, RUN / USE / LOOK / MUSIC buttons
-- run only once: a second copy would break the first one
local env = getgenv and getgenv() or shared
if env.FoxoSchoolhouseLoaded then
	warn("Foxo's Schoolhouse is already loaded. Rejoin to load it again.")
	return
end
env.FoxoSchoolhouseLoaded = true

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local StarterGui = game:GetService("StarterGui")
local PathfindingService = game:GetService("PathfindingService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

-- ========= GITHUB SETTINGS =========
-- Change YOURNAME and YOURREPO. The repo must be public.
local BASE = "https://raw.githubusercontent.com/yansmg3-a11y/FFS_playable/main/"
local FOLDER = "FoxoAssets/" -- downloaded copies are saved here
-- Each value is a file name in the GitHub folder, or a Roblox asset ID number (for Studio)
local IMG = {
	items = "ItemSheet.png",
	slots = "ItemSlotsSheet.png",
	stamina = "StaminaBarSheet.png",
	health = "HealthBarSheet.png",
	extSheet = "Item_FireExtinguisherSheet.png",
	malletSheet = "Item_SwingingMalletSheet.png",
	bucket = "WaterBucketFall.png",
	splash = "WaterSplash.png",
	cursor = "CursorNew.png",
	foxo = "Foxo_AngerSheet_roblox.png",
	media = "Permis_MediaPlayer_Main.png",
	buttons = "Permis_MediaPlayer_ButtonSheet.png",
	viz = "Permis_MediaPlayer_Viz0Sheet.png",
	fail = "Foxo_TeleportFailSheet_roblox.png",
	drop = "Foxo_DeploymentToWarSheet_roblox.png",
	spark = "Particle_ExplosionSparkSheet.png",
}
local SFX = { splash = "sfx_WaterSplash.wav", slap = "Foxo_Slap.wav", spray = "", scream = "Foxo_Scream.wav",
	teleport = "sfx_Teleport.wav", fail = "sfx_TeleportFail.wav", loud = "Foxo_Loud.wav", revGrab = "Rev_RAA_0.wav", revWarn = "Rev_Liberty_0.wav", grab = "",
	mallet = "", clock = "", melodica = "",
	niceHey = "Nice_Hey0.wav", niceHey2 = "Nice_Hey2.wav", niceClick = "Nice_ClickOn.wav", niceAngry = "Nice_Angry3.wav",
	niceScream0 = "Nice_Scream0.wav", niceScream1 = "Nice_Scream1.wav", niceWin = "Nice_Win0.wav" }
local SONGS = {
	{ name = "Trail Intro", id = "trailIntro.wav" },
	{ name = "Trail", id = "trail.wav" },
	{ name = "Agony Tutorial", id = "agonyTutorial.wav" },
	{ name = "Graduation", id = "graduation.wav" },
	{ name = "Devtest Main", id = "devtest_main.wav" },
	{ name = "Devtest Loop", id = "devtest_loop.wav" },
}
local TOTAL_COMICS = 8

local cache = {}
local loadError -- first loading problem, shown on screen
local function asset(v)
	if type(v) == "number" then return v == 0 and "" or "rbxassetid://" .. v end
	if not v or v == "" then return "" end
	if cache[v] then return cache[v] end
	local ok, result = pcall(function()
		assert(writefile and isfile and getcustomasset, "this environment cannot load files from a URL")
		if makefolder and not isfolder("FoxoAssets") then makefolder("FoxoAssets") end
		local ext = string.lower(string.match(v, "%.(%w+)$") or "")
		local sub = (ext == "wav" or ext == "mp3" or ext == "ogg") and "sounds/" or "textures/"
		if makefolder and not isfolder(FOLDER .. sub) then makefolder(FOLDER .. sub) end
		local path = FOLDER .. sub .. v
		if not isfile(path) or (readfile and readfile(path):sub(1, 3) == "404") then
			assert(not BASE:find("YOURNAME"), "edit the BASE line with your GitHub name and repo")
			local data = game:HttpGet(BASE .. sub .. v)
			assert(data:sub(1, 3) ~= "404", "not found on GitHub: " .. sub .. v)
			writefile(path, data)
		end
		return getcustomasset(path)
	end)
	if not ok then
		loadError = loadError or (v .. ": " .. tostring(result))
		warn("Could not load " .. v .. ": " .. tostring(result))
		return ""
	end
	cache[v] = result
	return result
end

-- ========= COOPER FONT =========
local cooper
do
	local ttf = asset("CooperBlack.ttf")
	if ttf ~= "" then
		local ok, result = pcall(function()
			local family = { name = "FoxoCooper", faces = { { name = "Regular", weight = 400, style = "normal", assetId = ttf } } }
			writefile(FOLDER .. "cooper.json", game:GetService("HttpService"):JSONEncode(family))
			return Font.new(getcustomasset(FOLDER .. "cooper.json"))
		end)
		if ok then cooper = result else warn("Font failed: " .. tostring(result)) end
	end
end

-- item data: col,row = position on ItemSheet
local ITEMS = {
	oos = { name = "Foxo O's", col = 1, row = 0 },
	ext = { name = "Fire Extinguisher", col = 2, row = 0 },
	fire = { name = "Placeable Fire", col = 3, row = 0 },
	water = { name = "Water Bucket of Water", col = 4, row = 0 },
	clock = { name = "Slowly Ticking Clock", col = 0, row = 1 },
	rng = { name = "Bottle of RNG", col = 3, row = 1 },
	mallet = { name = "Swinging Mallet", col = 4, row = 1 },
	melodica = { name = "Melodica", col = 5, row = 1 },
}

local slots, selected = {}, 1
local stamina, hp, comics = 100, 100, 0
local running, looking = false, false
local lastHit = 0
local foxoOn = true
local dead = true -- nothing happens until a mode is picked
local eyeOffset = Vector3.zero
local DAMAGE = 999 -- one catch is a jumpscare
local mode, goalComics, roundId = "normal", TOTAL_COMICS, 0
local clones = {} -- extra Foxos for Clone Chaos
local survive, record, usedItem = 0, 0, false
pcall(function() record = tonumber(readfile(FOLDER .. "endless_record.txt")) or 0 end)

local world = Instance.new("Folder")
world.Name, world.Parent = "FoxoLocal", workspace

-- ========= UI HELPERS =========
local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn = "FoxoHUD", false
gui.IgnoreGuiInset = true
gui.Parent = player:WaitForChild("PlayerGui")

local function make(class, props, parent)
	local o = Instance.new(class)
	for k, v in props do o[k] = v end
	o.Parent = parent
	return o
end
local function image(parent, id, pos, size, props)
	local o = make("ImageLabel", { BackgroundTransparency = 1, Image = asset(id), Position = pos,
		Size = size, ResampleMode = Enum.ResamplerMode.Pixelated }, parent)
	for k, v in props or {} do o[k] = v end
	return o
end
local function text(parent, pos, size, str, ts)
	local label = make("TextLabel", { BackgroundTransparency = 1, Position = pos, Size = size, Text = str,
		Font = Enum.Font.Bodoni, TextSize = ts, TextColor3 = Color3.new(1, 1, 1), TextStrokeTransparency = 0,
		TextWrapped = true }, parent)
	if cooper then label.FontFace = cooper end
	return label
end
local function button(parent, pos, size, str, fn)
	local b = make("TextButton", { Position = pos, Size = size, Text = str, TextSize = 16,
		Font = Enum.Font.FredokaOne, BackgroundColor3 = Color3.fromRGB(255, 150, 0),
		TextColor3 = Color3.new(1, 1, 1) }, parent)
	make("UICorner", { CornerRadius = UDim.new(0.3, 0) }, b)
	if cooper then b.FontFace = cooper end
	b.Activated:Connect(fn)
	return b
end

local function sound(name)
	local id = asset(SFX[name])
	if id == "" then return end
	local s = make("Sound", { SoundId = id }, gui)
	s:Play()
	Debris:AddItem(s, 10)
end

-- dither fades: 14 patterns, from a few dots (0) to solid (13)
local function dither(parent, color, z)
	return image(parent, "NckDither.png", UDim2.new(), UDim2.fromScale(1, 1), { ImageRectSize = Vector2.new(320, 180),
		ScaleType = Enum.ScaleType.Crop, ImageColor3 = color, ImageTransparency = 0.999, ZIndex = z })
end
local function setDither(o, amount) -- 0 = nothing, 1 = solid
	local k = math.clamp(math.floor(amount * 14), 0, 14) - 1
	o.ImageTransparency = k < 0 and 0.999 or 0
	if k >= 0 then o.ImageRectOffset = Vector2.new(k % 3 * 320, k // 3 * 180) end
end

-- ========= NICEC00LKIDD INTRO =========
-- plays once before the game starts. Times are seconds into nckGames.wav
do
	local CELL_W, CELL_H, CROP_X, CROP_Y = 460, 325, 22, 0
	-- when each picture appears (19 pictures, the flash is number 17)
	local TIMES = { 0.03, 0.33, 0.63, 0.86, 1.16, 1.53, 1.87, 2.02, 2.36, 2.66, 3.00, 3.23,
		3.34, 3.56, 3.71, 3.86, 4.05, 4.65, 4.73 }
	local FLASH, FLASH_END = 4.05, 4.73
	local FADE, FADE_END = 5.45, 5.95

	local intro = make("ScreenGui", { Name = "NckIntro", IgnoreGuiInset = true, ResetOnSpawn = false,
		DisplayOrder = 100 }, player.PlayerGui)
	local back = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0),
		BorderSizePixel = 0, Active = true }, intro)
	local screen = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, back)
	make("UIAspectRatioConstraint", { AspectRatio = 4 / 3 }, screen)

	local sheets, ready = {}, true
	for i = 1, 4 do
		sheets[i] = image(screen, "NckIntro" .. i .. ".png", UDim2.fromScale(CROP_X / 480, CROP_Y / 360),
			UDim2.fromScale(CELL_W / 480, CELL_H / 360),
			{ ImageRectSize = Vector2.new(CELL_W, CELL_H), ImageTransparency = 0.999 })
		ready = ready and sheets[i].Image ~= ""
	end
	local flash = dither(screen, Color3.new(1, 1, 1), 2)
	local cover = dither(intro, Color3.new(0, 0, 0), 3)
	ready = ready and cover.Image ~= ""

	local music = make("Sound", { SoundId = asset("nckGames.wav"), Volume = 1 }, intro)

	if ready and music.SoundId ~= "" then
		pcall(function()
			game:GetService("ContentProvider"):PreloadAsync({ sheets[1], sheets[2], sheets[3], sheets[4], cover, music })
		end)
		local limit = os.clock() + 5
		while not music.IsLoaded and os.clock() < limit do task.wait() end

		music:Play()
		local began, shown = os.clock(), 0
		repeat
			local t = os.clock() - began
			while shown < #TIMES and t >= TIMES[shown + 1] do
				shown += 1
				local k = shown - 1
				for i, s in sheets do s.ImageTransparency = i == k // 6 + 1 and 0 or 0.999 end
				sheets[k // 6 + 1].ImageRectOffset = Vector2.new(k % 2 * CELL_W, k % 6 // 2 * CELL_H)
			end
			local white = 0
			if t >= FLASH and t < FLASH_END then white = 0.5 * (FLASH_END - t) / (FLASH_END - FLASH) end
			setDither(flash, white)
			setDither(cover, (t - FADE) / (FADE_END - FADE))
			RunService.RenderStepped:Wait()
		until t >= FADE_END + 0.2

		-- dither from black into the game, while the game sets itself up
		back:Destroy()
		music:Destroy()
		task.spawn(function()
			task.wait(1.2)
			local start = os.clock()
			repeat
				local left = 1 - (os.clock() - start) / 0.6
				setDither(cover, left)
				RunService.RenderStepped:Wait()
			until left <= 0
			intro:Destroy()
		end)
	else
		intro:Destroy()
	end
end

local captions = make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 0.82, 0), Size = UDim2.fromOffset(260, 150) }, gui)
make("UIListLayout", { VerticalAlignment = Enum.VerticalAlignment.Bottom,
	HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 4) }, captions)
local heard = {} -- captions that follow a place in the world
local function place(c, info)
	local offset = camera.CFrame:PointToObjectSpace(info.source())
	local angle = math.atan2(offset.X, -offset.Z) -- 0 = ahead, pi = behind
	c.Position = UDim2.fromScale(0.5 + math.sin(angle) * 0.34, 0.5 - math.cos(angle) * 0.32)
	info.scale.Scale = math.clamp(1.6 - offset.Magnitude / 60, 0.5, 1.5) -- close = big
end

-- the soft "keyboard" shape behind words
local function fadeBox(parent, position, size, str, textSize)
	local box = image(parent, "KeyboardFade.png", position, size,
		{ ScaleType = Enum.ScaleType.Slice, SliceCenter = Rect.new(40, 40, 252, 102), SliceScale = 0.35 })
	local label = text(box, UDim2.new(0, 8, 0, 0), UDim2.new(1, -16, 1, 0), str, textSize)
	label.TextWrapped = true
	return box, label
end

-- source: a Vector3, or a function that returns one. Leave it out for your own sounds
local function caption(str, source)
	local parent = source and gui or captions
	local c, label = fadeBox(parent, UDim2.new(), UDim2.fromOffset(200, 36), str, 20)
	if str == "*SLAP*" then label.TextColor3 = Color3.fromRGB(255, 210, 40) end
	if source then
		c.AnchorPoint = Vector2.new(0.5, 0.5)
		local point = type(source) == "function" and source or function() return source end
		heard[c] = { source = point, scale = make("UIScale", {}, c) }
		place(c, heard[c])
	end
	Debris:AddItem(c, 1.5)
end

RunService.RenderStepped:Connect(function()
	for c, info in heard do
		if c.Parent then place(c, info) else heard[c] = nil end
	end
end)

-- ========= HUD =========
-- same proportions as the 480p gameplay video, scaled to any screen
local scales = {}
local function scaled(o) table.insert(scales, make("UIScale", {}, o)) end
local function resize()
	local k = math.max(0.8, camera.ViewportSize.Y / 480 * 1.3)
	for _, u in scales do u.Scale = k end
end
camera:GetPropertyChangedSignal("ViewportSize"):Connect(resize)
local comicText = text(gui, UDim2.fromOffset(6, 58), UDim2.fromOffset(180, 26), "", 22)
scaled(comicText)
comicText.TextXAlignment = Enum.TextXAlignment.Left
comicText.TextColor3, comicText.TextStrokeTransparency = Color3.new(0, 0, 0), 1

local slotImg = image(gui, IMG.slots, UDim2.new(1, -6, 0, 4), UDim2.fromOffset(198, 50),
	{ ImageRectSize = Vector2.new(198, 50), AnchorPoint = Vector2.new(1, 0) })
scaled(slotImg)
local itemName = text(slotImg, UDim2.fromOffset(48, 50), UDim2.fromOffset(150, 50), "Nothing", 22)
itemName.TextColor3, itemName.TextStrokeTransparency = Color3.new(0, 0, 0), 1
itemName.TextXAlignment, itemName.TextYAlignment = Enum.TextXAlignment.Right, Enum.TextYAlignment.Top

local slotIcons = {}
local function refresh()
	slotImg.ImageRectOffset = Vector2.new(0, selected * 50)
	for i = 1, 5 do
		local it = ITEMS[slots[i]]
		slotIcons[i].ImageTransparency = it and 0 or 1
		if it then slotIcons[i].ImageRectOffset = Vector2.new(it.col * 32, it.row * 32) end
	end
	itemName.Text = ITEMS[slots[selected]] and ITEMS[slots[selected]].name or "Nothing"
	if mode == "endless" then
		comicText.Text = comics .. " Comics (Best " .. record .. ")"
	elseif mode == "clones" then
		comicText.Text = string.format("Survive %d:%02d", survive // 60, survive % 60)
	else
		comicText.Text = comics .. "/" .. TOTAL_COMICS .. " Comics"
	end
end
for i, x in { 24, 62, 99, 137, 174 } do
	local b = make("ImageButton", { BackgroundTransparency = 1, Position = UDim2.fromOffset(x - 17, 8),
		Size = UDim2.fromOffset(34, 34), Image = asset(IMG.items), ImageRectSize = Vector2.new(32, 32) }, slotImg)
	b.Activated:Connect(function() selected = i; refresh() end)
	slotIcons[i] = b
end

local function bar(sheet, pos)
	local holder = image(gui, 0, pos, UDim2.fromOffset(170, 41), { AnchorPoint = Vector2.new(0, 1) })
	scaled(holder)
	image(holder, sheet, UDim2.fromOffset(7, 7), UDim2.fromOffset(156, 26), -- back: bottom strip
		{ ImageRectOffset = Vector2.new(0, 67), ImageRectSize = Vector2.new(156, 26), ZIndex = 1 })
	local fill = image(holder, sheet, UDim2.fromOffset(7, 7), UDim2.fromOffset(156, 26), -- fill: middle strip
		{ ImageRectOffset = Vector2.new(0, 41), ImageRectSize = Vector2.new(156, 26), ZIndex = 2 })
	image(holder, sheet, UDim2.new(), UDim2.fromScale(1, 1), { ImageRectSize = Vector2.new(170, 41), ZIndex = 3 })
	return holder, function(a)
		a = math.clamp(a, 0, 1)
		fill.Size = UDim2.fromOffset(156 * a, 26)
		fill.ImageRectSize = Vector2.new(math.max(1, 156 * a), 26)
		fill.Visible = a > 0
	end
end
local _, setStamina = bar(IMG.stamina, UDim2.new(0, 6, 1, -6))
local hpHolder, setHp = bar(IMG.health, UDim2.new(0, 6, 1, -70))
resize()

-- small dot in the middle of the screen
make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(3, 3), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0 }, gui)

-- ========= PLAYER =========
local function getChar()
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local r = c and c:FindFirstChild("HumanoidRootPart")
	if h and r and h.Health > 0 then return h, r, c end
end

local function floorAt(pos)
	local p = RaycastParams.new()
	p.FilterDescendantsInstances = { player.Character, world }
	local hit = workspace:Raycast(pos + Vector3.new(0, 2, 0), Vector3.new(0, -30, 0), p)
	return hit and hit.Position or pos - Vector3.new(0, 3, 0)
end

local function billboard(cf, sheet, w, h, life)
	local p = make("Part", { Anchored = true, CanCollide = false, CanQuery = false, Transparency = 1,
		Size = Vector3.one, CFrame = cf }, world)
	local bb = make("BillboardGui", { Size = UDim2.fromScale(w, h), LightInfluence = 0 }, p)
	local img = image(bb, sheet, UDim2.new(), UDim2.fromScale(1, 1))
	if life then Debris:AddItem(p, life) end
	return p, img
end

local function animate(img, fw, fh, count, delayTime)
	task.spawn(function()
		for i = 0, count - 1 do
			img.ImageRectSize = Vector2.new(fw, fh)
			img.ImageRectOffset = Vector2.new(i * fw, 0)
			task.wait(delayTime)
		end
	end)
end

-- solid floor under pos (searching from "up" studs above it). nil if there is none
local function ground(pos, up)
	local ignore = { world }
	for _, other in Players:GetPlayers() do
		if other.Character then table.insert(ignore, other.Character) end
	end
	local p = RaycastParams.new()
	p.FilterDescendantsInstances = ignore
	p.RespectCanCollide = true
	local hit = workspace:Raycast(pos + Vector3.new(0, up, 0), Vector3.new(0, -500, 0), p)
	return hit and hit.Position
end

-- a floor spot near the player, on the same level as them
local function spotNear(root, distance)
	local floor = ground(root.Position, 0)
	local spot = floor and ground(floor + root.CFrame.LookVector * distance, 3)
	if spot and math.abs(spot.Y - floor.Y) < 4 then return spot end
end

-- ========= THE SCHOOL MODEL =========
-- built from the model's flat pieces, far away from the Roblox map
local SCHOOL_AT = Vector3.new(20000, 500, 20000)
local SCHOOL_SCALE = 5 -- studs per model unit (halls are 10 studs wide and tall)
local schoolOn, schoolFolder, returnTo = false, nil, nil

local function schoolPoint(x, y, z) -- model position -> place in the game
	return SCHOOL_AT + (Vector3.new(x, y, z) - Vector3.new(-47, 0, 17)) * SCHOOL_SCALE
end

local buildSchool, randomSchoolSpot, moveToSchool
local lightSchool -- colors the school for a mode
local whoIsNear -- positions of everyone who opens doors, filled in below
do
	local BOXES = {
		{-77,1,43,0.1,2,8,2}, {-69,1,40,0.1,2,2,2}, {-69,1,52,0.1,2,18,2}, {-67,5,58,0.1,2,6,2},
		{-65,1,35,0.1,2,8,2}, {-65,1,51,0.1,2,12,2}, {-63,1,36,0.1,2,6,2}, {-61,5,58,0.1,2,6,2},
		{-59,1,27,0.1,2,8,2}, {-59,1,47,0.1,2,4,2}, {-57,3,42,0.1,2,6,2}, {-57,1,36,0.1,2,6,2},
		{-57,1,53,0.1,2,8,2}, {-57,1,67,0.1,2,12,2}, {-55,1,36,0.1,2,6,2}, {-55,1,51,0.1,2,12,2},
		{-55,5,58,0.1,2,6,2}, {-51,2,27,0.1,4,8,2}, {-51,1,46,0.1,2,2,2}, {-51,1,53,0.1,2,8,2},
		{-49,2,29,0.1,4,4,2}, {-49,1,35,0.1,2,4,2}, {-49,1,55,0.1,2,4,2}, {-47,1,46,0.1,2,2,2},
		{-47,1,51,0.1,2,4,2}, {-45,1,46,0.1,2,2,2}, {-45,1,53,0.1,2,8,2}, {-43,2,29,0.1,4,4,2},
		{-43,1,34,0.1,2,2,2}, {-43,1,38,0.1,2,2,2}, {-41,1,27,0.1,2,8,2}, {-39,1,61,0.1,2,8,2},
		{-39,1,72,0.1,2,2,2}, {-37,2,27,0.1,4,8,2}, {-37,1,36,0.1,2,6,2}, {-37,1,48,0.1,2,6,2},
		{-37,4,68,0.1,4,2,2}, {-37,3,66,0.1,6,2,2}, {-37,3,70,0.1,6,2,2}, {-35,3,50,0.1,6,10,2},
		{-35,3,63,0.1,6,4,2}, {-35,3,42,0.1,2,6,2}, {-35,2,73,0.1,4,4,2}, {-35,1,36,0.1,2,6,2},
		{-35,1,59,0.1,2,4,2}, {-35,5,58,0.1,2,6,2}, {-33,1,37,0.1,2,4,2}, {-29,2,34,0.1,4,2,2},
		{-29,1,27,0.1,2,8,2}, {-29,1,57,0.1,2,4,2}, {-29,1,63,0.1,2,4,2}, {-27,2,34,0.1,4,2,2},
		{-27,1,29,0.1,2,4,2}, {-27,1,40,0.1,2,10,2}, {-27,1,72,0.1,2,2,2}, {-25,1,72,0.1,2,2,2},
		{-23,1,29,0.1,2,4,2}, {-23,1,39,0.1,2,12,2}, {-23,1,63,0.1,2,16,2}, {-21,1,38,0.1,2,14,2},
		{-19,3,50,0.1,6,10,2}, {-50,-0.05,37,30,0.1,4,1}, {-30,-0.05,37,6,0.1,4,1}, {-22,-0.05,37,2,0.1,8,1},
		{-40,-0.05,68,34,0.1,6,1}, {-49,-0.05,43,56,0.1,4,1}, {-47,-0.05,-5,64,0.1,72,1}, {-48,-0.05,63,18,0.1,4,1},
		{-48,-0.05,72,18,0.1,2,1}, {-26,-0.05,56,6,0.1,2,1}, {-26,-0.05,64,6,0.1,2,1}, {-63,-0.05,53,12,0.1,8,1},
		{-53,-0.05,53,4,0.1,8,1}, {-47,-0.05,55,4,0.1,4,1}, {-27,-0.05,50,16,0.1,10,1}, {-67,-0.05,48,4,0.1,2,1},
		{-48,-0.05,48,22,0.1,2,1}, {-54,-0.05,59,30,0.1,4,1}, {-29,-0.05,60,12,0.1,6,1}, {-46,-0.05,52,2,0.1,2,1},
		{-52,-0.05,40,50,0.1,2,1}, {-60,-0.05,34,10,0.1,2,1}, {-42,-0.05,34,14,0.1,2,1}, {-28,-0.05,34,2,0.1,2,1},
		{-42,-0.05,46,10,0.1,2,1}, {-42,-0.05,50,10,0.1,2,1}, {-43,-0.05,32,44,0.1,2,1}, {-71,-0.05,46,12,0.1,2,1},
		{-55,-0.05,46,8,0.1,2,1}, {-36,-0.05,73,2,0.1,4,1}, {-26,-0.05,72,2,0.1,2,1}, {-50,2.05,37,30,0.1,4,3},
		{-30,2.05,37,6,0.1,4,3}, {-22,2.05,37,2,0.1,8,3}, {-63,2.05,53,12,0.1,8,3}, {-53,2.05,53,4,0.1,8,3},
		{-47,2.05,55,4,0.1,4,3}, {-54,2.05,59,30,0.1,4,3}, {-29,2.05,60,12,0.1,6,3}, {-67,2.05,42,20,0.1,6,3},
		{-28,2.05,43,14,0.1,4,3}, {-55,2.05,27,8,0.1,8,3}, {-55,2.05,46,8,0.1,2,3}, {-46,2.05,29,6,0.1,4,3},
		{-33,2.05,27,8,0.1,8,3}, {-25,2.05,29,4,0.1,4,3}, {-31,2.05,40,8,0.1,2,3}, {-60,2.05,34,10,0.1,2,3},
		{-42,2.05,34,14,0.1,2,3}, {-28,2.05,34,2,0.1,2,3}, {-26,2.05,56,6,0.1,2,3}, {-26,2.05,64,6,0.1,2,3},
		{-42,2.05,46,10,0.1,2,3}, {-42,2.05,50,10,0.1,2,3}, {-43,2.05,32,44,0.1,2,3}, {-30,2.05,68,14,0.1,6,3},
		{-67,2.05,48,4,0.1,2,3}, {-48,2.05,48,22,0.1,2,3}, {-46,2.05,52,2,0.1,2,3}, {-71,2.05,46,12,0.1,2,3},
		{-26,2.05,72,2,0.1,2,3}, {-46,4.05,42,22,0.1,6,3}, {-28,4.05,32,6,0.1,2,3}, {-28,4.05,34,2,0.1,2,3},
		{-27,6.05,50,16,0.1,10,3}, {-51,6.05,59,32,0.1,4,3}, {-34,6.05,68,6,0.1,6,3}, {-50,1,23,18,2,0.1,2},
		{-33,2,23,8,4,0.1,2}, {-55,3,23,8,2,0.1,2}, {-48,1,27,2,2,0.1,2}, {-44,1,27,2,2,0.1,2},
		{-25,1,27,4,2,0.1,2}, {-46,3,27,6,2,0.1,2}, {-60,1,31,10,2,0.1,2}, {-51,1,31,4,2,0.1,2},
		{-38,1,31,10,2,0.1,2}, {-28,2,31,6,4,0.1,2}, {-22,1,31,2,2,0.1,2}, {-50,3,31,2,2,0.1,2},
		{-40,3,31,6,2,0.1,2}, {-62,1,33,2,2,0.1,2}, {-58,1,33,2,2,0.1,2}, {-52,1,33,6,2,0.1,2},
		{-40,1,33,6,2,0.1,2}, {-32,1,33,6,2,0.1,2}, {-25,1,33,4,2,0.1,2}, {-52,1,35,6,2,0.1,2},
		{-30,1,35,6,2,0.1,2}, {-28,3,35,2,2,0.1,2}, {-71,1,39,12,2,0.1,2}, {-60,1,39,6,2,0.1,2},
		{-52,1,39,6,2,0.1,2}, {-40,1,39,6,2,0.1,2}, {-33,1,39,4,2,0.1,2}, {-28,1,39,2,2,0.1,2},
		{-46,3,39,22,2,0.1,2}, {-25,1,41,4,2,0.1,2}, {-27,5,45,16,2,0.1,2}, {-62,1,45,6,2,0.1,2},
		{-56,1,45,2,2,0.1,2}, {-49,1,45,4,2,0.1,2}, {-39,1,45,12,2,0.1,2}, {-27,1,45,4,2,0.1,2},
		{-20,1,45,2,2,0.1,2}, {-38,3,45,38,2,0.1,2}, {-73,1,47,8,2,0.1,2}, {-49,1,47,4,2,0.1,2},
		{-60,1,49,10,2,0.1,2}, {-49,1,49,4,2,0.1,2}, {-41,1,51,8,2,0.1,2}, {-47,1,53,4,2,0.1,2},
		{-27,3,55,16,6,0.1,2}, {-63,1,57,4,2,0.1,2}, {-57,1,57,4,2,0.1,2}, {-49,1,57,4,2,0.1,2},
		{-42,1,57,6,2,0.1,2}, {-32,1,57,6,2,0.1,2}, {-52,3,61,34,6,0.1,2}, {-32,1,63,6,2,0.1,2},
		{-34,1,65,10,2,0.1,2}, {-34,5,65,6,2,0.1,2}, {-36,3,65,2,2,0.1,2}, {-33,1,71,12,2,0.1,2},
		{-24,1,71,2,2,0.1,2}, {-34,5,71,6,2,0.1,2}, {-36,3,71,2,2,0.1,2}, {-48,1,73,18,2,0.1,2},
		{-26,1,73,2,2,0.1,2},
	}
	-- desks and tables: x, z, width, depth, turn, bottom, top
	local DESKS = {
		{-34,52.5,1.4,4.005,0,0.25,0.601},
		{-34,52.498,0.7,3.57,0,-0.001,0.549},
		{-31,52.5,1.4,4.005,0,0.25,0.601},
		{-31,52.498,0.7,3.57,0,-0.001,0.549},
		{-21,53,4.005,1.4,45,0.25,0.601},
		{-21.001,52.998,3.57,0.7,45,-0.001,0.549},
		{-27,51.5,1.4,4.005,65,0.25,0.601},
		{-27.002,51.501,0.7,3.57,65,-0.001,0.549},
		{-32.75,48,4.005,1.4,0,0.25,0.601},
		{-32.752,48,3.57,0.7,0,-0.001,0.549},
		{-20,47.5,1.4,4.005,0,0.25,0.601},
		{-20,47.498,0.7,3.57,0,-0.001,0.549},
		{-25.5,47,4.005,1.4,25,0.25,0.601},
		{-25.502,46.999,3.57,0.7,25,-0.001,0.549},
	}
	-- floor tiles inside the school, where things can appear
	local SPOTS = {
		{-62,36}, {-38,70}, {-44,42}, {-68,28}, {-40,64}, {-60,54}, {-56,70}, {-20,48},
		{-58,60}, {-58,42}, {-46,30}, {-54,64}, {-64,36}, {-32,52}, {-38,44}, {-40,38},
		{-60,28}, {-40,70}, {-72,40}, {-52,66}, {-58,34}, {-54,56}, {-30,54}, {-42,26},
		{-54,38}, {-74,28}, {-46,64}, {-32,26}, {-52,58}, {-40,44}, {-36,24}, {-52,40},
		{-54,30}, {-30,28}, {-66,26}, {-26,50}, {-70,24}, {-42,60}, {-62,50}, {-52,32},
		{-64,44}, {-68,42}, {-24,46}, {-26,24}, {-42,34}, {-42,66}, {-48,40}, {-32,66},
		{-36,32}, {-44,48}, {-54,52}, {-60,60}, {-56,44}, {-28,62}, {-68,50}, {-34,52},
		{-66,40}, {-50,62}, {-26,64}, {-38,50}, {-72,46}, {-60,34}, {-76,44}, {-28,36},
		{-22,30}, {-30,60}, {-46,38}, {-34,26}, {-46,70}, {-78,26}, {-38,24}, {-50,36},
		{-32,32}, {-48,72}, {-48,54}, {-50,28}, {-58,56}, {-46,44}, {-62,24}, {-34,60},
		{-66,48}, {-20,54}, {-44,62}, {-60,42}, {-56,58}, {-48,28}, {-58,48}, {-22,38},
		{-30,68}, {-58,30}, {-42,40}, {-74,42}, {-34,66}, {-64,24}, {-20,28}, {-38,32},
		{-32,40}, {-40,58}, {-36,38}, {-56,32}, {-76,26}, {-30,42}, {-18,28}, {-54,26},
		{-46,52}, {-34,40}, {-56,24}, {-32,46}, {-64,58}, {-52,46}, {-28,68}, {-40,32},
		{-44,70}, {-68,56}, {-36,72}, {-24,60}, {-66,46}, {-26,70}, {-46,26}, {-42,48},
		{-62,38}, {-64,32}, {-28,42}, {-68,30}, {-40,66}, {-26,44}, {-74,24}, {-34,48},
		{-70,46}, {-64,38}, {-52,54}, {-32,54}, {-54,58}, {-66,54}, {-44,36}, {-32,28},
		{-52,28}, {-28,50}, {-52,60}, {-22,44}, {-54,32}, {-66,28}, {-38,38}, {-26,52},
		{-36,44}, {-42,62}, {-28,24}, {-30,48}, {-50,42}, {-34,46}, {-50,24}, {-26,26},
		{-54,66}, {-48,60}, {-60,56}, {-24,66}, {-20,50}, {-52,68}, {-22,52}, {-46,32},
		{-62,44}, {-54,40}, {-56,64}, {-26,60}, {-38,46}, {-48,34}, {-60,30}, {-20,24},
		{-58,36}, {-22,26}, {-74,30}, {-34,54}, {-56,38}, {-50,64}, {-44,24}, {-32,60},
		{-36,26}, {-60,36}, {-46,58}, {-30,30}, {-22,32}, {-30,62}, {-34,28}, {-70,26},
		{-62,52}, {-50,38}, {-56,72}, {-68,44}, {-24,48}, {-58,44}, {-30,36}, {-26,58},
		{-50,30}, {-62,26}, {-44,50}, {-34,62}, {-40,72}, {-28,30}, {-64,52}, {-56,46},
		{-32,68}, {-60,44}, {-36,66}, {-42,28}, {-58,50}, {-54,72}, {-26,32}, {-30,70},
		{-22,40}, {-40,46}, {-64,26}, {-20,30}, {-32,42}, {-52,42}, {-28,64}, {-54,46},
		{-46,72}, {-30,44}, {-66,42}, {-26,66}, {-70,40}, {-76,46}, {-16,26}, {-28,38},
		{-52,48}, {-28,70}, {-64,60}, {-68,58}, {-36,74}, {-58,58}, {-38,26}, {-42,68},
		{-26,72}, {-64,34}, {-28,44}, {-62,58}, {-54,54}, {-42,42}, {-48,48}, {-24,54},
		{-40,60}, {-52,56}, {-74,44}, {-54,28}, {-34,68}, {-62,32}, {-66,56}, {-38,66},
		{-24,28}, {-36,40}, {-60,50}, {-58,24}, {-28,52}, {-22,46}, {-50,70}, {-44,30},
		{-34,42}, {-56,26}, {-38,40}, {-32,48}, {-60,24}, {-24,62}, {-46,46}, {-30,50},
		{-50,44}, {-40,26}, {-72,28}, {-62,40}, {-44,64}, {-56,60}, {-48,62}, {-60,58},
		{-24,68}, {-58,32}, {-30,24}, {-26,46}, {-22,54}, {-44,38}, {-68,24}, {-56,34},
		{-56,66}, {-48,36}, {-38,48}, {-60,32}, {-24,42}, {-18,30}, {-58,38}, {-54,60},
		{-22,28}, {-30,58}, {-40,34}, {-52,30}, {-32,30}, {-56,40}, {-52,62}, {-32,62},
		{-36,28}, {-46,60}, {-30,32}, {-66,30}, {-26,54}, {-70,28}, {-40,40}, {-28,26},
		{-52,36}, {-20,52}, {-68,46}, {-46,34}, {-58,46}, {-54,68}, {-26,28}, {-64,40},
		{-28,32}, {-20,26}, {-52,70}, {-32,70}, {-42,30}, {-54,42}, {-48,68}, {-40,48},
		{-52,44}, {-28,66}, {-44,44}, {-54,48}, {-66,44}, {-48,42}, {-26,68}, {-60,38},
		{-28,58}, {-28,40}, {-22,34}, {-50,58}, {-34,30}, {-72,42}, {-62,54}, {-38,28},
		{-32,36}, {-76,40}, {-72,24}, {-64,54}, {-24,50}, {-46,66}, {-30,38}, {-50,32},
		{-62,28}, {-62,60}, {-24,24}, {-24,56}, {-36,68}, {-46,40}, {-58,52}, {-22,42},
		{-50,66}, {-44,26}, {-62,34}, {-74,46}, {-34,70}, {-44,58}, {-48,24}, {-32,44},
		{-36,42}, {-24,30}, {-58,26}, {-42,36}, {-30,46}, {-50,40}, {-50,72}, {-34,44},
		{-70,42}, {-36,34}, {-56,28}, {-16,28}, {-52,50}, {-48,58}, {-68,60}, {-24,64},
		{-18,24}, {-46,48}, {-42,70}, {-26,42}, {-40,28}, {-72,30}, {-62,42}, {-44,66},
		{-68,52}, {-52,24}, {-32,24}, {-56,62}, {-48,32}, {-42,44}, {-64,28}, {-68,26},
		{-40,62}, {-56,36}, {-32,58}, {-78,28}, {-54,62}, {-42,50}, {-66,58}, {-48,56},
		{-32,50}, {-60,52}, {-40,36}, {-52,64}, {-28,54}, {-22,48}, {-66,50}, {-44,32},
		{-54,36}, {-48,30}, {-26,56}, {-60,26}, {-28,46}, {-28,28}, {-64,50}, {-66,24},
		{-38,34}, {-26,48}, {-54,70}, {-26,30}, {-42,58}, {-76,28}, {-64,42}, {-48,64},
		{-24,70}, {-46,54}, {-52,72}, {-38,68}, {-44,40}, {-54,44}, {-44,72}, {-56,68},
		{-48,38}, {-20,46}, {-48,70}, {-24,44}, {-58,40}, {-16,24}, {-46,28}, {-50,26},
		{-38,42}, {-34,58}, {-44,46}, {-40,68}, {-56,42}, {-60,40}, {-36,30}, {-30,52},
		{-42,24}, {-74,26}, {-46,62}, {-34,50}, {-22,36}, {-50,60}, {-34,32}, {-40,42},
		{-72,44}, {-62,56}, {-52,38}, {-72,26}, {-30,26}, {-24,52}, {-34,24}, {-46,36},
		{-46,68}, {-62,30}, {-68,40}, {-24,26}, {-36,70}, {-42,32}, {-58,54}, {-42,64},
		{-50,68}, {-44,28}, {-40,50}, {-30,66}, {-42,38}, {-54,50}, {-70,30}, {-48,44},
		{-32,38}, {-28,60}, {-40,24}, {-68,48}, {-16,30}, {-52,52}, {-30,40}, {-26,62},
		{-54,24}, {-42,72}, {-76,42}, {-28,34}, {-64,56}, {-68,54}, {-78,24}, {-42,46},
		{-64,30}, {-24,58}, {-46,42}, {-78,30}, {-44,60}, {-70,44}, {-48,26}, {-66,60},
		{-24,32}, {-58,28}, {-28,56}, {-74,40}, {-22,50}, {-38,30}, {-56,48}, {-66,52},
		{-44,34}, {-36,36}, {-56,30}, {-76,24}, {-28,48}, {-18,26}, {-46,50}, {-22,24},
		{-50,48}, {-38,36}, {-40,30}, {-44,68}, {-52,26}, {-76,30}, {-48,66}, {-46,24},
		{-46,56},
	}
	-- openings that get a door: picture, wall direction, wall position, middle of the opening
	local DOORS = {
		{"SwingDoor", "z", 31, -40}, -- the way out to the yard
		{"DoorOrange", "x", -69, 42}, {"DoorOrange", "z", 27, -46}, {"DoorOrange", "z", 31, -54}, {"DoorOrange", "z", 31, -32},
		{"DoorOrange", "z", 31, -24}, {"DoorOrange", "z", 33, -60}, {"DoorYellow", "x", -43, 36}, {"DoorYellow", "x", -35, 56},
		{"DoorYellow", "x", -29, 60}, {"DoorYellow", "z", 39, -30}, {"DoorYellow", "z", 45, -58}, {"DoorYellow", "z", 57, -60},
		{"SwingDoor", "x", -49, 32}, {"SwingDoor", "x", -43, 32}, {"SwingDoor", "x", -37, 68}, {"SwingDoor", "z", 39, -64},
		{"SwingDoor", "z", 39, -56}, {"ElevatorDoor", "z", 71, -26},
	}
	-- lighting from the lightmaps: one color for every tile, 32 across and 26 down
	local LIGHTS = {
		normal = "ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffeaeaeaffffffffffffeaeaeaffffffffffffffffffffffffffffffffffffffffff58330975480b7042085a3002ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff785117b99a20b08b1b70440affffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffe8e8e8ecececd8d8d8ffffffffffffffffff8c763cbeb44eb3a13b7b551bfffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff9f9f9fffffffffffff5f5f5ffffffecececffffffeaeaeaffffffffffffffffff837349a59f6894824b6e4f20fffffffffffffbfbfbfffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffdfdfdfffffffffffffffffffafafaf5f5f5fffffffffffffffffff7f7f7fbfbfbfffffffffffffffffffdfdfdfffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffbfbfbfffffff9f9f9ffffffffffffffffffffffffecececfffffff2f2f2f4f4f4fffffff8f8f8fffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffdfdfdf9f9f9ffffffecececedededf8f8f8f4f4f4fffffffffffffffffffbfbfbffffff565656616161686969fffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffbfbfbfdfdfdfffffffffffffffffff4f4f4f8f8f8edededeeeeeefffffff5f5f5fafafaffffff5a5b5a565556515151ffffffffffffffffffffffffffffffffffffffffffeaeaeafffffffffffff8f8f89e9e9e959595aaaaaaaaaaaac2c2c2dcdcdcfffffffbfbfbfffffff5f5f5f2f2f2ffffffeeeeeef2f2f2f8f8f8f4f4f4fffffff7f7f7e4e4e4e0e0e0afafafffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff9f9f9f959595959595b5b5b5c2c2c2efefeffffffffffffffefefefafafafffffffffffffffffffbfbfbfcfcfcffffffffffffefefefe7e7e7d6d6d6b6b6b6f5f5f5ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff9f9f9faaaaaac2c2c2cbcbcbbfbfbfefefefefefeffffffffffffff5f5f5f4f4f4fffffff8f8f8fffffffffffffbfbfbffffffefefefe5e5e5c7c7c7afafafffffffffffffffffffffffffffffffffffffffffffecececffffffffffffffffffb6b6b6c3c3c3fffffffffffffffffffffffffffffffffffffffffffffffffffffffbfbfbfffffffffffffffffffffffffffffffffffffffffff5f5f5f8f8f8fbfbfbffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffc3c3c3e0e0e0fffffffffffffffffffffffffffffffffffffffffffffffff5f5f5fafafafffffffffffffffffffffffffffffffffffff5f5f5f2f2f2fffffffffffffbfbfbf9f9f9ffffffffffffffffffffffffffffffffffffffffffffffffd1d1d1efefeffbfbfbfffffffffffffbfbfbfffffffffffffffffffffffffffffff5f5f5f2f2f2ffffffffffffeeeeeefffffffbfbfbf7f7f7fffffffffffffffffffffffff8f8f8fbfbfbffffffffffffffffffffffffffffffffffffffffffefefeffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff5f5f5f2f2f2fffffffffffff4f4f4f4f4f4ffffffffffffffffffffffffffffffffffffffffffffffffefefeffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff4f4f4f5f5f5f8f8f8f4f4f4fffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff9f9f9fffffffffffffffffffffffffbfbfbffffffffffffffffffffffffffffffffffffffffffffffffffffffedededf4f4f4eaeaeafffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffbfbfbe7e7e7d3d3d3d4d4d4dadadaefefeffffffffffffffdfdfdedededd2d2d2d1d1d1c3c3c3fffffffffffffbfbfbfffffff4f4f4f4f4f4ffffffecececffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffe4e4e4dbdbdbc4c4c4d6d6d6e9e9e9ffffffffffffffffffeeeeeef0f0f0ebebebdcdcdcd5d5d5ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffcececeadadadf5f5f5fffffff2f2f2f4f4f4ffffffecececffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffe2e2e2cececeffffffffffffffffffeaeaeaf8f8f8e8e8e8ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff9e9e9ec8c8c8c6c6c6c9c9c9d1d1d1e0e0e0ecececffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffaaaaaaaeaeaed8d8d8cfcfcfffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffa7a7a7aaaaaacbcbcbc5c5c5cececef0f0f0eaeaeaffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffcececeffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffadadadffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff",
		speedy = "ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffa4ffffa8ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffb5a95bd9c96dfcea7ffae881f0de7cccbd6afcec87f8eb88d7ce79fffffffffffffbfbfbe9e9ecffffffffffffffffffeaffbbc7e9a5d5ffbccafeba9acd98ffffff5880634d7158365141ffffffffffffffffffffffffffffffffffffffffffe8d274fff688ffff92ffff92ffff95bcad63ffff97ffff9cfffe99feffffffffffd0d1e6babbd4d1d4eddcdff5ffffffe9ffbedbffb9d8ffc5d4ffc7b6f0b8ffffff94d2a88acda577b696ffffffffffffffffffffffffffffffffffffffffffd7c36cffea83ffff90ffff91ffff94b3a55effff99ffff9cfffe9c777ab47d80bc6265a6595ea26466b56b6ebbffffffe8ffc2d4f7b5d5ffc4ceffc5baf5bfffffffb3ffd0b1ffd5a2f7d1ffffffffffffffffffffffffffffffffffffd6bd6adec46fddc36ecbb668c1ad63b6a160b7a362ffffffffffffffffffffffffffffffffffffffffffc9cf91d6e1a2d7ebade6ffc5e2ffc8d4ffcbd0ffcec7ffd5c3ffd8bbffdfb6ffe2afffe7a9ffeda6ffee9fffeffffffffffffffffffffffffffffffffffffffffffffffffffff795fff997fffa9cfffb9effffffffffffffffffffffffffffffffffbffaffc0f0ffc5e3ffcad8fac4cbfac9c2f3c6a7dcb8ffffffffffffffffffffffffffffffffffffffffffe8c473fff18cfff38effd981ffffffffffffffffffffffffffe28dfff39afff69dfff69ffffffffffffffffffffffffffffffffeffc1f9ffc5eeffcad7f4c3d8fbcbc9f6ccbbebc698c9aec1ffe5ffffffffffffffffffffffffffffffffffffffef8dffef8fffef8fffef8ffffffffffffffffffffffffffed486ffef9afff09efff2a0fff1a7f6dd9cf0dc9ff7e8acfaefb6ffffffffffffeefdcdd8f3caceecc6d1fedaffffffffffffc0ffe8ffffffffffffaffff7a9fffda7ffffffffffffe98fffe98fffe98fffe990ffffffffffffffffffffffffeac07fffe195ffeaa1ffeba3ffe8a6f5d8a0f4daa4f6e2aff2e4b3ffffffffffffe3efc9cfe5c6bed7bcc9f2d7ffffffffffffbdfcecffffffffffffaffffda8ffffa7ffffa4ffffffe48effe48fffe490ffe192ffffffffffffffffffffffffba9665e1b67effd597ffd799e3bf8effffffffffffffffffffffffffffffffffffd4ddc0b8cab4a5b8a8b2d5c4ffffffffffffa7d9d4ffffffffffff9ee8ea9ff0f592e2e7ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffd1bda0e2d8bcded8bfffffffffffffffffffa6c3bcffffffffffff98c5c5ffffffffffffffffffffffffffffffffffffffffffffffffffffffffd28fffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffc8b29ce2d2bedacfbfffffffffffffffffffa1bbb9ffffffffffff93bfc2fffffffffffffffffffffffffffffffffffffffffffffffffffffff2af7affd095ffcf96ffc28fecae81ffffffffffffffffffffffffffffffffffffffffffffffff9c877cbaa9a0b1a69fffffffffffffffffffa4bac1ffffffffffff97bfccffffffffffffadf0ffa7edffa0e7ff9be1feffffffffffffffffffffffffffcc94ffcc96ffcb9affbb90ffffffffffff97705ca57a66c99a85e6b5a2e8b9a9e3bdb1e5c4b9f2d9d3f1dfdbeae2e2dbe2e8c8d4dba9bdc8ffffffffffff9cc2d5ffffffffffffadeeffaaedffa6edff82bad6ffffffffffffffffffffffffffc696ffc697ffc59affbe98ffffffffffffa17262ffffffffffffffffffffffffffffffffffffffffffffffffffffffdde1efffffffbbcee1ffffffffffffaed4f0ffffffffffffaee7ffaae8ffa8e7ff84b8d9ffffffffffffffffffffffffffbf96ffc098ffb998f2a287ffffffffffffd39282ffffffffffffffffffffffffffffffffffffffffffffffffffffffdddaf1ffffffcedefbffffffffffffbde1ffffffffffffffa6d9ff9ed1fb93c6f0729abdffffffffffff5d3d30ffba94ffb997ffb897ffffffffffffffffffffffffffb0a5ffffffffffffffffffffffffffffffffffffe5bfd3f1d1e8e9d3f0dcd5f5ffffffcdd6fdffffffffffffbcdbffffffffffffff8eb4de7fa1cb7595b9556f8affffffffffff8a5747ffb496ffb598fda189ffffffffffffffffffffffffffb5b1ffffffffffffffffffffffffffffffffffffe5bcd9f2ccede8cff3dbcff8ffffffcdd0ffc9d2ffc0d4ffbdd4ffafccffffffffffffffffffffffffffffffffffffffffffffd2806cffaf96ff9f8bdb8678ffffffffffffffffffffffffffaeb5ffffffffffffffffffffffffffffffffffffc199b8d5afd4e4c4f1decafcffffffcccaffc9caffc1ceffbdcfffa4b7f1ffffffffffffffffffffffffffffffffffffffffffffa991ff9e8cd58075b26b62ffffffffffffffffffffffffffa0adffa9bbffa6bdbf8097946579ffffffffffff7b6077907390a489b1ddc5ffffffffa5a0d2a7a5daa3a8e29ba2da737cacffffffffffffffffffffffffffffffffffffffffffffa894ffffffffffffffffffffffffffffffffffffffffffffa2b6ffa8c2ffabcbdd90b2ab728effffffffffffffffffffffffffffffddc0ffd5bdffaea4df9792c86b699557577b40405c373952ffffffffffffffffffffffffffffffffffffffa496ffffffffffffce7775f28b8ff99098ff97a5ff9badffa4c1ffa6c5ffa8d0d085ab9d6786ffffffffffffffffffffffffffffffac91cbffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff988fffffffffffffff9397ff9fa8ff9facffa1b6ff9fbaffa1c4ffa2caffa4d3ffa8deffaae4df97cfce8fc3af7eb09f76a88b6c9978628effffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffde7d75ffffffffffffff9ca3ff9cabff9cb0ff9eb7ff9ebdffffffffffffffffffffffffffffffae73a3ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffb56460ffffffffffffff8d98ff9badff9bb0ff9cb9fc8cacffffffffffffffffffffffffffffff915f8affffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff9abcff9ac0ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff",
	}
	local lit, lights = {}, LIGHTS.normal

	-- tile number under a model position
	local function tileAt(x, z)
		return math.floor((x + 79) / 2), math.floor((z - 23) / 2)
	end
	local function paint(entry)
		local thing, property, x, z, base = table.unpack(entry)
		local light = Color3.new(1, 1, 1)
		if x >= 0 and x < 32 and z >= 0 and z < 26 then
			local i = (z * 32 + x) * 6
			light = Color3.fromHex(string.sub(lights, i + 1, i + 6))
		end
		thing[property] = Color3.new(base.R * light.R, base.G * light.G, base.B * light.B)
	end
	-- remembers what to color. x and z are the model position the light is taken from
	local function lightUp(thing, property, x, z, base)
		local tx, tz = tileAt(x, z)
		local entry = { thing, property, tx, tz, base or Color3.new(1, 1, 1) }
		table.insert(lit, entry)
		paint(entry)
	end
	function lightSchool(name)
		lights = LIGHTS[name] or LIGHTS.normal
		for _, entry in lit do paint(entry) end
	end

	local ELEVATOR_X, ELEVATOR_Z = -26, 71 -- the little room behind the elevator door

	-- parts are named after what they are. Colors show only if a picture is missing
	local KINDS = {
		{ "Floor", Color3.fromRGB(196, 140, 84) },
		{ "Wall", Color3.fromRGB(222, 214, 190) },
		{ "Ceiling", Color3.fromRGB(235, 235, 235) },
		{ "Desk", Color3.fromRGB(130, 85, 45) },
	}
	local TILE = 2 * SCHOOL_SCALE -- one picture covers 2x2 model units
	local doors = {} -- { position, list of textures, closed id, open id }

	local STEP = { [Enum.NormalId.Left] = { -1, 0 }, [Enum.NormalId.Right] = { 1, 0 },
		[Enum.NormalId.Front] = { 0, -1 }, [Enum.NormalId.Back] = { 0, 1 } }

	local function cover(part, id, faces, wide, tall)
		local list = {}
		local at = (part.Position - SCHOOL_AT) / SCHOOL_SCALE + Vector3.new(-47, 0, 17) -- model position
		for _, face in faces do
			local texture = make("Texture", { Texture = id, Face = face, StudsPerTileU = wide or TILE,
				StudsPerTileV = tall or TILE }, part)
			table.insert(list, texture)
			local step = STEP[face] or { 0, 0 }
			lightUp(texture, "Color3", at.X + step[1], at.Z + step[2])
		end
		return list
	end

	local function piece(kind, size, cf)
		return make("Part", { Name = KINDS[kind][1], Anchored = true, Size = size, CFrame = cf, Color = KINDS[kind][2],
			Material = Enum.Material.SmoothPlastic, CastShadow = false, TopSurface = Enum.SurfaceType.Smooth,
			BottomSurface = Enum.SurfaceType.Smooth }, schoolFolder)
	end

	-- the two big faces of a thin wall
	local function sides(size)
		if size.X < size.Z then return { Enum.NormalId.Left, Enum.NormalId.Right } end
		return { Enum.NormalId.Front, Enum.NormalId.Back }
	end

	-- a flat picture that nothing bumps into
	local function panel(alongX, width, height, position, thick)
		local size = alongX and Vector3.new(width, height, thick) or Vector3.new(thick, height, width)
		local part = piece(2, size, CFrame.new(position))
		part.Transparency, part.CanCollide, part.CanQuery = 1, false, false
		return part, sides(size)
	end

	local function addDoor(kind, axis, at, middle)
		local alongX = axis == "z"
		local x, z = alongX and middle or at, alongX and at or middle
		local centre = schoolPoint(x, 1, z)
		local width = (kind == "SwingDoor" or kind == "ElevatorDoor") and TILE or TILE / 2
		local part, faces = panel(alongX, width, TILE, centre, 0.4)
		local closed = asset("Env_" .. kind .. ".png")
		local open = asset("Env_" .. kind .. (kind == "ElevatorDoor" and "Open.png" or "_Open.png"))
		table.insert(doors, { centre, cover(part, closed, faces, width, TILE), closed, open })
		if width < TILE then -- brick on both sides of the narrow classroom doors
			local side = (TILE - width) / 2
			for _, way in { -1, 1 } do
				local offset = (alongX and Vector3.xAxis or Vector3.zAxis) * way * (width + side) / 2
				local size = alongX and Vector3.new(side, TILE, 0.6) or Vector3.new(0.6, TILE, side)
				cover(piece(2, size, CFrame.new(centre + offset)), asset("Env_BrickWall.png"), sides(size))
			end
		end
	end

	-- the yard: a metal fence, a wall of trees behind it and a few trees to walk around
	local function buildYard()
		local fence, forest = asset("Env_MetalFence.png"), asset("TreeWall.png")
		-- wall direction, position, start, end, which way is outward
		for _, f in { { "x", -79, -41, 31, -1 }, { "x", -15, -41, 31, 1 }, { "z", -41, -79, -15, -1 },
			{ "z", 31, -79, -65, 1 }, { "z", 31, -21, -15, 1 } } do
			local alongX, at, middle, long = f[1] == "z", f[2], (f[3] + f[4]) / 2, (f[4] - f[3]) * SCHOOL_SCALE
			local function place(out, height, thick)
				local x, z = alongX and middle or at + out, alongX and at + out or middle
				local size = alongX and Vector3.new(long, height, thick) or Vector3.new(thick, height, long)
				return piece(2, size, CFrame.new(schoolPoint(x, height / 2 / SCHOOL_SCALE, z))), sides(size)
			end
			local wire, wireFaces = place(0, TILE, 0.4)
			wire.Name, wire.Transparency = "Fence", 1
			cover(wire, fence, wireFaces)
			local trees, treeFaces = place(f[5], 24, 0.2)
			trees.Name, trees.Transparency, trees.CanCollide, trees.CanQuery = "TreeWall", 1, false, false
			cover(trees, forest, treeFaces, 36, 24)
		end
		local picture = asset("Tree.png")
		for _, t in { { -72, -30 }, { -58, -34 }, { -40, -28 }, { -24, -33 }, { -66, -14 }, { -50, -8 }, { -28, -12 },
			{ -72, 14 }, { -56, 12 }, { -30, 15 }, { -20, 18 }, { -68, 22 } } do
			local foot = schoolPoint(t[1], 0, t[2])
			local trunk = piece(2, Vector3.new(1.5, 8, 1.5), CFrame.new(foot + Vector3.new(0, 4, 0)))
			trunk.Name, trunk.Transparency = "Tree", 1
			local bb = make("BillboardGui", { Size = UDim2.fromScale(15, 22), LightInfluence = 0,
				StudsOffsetWorldSpace = Vector3.new(0, 7, 0) }, trunk)
			make("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = picture }, bb)
		end
	end

	-- a picture on a wall, facing toward smaller z. Sizes are in model units
	local function poster(file, x, y, z, wide, tall)
		local part = piece(2, Vector3.new(wide, tall, 0.02) * SCHOOL_SCALE, CFrame.new(schoolPoint(x, y, z)))
		part.Name, part.Transparency, part.CanCollide, part.CanQuery = "Poster", 1, false, false
		make("Decal", { Texture = asset(file), Face = Enum.NormalId.Front }, part)
	end

	local function buildFront()
		poster("Env_PosterMain.png", -40, 3, 30.85, 9, 3) -- big sign over the doors
		for _, x in { -42, -38 } do
			local window, faces = panel(true, TILE, TILE, schoolPoint(x, 1, 30.88), 0.3)
			cover(window, asset("Env_BrickWall_Window.png"), faces)
		end
		poster("EnvDeco_PosterRules.png", -36, 1, 44.85, 1.8, 1.8)
		poster("EnvDeco_PosterSpray.png", -49, 1, 44.85, 1.8, 1.8)
		poster("EnvDeco_PosterFoxoOs.png", -27, 1, 44.85, 1.8, 1.8)
		local function flat(name, color, x, y, z, wide, deep)
			local part = piece(1, Vector3.new(wide, 0.02, deep) * SCHOOL_SCALE, CFrame.new(schoolPoint(x, y, z)))
			part.Name, part.Color = name, color
		end
		flat("Road", Color3.fromRGB(45, 45, 48), -47, -0.01, 5, 64, 8)
		for x = -77, -17, 4 do
			for _, z in { 3, 7 } do flat("RoadLine", Color3.new(1, 1, 1), x, 0.005, z, 2, 0.3) end
		end
	end

	function buildSchool()
		if schoolFolder and schoolFolder.Parent then return end
		schoolFolder = make("Folder", { Name = "FoxoSchool" }, workspace)
		doors, lit = {}, {}
		local brick, carpet, ceiling = asset("Env_BrickWall.png"), asset("Env_Classic_OrangeCarpet.png"),
			asset("Env_Ceiling.png")
		local windows = 0
		local tiles = {}
		for _, b in BOXES do
			local nx, nz = math.max(1, math.round(b[4] / 2)), math.max(1, math.round(b[6] / 2))
			if b[4] > 40 and b[6] > 40 then nx, nz = 1, 1 end -- the big field outside stays whole
			local wx, wz = b[4] / nx, b[6] / nz
			local field = b[4] > 40 and b[6] > 40
			for i = 0, nx - 1 do
				for j = 0, nz - 1 do
					local x, z = b[1] - b[4] / 2 + (i + 0.5) * wx, b[3] - b[6] / 2 + (j + 0.5) * wz
					local doorway = b[7] == 2 and math.abs(z - 31) < 0.1 and math.abs(x + 40) < 0.5
					if not doorway then
						table.insert(tiles, { x, field and b[2] - 0.03 or b[2], z, wx, b[5], wz, b[7], field })
					end
				end
			end
		end
		for _, b in BOXES do -- carpet under every ceiling that hangs over the lawn
			local low, high = b[3] - b[6] / 2, math.min(31, b[3] + b[6] / 2)
			if b[7] ~= 3 or high <= low then continue end
			local nx, nz = math.max(1, math.round(b[4] / 2)), math.max(1, math.round((high - low) / 2))
			local wx, wz = b[4] / nx, (high - low) / nz
			for i = 0, nx - 1 do
				for j = 0, nz - 1 do
					table.insert(tiles, { b[1] - b[4] / 2 + (i + 0.5) * wx, -0.05, low + (j + 0.5) * wz, wx, 0.1, wz, 1 })
				end
			end
		end
		for _, b in tiles do
			local size = Vector3.new(b[4], b[5], b[6]) * SCHOOL_SCALE
			local centre = schoolPoint(b[1], b[2], b[3])
			local part = piece(b[7], size, CFrame.new(centre))
			if b[8] then
				part.Name, part.Material, part.Color = "Grass", Enum.Material.SmoothPlastic, Color3.fromRGB(45, 125, 35)
			elseif b[7] == 1 then
				cover(part, carpet, { Enum.NormalId.Top })
			elseif b[7] == 3 then
				cover(part, ceiling, { Enum.NormalId.Bottom })
			elseif math.abs(b[1] - ELEVATOR_X) <= 1.1 and b[3] > ELEVATOR_Z + 0.5 and b[3] < ELEVATOR_Z + 2.5
				and math.max(b[4], b[6]) <= 2.1 then
				cover(part, asset("Env_ElevatorWall.png"), sides(size))
			elseif b[5] >= 4 and b[2] - b[5] / 2 < 0.5 then
				cover(part, asset("Env_BrickWallFade.png"), sides(size), TILE, TILE * 4) -- tall walls get dark
			else
				cover(part, brick, sides(size))
			end
		end
		for _, b in BOXES do -- windows on every fourth stretch of the long walls
			local alongX = b[4] > b[6]
			local length = math.max(b[4], b[6])
			if b[7] == 2 and b[5] == 2 and length >= 6 then
				local centre = schoolPoint(b[1], b[2], b[3])
				for i = 1, length // 2 - 1, 4 do
					if math.abs(b[3] - 31) < 0.1 and math.abs(b[1] - length / 2 + (i + 0.5) * 2 + 40) < 0.5 then continue end
					windows += 1
					local offset = (alongX and Vector3.xAxis or Vector3.zAxis) * ((i + 0.5) * 2 - length / 2) * SCHOOL_SCALE
					local window, faces = panel(alongX, TILE, TILE, centre + offset, 0.8)
					local file = windows == 5 and "Env_BrickWall_WindowBroken.png" or "Env_BrickWall_Window.png"
					cover(window, asset(file), faces)
				end
			end
		end
		for _, d in DESKS do
			local height = d[7] - d[6]
			local desk = piece(4, Vector3.new(d[3], height, d[4]) * SCHOOL_SCALE,
				CFrame.new(schoolPoint(d[1], d[6] + height / 2, d[2])) * CFrame.Angles(0, math.rad(d[5]), 0))
			lightUp(desk, "Color", d[1], d[2], desk.Color)
		end
		for _, door in DOORS do addDoor(table.unpack(door)) end
		buildYard()
		buildFront()

		-- doors open while you or Foxo are close
		task.spawn(function()
			local folder = schoolFolder
			while folder.Parent do
				task.wait(0.15)
				if not schoolOn then continue end
				local near = whoIsNear and whoIsNear() or {}
				for _, door in doors do
					local id = door[3]
					for _, position in near do
						if (position - door[1]).Magnitude < 10 then id = door[4] break end
					end
					for _, texture in door[2] do
						if texture.Texture ~= id then texture.Texture = id end
					end
				end
			end
		end)
	end

	-- a floor spot inside the school, at least "away" studs from a position
	function randomSchoolSpot(from, away)
		local spot
		for _ = 1, 30 do
			local tile = SPOTS[math.random(#SPOTS)]
			spot = schoolPoint(tile[1], 0, tile[2])
			if (spot - from).Magnitude > away then break end
		end
		return spot
	end
end

local schoolMissing = false -- some pictures were not on GitHub last time

local Lighting = game:GetService("Lighting")
local oldLight
local function brighten(on)
	if on then
		oldLight = oldLight or { Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient,
			Brightness = Lighting.Brightness, ClockTime = Lighting.ClockTime, GlobalShadows = Lighting.GlobalShadows,
			ExposureCompensation = Lighting.ExposureCompensation }
		local soft = Color3.fromRGB(185, 185, 185)
		Lighting.Ambient, Lighting.OutdoorAmbient, Lighting.GlobalShadows = soft, soft, false
		Lighting.Brightness, Lighting.ClockTime, Lighting.ExposureCompensation = 1, 13, 0
	elseif oldLight then
		for name, value in oldLight do Lighting[name] = value end
		oldLight = nil
	end
end

function moveToSchool(root)
	if schoolMissing and schoolFolder then schoolFolder:Destroy() end -- try the pictures again
	buildSchool()
	local missing = {}
	for _, name in { "BrickWall", "BrickWallFade", "BrickWall_Window", "BrickWall_WindowBroken", "Ceiling",
		"Classic_OrangeCarpet", "DoorOrange", "DoorOrange_Open", "DoorYellow", "DoorYellow_Open", "ElevatorDoor",
		"ElevatorDoorOpen", "ElevatorWall", "SwingDoor", "SwingDoor_Open" } do
		if asset("Env_" .. name .. ".png") == "" then table.insert(missing, "Env_" .. name .. ".png") end
	end
	for _, file in { "Env_MetalFence.png", "Tree.png", "TreeWall.png" } do
		if asset(file) == "" then table.insert(missing, file) end
	end
	schoolMissing = #missing > 0
	if schoolMissing then
		local note = text(gui, UDim2.new(0.2, 0, 0.25, 0), UDim2.new(0.6, 0, 0, 90),
			#missing .. " school pictures are missing on GitHub. Upload them into textures/ (first: " .. missing[1] .. ")", 20)
		note.TextWrapped = true
		Debris:AddItem(note, 15)
	end
	brighten(true)
	-- outside, in front of the entrance
	local spot = schoolPoint(-40, 0, 17) + Vector3.new(0, 4, 0)
	root.CFrame = CFrame.lookAt(spot, spot + Vector3.zAxis)
	root.AssemblyLinearVelocity = Vector3.zero
	camera.CFrame = CFrame.lookAt(spot, spot + Vector3.zAxis)
end

-- ========= FOXO =========
local foxo, foxoImg = billboard(CFrame.new(), IMG.foxo, 6, 8.5)
foxoImg.ImageRectSize = Vector2.new(140, 200)
local stunned, slowed, fast = 0, 0, false
local lure, puddles = nil, {}
local path = PathfindingService:CreatePath({ AgentRadius = 2, AgentHeight = 6, AgentCanJump = false })

local function wet(pos)
	for p in puddles do
		if (Vector3.new(pos.X, p.Position.Y, pos.Z) - p.Position).Magnitude < 6 then return true end
	end
	return false
end

local function frame(col, row) foxoImg.ImageRectOffset = Vector2.new(col * 140, row * 200) end

local function foxoSpot() return foxo.Position end

local function foxes()
	local list = { foxo }
	for _, c in clones do table.insert(list, c.body) end
	return list
end

function whoIsNear()
	local near = {}
	local _, root = getChar()
	if root then table.insert(near, root.Position) end
	if foxoOn then
		for _, body in foxes() do
			if body.Parent then table.insert(near, body.Position) end
		end
	end
	return near
end

local function showFoxo()
	for _, body in foxes() do
		body:FindFirstChildOfClass("BillboardGui").Enabled = foxoOn
	end
end

-- follows a path for "left" studs without leaving the floor, returns the new floor position
-- is there a wall between two floor spots?
local function wall(a, b)
	local ignore = { world }
	for _, other in Players:GetPlayers() do
		if other.Character then table.insert(ignore, other.Character) end
	end
	local p = RaycastParams.new()
	p.FilterDescendantsInstances = ignore
	p.RespectCanCollide = true
	local from = a + Vector3.new(0, 3.2, 0)
	return workspace:Raycast(from, b + Vector3.new(0, 3.2, 0) - from, p) ~= nil
end

-- floor spots leading to the goal. If no path is found (wide open places), head straight there
local function pointsTo(route, from, goal)
	local target = ground(goal, 0) or goal
	route:ComputeAsync(from, target)
	local points = {}
	if route.Status == Enum.PathStatus.Success then
		for _, waypoint in route:GetWaypoints() do table.insert(points, waypoint.Position) end
	end
	if #points < 2 then points = { from, target } end
	return points
end

-- one small step toward a spot, going around things if needed. nil if completely blocked
local function stepToward(here, spot, step)
	local flat = (spot - here) * Vector3.new(1, 0, 1)
	for _, turn in { 0, 40, -40, 80, -80 } do
		local dir = CFrame.Angles(0, math.rad(turn), 0):VectorToWorldSpace(flat.Unit)
		local nextPos = ground(here + dir * step, 3)
		if nextPos and not wet(nextPos) and not wall(here, nextPos) then return nextPos end
	end
end

-- follows a path for "left" studs without leaving the floor, returns the new floor position
local function walk(body, route, goal, left)
	local feet = body.Position - Vector3.new(0, 4.25, 0)
	local here = ground(feet, 2.5) or feet
	local points = pointsTo(route, here, goal)
	for i = 2, #points do
		while left > 0 do
			local flat = (points[i] - here) * Vector3.new(1, 0, 1)
			if flat.Magnitude < 0.5 then break end
			local step = math.min(2, left, flat.Magnitude)
			local nextPos = stepToward(here, points[i], step)
			if not nextPos then return here end
			here, left = nextPos, left - step
		end
		if left <= 0 then break end
	end
	return here
end

local failing, spawning = false, false

local function teleport(root)
	for i = 0, 4 do
		frame(i, 3)
		task.wait(0.08)
	end
	if dead or not foxoOn then return end
	if math.random() < 0.3 then -- failed teleport, he is stuck for a moment
		stunned = os.clock() + 6
		failing = true
		sound("fail")
		caption("*Teleport fails*", foxoSpot)
		local img = foxoImg
		img.Image = asset(IMG.fail)
		for i = 0, 16 do
			img.ImageRectSize = Vector2.new(140, 200)
			img.ImageRectOffset = Vector2.new(i % 6 * 140, i // 6 * 200)
			task.wait(0.12)
		end
		-- last image reached: explode, and stay like that for a few seconds
		if foxoOn and img.Parent then
			for _ = 1, 8 do
				local offset = Vector3.new(math.random(-25, 25) / 10, math.random(-25, 35) / 10, math.random(-10, 10) / 10)
				local _, spark = billboard(foxo.CFrame + offset, IMG.spark, 3.5, 3.5, 1)
				spark.Parent.AlwaysOnTop = true
				task.spawn(function()
					task.wait(math.random() * 0.3)
					for f = 0, 7 do
						spark.ImageRectSize = Vector2.new(64, 64)
						spark.ImageRectOffset = Vector2.new(f % 4 * 64, f // 4 * 64)
						task.wait(0.08)
					end
					spark.Visible = false
				end)
			end
			caption("*BOOM*", foxoSpot)
		end
		task.wait(3)
		img.Image = asset(IMG.foxo)
		failing = false
	else
		local pos = spotNear(root, -25)
		if pos and not wet(pos) then
			foxo.CFrame = CFrame.new(pos + Vector3.new(0, 4.25, 0))
			sound("teleport")
			caption("*Teleport*", foxoSpot)
		end
	end
	frame(0, 0)
end

local spawnId = 0
local function spawnFoxo(root)
	spawnId += 1
	local id, img, body = spawnId, foxoImg, foxo
	spawning = true
	local spot = spotNear(root, 35) or spotNear(root, -35) or spotNear(root, 20) or spotNear(root, -20)
		or spotNear(root, 8) or floorAt(root.Position)
	if schoolOn then spot = randomSchoolSpot(root.Position, 60) end
	local landing = spot + Vector3.new(0, 4.25, 0)
	local function show(i)
		img.ImageRectSize = Vector2.new(140, 200)
		img.ImageRectOffset = Vector2.new(i % 6 * 140, i // 6 * 200)
	end
	img.Image = asset(IMG.drop)
	show(0)
	body.CFrame = CFrame.new(landing + Vector3.new(0, 45, 0)) -- out of nowhere
	task.spawn(function()
		local fall = TweenService:Create(body, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ CFrame = CFrame.new(landing) })
		fall:Play()
		task.wait(0.9)
		if id ~= spawnId or not img.Parent then return end
		caption("*Thud*", landing)
		for i = 1, 17 do -- land, stand up, pull out the ruler
			show(i)
			task.wait(0.12)
			if id ~= spawnId or not img.Parent then return end
		end
		task.wait(1)
		if id ~= spawnId or not img.Parent then return end
		img.Image = asset(IMG.foxo)
		img.ImageRectOffset = Vector2.zero
		spawning = false
	end)
end

local stuck = 0
task.spawn(function()
	while true do
		local interval = math.max(0.35, 1.2 - comics * 0.1)
		if mode == "speedy" then interval = 0.3 end
		if fast then interval = 0.2 elseif os.clock() < slowed then interval = 2.5 end
		task.wait(interval)
		local _, root = getChar()
		if dead or spawning or not foxoOn or not root or comics >= goalComics then continue end
		if os.clock() < stunned then
			frame(math.floor(os.clock() * 4) % 2, 1)
			continue
		end
		if lure and not lure.Parent then lure = nil end
		local goal = lure and lure.Position or root.Position
		if (goal - foxo.Position).Magnitude < 6 and lure then
			task.wait(10) -- putting the fire out
			if lure then lure:Destroy() lure = nil end
			continue
		end
		if not lure and (goal - foxo.Position).Magnitude > 50 and math.random() < 0.08 then
			teleport(root)
			continue
		end
		local left = (goal - foxo.Position).Magnitude > 90 and 16 or 6 -- big bounce when far
		local here = walk(foxo, path, goal, left)
		-- still stuck after a few tries? teleport out of it
		if (here - (foxo.Position - Vector3.new(0, 4.25, 0))).Magnitude < 0.5 then stuck += 1 else stuck = 0 end
		if stuck >= 4 and not dead and foxoOn then
			stuck = 0
			teleport(root)
			continue
		end
		if dead or spawning or not foxoOn or os.clock() < stunned then continue end
		TweenService:Create(foxo, TweenInfo.new(0.15), { CFrame = CFrame.new(here + Vector3.new(0, 4.25, 0)) }):Play()
		caption("*SLAP*", foxoSpot)
		sound("slap")
		for i = 0, 4 do
			if dead then break end
			frame(i, 0)
			task.wait(0.04)
		end
	end
end)

-- ========= CLONES =========
local function addClone(position, id)
	local body, img = billboard(CFrame.new(position + Vector3.new(0, 4.25, 0)), IMG.foxo, 6, 8.5)
	img.ImageRectSize = Vector2.new(140, 200)
	table.insert(clones, { body = body, img = img })
	task.spawn(function()
		local route = PathfindingService:CreatePath({ AgentRadius = 2, AgentHeight = 6, AgentCanJump = false })
		task.wait(3 + math.random())
		while id == roundId and body.Parent do
			task.wait(os.clock() < slowed and 2.5 or 1.2 + math.random() * 0.6)
			local _, root = getChar()
			if dead or not foxoOn or not root or os.clock() < stunned then continue end
			local goal = lure and lure.Parent and lure.Position or root.Position
			local here = walk(body, route, goal, 6)
			if dead or id ~= roundId or os.clock() < stunned then continue end
			TweenService:Create(body, TweenInfo.new(0.15), { CFrame = CFrame.new(here + Vector3.new(0, 4.25, 0)) }):Play()
			for i = 0, 4 do
				img.ImageRectOffset = Vector2.new(i * 140, 0)
				task.wait(0.04)
			end
		end
	end)
end

-- ========= JUMPSCARE =========
local function jumpscare(hum, root)
	dead, looking, running = true, false, false
	root.Anchored = true
	camera.CameraType = Enum.CameraType.Scriptable
	for _, body in foxes() do body:FindFirstChildOfClass("BillboardGui").Enabled = false end

	local scare = make("ScreenGui", { Name = "FoxoScare", IgnoreGuiInset = true, ResetOnSpawn = false,
		DisplayOrder = 50 }, player.PlayerGui)
	local back = dither(scare, Color3.new(0, 0, 0), 1)
	local screen = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 2 }, scare)
	make("UIAspectRatioConstraint", { AspectRatio = 4 / 3 }, screen)
	-- smiling Foxo, first picture of the sheet, very close to your face
	local face = image(screen, IMG.foxo, UDim2.fromScale(-0.12, -0.54), UDim2.fromScale(1.18, 2.25),
		{ ImageRectSize = Vector2.new(140, 200), ImageColor3 = Color3.fromRGB(110, 110, 110) })
	local cover = dither(scare, Color3.new(0, 0, 0), 3)
	sound("loud")
	TweenService:Create(face, TweenInfo.new(0.2), { ImageColor3 = Color3.new(1, 1, 1) }):Play()

	task.spawn(function()
		local began, far = os.clock(), false
		repeat
			local t = os.clock() - began
			setDither(back, (t - 0.3) / 0.25) -- the room disappears
			if t >= 1 and not far then -- suddenly he is far away in the dark
				far = true
				face.AnchorPoint = Vector2.new(0.5, 0.5)
				face.Position, face.Size = UDim2.fromScale(0.5, 0.52), UDim2.fromScale(0.158, 0.3)
				face.ImageColor3 = Color3.fromRGB(120, 75, 30)
				setDither(back, 1)
			end
			setDither(cover, (t - 1.25) / 0.4)
			RunService.RenderStepped:Wait()
		until t >= 1.8
		if hum.Parent then hum.Health = 0 end
		task.wait(1)
		scare:Destroy()
	end)
end

-- ========= ITEM USE =========
local function nearFoxo(root, range)
	if not foxoOn or spawning or failing then return false end
	for _, body in foxes() do
		if (body.Position - root.Position).Magnitude < range then return true end
	end
	return false
end

local function stun(seconds)
	stunned = os.clock() + seconds
	frame(0, 1)
	caption("*Loud screaming*", function() return foxo.Position end)
	sound("scream")
end

local use = {}
function use.oos() stamina = 125 end

function use.ext(root)
	caption("*Fire extinguisher*")
	sound("spray")
	local can, img = billboard(root.CFrame * CFrame.new(0, 0, -3), IMG.extSheet, 2, 2, 4)
	animate(img, 32, 32, 5, 0.1)
	TweenService:Create(can, TweenInfo.new(0.5), { CFrame = CFrame.new(floorAt(can.Position) + Vector3.new(0, 1, 0)) }):Play()
	local fog = make("Atmosphere", { Density = 0.75, Haze = 8, Color = Color3.new(1, 1, 1) }, Lighting)
	TweenService:Create(fog, TweenInfo.new(6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Density = 0 }):Play()
	Debris:AddItem(fog, 6)
	if nearFoxo(root, 35) then stun(6) end
end

function use.fire(root)
	local p = make("Part", { Anchored = true, CanCollide = false, CanQuery = false, Transparency = 1,
		Size = Vector3.new(2, 1, 2), CFrame = CFrame.new(floorAt(root.Position + root.CFrame.LookVector * 6)) }, world)
	make("Fire", { Size = 6 }, p)
	Debris:AddItem(p, 25)
	lure = p
end

function use.water(root)
	local pos = floorAt(root.Position + root.CFrame.LookVector * 6)
	local _, img = billboard(CFrame.new(pos + Vector3.new(0, 1.5, 0)), IMG.bucket, 3, 3, 8)
	animate(img, 64, 64, 4, 0.12)
	task.delay(0.5, function()
		local p = make("Part", { Anchored = true, CanCollide = false, CanQuery = false, Transparency = 1,
			Size = Vector3.new(12, 0.1, 12), CFrame = CFrame.new(pos + Vector3.new(0, 0.1, 0)) }, world)
		local sg = make("SurfaceGui", { Face = Enum.NormalId.Top }, p)
		local splash = image(sg, IMG.splash, UDim2.new(), UDim2.fromScale(1, 1))
		animate(splash, 256, 256, 3, 0.1)
		caption("*Splash*", pos)
		sound("splash")
		puddles[p] = true
		task.delay(20, function() puddles[p] = nil; p:Destroy() end)
	end)
end

function use.clock()
	slowed = os.clock() + 12
	caption("*Tick... tock*")
	sound("clock")
end

function use.mallet(root)
	local _, img = billboard(root.CFrame * CFrame.new(1, 0, -4), IMG.malletSheet, 3, 3, 0.6)
	animate(img, 32, 32, 5, 0.1)
	sound("mallet")
	if nearFoxo(root, 12) then
		foxo.CFrame += root.CFrame.LookVector * 15
		stun(3)
	end
end

function use.melodica()
	fast = true -- permanent, like the game. He loves melodicas
	caption("*Melodica*")
	sound("melodica")
end

function use.rng(root)
	local pool = { "oos", "ext", "clock", "water", "melodica" }
	use[pool[math.random(#pool)]](root)
end

local carried, naughtyAt, safeUntil = false, -10, 0

local function useSelected()
	local _, root = getChar()
	local id = slots[selected]
	if root and id and not dead and not carried then
		slots[selected] = nil
		usedItem, naughtyAt = true, os.clock()
		gui:SetAttribute("Grab", os.clock()) -- hand animation
		refresh()
		use[id](root)
	end
end

-- ========= PICKUPS =========
local play, lobby -- defined after the book menu
local paused, menuClose = false, nil
local bookButton
local foxoButton

-- leave the round and open the book again
local function finish(message, id)
	caption(message)
	task.delay(3, function()
		while paused do task.wait(0.2) end
		local _, root = getChar()
		if id == roundId and root and not dead then lobby(root) end
	end)
end

local pickups = {} -- part -> function that picks it up (for controllers)

local function pickup(pos, id)
	local p = make("Part", { Anchored = true, CanCollide = false, Transparency = 1, Size = Vector3.one * 3,
		CFrame = CFrame.new(pos) }, world)
	local bb = make("BillboardGui", { Size = UDim2.fromScale(2.5, 2.5), LightInfluence = 0 }, p)
	if id == "comic" then
		local n = math.random(0, 17)
		image(bb, "ComicSheet.png", UDim2.new(), UDim2.fromScale(1, 1),
			{ ImageRectSize = Vector2.new(32, 32), ImageRectOffset = Vector2.new(n // 4 * 32, n % 4 * 32) })
	else
		local it = ITEMS[id]
		image(bb, IMG.items, UDim2.new(), UDim2.fromScale(1, 1),
			{ ImageRectSize = Vector2.new(32, 32), ImageRectOffset = Vector2.new(it.col * 32, it.row * 32) })
	end
	TweenService:Create(bb, TweenInfo.new(1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ StudsOffsetWorldSpace = Vector3.new(0, 0.6, 0) }):Play()
	local click = make("ClickDetector", { MaxActivationDistance = 12, CursorIcon = asset(IMG.cursor) }, p)
	local function take()
		gui:SetAttribute("Grab", os.clock())
		if dead or carried or not p.Parent then return end
		pickups[p] = nil
		local round = roundId
		if id == "comic" then
			comics += 1
			if mode == "endless" and comics > record then
				record = comics
				pcall(function() writefile(FOLDER .. "endless_record.txt", tostring(record)) end)
			end
			if comics == goalComics then finish("All comics! You win!", round) end
		else
			local free
			for i = 1, 5 do
				if not slots[i] then free = i break end
			end
			local target = free or selected
			local old = slots[target]
			slots[target] = id
			if old then pickup(p.Position, old) end -- swap
		end
		local back = mode == "endless" and 8 or mode == "friends" and 3
		if back then
			task.delay(back, function()
				if round == roundId then pickup(pos, id) end
			end)
		end
		sound("grab")
		p:Destroy()
		refresh()
	end
	click.MouseClick:Connect(take)
	pickups[p] = take
end

local hint = text(gui, UDim2.new(0.2, 0, 0, 100), UDim2.new(0.6, 0, 0, 50), "", 24)

local function tutorial(id)
	local function hum() local h = getChar() return h end
	local steps = {
		{ "Walk around", function() return hum() and hum().MoveDirection.Magnitude > 0 end },
		{ "Run (hold Shift, or tap RUN)", function() return running and hum() and hum().MoveDirection.Magnitude > 0 end },
		{ "Grab an item (click or tap it)", function() return next(slots) ~= nil end },
		{ "Pick its slot, then use it (E or USE)", function() return usedItem end },
		{ "Now grab a comic", function() return comics > 0 end },
	}
	task.spawn(function()
		for _, step in steps do
			hint.Text = step[1]
			repeat task.wait(0.2) until id ~= roundId or step[2]()
			if id ~= roundId then return end
		end
		hint.Text = "Great! In a real game, don't let Foxo catch you."
		task.wait(4)
		while paused do task.wait(0.2) end
		local _, root = getChar()
		if id == roundId and root then lobby(root) end
	end)
end

-- ========= REV (Power of Friendship) =========
-- walks around. Break a rule where he can see it and he runs off with you
local REV_SCALE = 7.6 / 237 -- studs per picture pixel
local REV = { -- file, cell width, cell height, where the feet are inside a cell
	stand = { "RevStand.png", 240, 260, 253 },
	lecture = { "RevEnd.png", 240, 260, 253 },
	main = { "RevMain.png", 256, 256, 249 },
}

local function startRev(root, id)
	local up = Vector3.new(0, 1, 0)
	local floor = ground(root.Position, 0) or floorAt(root.Position)
	local here = schoolOn and randomSchoolSpot(root.Position, 30)
		or ground(floor + root.CFrame.LookVector * 25, 3) or floor
	local facing = -root.CFrame.LookVector
	local body, img = billboard(CFrame.new(here), REV.stand[1], 7, 8)
	local bb = body:FindFirstChildOfClass("BillboardGui")
	local route = PathfindingService:CreatePath({ AgentRadius = 2, AgentHeight = 6, AgentCanJump = false })

	-- shows one picture and keeps his feet on the floor
	local function show(sheet, cell)
		local info = REV[sheet]
		img.Image = asset(info[1])
		img.ImageRectSize = Vector2.new(info[2], info[3])
		img.ImageRectOffset = Vector2.new(cell % 4 * info[2], cell // 4 * info[3])
		bb.Size = UDim2.fromScale(info[2] * REV_SCALE, info[3] * REV_SCALE)
		body.CFrame = CFrame.new(here + up * (info[4] - info[3] / 2) * REV_SCALE)
	end

	-- which of the 8 sides of him the camera sees (0 = front, 4 = back)
	local function side()
		local toCam = (camera.CFrame.Position - here) * Vector3.new(1, 0, 1)
		if toCam.Magnitude < 0.1 then return 0 end
		toCam = toCam.Unit
		local right = (-toCam):Cross(up)
		return math.round(math.atan2(facing:Dot(right), facing:Dot(toCam)) / (math.pi / 4)) % 8
	end

	local function sees(target)
		local offset = target.Position - (here + up * 5)
		if offset.Magnitude > 45 then return false end
		local flat = offset * Vector3.new(1, 0, 1)
		if flat.Magnitude > 8 and facing:Dot(flat.Unit) < -0.2 then return false end -- behind his back
		local ignore = { world }
		for _, other in Players:GetPlayers() do
			if other.Character then table.insert(ignore, other.Character) end
		end
		local p = RaycastParams.new()
		p.FilterDescendantsInstances = ignore
		p.RespectCanCollide = true
		return workspace:Raycast(here + up * 5, offset, p) == nil
	end

	local function length(points)
		local total = 0
		for i = 2, #points do total += (points[i] - points[i - 1]).Magnitude end
		return total
	end
	local function along(points, distance)
		for i = 2, #points do
			local part = points[i] - points[i - 1]
			if distance <= part.Magnitude and part.Magnitude > 0 then
				return points[i - 1] + part.Unit * distance
			end
			distance -= part.Magnitude
		end
		return points[#points]
	end

	-- a random place far enough away that there is a real path to
	local function farSpot()
		for _ = 1, 16 do
			local a = math.random() * math.pi * 2
			local spot = ground(here + Vector3.new(math.cos(a), 0, math.sin(a)) * math.random(40, 80), 6)
			if spot and not wet(spot) and math.abs(spot.Y - here.Y) < 8 then
				local points = pointsTo(route, here, spot)
				if route.Status == Enum.PathStatus.Success and #points > 2 then return points end
			end
		end
	end

	local function grab(reason)
		carried, running, looking = true, false, false
		local height = root.Position.Y - (ground(root.Position, 0) or here).Y
		root.Anchored = true
		camera.CameraType = Enum.CameraType.Scriptable
		local subtitle = fadeBox(gui, UDim2.new(0.5, -190, 0.7, 0), UDim2.fromOffset(380, 64),
			"Rev: " .. reason .. " Come with me!", 20)
		sound("revGrab")

		local function view()
			camera.CFrame = CFrame.lookAt(root.Position + up * 1.5 + eyeOffset, here + up * 5)
		end

		-- you go in front, he runs behind with his arms out, holding on
		local points = farSpot()
		if points then
			local total, done = length(points), 0
			while done < total - 5 and id == roundId do
				done = math.min(total - 5, done + 38 * RunService.RenderStepped:Wait())
				local nextPos = along(points, done)
				local you = along(points, done + 5)
				local move = (you - nextPos) * Vector3.new(1, 0, 1)
				if move.Magnitude > 0.1 then facing = move.Unit end
				here = nextPos
				root.CFrame = CFrame.lookAt(you + up * height, here + up * height)
				show("main", 5 + math.floor(os.clock() * 12) % 5)
				view()
			end
		end

		if id == roundId then
			subtitle:FindFirstChildOfClass("TextLabel").Text = "Rev: Stay right there. No running, and no causing trouble!"
			sound("revWarn")
			facing = ((root.Position - here) * Vector3.new(1, 0, 1)).Unit
			local untilTime = os.clock() + 4
			while os.clock() < untilTime and id == roundId do
				show("lecture", side())
				view()
				RunService.RenderStepped:Wait()
			end
		end

		subtitle:Destroy()
		camera.CameraType = Enum.CameraType.Custom
		carried, safeUntil = false, os.clock() + 4
		if id == roundId then root.Anchored = false end
	end

	task.spawn(function()
		local points, done, nextPath = nil, 0, 0
		local ranFor, rest = 0, 0
		while id == roundId and body.Parent do
			local dt = RunService.RenderStepped:Wait()
			if dead then continue end

			local hum = getChar()
			local sprinting = running and hum and hum.MoveDirection.Magnitude > 0
			ranFor = sprinting and ranFor + dt or 0
			if os.clock() > rest and (ranFor > 0.6 or os.clock() - naughtyAt < 1) and sees(root) then
				grab(ranFor > 0.6 and "No running!" or "No causing trouble!")
				ranFor, rest, points, naughtyAt = 0, os.clock() + 8, nil, -10
				continue
			end

			-- wander
			if (not points or done >= length(points)) and os.clock() > nextPath then
				nextPath = os.clock() + 1
				points, done = farSpot(), 0
			end
			local walking = false
			if points and done < length(points) then
				done += 7 * dt
				local spot = along(points, done)
				local move = (spot - here) * Vector3.new(1, 0, 1)
				if move.Magnitude > 0.05 then
					facing, walking = move.Unit, true
					here = ground(spot, 3) or here
				end
			end
			local view = side()
			if walking and view == 0 then
				show("main", math.floor(os.clock() * 8) % 5)
			else
				show("stand", view)
			end
		end
		if carried then
			carried = false
			camera.CameraType = Enum.CameraType.Custom
		end
	end)
end

-- ========= NICEC00LKID (Power of Friendship) =========
local function startNice(root, id)
	local here = schoolOn and randomSchoolSpot(root.Position, 40) or spotNear(root, -35) or floorAt(root.Position)
	local body, img = billboard(CFrame.new(here + Vector3.new(0, 3.5, 0)), "Nice_MainSheet_roblox.png", 5.5, 7)
	local route = PathfindingService:CreatePath({ AgentRadius = 2, AgentHeight = 6 })
	local function show(file, index, columns)
		img.Image = asset(file)
		img.ImageRectSize = Vector2.new(200, 256)
		img.ImageRectOffset = Vector2.new(index % columns * 200, index // columns * 256)
	end
	local function main(i) show("Nice_MainSheet_roblox.png", i, 5) end
	local function spot() return body.Position end
	local function over() return id ~= roundId or not body.Parent end

	local function sees(target)
		local eye = here + Vector3.new(0, 4, 0)
		local offset = target.Position - eye
		if offset.Magnitude > 60 then return false end
		local ignore = { world }
		for _, other in Players:GetPlayers() do
			if other.Character then table.insert(ignore, other.Character) end
		end
		local params = RaycastParams.new()
		params.FilterDescendantsInstances, params.RespectCanCollide = ignore, true
		return workspace:Raycast(eye, offset, params) == nil
	end

	local SHAPES = { "Circle", "Square", "Diamond", "Rectangle" }

	-- returns true (right shape), false (3 mistakes) or nil (interrupted)
	local function quiz()
		local panel = make("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -40),
			Size = UDim2.fromOffset(300, 150), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.3 }, gui)
		make("TextButton", { Size = UDim2.new(), Text = "", Modal = true }, panel) -- frees the mouse on PC
		local ask = text(panel, UDim2.fromOffset(0, 4), UDim2.new(1, 0, 0, 30), "", 22)
		local timer = make("Frame", { Position = UDim2.fromOffset(10, 136), BorderSizePixel = 0,
			BackgroundColor3 = Color3.fromRGB(255, 150, 0) }, panel)
		local mistakes, result = 0, nil

		while mistakes < 3 and result == nil do
			local order = table.clone(SHAPES)
			for i = 4, 2, -1 do
				local j = math.random(i)
				order[i], order[j] = order[j], order[i]
			end
			local wanted, picked = order[math.random(3)], nil
			ask.Text = "Click on the " .. wanted .. "!"
			sound("niceClick")
			local buttons = {}
			for i = 1, 3 do
				local b = make("TextButton", { Text = "", BackgroundTransparency = 1,
					Position = UDim2.fromOffset(20 + (i - 1) * 95, 46), Size = UDim2.fromOffset(70, 70) }, panel)
				local shape = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromOffset(50, 50), BackgroundColor3 = Color3.fromRGB(230, 30, 30), BorderSizePixel = 0 }, b)
				if order[i] == "Circle" then make("UICorner", { CornerRadius = UDim.new(1, 0) }, shape)
				elseif order[i] == "Diamond" then shape.Size, shape.Rotation = UDim2.fromOffset(42, 42), 45
				elseif order[i] == "Rectangle" then shape.Size = UDim2.fromOffset(70, 34) end
				b.Activated:Connect(function() picked = picked or order[i] end)
				table.insert(buttons, b)
			end
			if UIS.GamepadEnabled then game:GetService("GuiService").SelectedObject = buttons[1] end

			local start = os.clock()
			while not picked and os.clock() - start < 5 do
				if over() or dead or paused then
					panel:Destroy()
					return nil
				end
				local used = (os.clock() - start) / 5
				timer.Size = UDim2.fromOffset(280 * (1 - used), 6)
				safeUntil = os.clock() + 1 -- Foxo cannot get you mid-question
				-- his face slowly gets angrier as time runs out
				show("Nice_OutcomeSheet.png", math.min(3, mistakes + math.floor(used * 2)), 4)
				task.wait()
			end
			for _, b in buttons do b:Destroy() end

			if picked == wanted then
				result = true
			else
				mistakes += 1
				show("Nice_OutcomeSheet.png", mistakes, 4)
				caption(picked and "Nicec00lkid: Wrong!" or "Nicec00lkid: Too slow!", spot)
				sound("niceAngry")
				task.wait(1.2)
			end
		end
		panel:Destroy()
		return result == true
	end

	task.spawn(function()
		local points, target, nextPath, rest = nil, nil, 0, os.clock() + 8
		while not over() do
			local dt = task.wait()
			local _, me = getChar()
			if not me or dead or paused or carried then continue end
			local chasing = os.clock() > rest and sees(me)

			if chasing and ((me.Position - here) * Vector3.new(1, 0, 1)).Magnitude < 7 then
				main(6)
				caption("Nicec00lkid: Hey!", spot)
				sound("niceHey")
				me.Anchored = true
				task.wait(0.8)
				local won
				if not over() and not dead and not paused then won = quiz() end
				if not paused and me.Parent then me.Anchored = false end
				if over() then return end
				if won == true then
					caption("Nicec00lkid: Yay!", spot)
					sound("niceWin")
					for i = 0, 17 do
						if over() then return end
						show("Nice_YaySheet_roblox.png", i, 5)
						task.wait(0.1)
					end
				elseif won == false then
					main(11)
					caption("Nicec00lkid: AAAAAAA!", spot)
					sound("niceScream" .. math.random(0, 1))
					local noise = make("Part", { Anchored = true, CanCollide = false, CanQuery = false,
						Transparency = 1, Size = Vector3.one, CFrame = CFrame.new(here) }, world)
					Debris:AddItem(noise, 30)
					lure = noise -- Foxo comes to the sound
					task.wait(2.5)
				end
				safeUntil, rest, points = os.clock() + 3, os.clock() + 20, nil
				continue
			end

			if chasing then
				if os.clock() > nextPath then
					nextPath, target = os.clock() + 0.4, me.Position
					points = pointsTo(route, here, target)
				end
			elseif not points or #points < 2 then
				target = schoolOn and randomSchoolSpot(here, 25)
					or ground(here + Vector3.new(math.random(-30, 30), 0, math.random(-30, 30)), 3) or here
				points = pointsTo(route, here, target)
			end

			local goal = points and points[2]
			if not goal then continue end
			local flat = (goal - here) * Vector3.new(1, 0, 1)
			if flat.Magnitude < 1 then
				table.remove(points, 2)
				continue
			end
			local step = math.min((chasing and 30 or 8) * dt, flat.Magnitude)
			local nextPos = stepToward(here, goal, step)
			if nextPos then here = nextPos else points = nil end
			body.CFrame = CFrame.new(here + Vector3.new(0, 3.5, 0))
			main(1 + math.floor(os.clock() * (chasing and 12 or 6)) % 3)
		end
	end)
end

local function newRound(root)
	roundId += 1
	local id = roundId
	foxoButton.Visible = true
	if lightSchool then lightSchool(mode == "speedy" and "speedy" or "normal") end
	world:ClearAllChildren()
	foxo, foxoImg = billboard(CFrame.new(), IMG.foxo, 6, 8.5)
	foxoImg.ImageRectSize = Vector2.new(140, 200)
	slots, puddles, lure, clones = {}, {}, nil, {}
	comics, hp, stamina, fast, stunned, slowed = 0, 100, 100, false, 0, 0
	spawning, failing, usedItem, hint.Text = false, false, false, ""
	goalComics = mode == "endless" and math.huge or mode == "clones" and math.huge or TOTAL_COMICS
	foxoOn = mode ~= "tutorial"
	foxoButton.Text = foxoOn and "FOXO: ON" or "FOXO: OFF"
	if foxoOn then spawnFoxo(root) end
	dead = false
	showFoxo()

	local floor = ground(root.Position, 0) or floorAt(root.Position)
	local function around(i, count, radius)
		if schoolOn then return randomSchoolSpot(root.Position, 20) end
		local a = i / count * math.pi * 2
		local spot = floor + Vector3.new(math.cos(a) * radius, 0, math.sin(a) * radius)
		return ground(spot, 3) or floorAt(spot)
	end
	local list = { "oos", "ext", "fire", "water", "clock", "rng", "mallet", "melodica" }
	for i = 1, 16 do
		local isComic = i % 2 == 0
		if isComic or mode ~= "speedy" then -- Speedy is just you, Foxo and the comics
			pickup(around(i, 16, isComic and 40 or 25) + Vector3.new(0, 2, 0), isComic and "comic" or list[(i + 1) // 2])
		end
	end
	if mode == "friends" then
		slots = { "ext", "mallet", "water", "oos", "fire" }
		carried, naughtyAt = false, -10
		startRev(root, id)
		startNice(root, id)
	end

	if mode == "clones" then
		for i = 1, 7 do addClone(around(i, 7, 55), id) end
		survive = 120
		task.spawn(function()
			while survive > 0 do
				task.wait(1)
				if id ~= roundId then return end
				if not dead then
					survive -= 1
					refresh()
				end
			end
			goalComics = 0 -- stops the Foxos
			finish("You survived! You win!", id)
		end)
	elseif mode == "tutorial" then
		tutorial(id)
	end
	refresh()
end

-- ========= THE BOOKS =========
local ICONS = "ExtraBookSheet.png"
-- name, icon column, icon row, mode id (none = not made yet), description
local PAGES = {
	{
		{ "Tutorial", 1, 0, "tutorial", "Basics walkthrough for learning how to play." },
		{ "Normal", 1, 2, "normal", "The opening stretch of the schoolhouse." },
	},
	{
		{ "Math Madness", 0, 0 },
		{ "Spelling Run", 1, 0 },
		{ "Burger Stack", 2, 0 },
		{ "Clone Chaos", 3, 0, "clones", "Survive against eight Foxo clones for 2 minutes." },
		{ "Teacher Trouble", 0, 1 },
		{ "Outdoors", 3, 1 },
		{ "Power of Friendship", 0, 3, "friends", "Overpowered chaos: endless stamina and items. But watch out for Rev's rules!" },
	},
	{
		{ "Endless", 2, 2, "endless", "Nonstop comics and items until you're caught." },
		{ "Speedy", 0, 2, "speedy", "High-speed one-on-one run with just you and Foxo." },
		{ "Classic", 1, 2 },
		{ "Double Wield", 1, 1 },
		{ "Cosmic Wander", 2, 1 },
		{ "Yoo?", 3, 2 },
	},
}

local menu -- the open menu, if any

-- waits until a mode is picked. Returns false if another menu replaced this one
local function showMenu()
	if menu then menu:Destroy() end
	local screenGui = make("ScreenGui", { Name = "FoxoBook", IgnoreGuiInset = true, ResetOnSpawn = false,
		DisplayOrder = 30 }, player.PlayerGui)
	menu = screenGui
	local back = make("Frame", { Size = UDim2.fromScale(1, 1), BorderSizePixel = 0,
		BackgroundColor3 = Color3.fromRGB(255, 232, 50) }, screenGui)
	make("TextButton", { Size = UDim2.fromOffset(0, 0), Text = "", Modal = true }, back) -- frees the mouse
	-- everything below uses the book's own 480x360 pixels
	local holder = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(480, 360), BackgroundTransparency = 1 }, back)
	local scale = make("UIScale", {}, holder)
	local function fit()
		scale.Scale = math.min(screenGui.AbsoluteSize.X / 480, screenGui.AbsoluteSize.Y / 360)
	end
	screenGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()

	local books = {}
	for _, color in { "Blue", "Yellow" } do
		local sheets = {}
		for i = 1, 3 do
			sheets[i] = image(holder, "Book" .. color .. i .. ".png", UDim2.new(), UDim2.fromScale(1, 1),
				{ ImageRectSize = Vector2.new(480, 360), ImageTransparency = 0.999 })
		end
		books[color] = sheets
	end

	local content, busy, page, chosen = nil, false, 1, nil
	local function animateBook(color, opening)
		for n = 0, 11 do
			local k = opening and n or 11 - n
			for i, sheet in books[color] do sheet.ImageTransparency = i == k // 4 + 1 and 0 or 0.999 end
			books[color][k // 4 + 1].ImageRectOffset = Vector2.new(k % 2 * 480, k % 4 // 2 * 360)
			task.wait(0.045)
		end
		if not opening then
			for _, sheet in books[color] do sheet.ImageTransparency = 0.999 end
		end
	end

	local function words(parent, x, y, w, h, str, size, color)
		local label = text(parent, UDim2.fromOffset(x, y), UDim2.fromOffset(w, h), str, size)
		label.TextColor3, label.TextStrokeTransparency = color or Color3.new(0, 0, 0), 1
		label.ZIndex = 3
		return label
	end
	local function picture(parent, x, y, w, h, sheet, rx, ry, rw, rh, color)
		local b = make("ImageButton", { BackgroundTransparency = 1, Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(w, h), Image = asset(sheet), ImageRectOffset = Vector2.new(rx, ry),
			ImageRectSize = Vector2.new(rw, rh), ImageColor3 = color or Color3.new(1, 1, 1), ZIndex = 3,
			ResampleMode = Enum.ResamplerMode.Pixelated }, parent)
		return b
	end
	local function fresh()
		if content then content:Destroy() end
		content = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 2 }, holder)
		return content
	end

	local showCredits
	local function showModes()
		local c = fresh()
		words(c, 268, 56, 146, 30, "Pick a mode!", 20)
		local shut = button(c, UDim2.fromOffset(418, 54), UDim2.fromOffset(46, 26), "X", function()
			if menuClose then menuClose() end
		end)
		shut.ZIndex = 3
		if mode ~= "lobby" then -- stop the mode that is running
			local off = button(c, UDim2.fromOffset(274, 240), UDim2.fromOffset(100, 28), "TURN OFF", function()
				if not busy then chosen = "off" end
			end)
			off.ZIndex, off.TextSize = 3, 13
		end
		local about = words(c, 274, 94, 186, 142, "", 17)
		local playButton = picture(c, 350, 268, 104, 37, "BookArrowSheet.png", 0, 21, 78, 28)
		playButton.ImageTransparency = 0.6
		local picked
		for i, entry in PAGES[page] do
			local y = 52 + (i - 1) * 32
			local row = make("TextButton", { Position = UDim2.fromOffset(18, y), Size = UDim2.fromOffset(198, 31),
				Text = "", BackgroundColor3 = Color3.fromRGB(200, 200, 200), BackgroundTransparency = 1,
				BorderSizePixel = 0, ZIndex = 3 }, c)
			local icon = picture(row, 0, 0, 31, 31, ICONS, entry[2] * 32, entry[3] * 32, 32, 32)
			local label = words(row, 33, 0, 165, 31, entry[1], 19)
			label.TextXAlignment, label.TextScaled = Enum.TextXAlignment.Left, true
			make("UITextSizeConstraint", { MaxTextSize = 19 }, label)
			local function choose()
				for _, other in c:GetChildren() do
					if other:IsA("TextButton") then other.BackgroundTransparency = 1 end
				end
				row.BackgroundTransparency = 0.5
				picked = entry[4]
				about.Text = entry[1] .. "\n\n" .. (entry[5] or "Coming soon!")
				playButton.ImageTransparency = picked and 0 or 0.6
			end
			row.Activated:Connect(choose)
			if i == 1 and UIS.GamepadEnabled then game:GetService("GuiService").SelectedObject = row end
			icon.Activated:Connect(choose)
		end
		playButton.Activated:Connect(function()
			if picked then chosen = picked end
		end)
		local function turn(step)
			page = math.clamp(page + step, 1, #PAGES)
			showModes()
		end
		if page > 1 then
			picture(c, 24, 281, 20, 33, "BookArrowSheet.png", 0, 0, 12, 20, Color3.fromRGB(40, 150, 255))
				.Activated:Connect(function() turn(-1) end)
		end
		if page < #PAGES then
			picture(c, 188, 281, 20, 33, "BookArrowSheet.png", 12, 0, 12, 20, Color3.fromRGB(40, 190, 40))
				.Activated:Connect(function() turn(1) end)
		end
		local credits = button(c, UDim2.fromOffset(274, 274), UDim2.fromOffset(68, 28), "CREDITS", function()
			if busy then return end
			busy = true
			fresh()
			animateBook("Blue", false)
			animateBook("Yellow", true)
			busy = false
			showCredits()
		end)
		credits.ZIndex, credits.TextSize = 3, 12
	end

	function showCredits()
		local c = fresh()
		words(c, 268, 56, 195, 30, "Credits", 26)
		local window = make("Frame", { Position = UDim2.fromOffset(24, 54), Size = UDim2.fromOffset(190, 256),
			BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 3 }, c)
		local roll = words(window, 0, 256, 190, 300,
			"Original game by\nBasically Games\n\n\n\nFoxo's Fun Schoolhouse\nby Nicec00lkid and jinx\n\n\n\nThanks for playing!",
			20, Color3.new(1, 1, 1))
		roll.TextYAlignment = Enum.TextYAlignment.Top
		task.spawn(function()
			while roll.Parent do
				local y = roll.Position.Y.Offset - task.wait() * 32
				roll.Position = UDim2.fromOffset(0, y < -300 and 256 or y)
			end
		end)
		picture(c, 272, 278, 20, 33, "BookArrowSheet.png", 0, 0, 12, 20, Color3.fromRGB(40, 150, 255))
			.Activated:Connect(function()
				if busy then return end
				busy = true
				fresh()
				animateBook("Yellow", false)
				animateBook("Blue", true)
				busy = false
				showModes()
			end)
	end

	menuClose = function()
		if not busy then chosen = "close" end
	end
	busy = true
	animateBook("Blue", true)
	busy = false
	showModes()

	while not chosen and menu == screenGui and screenGui.Parent do task.wait() end
	if menu ~= screenGui then return false end
	menuClose = nil
	fresh()
	animateBook("Blue", false)
	local cover = dither(screenGui, Color3.new(0, 0, 0), 5)
	for i = 1, 14 do setDither(cover, i / 14) task.wait(0.02) end
	back:Destroy()
	task.spawn(function()
		for i = 13, 0, -1 do setDither(cover, i / 14) task.wait(0.03) end
		screenGui:Destroy()
		if menu == screenGui then menu = nil end
	end)
	return chosen
end

-- pauses the game while the book is open
function play(root)
	paused, dead, running, looking = true, true, false, false
	root.Anchored = true
	gui.Enabled = false
	player.CameraMode = Enum.CameraMode.Classic
	local choice = showMenu()
	if not choice or not root.Parent then return end
	paused = false
	if choice == "off" then
		lobby(root)
		return
	end
	root.Anchored = false
	gui.Enabled = true
	player.CameraMode = Enum.CameraMode.LockFirstPerson
	local hum = root.Parent:FindFirstChildOfClass("Humanoid")
	if hum then hum.CameraOffset = eyeOffset end
	if choice == "close" then
		dead = false -- carry on where you left off
	else
		mode = choice
		newRound(root)
	end
end

local function openBook()
	local _, root = getChar()
	if root and not dead and not carried then play(root) end
end

-- same HUD and controls as the game, but no Foxo, items or comics
function lobby(root)
	roundId += 1
	world:ClearAllChildren()
	mode, clones, hint.Text = "lobby", {}, ""
	slots, puddles, lure = {}, {}, nil
	comics, hp, stamina, fast, stunned, slowed = 0, 100, 100, false, 0, 0
	foxoOn, spawning, running, looking = false, false, false, false
	if menu then menu:Destroy() menu = nil end
	paused, menuClose = false, nil
	root.Anchored = false
	player.CameraMode = Enum.CameraMode.LockFirstPerson
	local hum = root.Parent:FindFirstChildOfClass("Humanoid")
	if hum then hum.CameraOffset = eyeOffset end
	foxoButton.Visible = false
	if lightSchool then lightSchool("normal") end
	gui.Enabled = true
	refresh()
	dead = false
end

-- always there. On PC the mouse is locked, so B opens and closes the book too
bookButton = button(gui, UDim2.new(0, 8, 0, 124), UDim2.fromOffset(100, 28),
	UIS.KeyboardEnabled and "BOOK (B)" or "BOOK", openBook)
UIS.InputBegan:Connect(function(input, processed)
	if processed or input.KeyCode ~= Enum.KeyCode.B then return end
	if menuClose then menuClose() else openBook() end
end)

-- ========= SCHOOL TOGGLE =========
local schoolButton

local function toggleSchool()
	local _, root = getChar()
	if not root or dead or carried then return end
	schoolOn = not schoolOn
	schoolButton.Text = schoolOn and "SCHOOL: ON" or "SCHOOL: OFF"
	lobby(root) -- stops the running mode before moving
	if schoolOn then
		returnTo = root.CFrame
		moveToSchool(root)
	elseif returnTo then
		brighten(false)
		root.CFrame = returnTo
		root.AssemblyLinearVelocity = Vector3.zero
	end
end

schoolButton = button(gui, UDim2.new(0, 8, 0, 156), UDim2.fromOffset(120, 28), "SCHOOL: OFF", toggleSchool)
UIS.InputBegan:Connect(function(input, processed)
	if input.KeyCode == Enum.KeyCode.DPadDown or (input.KeyCode == Enum.KeyCode.N and not processed) then
		toggleSchool()
	end
end)

-- ========= XBOX CONTROLLER =========
-- LT use, RT pick up, X hold to run, Y hold to look back, B run on/off
-- LB/RB change item slot, D-pad up opens and closes the book
local function pickUpNearest()
	local _, root = getChar()
	if not root then return end
	local best, bestScore
	for part, take in pickups do
		if not part.Parent then
			pickups[part] = nil
		else
			local offset = part.Position - camera.CFrame.Position
			local facing = camera.CFrame.LookVector:Dot(offset.Unit)
			if (part.Position - root.Position).Magnitude < 12 and facing > 0.5 and (not best or facing > bestScore) then
				best, bestScore = take, facing
			end
		end
	end
	if best then best() end
end

UIS.InputBegan:Connect(function(input)
	local key = input.KeyCode
	if key == Enum.KeyCode.DPadUp then
		if menuClose then menuClose() else openBook() end
		return
	end
	if dead or carried then return end
	if key == Enum.KeyCode.ButtonL2 then
		useSelected()
	elseif key == Enum.KeyCode.ButtonR2 then
		pickUpNearest()
	elseif key == Enum.KeyCode.ButtonX then
		running = true
	elseif key == Enum.KeyCode.ButtonB then
		running = not running
	elseif key == Enum.KeyCode.ButtonY then
		looking = true
	elseif key == Enum.KeyCode.ButtonL1 or key == Enum.KeyCode.ButtonR1 then
		selected = (selected - 1 + (key == Enum.KeyCode.ButtonR1 and 1 or -1)) % 5 + 1
		refresh()
	end
end)
UIS.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.ButtonX then
		running = false
	elseif input.KeyCode == Enum.KeyCode.ButtonY then
		looking = false
	end
end)

-- ========= MUSIC PLAYER =========
local mp = image(gui, IMG.media, UDim2.new(0.5, -128, 0.5, -128), UDim2.fromOffset(256, 256), { Visible = false })
local viz = image(mp, IMG.viz, UDim2.fromOffset(38, 40), UDim2.fromOffset(140, 102),
	{ ImageRectSize = Vector2.new(140, 102) })
local title = text(mp, UDim2.fromOffset(32, 28), UDim2.fromOffset(152, 20), "", 16)
local music = make("Sound", { Looped = true }, gui)
local track = 1
local function load(i, play)
	track = (i - 1) % #SONGS + 1
	music:Stop()
	music.SoundId = asset(SONGS[track].id)
	title.Text = SONGS[track].name .. (music.SoundId == "" and " (failed)" or "")
	if play then music:Play() end
end
load(1)
local function mediaButton(x, col, fn)
	local b = make("ImageButton", { BackgroundTransparency = 1, Position = UDim2.fromOffset(x - 20, 178),
		Size = UDim2.fromOffset(40, 40), Image = asset(IMG.buttons), ImageRectSize = Vector2.new(40, 40),
		ImageRectOffset = Vector2.new(col * 40, 1) }, mp)
	b.Activated:Connect(fn)
end
mediaButton(38, 0, function() load(track - 1, true) end)
mediaButton(80, 1, function() music:Pause() end)
mediaButton(122, 2, function()
	if music.IsPaused and music.TimePosition > 0 then music:Resume() else music:Play() end
end)
mediaButton(163, 3, function() music:Stop() end)
mediaButton(205, 4, function() load(track + 1, true) end)
local close = make("ImageButton", { BackgroundTransparency = 1, Position = UDim2.fromOffset(193, 34),
	Size = UDim2.fromOffset(30, 30), Image = asset(IMG.buttons), ImageRectOffset = Vector2.new(2, 83),
	ImageRectSize = Vector2.new(30, 30) }, mp)
close.Activated:Connect(function() mp.Visible = false end)
local function toggleMusic() mp.Visible = not mp.Visible end
button(gui, UDim2.new(0, 8, 0, 92), UDim2.fromOffset(70, 30), "MUSIC", toggleMusic)

-- ========= FOXO TOGGLE =========
local function toggleFoxo()
	local _, root = getChar()
	if not root or dead or mode == "tutorial" or mode == "lobby" then return end
	foxoOn = not foxoOn
	if foxoOn then
		spawnFoxo(root)
	end
	showFoxo()
	foxoButton.Text = foxoOn and "FOXO: ON" or "FOXO: OFF"
end
foxoButton = button(gui, UDim2.new(0, 8, 0, 188), UDim2.fromOffset(100, 30), "FOXO: ON", toggleFoxo)

-- ========= CONTROLS =========
if UIS.TouchEnabled then
	local runBtn
	runBtn = button(gui, UDim2.new(), UDim2.fromOffset(64, 64), "RUN", function()
		running = not running
		runBtn.BackgroundColor3 = running and Color3.fromRGB(60, 190, 60) or Color3.fromRGB(255, 150, 0)
	end)
	local useBtn = button(gui, UDim2.new(), UDim2.fromOffset(64, 64), "USE", useSelected)
	local lb = button(gui, UDim2.new(), UDim2.fromOffset(64, 64), "LOOK", function() end)
	lb.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.Touch then looking = true end end)
	lb.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.Touch then looking = false end end)

	-- follow the real jump button, so nothing covers it on phones or iPads
	RunService.RenderStepped:Connect(function()
		local screen = gui.AbsoluteSize
		local small = math.min(screen.X, screen.Y) <= 500
		local js = small and 70 or 120
		local jx, jy = screen.X - (js * 1.5 - 10), screen.Y - (small and js + 20 or js * 1.75)
		local touch = player.PlayerGui:FindFirstChild("TouchGui")
		local jump = touch and touch:FindFirstChild("JumpButton", true)
		if jump and jump.AbsoluteSize.X > 0 then
			local at = jump.AbsolutePosition - gui.AbsolutePosition
			js, jx, jy = jump.AbsoluteSize.X, at.X, at.Y
		end
		local size = small and 64 or 80
		local right, top = jx + js, jy - size - 14
		for _, b in { runBtn, useBtn, lb } do b.Size = UDim2.fromOffset(size, size) end
		useBtn.Position = UDim2.fromOffset(right - size, top)
		runBtn.Position = UDim2.fromOffset(right - size * 2 - 12, top)
		lb.Position = UDim2.fromOffset(jx - size - 16, jy + js - size)
	end)
end

local keys = { [Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four] = 4, [Enum.KeyCode.Five] = 5 }
local rightDown = 0
UIS.InputBegan:Connect(function(input, processed)
	if input.UserInputType == Enum.UserInputType.MouseButton2 then rightDown = os.clock() end
	if processed then return end
	if keys[input.KeyCode] then selected = keys[input.KeyCode]; refresh()
	elseif input.KeyCode == Enum.KeyCode.E then useSelected()
	elseif input.KeyCode == Enum.KeyCode.M then toggleMusic()
	elseif input.KeyCode == Enum.KeyCode.F then toggleFoxo()
	elseif input.KeyCode == Enum.KeyCode.Q then looking = true
	elseif input.KeyCode == Enum.KeyCode.LeftShift then running = true end
end)
UIS.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.Q then looking = false
	elseif input.KeyCode == Enum.KeyCode.LeftShift then running = false
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 and os.clock() - rightDown < 0.2 then useSelected() end
end)
UIS.InputChanged:Connect(function(input, processed)
	if not processed and input.UserInputType == Enum.UserInputType.MouseWheel then
		selected = (selected - 1 - math.sign(input.Position.Z)) % 5 + 1
		refresh()
	end
end)

if loadError then
	local e = text(gui, UDim2.new(0.15, 0, 0.3, 0), UDim2.new(0.7, 0, 0, 90), "LOAD ERROR: " .. loadError, 18)
	e.BackgroundTransparency, e.BackgroundColor3 = 0.2, Color3.fromRGB(120, 0, 0)
	Debris:AddItem(e, 30)
end

-- ========= LOOP =========
RunService:BindToRenderStep("FoxoLook", Enum.RenderPriority.Camera.Value + 1, function()
	if looking then
		camera.CFrame *= CFrame.Angles(0, math.pi, 0)
	end
end)

RunService.Heartbeat:Connect(function(dt)
	viz.ImageRectOffset = music.IsPlaying
		and Vector2.new(math.floor(os.clock() * 10) % 4 * 140, math.clamp(math.floor(music.PlaybackLoudness / 120), 0, 3) * 102)
		or Vector2.zero
	local hum, root = getChar()
	if not hum or dead or carried then return end
	local moving = hum.MoveDirection.Magnitude > 0
	local sprint = running and moving and stamina > 0
	if sprint and mode ~= "friends" then
		stamina = math.max(0, stamina - 20 * dt)
	elseif not moving and stamina < 100 then
		stamina = math.min(100, stamina + 15 * dt)
	end
	if mode == "speedy" then
		hum.WalkSpeed = sprint and 34 or 24
	else
		hum.WalkSpeed = sprint and 26 or 16
	end
	setStamina(stamina / 100)

	local catcher
	if foxoOn and not spawning and comics < goalComics then
		for _, body in foxes() do
			if (body.Position - root.Position).Magnitude < 5 then
				catcher = body
				break
			end
		end
	end
	if catcher and os.clock() > safeUntil and os.clock() > stunned and os.clock() - lastHit > 2 then
		lastHit, hp = os.clock(), hp - DAMAGE
		caption("Ouch!")
		if hp <= 0 then
			hpHolder.Visible = true
			setHp(0)
			foxo = catcher -- the one that caught you does the jumpscare
			jumpscare(hum, root)
			return
		end
	elseif os.clock() - lastHit > 6 then
		hp = math.min(100, hp + 5 * dt)
	end
	local health = math.min(hp / 100, hum.Health / hum.MaxHealth)
	hpHolder.Visible = health < 1
	setHp(health)
end)

local function start(char)
	local root = char:WaitForChild("HumanoidRootPart")
	task.wait(1)
	camera.CameraType = Enum.CameraType.Custom
	camera.CameraSubject = char:FindFirstChildOfClass("Humanoid")
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	end)
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then
		-- eyes about halfway up Foxo, like the gameplay video
		local floorY = floorAt(root.Position).Y
		local eyeNow = root.Position.Y - floorY + 1.5
		eyeOffset = Vector3.new(0, math.clamp(3.2 - eyeNow, -3, 0), 0)
	end
	camera.FieldOfView = 65
	if schoolOn then
		returnTo = root.CFrame
		moveToSchool(root)
	end
	lobby(root)
end
player.CharacterAdded:Connect(start)
if player.Character then task.spawn(start, player.Character) end

-- ========= PLAYER MODEL (by mrfloppa1234) =========
-- V = see yourself, G = male/female, H = mouth, J = model on/off
task.spawn(function()
	local function load(name)
		local file = "foxo_" .. name .. ".mesh"
		if not isfolder("FoxoAssets") then makefolder("FoxoAssets") end
		if not isfolder("FoxoAssets/models") then makefolder("FoxoAssets/models") end
		local path = "FoxoAssets/models/" .. file
		if not isfile(path) then
			local data = game:HttpGet(BASE .. "models/" .. file)
			assert(data:sub(1, 7) == "version", "not found on GitHub: models/" .. file)
			writefile(path, data)
		end
		return getcustomasset(path)
	end

	local GRAY, BLACK = Color3.fromRGB(140, 140, 140), Color3.fromRGB(10, 10, 10)
	local WHITE = Color3.fromRGB(245, 245, 245)
	local COLORS = { head = GRAY, torso = GRAY, legA = GRAY, legB = GRAY, armA = GRAY, armB = GRAY,
		eyes = WHITE, pupils = BLACK, face = BLACK, lashes = BLACK,
		mouth_smile = BLACK, mouth_open = BLACK, mouth_sad = BLACK }

	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "FoxoPlayerModel", workspace
	local parts = {}
	local ok, problem = pcall(function()
		for name, color in COLORS do
			local part = Instance.new("Part")
			part.Name, part.Color, part.Material = name, color, Enum.Material.SmoothPlastic
			part.Size, part.Anchored, part.CastShadow = Vector3.one, true, false
			part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType, mesh.MeshId = Enum.MeshType.FileMesh, load(name)
			mesh.Parent = part
			part.Parent = folder
			parts[name] = part
		end
	end)
	if not ok then
		local label = Instance.new("TextLabel")
		label.Size, label.Position = UDim2.new(0.7, 0, 0, 80), UDim2.fromScale(0.15, 0.3)
		label.Text, label.TextWrapped, label.TextSize = "MODEL ERROR: " .. tostring(problem), true, 16
		label.Parent = gui
		folder:Destroy()
		return
	end

	-- ========= SETTINGS (a proper settings page comes later) =========
	local enabled, female, preview = true, false, false
	local mouths, mouth = { "smile", "open", "sad" }, 1
	local hidden = {} -- your normal avatar, to put back later

	local function restore()
		for part, value in hidden do part.Transparency = value end
		table.clear(hidden)
	end

	local panel = Instance.new("Frame")
	panel.BackgroundTransparency, panel.Position, panel.Size = 1, UDim2.new(0, 118, 0, 124), UDim2.fromOffset(120, 180)
	panel.Visible, panel.Parent = false, gui
	local open = Instance.new("TextButton")
	open.Position, open.Size, open.Text = UDim2.new(0, 118, 0, 92), UDim2.fromOffset(90, 28), "MY MODEL"
	open.BackgroundColor3, open.TextColor3 = Color3.fromRGB(255, 150, 0), Color3.new(1, 1, 1)
	open.Font, open.TextSize, open.Parent = Enum.Font.FredokaOne, 14, gui
	open.Activated:Connect(function() panel.Visible = not panel.Visible end)
	local function button(y, fn)
		local b = Instance.new("TextButton")
		b.Position, b.Size = UDim2.fromOffset(0, y), UDim2.fromOffset(120, 28)
		b.BackgroundColor3, b.TextColor3 = Color3.fromRGB(255, 150, 0), Color3.new(1, 1, 1)
		b.Font, b.TextSize, b.Parent = Enum.Font.FredokaOne, 14, panel
		b.Activated:Connect(fn)
		return b
	end
	local seeButton, genderButton, mouthButton, modelButton
	local free = Instance.new("TextButton") -- frees the mouse while you look at yourself
	free.Size, free.Text, free.Modal, free.Visible, free.Parent = UDim2.new(), "", true, false, gui

	local function labels()
		seeButton.Text = preview and "BACK" or "SEE ME"
		genderButton.Text = female and "FEMALE" or "MALE"
		mouthButton.Text = "MOUTH: " .. mouths[mouth]:upper()
		modelButton.Text = enabled and "MODEL: ON" or "MODEL: OFF"
	end
	local function togglePreview()
		preview = not preview
		free.Visible = preview
		if not preview then camera.CameraType = Enum.CameraType.Custom end
		labels()
	end
	local function toggleGender() female = not female; labels() end
	local function nextMouth() mouth = mouth % #mouths + 1; labels() end
	local function toggleModel()
		enabled = not enabled
		if not enabled then restore() end
		labels()
	end
	seeButton = button(0, togglePreview)
	genderButton = button(32, toggleGender)
	mouthButton = button(64, nextMouth)
	modelButton = button(96, toggleModel)
	local credit = Instance.new("TextLabel")
	credit.BackgroundTransparency, credit.Position, credit.Size = 1, UDim2.fromOffset(0, 128), UDim2.fromOffset(120, 34)
	credit.Text, credit.TextWrapped = "Player model by mrfloppa1234", true
	credit.TextColor3, credit.TextStrokeTransparency, credit.TextSize = Color3.new(1, 1, 1), 0, 13
	credit.Font, credit.Parent = Enum.Font.FredokaOne, panel
	labels()

	local keys = { [Enum.KeyCode.V] = togglePreview, [Enum.KeyCode.G] = toggleGender,
		[Enum.KeyCode.H] = nextMouth, [Enum.KeyCode.J] = toggleModel }
	UIS.InputBegan:Connect(function(input, processed)
		if not processed and keys[input.KeyCode] then keys[input.KeyCode]() end
	end)

	-- ========= ANIMATION =========
	local JUMP_HEIGHT = 1.2 -- really low
	local FLOAT = 0.45 -- how much of gravity is cancelled in the air (slower jump)
	local walkTime, eyes = 0, Vector2.zero
	local reach, airTime, walled, nextCheck = 0, 0, false, 0
	local fall = nil -- ragdoll state while dead
	local jumpFor, float, oldJump = nil, nil, nil

	-- low, floaty jump. Puts your normal jump back when the model is off
	local function jumping(hum, root, on)
		if jumpFor ~= hum then
			if float then float:Destroy() end
			jumpFor = hum
			oldJump = { hum.UseJumpPower, hum.JumpHeight, hum.JumpPower }
			local attachment = Instance.new("Attachment")
			attachment.Parent = root
			float = Instance.new("VectorForce")
			float.Attachment0, float.RelativeTo, float.ApplyAtCenterOfMass = attachment, Enum.ActuatorRelativeTo.World, true
			float.Enabled, float.Parent = false, root
		end
		local state = hum:GetState()
		local inAir = state == Enum.HumanoidStateType.Jumping or state == Enum.HumanoidStateType.Freefall
		if on then
			hum.UseJumpPower, hum.JumpHeight = false, JUMP_HEIGHT
			float.Force = Vector3.new(0, root.AssemblyMass * workspace.Gravity * FLOAT, 0)
		else
			hum.UseJumpPower = oldJump[1]
			if oldJump[1] then hum.JumpPower = oldJump[3] else hum.JumpHeight = oldJump[2] end
		end
		float.Enabled = on and inAir
		return inAir
	end

	local function nearWall(char, root)
		local params = RaycastParams.new()
		params.FilterDescendantsInstances = { char, folder }
		params.RespectCanCollide = true
		return workspace:Raycast(root.Position, root.CFrame.LookVector * 2.6, params) ~= nil
	end

	-- where each arm and leg joins the body
	local PIVOT = { legA = Vector3.new(0.12, 1.4, 0), legB = Vector3.new(-0.21, 1.4, 0),
		armA = Vector3.new(-0.35, 2.15, 0), armB = Vector3.new(0.25, 2.15, 0) }
	local HEAD = { head = true, eyes = true, pupils = true, face = true, lashes = true,
		mouth_smile = true, mouth_open = true, mouth_sad = true }

	RunService:BindToRenderStep("FoxoPlayerModel", Enum.RenderPriority.Camera.Value + 3, function(dt)
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not (root and hum) then return end -- keep the ragdoll until you respawn
		if not enabled then
			jumping(hum, root, false)
			for _, part in parts do part.Transparency = 1 end
			return
		end

		for _, d in char:GetDescendants() do
			if (d:IsA("BasePart") or d:IsA("Decal")) and d.Transparency < 1 then
				hidden[d] = d.Transparency
				d.Transparency = 1
			end
		end

		local alive = hum.Health > 0
		if alive then
			fall = nil
		elseif not fall then
			local drop = hum.HipHeight + root.Size.Y / 2
			fall = { base = root.CFrame * CFrame.new(0, -drop, 0), angle = 0, speed = 1, time = 0 }
		end

		local inAir = alive and jumping(hum, root, true)
		airTime = inAir and airTime + dt or 0
		if os.clock() > nextCheck then
			nextCheck = os.clock() + 0.1
			walled = alive and nearWall(char, root)
		end

		local drop = hum.RigType == Enum.HumanoidRigType.R6 and 3 or hum.HipHeight + root.Size.Y / 2
		local base = root.CFrame * CFrame.new(0, -drop, 0)

		local moving = alive and hum.MoveDirection.Magnitude > 0 and not inAir
		local running_ = moving and hum.WalkSpeed > 20
		walkTime = moving and walkTime + dt * hum.WalkSpeed * 0.55 or 0
		local swing = moving and math.sin(walkTime) * (running_ and 1 or 0.6) or 0
		local breathe = math.sin(os.clock() * 2) * 0.02

		-- grabbing: a quick reach out and back
		local since = os.clock() - (gui:GetAttribute("Grab") or -10)
		local grab = since < 0.45 and math.sin(since / 0.45 * math.pi) or 0
		reach += ((walled and 1 or 0) - reach) * math.min(1, dt * 8)

		if preview and (dead or paused) then
			preview, free.Visible = false, false
			labels()
		end
		local want
		if preview then
			camera.CameraType = Enum.CameraType.Scriptable
			local middle = root.Position + Vector3.new(0, 0.3, 0)
			camera.CFrame = CFrame.lookAt(middle + root.CFrame.LookVector * 9, middle)
			local mouse = UIS:GetMouseLocation() / camera.ViewportSize
			want = Vector2.new(mouse.X - 0.5, 0.45 - mouse.Y) * 2
		else
			local look = root.CFrame:VectorToObjectSpace(camera.CFrame.LookVector)
			want = Vector2.new(look.X, look.Y) * 1.5
		end
		want = Vector2.new(math.clamp(want.X, -1, 1), math.clamp(want.Y, -1, 1))
		eyes = eyes:Lerp(want, math.min(1, dt * 12))

		-- ragdoll: tip over backwards, bounce once, arms and legs flop
		local flop = 0
		if fall then
			fall.time += dt
			fall.speed += dt * (2 + 9 * math.sin(fall.angle))
			fall.angle += fall.speed * dt
			if fall.angle > 1.5 then
				fall.angle, fall.speed = 1.5, fall.speed > 1.5 and -fall.speed * 0.25 or 0
			end
			flop = math.min(1, fall.time * 3)
			base = fall.base * CFrame.new(0, 0.3 * flop, 0) * CFrame.Angles(fall.angle, 0, 0)
			camera.CameraType = Enum.CameraType.Scriptable
			local at = fall.base.Position + Vector3.new(0, 1, 0)
			camera.CFrame = CFrame.lookAt(at + fall.base:VectorToWorldSpace(Vector3.new(6, 4, -5)), at)
		end

		local function joint(pivot, turn, from)
			return (from or base) * CFrame.new(pivot) * turn * CFrame.new(-pivot)
		end

		for name, part in parts do
			local side = (name == "armA" or name == "legA") and 1 or -1
			local cf = base * CFrame.new(0, (name == "torso" or HEAD[name]) and breathe or 0, 0)
			if name == "legA" or name == "legB" then
				local bend = swing * side
				if inAir then bend = side * 0.35 + 0.3 end
				if fall then bend = flop * (0.5 + side * 0.4) end
				cf = joint(PIVOT[name], CFrame.Angles(bend, 0, fall and side * 0.3 * flop or 0))
			elseif name == "armA" or name == "armB" then
				local down = 1.3 -- arms hanging
				local forward = -swing * side
				if inAir then down = -0.6 + math.min(airTime, 0.6) end
				-- swing the whole arm from hanging toward straight ahead
				local ahead = math.max(reach, name == "armB" and grab or 0)
				local hang = CFrame.Angles(forward, 0, 0) * CFrame.Angles(0, 0, down * side)
				local point = CFrame.Angles(reach * 0.25, 0, 0) * CFrame.Angles(0, -math.pi / 2 * side, 0)
				local turn = hang:Lerp(point, ahead)
				if fall then turn = CFrame.Angles(side * 1.4 * flop, 0, side * (1.3 - 1.9 * flop)) end
				cf = joint(PIVOT[name], turn)
			elseif name == "pupils" then
				cf = cf * CFrame.new(eyes.X * 0.09, eyes.Y * 0.1, -0.01)
			end

			local show = preview or fall ~= nil
			-- your own hands in first person
			if not show and (name == "armA" or name == "armB") and camera.CameraType == Enum.CameraType.Custom then
				local ahead = math.max(reach, name == "armB" and grab or 0)
				local bob = Vector3.new(math.sin(walkTime) * 0.04, math.abs(math.cos(walkTime)) * 0.05, 0)
				if not moving then bob = Vector3.new(0, breathe, 0) end
				local shoulder = Vector3.new(-0.95 * side + 0.25 * side * ahead, -1.15 + 0.45 * reach, 0.15 - 0.55 * ahead)
				cf = camera.CFrame * CFrame.new(shoulder + bob)
					* CFrame.Angles(0.2 + swing * side * 0.25 + (inAir and 0.3 or 0) + reach * 0.25, 0, 0)
					* CFrame.Angles(0, -math.pi / 2 * side, 0) * CFrame.new(-PIVOT[name])
				show = true
			end
			if name == "lashes" then show = show and female end
			if name:sub(1, 6) == "mouth_" then
				show = show and name == "mouth_" .. (fall and "sad" or mouths[mouth])
			end
			part.CFrame = cf
			part.Transparency = show and 0 or 1
		end
	end)
end)
