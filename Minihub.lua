# Minihub
--[[
	Mini Hub v2 | Roblox Delta
	Move     : Fly, Noclip, Speed, Infinite Jump, High Jump, Auto jump/walk, Fake lag, TP to target player, Click-TP tool
	Combat   : Aimbot, Wall Check, Team Check, FOV, Aim Part, Hitbox expander, Kill aura, Trigger bot, Auto clicker, Invisible
	Visuals  : ESP Box / Tracer / Name, Max Distance, Fullbright, Free cam, Infinite zoom
	Settings : Menu color, scale, transparency, ESP/FOV colors, Anti-AFK, Reset
	Configs  : Save / Load / Delete / Autoload (folder "MiniHub"), Rejoin / Server hop, Language (English / Tiếng Việt)
	PC: RightShift toggles the menu. Mobile: use the floating "M" button.
]]
-- Beacon: a toast shows as soon as the script starts running (no toast = the script never started)
print("[MiniHub] started")
pcall(function()
	game:GetService("StarterGui"):SetCore("SendNotification", {Title = "Mini Hub", Text = "Loading...", Duration = 4})
end)
-- __MiniHubWrapped: everything below runs inside xpcall so errors are visible
xpcall(function()

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local lp = Players.LocalPlayer
local env = (getgenv and getgenv()) or _G

-- Re-running the script removes the old copy
if env.__MiniHubUnload then pcall(env.__MiniHubUnload) end

----------------------------------------------------------------
-- Helpers
----------------------------------------------------------------
local conns = {}
local function connect(signal, fn)
	local c = signal:Connect(fn)
	conns[#conns + 1] = c
	return c
end

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end

local function guiParent()
	local ok, p = pcall(function()
		return (gethui and gethui()) or game:GetService("CoreGui")
	end)
	if ok and p then return p end
	return lp:WaitForChild("PlayerGui")
end

local function getChar()
	local c = lp.Character
	return c, c and c:FindFirstChildOfClass("Humanoid"), c and c:FindFirstChild("HumanoidRootPart")
end

----------------------------------------------------------------
-- State (everything in S is saved into configs)
----------------------------------------------------------------
local S = {
	-- Move
	fly = false, flySpeed = 60,
	noclip = false,
	speed = false, speedVal = 50,
	infJump = false,
	jump = false, jumpVal = 100,
	invis = false, invisMode = 1, tpTool = false, hopMode = 1,
	hitbox = false, hbSize = 8, hbPart = 2, hbShow = true,
	killAura = false, kaRange = 15, kaDelay = 0.15, kaFace = true, kaEquip = true,
	trigger = false, tbDelay = 0.08, tbRange = 500,
	freecam = false, fcSpeed = 40, fcFreeze = true, infZoom = false,
	fakeLag = false, flFreeze = 400, flMove = 600,
	autoJump = false, autoWalk = false, awDir = 1,
	autoClick = false, acValue = 100, acUnit = 1, acMode = 1, acMethod = 1, acPos = 1,
	lang = 1,
	-- Combat
	aim = false, wall = true, team = false, showFov = true, fov = 120, smooth = 0.3, aimPart = 1,
	fovR = 255, fovG = 255, fovB = 255,
	-- Visuals
	box = false, tracer = false, name = false, tracerFrom = 1, espDist = 2500,
	espR = 255, espG = 80, espB = 80,
	fullbright = false, fbLevel = 2,
	-- Settings
	accentR = 110, accentG = 120, accentB = 255,
	menuScale = 1, menuAlpha = 0, floatBtn = true, antiAfk = false,
}

local DEFAULTS = {}
for k, v in pairs(S) do DEFAULTS[k] = v end

local function rgb(prefix)
	return Color3.fromRGB(S[prefix .. "R"], S[prefix .. "G"], S[prefix .. "B"])
end

local C = {
	bg = Color3.fromRGB(20, 20, 26),
	item = Color3.fromRGB(34, 34, 44),
	off = Color3.fromRGB(62, 62, 76),
	text = Color3.fromRGB(235, 235, 245),
	sub = Color3.fromRGB(150, 150, 170),
	accent = rgb("accent"),
}
local FONT = Enum.Font.GothamMedium

local function isTeammate(plr)
	return S.team and plr.Team ~= nil and plr.Team == lp.Team
end

----------------------------------------------------------------
-- MOVE
----------------------------------------------------------------
-- Fly: joystick moves along camera direction (PC: Space = up, Shift = down)
local flyBV, flyBG
local function stopFly()
	if flyBV then flyBV:Destroy() flyBV = nil end
	if flyBG then flyBG:Destroy() flyBG = nil end
	local _, hum = getChar()
	if hum then hum.AutoRotate = true end
end

local function startFly()
	local _, hum, root = getChar()
	if not (hum and root) then return end
	stopFly()
	flyBV = new("BodyVelocity", {MaxForce = Vector3.new(9e9, 9e9, 9e9), Velocity = Vector3.zero}, root)
	flyBG = new("BodyGyro", {MaxTorque = Vector3.new(9e9, 9e9, 9e9), P = 9e4, CFrame = root.CFrame}, root)
	hum.AutoRotate = false
end

local function doFly()
	if S.fly then
		if not flyBV or not flyBV.Parent then startFly() end
		local _, hum = getChar()
		local cam = Workspace.CurrentCamera
		if flyBV and hum and cam then
			local dir = Vector3.zero
			local md = hum.MoveDirection
			if md.Magnitude > 0 then
				local lv = cam.CFrame:VectorToObjectSpace(md)
				dir = cam.CFrame.RightVector * lv.X + cam.CFrame.LookVector * (-lv.Z)
			end
			if UIS:IsKeyDown(Enum.KeyCode.Space) then dir += Vector3.yAxis end
			if UIS:IsKeyDown(Enum.KeyCode.LeftShift) then dir -= Vector3.yAxis end
			flyBV.Velocity = dir.Magnitude > 0 and dir.Unit * S.flySpeed or Vector3.zero
			flyBG.CFrame = cam.CFrame
		end
	elseif flyBV then
		stopFly()
	end
end

-- Noclip
local changed = {}
local function doNoclip()
	local char = lp.Character
	if S.noclip then
		if not char then return end
		for _, part in ipairs(char:GetDescendants()) do
			if part:IsA("BasePart") and part.CanCollide then
				changed[part] = true
				part.CanCollide = false
			end
		end
	elseif next(changed) then
		for part in pairs(changed) do
			if part and part.Parent then part.CanCollide = true end
		end
		changed = {}
	end
end

-- Walk speed + jump power (restored when turned off)
local orig = {}
local function doHum()
	local _, hum = getChar()
	if not hum then return end

	if S.speed then
		if orig.ws == nil then orig.ws = hum.WalkSpeed end
		hum.WalkSpeed = S.speedVal
	elseif orig.ws ~= nil then
		hum.WalkSpeed = orig.ws
		orig.ws = nil
	end

	if S.jump then
		if orig.jp == nil then
			orig.jp = hum.JumpPower
			orig.use = hum.UseJumpPower
		end
		hum.UseJumpPower = true
		hum.JumpPower = S.jumpVal
	elseif orig.jp ~= nil then
		hum.UseJumpPower = orig.use
		hum.JumpPower = orig.jp
		orig.jp = nil
		orig.use = nil
	end
end

-- Infinite jump
connect(UIS.JumpRequest, function()
	if S.infJump then
		local _, hum = getChar()
		if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
	end
end)

-- Anti-AFK
connect(lp.Idled, function()
	if S.antiAfk then
		pcall(function()
			local vu = game:GetService("VirtualUser")
			vu:CaptureController()
			vu:ClickButton2(Vector2.new())
		end)
	end
end)

----------------------------------------------------------------
-- FULLBRIGHT (restores original lighting when turned off)
----------------------------------------------------------------
local LIGHT_PROPS = {"Brightness", "ClockTime", "FogEnd", "GlobalShadows", "Ambient", "OutdoorAmbient"}
local lightOrig, atmOrig
local function doLight()
	if S.fullbright then
		if not lightOrig then
			lightOrig, atmOrig = {}, {}
			for _, k in ipairs(LIGHT_PROPS) do lightOrig[k] = Lighting[k] end
		end
		Lighting.Brightness = S.fbLevel
		Lighting.ClockTime = 14
		Lighting.FogEnd = 1e6
		Lighting.GlobalShadows = false
		Lighting.Ambient = Color3.fromRGB(178, 178, 178)
		Lighting.OutdoorAmbient = Color3.fromRGB(178, 178, 178)
		for _, v in ipairs(Lighting:GetChildren()) do
			if v:IsA("Atmosphere") then
				if atmOrig[v] == nil then atmOrig[v] = v.Density end
				v.Density = 0
			end
		end
	elseif lightOrig then
		for k, val in pairs(lightOrig) do Lighting[k] = val end
		for a, d in pairs(atmOrig) do
			if a.Parent then a.Density = d end
		end
		lightOrig, atmOrig = nil, nil
	end
end

----------------------------------------------------------------
-- INVISIBLE
-- Mode 1 (Local): hides your character on YOUR screen only.
-- Mode 2 (FE trick, experimental): seat-weld trick that tries to hide you
-- from other players too. Results depend on the game.
----------------------------------------------------------------
local invisParts, invisDecals, invisHum = {}, {}, nil
local function invisLocalStep()
	local c = lp.Character
	if S.invis and S.invisMode == 1 and c then
		for _, d in ipairs(c:GetDescendants()) do
			if d:IsA("BasePart") then
				invisParts[d] = true
				d.LocalTransparencyModifier = 1
			elseif d:IsA("Decal") then
				if invisDecals[d] == nil then invisDecals[d] = d.Transparency end
				d.Transparency = 1
			end
		end
		local hum = c:FindFirstChildOfClass("Humanoid")
		if hum and not invisHum then
			invisHum = {hum = hum, mode = hum.DisplayDistanceType}
			hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
	elseif next(invisParts) or next(invisDecals) or invisHum then
		for part in pairs(invisParts) do
			if part and part.Parent then part.LocalTransparencyModifier = 0 end
		end
		for d, t in pairs(invisDecals) do
			if d and d.Parent then d.Transparency = t end
		end
		if invisHum and invisHum.hum and invisHum.hum.Parent then
			invisHum.hum.DisplayDistanceType = invisHum.mode
		end
		invisParts, invisDecals, invisHum = {}, {}, nil
	end
end

local feSeat
local FE_POS = Vector3.new(-25.95, 84, 3537.55)
local function feInvisOff()
	if feSeat then
		feSeat:Destroy()
		feSeat = nil
	end
end
local function feInvisOn()
	local c, _, hrp = getChar()
	if not (c and hrp) or feSeat then return end
	local torso = c:FindFirstChild("Torso") or c:FindFirstChild("UpperTorso")
	if not torso then return end
	local saved = hrp.CFrame
	c:MoveTo(FE_POS)
	task.wait(0.15)
	if not S.invis or S.invisMode ~= 2 then
		hrp.CFrame = saved
		return
	end
	local seat = Instance.new("Seat")
	seat.Name = "invischair"
	seat.Anchored = false
	seat.CanCollide = false
	seat.Transparency = 1
	seat.Position = FE_POS
	seat.Parent = Workspace
	local weld = Instance.new("Weld")
	weld.Part0 = seat
	weld.Part1 = torso
	weld.Parent = seat
	feSeat = seat
	task.wait()
	seat.CFrame = saved
end

local function applyInvis()
	feInvisOff()
	if S.invis and S.invisMode == 2 then task.spawn(feInvisOn) end
end

----------------------------------------------------------------
-- CLICK-TP TOOL (shows up in the hotbar)
----------------------------------------------------------------
local tpTool
local function makeTpTool()
	local t = Instance.new("Tool")
	t.Name = "Click TP"
	t.ToolTip = "Equip, then tap/click a spot to teleport"
	t.RequiresHandle = false
	t.CanBeDropped = false
	t.Activated:Connect(function()
		local mouse = lp:GetMouse()
		local _, _, hrp = getChar()
		if not hrp or not mouse.Target then return end
		local pos = mouse.Hit.Position + Vector3.new(0, 3, 0)
		hrp.CFrame = CFrame.new(pos) * (hrp.CFrame - hrp.CFrame.Position)
	end)
	return t
end

local function tpToolStep()
	if S.tpTool then
		local bp = lp:FindFirstChildOfClass("Backpack")
		if not bp then return end
		if not tpTool or not tpTool.Parent then tpTool = makeTpTool() end
		if tpTool.Parent ~= bp and tpTool.Parent ~= lp.Character then tpTool.Parent = bp end
	elseif tpTool then
		tpTool:Destroy()
		tpTool = nil
	end
end

----------------------------------------------------------------
-- TELEPORT TO PLAYER
----------------------------------------------------------------
local function findPlayer(query)
	query = tostring(query or ""):lower()
	if query == "" then return nil end
	local prefix, contains
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= lp then
			local n, d = p.Name:lower(), p.DisplayName:lower()
			if n == query or d == query then return p end
			if not prefix and (n:sub(1, #query) == query or d:sub(1, #query) == query) then prefix = p end
			if not contains and (n:find(query, 1, true) or d:find(query, 1, true)) then contains = p end
		end
	end
	return prefix or contains
end

local function tpToPlayer(p)
	local _, _, myRoot = getChar()
	local c = p and p.Character
	local tr = c and c:FindFirstChild("HumanoidRootPart")
	if not myRoot then return false, "Your character is not loaded." end
	if not tr then return false, "That player has no character right now." end
	myRoot.CFrame = tr.CFrame * CFrame.new(0, 0, 3)
	return true
end

local function nearestPlayer()
	local _, _, myRoot = getChar()
	if not myRoot then return nil end
	local best, bd
	for _, p in ipairs(Players:GetPlayers()) do
		local c = p ~= lp and p.Character
		local r = c and c:FindFirstChild("HumanoidRootPart")
		local h = c and c:FindFirstChildOfClass("Humanoid")
		if r and h and h.Health > 0 then
			local d = (r.Position - myRoot.Position).Magnitude
			if not bd or d < bd then best, bd = p, d end
		end
	end
	return best
end

----------------------------------------------------------------
-- SERVER: rejoin / hop
----------------------------------------------------------------
local function httpGet(url)
	local ok, res = pcall(function() return game:HttpGet(url) end)
	if ok and type(res) == "string" and res ~= "" then return res end
	local req = (syn and syn.request) or (http and http.request) or http_request or request
	if req then
		local ok2, r = pcall(function() return req({Url = url, Method = "GET"}) end)
		if ok2 and r and r.Body then return r.Body end
	end
	return nil
end

local function rejoinServer(report)
	report("Rejoining...")
	local ok, err = pcall(function()
		if #Players:GetPlayers() <= 1 then
			TeleportService:Teleport(game.PlaceId, lp)
		else
			TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, lp)
		end
	end)
	if not ok then report("Rejoin failed: " .. tostring(err)) end
end

-- mode: 1 = random, 2 = fewest players, 3 = most players
local function hopServer(mode, report)
	task.spawn(function()
		report("Searching servers...")
		local order = (mode == 3) and "Desc" or "Asc"
		local url = "https://games.roblox.com/v1/games/" .. tostring(game.PlaceId) .. "/servers/Public?sortOrder=" .. order .. "&limit=100"
		local body = httpGet(url)
		if not body then report("Could not reach the servers API (no HTTP support in this executor).") return end
		local ok, data = pcall(function() return HttpService:JSONDecode(body) end)
		if not ok or type(data) ~= "table" or type(data.data) ~= "table" then
			report("Server list failed (rate limited?). Try again in a few seconds.")
			return
		end
		local pool = {}
		for _, sv in ipairs(data.data) do
			if sv.id ~= game.JobId and sv.playing and sv.maxPlayers and sv.playing < sv.maxPlayers then
				pool[#pool + 1] = sv
			end
		end
		if #pool == 0 then report("No other server found.") return end
		local pick = (mode == 1) and pool[math.random(#pool)] or pool[1]
		report("Joining server (" .. pick.playing .. "/" .. pick.maxPlayers .. " players)...")
		local ok2, err = pcall(function()
			TeleportService:TeleportToPlaceInstance(game.PlaceId, pick.id, lp)
		end)
		if not ok2 then report("Teleport failed: " .. tostring(err)) end
	end)
end

----------------------------------------------------------------
-- HITBOX EXPANDER (client side; restores the original size when turned off)
----------------------------------------------------------------
local hbOrig = {}
local function hbTarget(c)
	if S.hbPart == 1 then return c:FindFirstChild("Head") end
	return c:FindFirstChild("HumanoidRootPart")
end

local function hitboxStep()
	local active = {}
	if S.hitbox then
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= lp and not isTeammate(plr) then
				local c = plr.Character
				local hum = c and c:FindFirstChildOfClass("Humanoid")
				local part = c and hbTarget(c)
				if part and hum and hum.Health > 0 then
					local o = hbOrig[part]
					if not o then
						o = {size = part.Size, transp = part.Transparency, collide = part.CanCollide, mass = part.Massless}
						hbOrig[part] = o
					end
					active[part] = true
					local sz = S.hbSize
					part.Size = Vector3.new(sz, sz, sz)
					part.Transparency = S.hbShow and 0.65 or o.transp
					part.CanCollide = false
					part.Massless = true
				end
			end
		end
	end
	for part, o in pairs(hbOrig) do
		if not active[part] then
			if part.Parent then
				part.Size = o.size
				part.Transparency = o.transp
				part.CanCollide = o.collide
				part.Massless = o.mass
			end
			hbOrig[part] = nil
		end
	end
end

----------------------------------------------------------------
-- KILL AURA (uses your equipped tool: Activate + touch events)
----------------------------------------------------------------
local function equippedTool()
	local c = lp.Character
	local t = c and c:FindFirstChildOfClass("Tool")
	if t and t ~= tpTool then return t end
	return nil
end

local kaClock = 0
local function killAuraStep()
	if not S.killAura then return end
	local now = os.clock()
	if now - kaClock < S.kaDelay then return end
	local c, hum, hrp = getChar()
	if not (c and hum and hrp) or hum.Health <= 0 then return end

	local tool = equippedTool()
	if not tool then
		if S.kaEquip and not (tpTool and tpTool.Parent == c) then
			local bp = lp:FindFirstChildOfClass("Backpack")
			if bp then
				for _, t in ipairs(bp:GetChildren()) do
					if t:IsA("Tool") and t ~= tpTool then
						pcall(function() hum:EquipTool(t) end)
						break
					end
				end
			end
		end
		return
	end

	local targets = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= lp and not isTeammate(plr) then
			local tc = plr.Character
			local th = tc and tc:FindFirstChildOfClass("Humanoid")
			local troot = tc and tc:FindFirstChild("HumanoidRootPart")
			if th and troot and th.Health > 0 then
				local d = (troot.Position - hrp.Position).Magnitude
				if d <= S.kaRange then targets[#targets + 1] = {part = troot, dist = d} end
			end
		end
	end
	if #targets == 0 then return end
	table.sort(targets, function(a, b) return a.dist < b.dist end)
	kaClock = now

	if S.kaFace then
		local tp = targets[1].part.Position
		local flat = Vector3.new(tp.X - hrp.Position.X, 0, tp.Z - hrp.Position.Z)
		if flat.Magnitude > 0.1 then
			hrp.CFrame = CFrame.lookAt(hrp.Position, Vector3.new(tp.X, hrp.Position.Y, tp.Z))
		end
	end

	local handle = tool:FindFirstChild("Handle") or tool:FindFirstChildWhichIsA("BasePart")
	if handle and type(firetouchinterest) == "function" then
		for _, t in ipairs(targets) do
			pcall(function()
				firetouchinterest(handle, t.part, 0)
				firetouchinterest(handle, t.part, 1)
			end)
		end
	end
	pcall(function() tool:Activate() end)
end

----------------------------------------------------------------
-- TRIGGER BOT (fires when the crosshair is on an enemy)
----------------------------------------------------------------
local tbParams = RaycastParams.new()
tbParams.FilterType = Enum.RaycastFilterType.Exclude
tbParams.IgnoreWater = true

local function playerFromInstance(inst)
	local m = inst
	for _ = 1, 8 do
		if not m then return nil end
		local p = Players:GetPlayerFromCharacter(m)
		if p then return p end
		m = m.Parent
	end
	return nil
end

local tbClock = 0
local function triggerStep()
	if not S.trigger then return end
	local now = os.clock()
	if now - tbClock < S.tbDelay then return end
	local cam = Workspace.CurrentCamera
	if not cam then return end
	local vp = cam.ViewportSize
	local ray = cam:ViewportPointToRay(vp.X / 2, vp.Y / 2)
	tbParams.FilterDescendantsInstances = {lp.Character}
	local res = Workspace:Raycast(ray.Origin, ray.Direction * S.tbRange, tbParams)
	if not res then return end
	local plr = playerFromInstance(res.Instance)
	if not plr or plr == lp or isTeammate(plr) then return end
	local c = plr.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return end
	tbClock = now
	local tool = equippedTool()
	if tool then
		pcall(function() tool:Activate() end)
	elseif type(mouse1click) == "function" then
		pcall(mouse1click)
	end
end

----------------------------------------------------------------
-- FREE CAM
-- Scriptable camera: joystick / WASD moves it, drag the right side of the
-- screen (PC: hold right mouse) to look, PC Q/E = down/up.
----------------------------------------------------------------
local fc = {}
local function fcEnable(cam)
	fc.saved = {type = cam.CameraType, subject = cam.CameraSubject}
	local look = cam.CFrame.LookVector
	fc.pos = cam.CFrame.Position
	fc.yaw = math.atan2(-look.X, -look.Z)
	fc.pitch = math.asin(math.clamp(look.Y, -1, 1))
end

local function fcDisable()
	local cam = Workspace.CurrentCamera
	if cam and fc.saved then
		cam.CameraType = fc.saved.type
		local _, hum = getChar()
		cam.CameraSubject = hum or fc.saved.subject
	end
	fc.saved = nil
end

local function freecamStep(dt)
	local cam = Workspace.CurrentCamera
	if not cam then return end
	if S.freecam then
		if not fc.saved then fcEnable(cam) end
		cam.CameraType = Enum.CameraType.Scriptable
		local rot = CFrame.fromOrientation(fc.pitch, fc.yaw, 0)
		local _, hum = getChar()
		local md = hum and hum.MoveDirection or Vector3.zero
		local dir = Vector3.zero
		if md.Magnitude > 0 then
			local lv = rot:VectorToObjectSpace(md)
			dir = rot.RightVector * lv.X + rot.LookVector * (-lv.Z)
		end
		if UIS:IsKeyDown(Enum.KeyCode.E) then dir += Vector3.yAxis end
		if UIS:IsKeyDown(Enum.KeyCode.Q) then dir -= Vector3.yAxis end
		if dir.Magnitude > 0 then fc.pos += dir.Unit * S.fcSpeed * dt end
		cam.CFrame = CFrame.new(fc.pos) * rot
	elseif fc.saved then
		fcDisable()
	end
end

connect(UIS.InputChanged, function(input, processed)
	if not S.freecam or processed or not fc.saved then return end
	local t = input.UserInputType
	local look = false
	if t == Enum.UserInputType.Touch then
		local cam = Workspace.CurrentCamera
		look = cam ~= nil and input.Position.X > cam.ViewportSize.X * 0.4
	elseif t == Enum.UserInputType.MouseMovement then
		look = UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
	end
	if look then
		fc.yaw = fc.yaw - input.Delta.X * 0.005
		fc.pitch = math.clamp(fc.pitch - input.Delta.Y * 0.005, -1.5, 1.5)
	end
end)

connect(RunService.RenderStepped, freecamStep)

----------------------------------------------------------------
-- INFINITE ZOOM
----------------------------------------------------------------
local zoomSaved
local function zoomStep()
	if S.infZoom then
		if not zoomSaved then
			zoomSaved = {max = lp.CameraMaxZoomDistance, min = lp.CameraMinZoomDistance}
		end
		lp.CameraMaxZoomDistance = 1e5
	elseif zoomSaved then
		lp.CameraMaxZoomDistance = zoomSaved.max
		lp.CameraMinZoomDistance = zoomSaved.min
		zoomSaved = nil
	end
end

----------------------------------------------------------------
-- FAKE LAG (freeze move): the root part is anchored for flFreeze ms, then
-- released for flMove ms, over and over. Free cam can also freeze the body.
----------------------------------------------------------------
local anchSaved
local lagFrozen, lagClock = false, 0
local function anchorStep()
	local _, _, hrp = getChar()
	local want = false
	if S.fakeLag then
		local now = os.clock()
		if now >= lagClock then
			lagFrozen = not lagFrozen
			lagClock = now + (lagFrozen and S.flFreeze or S.flMove) / 1000
		end
		if lagFrozen then want = true end
	else
		lagFrozen, lagClock = false, 0
	end
	if S.freecam and S.fcFreeze then want = true end

	if want and hrp then
		if not anchSaved or anchSaved.part ~= hrp then
			anchSaved = {part = hrp, value = hrp.Anchored}
		end
		hrp.Anchored = true
	elseif anchSaved then
		if anchSaved.part and anchSaved.part.Parent then
			anchSaved.part.Anchored = anchSaved.value
		end
		anchSaved = nil
	end
end

----------------------------------------------------------------
-- AUTO JUMP / AUTO WALK (runs right after the default controls each frame;
-- your own joystick input always wins over auto walk)
----------------------------------------------------------------
local AW_DIRS = {Vector3.new(0, 0, -1), Vector3.new(0, 0, 1), Vector3.new(-1, 0, 0), Vector3.new(1, 0, 0)}
pcall(function() RunService:UnbindFromRenderStep("MiniHubAuto") end)
RunService:BindToRenderStep("MiniHubAuto", Enum.RenderPriority.Input.Value + 1, function()
	local _, hum = getChar()
	if not hum then return end
	if S.autoWalk and hum.MoveDirection.Magnitude < 0.05 then
		hum:Move(AW_DIRS[S.awDir] or AW_DIRS[1], true)
	end
	if S.autoJump then hum.Jump = true end
end)

----------------------------------------------------------------
-- AUTO CLICKER
-- Interval mode: click every N units. Rate mode: N clicks per unit.
-- Units: millisecond / second / minute. At most 30 clicks per frame.
----------------------------------------------------------------
local menuBlockers = {} -- filled once the menu exists (clicks are skipped on top of it)
local vimCache
local function getVIM()
	if vimCache == nil then
		local ok, v = pcall(function() return game:GetService("VirtualInputManager") end)
		vimCache = (ok and v) or false
	end
	return vimCache or nil
end

local function acInterval()
	local unit = ({0.001, 1, 60})[S.acUnit] or 1
	local n = math.max(S.acValue, 1e-6)
	local iv = (S.acMode == 1) and (n * unit) or (unit / n)
	return math.max(iv, 0.0005)
end

local function doClick()
	if S.acMethod == 1 then
		local tool = equippedTool()
		if tool then pcall(function() tool:Activate() end) end
		return
	end
	local cam = Workspace.CurrentCamera
	if not cam then return end
	local pt
	if S.acPos == 2 then
		pt = UIS:GetMouseLocation()
	else
		local vp = cam.ViewportSize
		pt = Vector2.new(vp.X / 2, vp.Y / 2)
	end
	local inset = GuiService:GetGuiInset()
	for _, g in ipairs(menuBlockers) do
		if g.Visible then
			local pos, size = g.AbsolutePosition, g.AbsoluteSize
			local y = pos.Y + inset.Y
			if pt.X >= pos.X and pt.X <= pos.X + size.X and pt.Y >= y and pt.Y <= y + size.Y then return end
		end
	end
	local vim = getVIM()
	if vim then
		pcall(function()
			vim:SendMouseButtonEvent(pt.X, pt.Y, 0, true, game, 0)
			vim:SendMouseButtonEvent(pt.X, pt.Y, 0, false, game, 0)
		end)
	elseif type(mouse1click) == "function" then
		pcall(mouse1click)
	end
end

local acClock = os.clock()
local function autoClickStep()
	local now = os.clock()
	if not S.autoClick then
		acClock = now
		return
	end
	local iv = acInterval()
	if now - acClock < iv then return end
	local n = math.max(1, math.min(math.floor((now - acClock) / iv), 30))
	acClock = (n >= 30) and now or (acClock + n * iv)
	for _ = 1, n do doClick() end
end

connect(RunService.Stepped, doNoclip)
connect(RunService.Heartbeat, function()
	doFly()
	doHum()
	doLight()
	invisLocalStep()
	tpToolStep()
	hitboxStep()
	killAuraStep()
	triggerStep()
	anchorStep()
	zoomStep()
	autoClickStep()
end)

----------------------------------------------------------------
-- Root GUIs
----------------------------------------------------------------
local parent = guiParent()
for _, n in ipairs({"MiniHub", "MiniHubESP"}) do
	local o = parent:FindFirstChild(n)
	if o then o:Destroy() end
end

local espGui = new("ScreenGui", {Name = "MiniHubESP", ResetOnSpawn = false, IgnoreGuiInset = true}, parent)
local mainGui = new("ScreenGui", {Name = "MiniHub", ResetOnSpawn = false}, parent)

----------------------------------------------------------------
-- AIMBOT
----------------------------------------------------------------
local fovFrame = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(S.fov * 2, S.fov * 2),
	BackgroundTransparency = 1,
	Visible = false,
}, espGui)
new("UICorner", {CornerRadius = UDim.new(1, 0)}, fovFrame)
local fovStroke = new("UIStroke", {Color = rgb("fov"), Thickness = 1, Transparency = 0.3}, fovFrame)

local function applyFovColor()
	fovStroke.Color = rgb("fov")
end

local function isVisible(part, char)
	local cam = Workspace.CurrentCamera
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = {lp.Character, char}
	params.IgnoreWater = true
	local origin = cam.CFrame.Position
	return Workspace:Raycast(origin, part.Position - origin, params) == nil
end

local function getAimPart(char)
	local head = char:FindFirstChild("Head")
	local torso = char:FindFirstChild("HumanoidRootPart")
	if S.aimPart == 1 then return head or torso end
	return torso or head
end

local function getTarget()
	local cam = Workspace.CurrentCamera
	local center = cam.ViewportSize / 2
	local best, bestDist = nil, S.fov
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= lp and not isTeammate(plr) then
			local char = plr.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local part = char and getAimPart(char)
			if part and hum and hum.Health > 0 then
				local p, on = cam:WorldToViewportPoint(part.Position)
				if on then
					local d = (Vector2.new(p.X, p.Y) - center).Magnitude
					if d < bestDist and (not S.wall or isVisible(part, char)) then
						best, bestDist = part, d
					end
				end
			end
		end
	end
	return best
end

pcall(function() RunService:UnbindFromRenderStep("MiniHubAim") end)
RunService:BindToRenderStep("MiniHubAim", Enum.RenderPriority.Camera.Value + 1, function()
	fovFrame.Visible = S.aim and S.showFov
	if not S.aim or S.freecam then return end
	local cam = Workspace.CurrentCamera
	if not cam then return end
	local target = getTarget()
	if target then
		local goal = CFrame.new(cam.CFrame.Position, target.Position)
		cam.CFrame = cam.CFrame:Lerp(goal, S.smooth)
	end
end)

----------------------------------------------------------------
-- ESP (built from GUI frames, works on any executor)
----------------------------------------------------------------
local esp = {}

local function makeEsp(plr)
	if esp[plr] then return end
	local col = rgb("esp")
	local box = new("Frame", {BackgroundTransparency = 1, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Visible = false}, espGui)
	local stroke = new("UIStroke", {Color = col, Thickness = 1.5}, box)
	local label = new("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.fromOffset(160, 16), AnchorPoint = Vector2.new(0.5, 1),
		TextColor3 = Color3.new(1, 1, 1), TextStrokeTransparency = 0.4, Font = FONT, TextSize = 12, Visible = false,
	}, espGui)
	local line = new("Frame", {BackgroundColor3 = col, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Visible = false}, espGui)
	esp[plr] = {box = box, stroke = stroke, label = label, line = line}
end

local function applyEspColor()
	local col = rgb("esp")
	for _, o in pairs(esp) do
		o.stroke.Color = col
		o.line.BackgroundColor3 = col
	end
end

local function hideEsp(o)
	o.box.Visible = false
	o.label.Visible = false
	o.line.Visible = false
end

for _, p in ipairs(Players:GetPlayers()) do
	if p ~= lp then makeEsp(p) end
end
connect(Players.PlayerAdded, function(p)
	if p ~= lp then makeEsp(p) end
end)
connect(Players.PlayerRemoving, function(p)
	local o = esp[p]
	if o then
		o.box:Destroy() o.label:Destroy() o.line:Destroy()
		esp[p] = nil
	end
end)

connect(RunService.RenderStepped, function()
	local cam = Workspace.CurrentCamera
	if not cam then return end
	local vp = cam.ViewportSize
	for plr, o in pairs(esp) do
		local char = plr.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not (root and hum and hum.Health > 0) or isTeammate(plr) or not (S.box or S.tracer or S.name) then
			hideEsp(o)
			continue
		end
		local dist = (cam.CFrame.Position - root.Position).Magnitude
		if dist > S.espDist then
			hideEsp(o)
			continue
		end
		local pos, on = cam:WorldToViewportPoint(root.Position)
		if not on then
			hideEsp(o)
			continue
		end
		local top = cam:WorldToViewportPoint(root.Position + Vector3.new(0, 2.8, 0))
		local bot = cam:WorldToViewportPoint(root.Position - Vector3.new(0, 3.2, 0))
		local h = math.abs(bot.Y - top.Y)
		local w = h * 0.55

		o.box.Visible = S.box
		if S.box then
			o.box.Size = UDim2.fromOffset(w, h)
			o.box.Position = UDim2.fromOffset(pos.X, (top.Y + bot.Y) / 2)
		end

		o.label.Visible = S.name
		if S.name then
			o.label.Text = plr.DisplayName .. " [" .. math.floor(dist) .. "m]"
			o.label.Position = UDim2.fromOffset(pos.X, top.Y - 2)
		end

		o.line.Visible = S.tracer
		if S.tracer then
			local originY = ({vp.Y, vp.Y / 2, 0})[S.tracerFrom] or vp.Y
			local a = Vector2.new(vp.X / 2, originY)
			local b = Vector2.new(pos.X, bot.Y)
			local d = b - a
			local mid = (a + b) / 2
			o.line.Size = UDim2.fromOffset(d.Magnitude, 1.5)
			o.line.Position = UDim2.fromOffset(mid.X, mid.Y)
			o.line.Rotation = math.deg(math.atan2(d.Y, d.X))
		end
	end
end)

----------------------------------------------------------------
-- Theme (accent color hooks)
----------------------------------------------------------------
local hooks = {}
local function themed(fn)
	hooks[#hooks + 1] = fn
	fn()
end
local function applyTheme()
	C.accent = rgb("accent")
	for _, fn in ipairs(hooks) do pcall(fn) end
end

----------------------------------------------------------------
-- Main window
----------------------------------------------------------------
local W, H = 340, 320
local main = new("Frame", {
	Position = UDim2.new(0.5, -W / 2, 0.5, -H / 2),
	Size = UDim2.fromOffset(W, H),
	BackgroundColor3 = C.bg,
	BorderSizePixel = 0,
	ClipsDescendants = true,
}, mainGui)
new("UICorner", {CornerRadius = UDim.new(0, 12)}, main)
new("UIStroke", {Color = Color3.fromRGB(55, 55, 70), Thickness = 1}, main)
local uiScale = new("UIScale", {Scale = 1}, main)

local header = new("Frame", {Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1, Active = true}, main)
new("TextLabel", {
	BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -80, 1, 0),
	Text = "Mini Hub", TextColor3 = C.text, Font = Enum.Font.GothamBold, TextSize = 15,
	TextXAlignment = Enum.TextXAlignment.Left,
}, header)

local function headerBtn(text, xOffset, color)
	local b = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, xOffset, 0.5, 0), Size = UDim2.fromOffset(24, 24),
		BackgroundColor3 = color, Text = text, TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.GothamBold, TextSize = 14,
		AutoButtonColor = true,
	}, header)
	new("UICorner", {CornerRadius = UDim.new(0, 6)}, b)
	return b
end
local closeBtn = headerBtn("X", -8, Color3.fromRGB(200, 70, 70))
local miniBtn = headerBtn("-", -38, C.off)

local body = new("Frame", {Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 1, -36), BackgroundTransparency = 1}, main)

local tabBar = new("Frame", {Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -16, 0, 28), BackgroundTransparency = 1}, body)
new("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder}, tabBar)

----------------------------------------------------------------
-- Drag helper (with tap detection)
----------------------------------------------------------------
local function makeDraggable(handle, target, onTap)
	local dragging, dragStart, startPos, moved = false, nil, nil, false
	connect(handle.InputBegan, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging, moved = true, false
			dragStart = input.Position
			startPos = target.Position
		end
	end)
	connect(UIS.InputChanged, function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local d = input.Position - dragStart
			if d.Magnitude > 6 then moved = true end
			target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end)
	connect(UIS.InputEnded, function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
			if not moved and onTap then onTap() end
		end
	end)
end

makeDraggable(header, main)

-- Floating button (show / hide menu)
local floatBtn = new("Frame", {
	Position = UDim2.new(0, 10, 0.5, -18), Size = UDim2.fromOffset(36, 36), BackgroundColor3 = C.accent,
	BorderSizePixel = 0, Active = true,
}, mainGui)
new("UICorner", {CornerRadius = UDim.new(1, 0)}, floatBtn)
new("TextLabel", {
	BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = "M", TextColor3 = Color3.new(1, 1, 1),
	Font = Enum.Font.GothamBold, TextSize = 16,
}, floatBtn)

menuBlockers[1], menuBlockers[2] = main, floatBtn

local function toggleMenu()
	main.Visible = not main.Visible
end
makeDraggable(floatBtn, floatBtn, toggleMenu)
connect(UIS.InputBegan, function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.RightShift then toggleMenu() end
end)

----------------------------------------------------------------
-- Localization: English / Tiếng Việt / Tieng Viet (khong dau)
----------------------------------------------------------------
local VI = {
	-- tabs
	["Move"] = "Di chuyển", ["Combat"] = "Chiến đấu", ["Visuals"] = "Hiển thị", ["Settings"] = "Cài đặt", ["Configs"] = "Cấu hình",
	-- headers
	["Movement"] = "Chuyển động", ["Teleport to player"] = "Dịch chuyển tới người chơi", ["Click-TP tool"] = "Công cụ Click-TP",
	["Players in server"] = "Người chơi trong server", ["Aim assist"] = "Hỗ trợ ngắm", ["Hitbox expander"] = "Mở rộng hitbox",
	["Kill aura"] = "Kill aura", ["Trigger bot"] = "Trigger bot", ["Stealth"] = "Ẩn mình", ["ESP"] = "ESP",
	["Lighting"] = "Ánh sáng", ["Appearance"] = "Giao diện", ["Colors"] = "Màu sắc", ["Misc"] = "Khác",
	["Language"] = "Ngôn ngữ", ["Config manager"] = "Quản lý cấu hình", ["Server"] = "Máy chủ",
	["Saved configs (tap to select)"] = "Cấu hình đã lưu (chạm để chọn)",
	-- move
	["Fly"] = "Bay", ["Fly speed"] = "Tốc độ bay", ["Noclip"] = "Xuyên tường", ["Speed hack"] = "Tăng tốc độ chạy",
	["Walk speed"] = "Tốc độ chạy", ["Infinite jump"] = "Nhảy vô hạn", ["High jump"] = "Nhảy cao", ["Jump power"] = "Lực nhảy",
	["TP tool in hotbar"] = "Tool TP trong hotbar", ["Teleport"] = "Dịch chuyển", ["Nearest"] = "Gần nhất", ["Refresh"] = "Làm mới",
	["Target player name"] = "Tên người chơi mục tiêu",
	-- combat
	["Aimbot"] = "Aimbot", ["Aim part"] = "Vị trí ngắm", ["Head"] = "Đầu", ["Torso"] = "Thân", ["Wall check"] = "Kiểm tra tường",
	["Team check"] = "Bỏ qua đồng đội", ["Show FOV circle"] = "Hiện vòng FOV", ["FOV radius"] = "Bán kính FOV", ["Aim strength"] = "Lực hút aim",
	["Expand hitbox"] = "Mở rộng hitbox", ["Hitbox part"] = "Phần hitbox", ["Hitbox size"] = "Kích thước hitbox", ["Show hitbox"] = "Hiện hitbox",
	["Enable kill aura"] = "Bật kill aura", ["Kill aura range"] = "Tầm kill aura", ["Attack delay"] = "Độ trễ đánh",
	["Face target"] = "Quay mặt về mục tiêu", ["Auto-equip weapon"] = "Tự cầm vũ khí",
	["Enable trigger bot"] = "Bật trigger bot", ["Trigger delay"] = "Độ trễ bắn", ["Trigger range"] = "Tầm trigger bot",
	["Invisible"] = "Tàng hình", ["Invisible mode"] = "Chế độ tàng hình", ["Local only"] = "Chỉ mình tôi", ["FE (exp.)"] = "FE (thử nghiệm)",
	-- visuals
	["ESP Box"] = "ESP Box", ["ESP Tracer"] = "ESP Tracer", ["Tracer origin"] = "Điểm xuất phát tracer", ["Bottom"] = "Dưới",
	["Center"] = "Giữa", ["Top"] = "Trên", ["Name + distance"] = "Tên + khoảng cách", ["ESP max distance"] = "Khoảng cách ESP tối đa",
	["Fullbright"] = "Fullbright", ["Fullbright level"] = "Độ sáng fullbright",
	-- settings
	["Menu color"] = "Màu menu", ["Menu scale"] = "Kích thước menu", ["Menu transparency"] = "Độ trong suốt menu",
	["Floating menu button"] = "Nút menu nổi", ["ESP color"] = "Màu ESP", ["FOV circle color"] = "Màu vòng FOV",
	["Anti-AFK"] = "Chống AFK", ["Reset all settings"] = "Đặt lại tất cả cài đặt",
	["Red"] = "Đỏ", ["Green"] = "Xanh lá", ["Blue"] = "Xanh dương",
	-- configs
	["Display language"] = "Ngôn ngữ hiển thị", ["Config name"] = "Tên cấu hình", ["Save"] = "Lưu", ["Load"] = "Tải", ["Delete"] = "Xóa",
	["Toggle autoload"] = "Bật/tắt autoload", ["Hop target"] = "Kiểu đổi server", ["Random"] = "Ngẫu nhiên",
	["Fewest"] = "Ít người nhất", ["Most"] = "Đông người nhất", ["Rejoin server"] = "Vào lại server", ["Hop server"] = "Đổi server",
	["autoload"] = "tự động tải",
	-- notes and statuses
	["Only works in games that use client-side hit detection."] = "Chỉ hiệu quả với game dùng hit detection phía client.",
	["Uses your equipped tool (melee tools work best)."] = "Dùng tool đang cầm (tool cận chiến hiệu quả nhất).",
	["Type a name (partial is fine) or tap a player below."] = "Nhập tên (gõ một phần cũng được) hoặc chạm vào người chơi bên dưới.",
	["Equip \"Click TP\" from the hotbar, then tap/click a spot to teleport there."] = "Cầm tool \"Click TP\" trong hotbar, rồi chạm/bấm vào vị trí muốn dịch chuyển tới.",
	["PC: RightShift shows/hides the menu. Mobile: tap the floating M button (drag to move it)."] = "PC: RightShift để ẩn/hiện menu. Điện thoại: chạm nút M nổi (kéo để di chuyển).",
	["Ready."] = "Sẵn sàng.",
	["No file access in this executor: configs are kept in memory until you close it."] = "Executor này không cho ghi file: cấu hình chỉ lưu tạm trong bộ nhớ đến khi bạn đóng.",
	["Rejoin the current server or hop to another one."] = "Vào lại server hiện tại hoặc đổi sang server khác.",
	["Player not found."] = "Không tìm thấy người chơi.", ["No player nearby."] = "Không có người chơi nào ở gần.",
	["No other players in this server."] = "Không có người chơi nào khác trong server.",
	["Your character is not loaded."] = "Nhân vật của bạn chưa tải xong.",
	["That player has no character right now."] = "Người chơi đó hiện chưa có nhân vật.",
	["Enter a config name first."] = "Hãy nhập tên cấu hình trước.", ["Save failed."] = "Lưu thất bại.",
	["Config not found."] = "Không tìm thấy cấu hình.", ["Config file is invalid."] = "File cấu hình không hợp lệ.",
	["Delete is not supported here."] = "Executor này không hỗ trợ xóa file.", ["Autoload cleared."] = "Đã tắt autoload.",
	["List refreshed."] = "Đã làm mới danh sách.", ["No saved configs yet."] = "Chưa có cấu hình nào được lưu.",
	["Rejoining..."] = "Đang vào lại...", ["Searching servers..."] = "Đang tìm server...",
	["Could not reach the servers API (no HTTP support in this executor)."] = "Không gọi được API server (executor không hỗ trợ HTTP).",
	["Server list failed (rate limited?). Try again in a few seconds."] = "Lấy danh sách server thất bại (có thể bị giới hạn). Thử lại sau vài giây.",
	["No other server found."] = "Không tìm thấy server khác.",
	-- free cam, automation, auto clicker
	["Camera"] = "Camera", ["Automation"] = "Tự động hóa", ["Auto clicker"] = "Tự động click",
	["Free cam"] = "Camera tự do", ["Free cam speed"] = "Tốc độ camera tự do", ["Freeze character"] = "Đóng băng nhân vật",
	["Infinite zoom"] = "Zoom vô hạn", ["Auto jump"] = "Tự động nhảy", ["Auto walk"] = "Tự động đi",
	["Auto walk direction"] = "Hướng tự động đi", ["Forward"] = "Tiến", ["Backward"] = "Lùi", ["Left"] = "Trái", ["Right"] = "Phải",
	["Fake lag (freeze move)"] = "Lag giả (đóng băng di chuyển)", ["Freeze time (ms)"] = "Thời gian đứng yên (ms)",
	["Move time (ms)"] = "Thời gian di chuyển (ms)", ["Auto click"] = "Tự động click", ["Click value"] = "Giá trị click",
	["Click unit"] = "Đơn vị click", ["Millisecond"] = "Mili giây", ["Second"] = "Giây", ["Minute"] = "Phút",
	["Click mode"] = "Kiểu click", ["Every N units"] = "Mỗi N đơn vị", ["N per unit"] = "N lần mỗi đơn vị",
	["Click method"] = "Cách click", ["Tool"] = "Tool", ["Screen click"] = "Click màn hình", ["Click position"] = "Vị trí click",
	["Screen center"] = "Giữa màn hình", ["Cursor"] = "Con trỏ",
	["Screen click is skipped when the point is on this menu: move or hide the menu."] = "Click màn hình sẽ bị bỏ qua nếu điểm click nằm trên menu: hãy dời hoặc ẩn menu.",
	["Free cam: drag the right side of the screen to look, joystick to move (PC: right-mouse drag, WASD, Q/E)."] = "Camera tự do: kéo nửa phải màn hình để xoay, joystick để di chuyển (PC: giữ chuột phải kéo, WASD, Q/E).",
}
for _, a in ipairs({"Menu color", "ESP color", "FOV circle color"}) do
	for _, b in ipairs({"Red", "Green", "Blue"}) do
		VI[a .. " - " .. b] = VI[a] .. " - " .. VI[b]
	end
end

-- Patterns for messages that contain a name or number (each %s receives one capture)
local VI_PAT = {
	{"^Teleported to (.+)%.$", "Đã dịch chuyển tới %s."},
	{"^Selected: (.+)$", "Đã chọn: %s"},
	{"^Saved: (.+)$", "Đã lưu: %s"},
	{"^Loaded: (.+)$", "Đã tải: %s"},
	{"^Deleted: (.+)$", "Đã xóa: %s"},
	{"^Autoload set: (.+)$", "Đã đặt autoload: %s"},
	{"^Autoloaded: (.+)$", "Đã tự động tải: %s"},
	{"^Rejoin failed: (.+)$", "Vào lại thất bại: %s"},
	{"^Teleport failed: (.+)$", "Dịch chuyển thất bại: %s"},
	{"^Joining server %((%d+)/(%d+) players%)%.%.%.$", "Đang vào server (%s/%s người)..."},
}

-- Vietnamese letters -> plain ASCII (used by the "no accents" language)
local VI_GROUPS = {
	a = "àáạảãâầấậẩẫăằắặẳẵ", e = "èéẹẻẽêềếệểễ", i = "ìíịỉĩ", o = "òóọỏõôồốộổỗơờớợởỡ",
	u = "ùúụủũưừứựửữ", y = "ỳýỵỷỹ", d = "đ",
	A = "ÀÁẠẢÃÂẦẤẬẨẪĂẰẮẶẲẴ", E = "ÈÉẸẺẼÊỀẾỆỂỄ", I = "ÌÍỊỈĨ", O = "ÒÓỌỎÕÔỒỐỘỔỖƠỜỚỢỞỠ",
	U = "ÙÚỤỦŨƯỪỨỰỬỮ", Y = "ỲÝỴỶỸ", D = "Đ",
}
local viMap = {}
for base, chars in pairs(VI_GROUPS) do
	for _, cp in utf8.codes(chars) do viMap[utf8.char(cp)] = base end
end
local function stripAccents(str)
	return (str:gsub(utf8.charpattern, function(ch) return viMap[ch] end))
end

local function trans(str)
	local v = VI[str]
	if v then return v end
	for _, pat in ipairs(VI_PAT) do
		local caps = {str:match(pat[1])}
		if #caps > 0 then
			local i = 0
			return (pat[2]:gsub("%%s", function()
				i += 1
				return caps[i] or ""
			end))
		end
	end
	return nil
end

-- lang: 1 = English, 2 = Tiếng Việt, 3 = Tieng Viet (khong dau)
local function tr(str)
	if S.lang == 1 then return str end
	local v = trans(str) or str
	if S.lang == 3 then v = stripAccents(v) end
	return v
end

local function headerText(str)
	if str:find("[\128-\255]") then return str end
	return str:upper()
end

local i18n = {}
local function reg(obj, prop, fn)
	i18n[#i18n + 1] = {obj = obj, prop = prop, fn = fn}
	obj[prop] = fn()
end

-- Vietnamese with accents needs a font that has those glyphs (Arimo does)
local origFont = setmetatable({}, {__mode = "k"})
local function applyFonts()
	for _, o in ipairs(mainGui:GetDescendants()) do
		if o:IsA("TextLabel") or o:IsA("TextButton") or o:IsA("TextBox") then
			if origFont[o] == nil then origFont[o] = o.Font end
			if S.lang == 2 then
				o.Font = (origFont[o] == Enum.Font.GothamBold) and Enum.Font.ArimoBold or Enum.Font.Arimo
			else
				o.Font = origFont[o]
			end
		end
	end
end

local function applyLanguage()
	for _, e in ipairs(i18n) do
		if e.obj.Parent then e.obj[e.prop] = e.fn() end
	end
	applyFonts()
end

local onLangRefresh = function() end -- assigned after the dynamic lists exist

----------------------------------------------------------------
-- UI builders
----------------------------------------------------------------
local tabs = {}
local currentTab

local function selectTab(name)
	currentTab = name
	for n, t in pairs(tabs) do
		local on = (n == name)
		t.page.Visible = on
		t.btn.BackgroundColor3 = on and C.accent or C.item
		t.btn.TextColor3 = on and Color3.new(1, 1, 1) or C.sub
	end
end

local function addTab(name, order)
	local btn = new("TextButton", {
		LayoutOrder = order, Size = UDim2.new(1 / 5, -3, 1, 0), BackgroundColor3 = C.item, Text = name,
		TextColor3 = C.sub, Font = FONT, TextSize = 12, AutoButtonColor = false,
	}, tabBar)
	new("UICorner", {CornerRadius = UDim.new(0, 8)}, btn)
	local page = new("ScrollingFrame", {
		Position = UDim2.fromOffset(8, 36), Size = UDim2.new(1, -16, 1, -44), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 3, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y, Visible = false,
	}, body)
	new("UIListLayout", {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}, page)
	new("UIPadding", {PaddingRight = UDim.new(0, 6)}, page)
	themed(function() page.ScrollBarImageColor3 = C.accent end)
	reg(btn, "Text", function() return tr(name) end)
	tabs[name] = {btn = btn, page = page, count = 0}
	btn.Activated:Connect(function() selectTab(name) end)
	return tabs[name]
end

local function nextOrder(tab)
	tab.count += 1
	return tab.count
end

local controls = {} -- key -> {set = function(value, fire)}

local function newRow(tab, height)
	local row = new("Frame", {LayoutOrder = nextOrder(tab), Size = UDim2.new(1, 0, 0, height), BackgroundColor3 = C.item, BorderSizePixel = 0}, tab.page)
	new("UICorner", {CornerRadius = UDim.new(0, 8)}, row)
	return row
end

local function rowLabel(row, text, width)
	local l = new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, width or -60, 1, 0), Text = text,
		TextColor3 = C.text, Font = FONT, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
	}, row)
	reg(l, "Text", function() return tr(text) end)
	return l
end

local function addHeader(tab, text)
	local l = new("TextLabel", {
		LayoutOrder = nextOrder(tab), Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, Text = string.upper(text),
		Font = Enum.Font.GothamBold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
	}, tab.page)
	reg(l, "Text", function() return headerText(tr(text)) end)
	themed(function() l.TextColor3 = C.accent end)
	return l
end

local function addLabel(tab, text, height)
	local l = new("TextLabel", {
		LayoutOrder = nextOrder(tab), Size = UDim2.new(1, 0, 0, height or 22), BackgroundTransparency = 1, Text = text,
		TextColor3 = C.sub, Font = FONT, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true,
	}, tab.page)
	reg(l, "Text", function() return tr(text) end)
	return l
end

local function addToggle(tab, text, key, cb)
	local row = newRow(tab, 34)
	rowLabel(row, text)
	local sw = new("Frame", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(36, 18), BackgroundColor3 = C.off, BorderSizePixel = 0}, row)
	new("UICorner", {CornerRadius = UDim.new(1, 0)}, sw)
	local knob = new("Frame", {AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 2, 0.5, 0), Size = UDim2.fromOffset(14, 14), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0}, sw)
	new("UICorner", {CornerRadius = UDim.new(1, 0)}, knob)
	local btn = new("TextButton", {BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = ""}, row)

	local function render()
		local on = S[key]
		local info = TweenInfo.new(0.15)
		TweenService:Create(sw, info, {BackgroundColor3 = on and C.accent or C.off}):Play()
		TweenService:Create(knob, info, {Position = on and UDim2.new(1, -16, 0.5, 0) or UDim2.new(0, 2, 0.5, 0)}):Play()
	end
	local function set(v, fire)
		S[key] = v and true or false
		render()
		if fire and cb then cb(S[key]) end
	end
	btn.Activated:Connect(function() set(not S[key], true) end)
	themed(render)
	controls[key] = {set = set}
end

local activeSlider -- slider currently being dragged

local function addSlider(tab, text, key, min, max, decimals, cb, hidden)
	local row = newRow(tab, 46)
	local nameLabel = rowLabel(row, text, -70)
	nameLabel.Position = UDim2.fromOffset(10, 2)
	nameLabel.Size = UDim2.new(1, -70, 0, 22)
	local valLabel = new("TextLabel", {
		BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 2), Size = UDim2.fromOffset(56, 22),
		Text = "", Font = FONT, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Right,
	}, row)
	local bar = new("Frame", {Position = UDim2.fromOffset(10, 31), Size = UDim2.new(1, -20, 0, 6), BackgroundColor3 = C.off, BorderSizePixel = 0}, row)
	new("UICorner", {CornerRadius = UDim.new(1, 0)}, bar)
	local fill = new("Frame", {Size = UDim2.fromScale(0, 1), BorderSizePixel = 0}, bar)
	new("UICorner", {CornerRadius = UDim.new(1, 0)}, fill)
	local hit = new("TextButton", {Position = UDim2.fromOffset(10, 24), Size = UDim2.new(1, -20, 0, 20), BackgroundTransparency = 1, Text = ""}, row)
	themed(function()
		fill.BackgroundColor3 = C.accent
		valLabel.TextColor3 = C.accent
	end)

	local mult = 10 ^ decimals
	local function setValue(v, fire)
		v = math.clamp(math.floor(v * mult + 0.5) / mult, min, max)
		S[key] = v
		valLabel.Text = tostring(v)
		fill.Size = UDim2.fromScale((v - min) / (max - min), 1)
		if fire and cb then cb(v) end
	end
	local function fromX(x)
		local a = math.clamp((x - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
		setValue(min + (max - min) * a, true)
	end

	hit.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			activeSlider = {page = tab.page, update = fromX}
			tab.page.ScrollingEnabled = false
			fromX(input.Position.X)
		end
	end)
	setValue(S[key], false)
	controls[key] = {set = setValue}
	if hidden then row.Visible = false end
	return row
end

connect(UIS.InputChanged, function(input)
	if activeSlider and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		activeSlider.update(input.Position.X)
	end
end)
connect(UIS.InputEnded, function(input)
	if activeSlider and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
		activeSlider.page.ScrollingEnabled = true
		activeSlider = nil
	end
end)

-- Option row: tap to cycle through a list of choices
local function addOption(tab, text, key, options, cb)
	local row = newRow(tab, 34)
	rowLabel(row, text, -150)
	local valLabel = new("TextLabel", {
		BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(130, 22),
		Text = "", Font = FONT, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Right,
	}, row)
	themed(function() valLabel.TextColor3 = C.accent end)
	local btn = new("TextButton", {BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = ""}, row)
	local function set(v, fire)
		v = math.clamp(math.floor(v), 1, #options)
		S[key] = v
		valLabel.Text = tr(options[v])
		if fire and cb then cb(v) end
	end
	btn.Activated:Connect(function() set(S[key] % #options + 1, true) end)
	set(S[key], false)
	reg(valLabel, "Text", function() return tr(options[S[key]]) end)
	controls[key] = {set = set}
end

local function addNumberBox(tab, text, key, min, max, cb)
	local row = newRow(tab, 34)
	rowLabel(row, text, -110)
	local box = new("TextBox", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(90, 22),
		BackgroundColor3 = C.off, BorderSizePixel = 0, Text = tostring(S[key]), TextColor3 = C.text, Font = FONT,
		TextSize = 13, ClearTextOnFocus = false,
	}, row)
	new("UICorner", {CornerRadius = UDim.new(0, 6)}, box)
	local function set(v, fire)
		v = tonumber(v)
		if not v then
			box.Text = tostring(S[key])
			return
		end
		v = math.clamp(v, min, max)
		S[key] = v
		box.Text = tostring(v)
		if fire and cb then cb(v) end
	end
	box.FocusLost:Connect(function() set(box.Text, true) end)
	controls[key] = {set = set}
end

local function addButtonRow(tab, specs)
	local row = new("Frame", {LayoutOrder = nextOrder(tab), Size = UDim2.new(1, 0, 0, 32), BackgroundTransparency = 1}, tab.page)
	new("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}, row)
	local n = #specs
	for i, spec in ipairs(specs) do
		local b = new("TextButton", {
			LayoutOrder = i, Size = UDim2.new(1 / n, -(6 * (n - 1)) / n, 1, 0), Text = spec[1],
			TextColor3 = Color3.new(1, 1, 1), Font = FONT, TextSize = 13, AutoButtonColor = true,
			BackgroundColor3 = spec.danger and Color3.fromRGB(190, 70, 70) or C.accent, BorderSizePixel = 0,
		}, row)
		new("UICorner", {CornerRadius = UDim.new(0, 8)}, b)
		if not spec.danger then themed(function() b.BackgroundColor3 = C.accent end) end
		reg(b, "Text", function() return tr(spec[1]) end)
		b.Activated:Connect(spec[2])
	end
end

local PRESETS = {
	{110, 120, 255}, {255, 80, 80}, {80, 200, 120}, {255, 170, 60},
	{255, 105, 180}, {60, 200, 255}, {255, 230, 80}, {255, 255, 255},
}

-- Color picker: preset swatches + optional custom RGB sliders
local function addColorPicker(tab, text, prefix, cb)
	local row = newRow(tab, 62)
	rowLabel(row, text, -120)
	local preview = new("Frame", {AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 7), Size = UDim2.fromOffset(32, 14), BorderSizePixel = 0}, row)
	new("UICorner", {CornerRadius = UDim.new(0, 4)}, preview)
	local rgbBtn = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -50, 0, 5), Size = UDim2.fromOffset(40, 18), BackgroundColor3 = C.off,
		Text = "RGB", TextColor3 = C.text, Font = FONT, TextSize = 11, BorderSizePixel = 0,
	}, row)
	new("UICorner", {CornerRadius = UDim.new(0, 5)}, rgbBtn)
	local labelFix = row:FindFirstChildOfClass("TextLabel")
	if labelFix then labelFix.Size = UDim2.new(1, -110, 0, 28) end

	local swatches = new("Frame", {Position = UDim2.fromOffset(10, 30), Size = UDim2.new(1, -20, 0, 26), BackgroundTransparency = 1}, row)
	new("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}, swatches)

	local function updatePreview()
		preview.BackgroundColor3 = rgb(prefix)
	end
	updatePreview()

	local sliderRows = {}
	local names = {"Red", "Green", "Blue"}
	for i, ch in ipairs({"R", "G", "B"}) do
		sliderRows[i] = addSlider(tab, text .. " - " .. names[i], prefix .. ch, 0, 255, 0, function()
			updatePreview()
			cb()
		end, true)
	end

	for i, p in ipairs(PRESETS) do
		local sw = new("TextButton", {
			LayoutOrder = i, Size = UDim2.fromOffset(28, 26), BackgroundColor3 = Color3.fromRGB(p[1], p[2], p[3]),
			Text = "", BorderSizePixel = 0, AutoButtonColor = true,
		}, swatches)
		new("UICorner", {CornerRadius = UDim.new(0, 6)}, sw)
		sw.Activated:Connect(function()
			controls[prefix .. "R"].set(p[1], false)
			controls[prefix .. "G"].set(p[2], false)
			controls[prefix .. "B"].set(p[3], false)
			updatePreview()
			cb()
		end)
	end

	local open = false
	rgbBtn.Activated:Connect(function()
		open = not open
		for _, r in ipairs(sliderRows) do r.Visible = open end
	end)
end

----------------------------------------------------------------
-- Configs (file system if available, otherwise kept in memory)
----------------------------------------------------------------
local FOLDER = "MiniHub"
local AUTO_PATH = FOLDER .. "/_autoload.txt"
local hasFS = type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"
	and type(isfolder) == "function" and type(makefolder) == "function" and type(listfiles) == "function"
env.__MiniHubMem = env.__MiniHubMem or {configs = {}, auto = nil}
local mem = env.__MiniHubMem

local function ensureFolder()
	if hasFS and not isfolder(FOLDER) then makefolder(FOLDER) end
end

local function cleanName(n)
	n = tostring(n or ""):gsub("[^%w_%- ]", ""):gsub("^%s+", ""):gsub("%s+$", "")
	return n
end

local function cfgList()
	local names = {}
	if hasFS then
		pcall(function()
			ensureFolder()
			for _, f in ipairs(listfiles(FOLDER)) do
				local n = tostring(f):match("([^/\\]+)%.json$")
				if n then names[#names + 1] = n end
			end
		end)
	else
		for n in pairs(mem.configs) do names[#names + 1] = n end
	end
	table.sort(names, function(a, b) return a:lower() < b:lower() end)
	return names
end

local function cfgSave(name)
	return pcall(function()
		local json = HttpService:JSONEncode(S)
		if hasFS then
			ensureFolder()
			writefile(FOLDER .. "/" .. name .. ".json", json)
		else
			mem.configs[name] = json
		end
	end)
end

local function cfgRead(name)
	local ok, res = pcall(function()
		if hasFS then
			local path = FOLDER .. "/" .. name .. ".json"
			if not isfile(path) then return nil end
			return readfile(path)
		end
		return mem.configs[name]
	end)
	if ok then return res end
	return nil
end

local function cfgApply(json)
	local ok, data = pcall(function() return HttpService:JSONDecode(json) end)
	if not ok or type(data) ~= "table" then return false end
	for k, v in pairs(data) do
		local c = controls[k]
		if c and type(v) == type(S[k]) then pcall(c.set, v, true) end
	end
	return true
end

local function cfgDelete(name)
	if hasFS then
		if type(delfile) ~= "function" then return false end
		return pcall(function()
			local path = FOLDER .. "/" .. name .. ".json"
			if isfile(path) then delfile(path) end
		end)
	end
	mem.configs[name] = nil
	return true
end

local function getAuto()
	if hasFS then
		local ok, res = pcall(function()
			if isfile(AUTO_PATH) then return readfile(AUTO_PATH) end
		end)
		if ok and res and res ~= "" then return res end
		return nil
	end
	return mem.auto
end

local function setAuto(name)
	if hasFS then
		pcall(function()
			ensureFolder()
			writefile(AUTO_PATH, name or "")
		end)
	else
		mem.auto = name
	end
end

----------------------------------------------------------------
-- Tab contents
----------------------------------------------------------------
local tMove = addTab("Move", 1)
addHeader(tMove, "Movement")
addToggle(tMove, "Fly", "fly")
addSlider(tMove, "Fly speed", "flySpeed", 20, 250, 0)
addToggle(tMove, "Noclip", "noclip")
addToggle(tMove, "Speed hack", "speed")
addSlider(tMove, "Walk speed", "speedVal", 16, 250, 0)
addToggle(tMove, "Infinite jump", "infJump")
addToggle(tMove, "High jump", "jump")
addSlider(tMove, "Jump power", "jumpVal", 50, 300, 0)
addHeader(tMove, "Automation")
addToggle(tMove, "Auto jump", "autoJump")
addToggle(tMove, "Auto walk", "autoWalk")
addOption(tMove, "Auto walk direction", "awDir", {"Forward", "Backward", "Left", "Right"})
addToggle(tMove, "Fake lag (freeze move)", "fakeLag")
addSlider(tMove, "Freeze time (ms)", "flFreeze", 50, 3000, 0)
addSlider(tMove, "Move time (ms)", "flMove", 50, 3000, 0)
addHeader(tMove, "Teleport to player")
local tpStatus = addLabel(tMove, "Type a name (partial is fine) or tap a player below.", 30)
local tpRow = newRow(tMove, 34)
local tpBox = new("TextBox", {
	BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -20, 1, 0), Text = "",
	PlaceholderText = "Target player name", PlaceholderColor3 = C.sub, TextColor3 = C.text, Font = FONT, TextSize = 13,
	TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false,
}, tpRow)
reg(tpBox, "PlaceholderText", function() return tr("Target player name") end)

local tpRows = {}
local refreshTp

addButtonRow(tMove, {
	{"Teleport", function()
		local p = findPlayer(tpBox.Text)
		if not p then tpStatus.Text = tr("Player not found.") return end
		local ok, err = tpToPlayer(p)
		tpStatus.Text = tr(ok and ("Teleported to " .. p.DisplayName .. ".") or err)
	end},
	{"Nearest", function()
		local p = nearestPlayer()
		if not p then tpStatus.Text = tr("No player nearby.") return end
		tpBox.Text = p.Name
		local ok, err = tpToPlayer(p)
		tpStatus.Text = tr(ok and ("Teleported to " .. p.DisplayName .. ".") or err)
	end},
	{"Refresh", function() refreshTp() end},
})
addHeader(tMove, "Click-TP tool")
addToggle(tMove, "TP tool in hotbar", "tpTool")
addLabel(tMove, "Equip \"Click TP\" from the hotbar, then tap/click a spot to teleport there.", 30)
addHeader(tMove, "Players in server")

refreshTp = function()
	if not tMove.page.Parent then return end
	task.defer(applyFonts)
	for _, r in ipairs(tpRows) do r:Destroy() end
	tpRows = {}
	local list = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= lp then list[#list + 1] = p end
	end
	table.sort(list, function(a, b) return a.DisplayName:lower() < b.DisplayName:lower() end)
	if #list == 0 then
		tpRows[1] = new("TextLabel", {
			LayoutOrder = 101, Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1, Text = tr("No other players in this server."),
			TextColor3 = C.sub, Font = FONT, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
		}, tMove.page)
		return
	end
	for i, p in ipairs(list) do
		local b = new("TextButton", {
			LayoutOrder = 100 + i, Size = UDim2.new(1, 0, 0, 28), BorderSizePixel = 0, Font = FONT, TextSize = 12,
			Text = "  " .. p.DisplayName .. "  (@" .. p.Name .. ")", TextXAlignment = Enum.TextXAlignment.Left,
			BackgroundColor3 = (tpBox.Text == p.Name) and C.accent or C.item, TextColor3 = C.text, AutoButtonColor = false,
		}, tMove.page)
		new("UICorner", {CornerRadius = UDim.new(0, 8)}, b)
		b.Activated:Connect(function()
			tpBox.Text = p.Name
			tpStatus.Text = tr("Selected: " .. p.DisplayName)
			for _, r in ipairs(tpRows) do r.BackgroundColor3 = C.item end
			b.BackgroundColor3 = C.accent
		end)
		tpRows[#tpRows + 1] = b
	end
end

local function delayedTpRefresh()
	task.delay(0.3, function()
		if mainGui.Parent then refreshTp() end
	end)
end
connect(Players.PlayerAdded, delayedTpRefresh)
connect(Players.PlayerRemoving, delayedTpRefresh)


local tCombat = addTab("Combat", 2)
addHeader(tCombat, "Aim assist")
addToggle(tCombat, "Aimbot", "aim")
addOption(tCombat, "Aim part", "aimPart", {"Head", "Torso"})
addToggle(tCombat, "Wall check", "wall")
addToggle(tCombat, "Team check", "team")
addToggle(tCombat, "Show FOV circle", "showFov")
addSlider(tCombat, "FOV radius", "fov", 30, 400, 0, function(v)
	fovFrame.Size = UDim2.fromOffset(v * 2, v * 2)
end)
addSlider(tCombat, "Aim strength", "smooth", 0.05, 1, 2)
addHeader(tCombat, "Hitbox expander")
addToggle(tCombat, "Expand hitbox", "hitbox")
addOption(tCombat, "Hitbox part", "hbPart", {"Head", "Torso"})
addSlider(tCombat, "Hitbox size", "hbSize", 2, 40, 0)
addToggle(tCombat, "Show hitbox", "hbShow")
addLabel(tCombat, "Only works in games that use client-side hit detection.", 30)
addHeader(tCombat, "Kill aura")
addToggle(tCombat, "Enable kill aura", "killAura")
addSlider(tCombat, "Kill aura range", "kaRange", 5, 60, 0)
addSlider(tCombat, "Attack delay", "kaDelay", 0.05, 1, 2)
addToggle(tCombat, "Face target", "kaFace")
addToggle(tCombat, "Auto-equip weapon", "kaEquip")
addLabel(tCombat, "Uses your equipped tool (melee tools work best).", 30)
addHeader(tCombat, "Trigger bot")
addToggle(tCombat, "Enable trigger bot", "trigger")
addSlider(tCombat, "Trigger delay", "tbDelay", 0.02, 0.5, 2)
addSlider(tCombat, "Trigger range", "tbRange", 50, 2000, 0)
addHeader(tCombat, "Auto clicker")
addToggle(tCombat, "Auto click", "autoClick")
addNumberBox(tCombat, "Click value", "acValue", 0.001, 100000)
addOption(tCombat, "Click unit", "acUnit", {"Millisecond", "Second", "Minute"})
addOption(tCombat, "Click mode", "acMode", {"Every N units", "N per unit"})
addOption(tCombat, "Click method", "acMethod", {"Tool", "Screen click"})
addOption(tCombat, "Click position", "acPos", {"Screen center", "Cursor"})
addLabel(tCombat, "Screen click is skipped when the point is on this menu: move or hide the menu.", 30)
addHeader(tCombat, "Stealth")
addToggle(tCombat, "Invisible", "invis", applyInvis)
addOption(tCombat, "Invisible mode", "invisMode", {"Local only", "FE (exp.)"}, applyInvis)

local tVis = addTab("Visuals", 3)
addHeader(tVis, "ESP")
addToggle(tVis, "ESP Box", "box")
addToggle(tVis, "ESP Tracer", "tracer")
addOption(tVis, "Tracer origin", "tracerFrom", {"Bottom", "Center", "Top"})
addToggle(tVis, "Name + distance", "name")
addSlider(tVis, "ESP max distance", "espDist", 100, 5000, 0)
addHeader(tVis, "Lighting")
addToggle(tVis, "Fullbright", "fullbright")
addSlider(tVis, "Fullbright level", "fbLevel", 1, 5, 1)
addHeader(tVis, "Camera")
addToggle(tVis, "Free cam", "freecam")
addSlider(tVis, "Free cam speed", "fcSpeed", 5, 300, 0)
addToggle(tVis, "Freeze character", "fcFreeze")
addToggle(tVis, "Infinite zoom", "infZoom")
addLabel(tVis, "Free cam: drag the right side of the screen to look, joystick to move (PC: right-mouse drag, WASD, Q/E).", 42)

local tSet = addTab("Settings", 4)
addHeader(tSet, "Appearance")
addColorPicker(tSet, "Menu color", "accent", applyTheme)
addSlider(tSet, "Menu scale", "menuScale", 0.6, 1.2, 2, function(v)
	uiScale.Scale = v
end)
addSlider(tSet, "Menu transparency", "menuAlpha", 0, 0.6, 2, function(v)
	main.BackgroundTransparency = v
end)
addToggle(tSet, "Floating menu button", "floatBtn", function(v)
	floatBtn.Visible = v
end)
addHeader(tSet, "Colors")
addColorPicker(tSet, "ESP color", "esp", applyEspColor)
addColorPicker(tSet, "FOV circle color", "fov", applyFovColor)
addHeader(tSet, "Misc")
addToggle(tSet, "Anti-AFK", "antiAfk")
addButtonRow(tSet, {
	{"Reset all settings", function()
		for k, v in pairs(DEFAULTS) do
			local c = controls[k]
			if c then pcall(c.set, v, true) end
		end
	end, danger = true},
})
addLabel(tSet, "PC: RightShift shows/hides the menu. Mobile: tap the floating M button (drag to move it).", 44)

local tCfg = addTab("Configs", 5)
addHeader(tCfg, "Language")
addOption(tCfg, "Display language", "lang", {"English", "Tiếng Việt", "VN (không dấu)"}, function()
	onLangRefresh()
	applyLanguage()
end)
addHeader(tCfg, "Config manager")

local nameRow = newRow(tCfg, 34)
local nameBox = new("TextBox", {
	BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -20, 1, 0), Text = "default",
	PlaceholderText = "Config name", PlaceholderColor3 = C.sub, TextColor3 = C.text, Font = FONT, TextSize = 13,
	TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false,
}, nameRow)
reg(nameBox, "PlaceholderText", function() return tr("Config name") end)

local status = addLabel(tCfg, hasFS and "Ready." or "No file access in this executor: configs are kept in memory until you close it.", 32)

local listRows = {}
local refreshList

local function setStatus(t)
	status.Text = tr(t)
end

addButtonRow(tCfg, {
	{"Save", function()
		local name = cleanName(nameBox.Text)
		if name == "" then setStatus("Enter a config name first.") return end
		local ok = cfgSave(name)
		setStatus(ok and ("Saved: " .. name) or "Save failed.")
		refreshList()
	end},
	{"Load", function()
		local name = cleanName(nameBox.Text)
		local json = name ~= "" and cfgRead(name)
		if not json then setStatus("Config not found.") return end
		setStatus(cfgApply(json) and ("Loaded: " .. name) or "Config file is invalid.")
	end},
	{"Delete", function()
		local name = cleanName(nameBox.Text)
		if name == "" or not cfgRead(name) then setStatus("Config not found.") return end
		setStatus(cfgDelete(name) and ("Deleted: " .. name) or "Delete is not supported here.")
		refreshList()
	end, danger = true},
})
addButtonRow(tCfg, {
	{"Toggle autoload", function()
		local name = cleanName(nameBox.Text)
		if getAuto() == name then
			setAuto(nil)
			setStatus("Autoload cleared.")
		elseif name ~= "" and cfgRead(name) then
			setAuto(name)
			setStatus("Autoload set: " .. name)
		else
			setStatus("Config not found.")
		end
		refreshList()
	end},
	{"Refresh", function()
		refreshList()
		setStatus("List refreshed.")
	end},
})
addHeader(tCfg, "Server")
addOption(tCfg, "Hop target", "hopMode", {"Random", "Fewest", "Most"})
local srvStatus = addLabel(tCfg, "Rejoin the current server or hop to another one.", 30)
addButtonRow(tCfg, {
	{"Rejoin server", function()
		rejoinServer(function(t) srvStatus.Text = tr(t) end)
	end},
	{"Hop server", function()
		hopServer(S.hopMode, function(t) srvStatus.Text = tr(t) end)
	end},
})
addHeader(tCfg, "Saved configs (tap to select)")

refreshList = function()
	task.defer(applyFonts)
	for _, r in ipairs(listRows) do r:Destroy() end
	listRows = {}
	local names = cfgList()
	local auto = getAuto()
	if #names == 0 then
		local l = new("TextLabel", {
			LayoutOrder = 101, Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1, Text = tr("No saved configs yet."),
			TextColor3 = C.sub, Font = FONT, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
		}, tCfg.page)
		listRows[1] = l
		return
	end
	for i, n in ipairs(names) do
		local b = new("TextButton", {
			LayoutOrder = 100 + i, Size = UDim2.new(1, 0, 0, 28), BackgroundColor3 = C.item, BorderSizePixel = 0,
			Text = n .. (n == auto and ("   (" .. tr("autoload") .. ")") or ""), TextColor3 = C.text, Font = FONT, TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Left, AutoButtonColor = true,
		}, tCfg.page)
		new("UICorner", {CornerRadius = UDim.new(0, 8)}, b)
		new("UIPadding", {PaddingLeft = UDim.new(0, 10)}, b)
		b.Activated:Connect(function() nameBox.Text = n end)
		listRows[#listRows + 1] = b
	end
end

onLangRefresh = function()
	refreshTp()
	refreshList()
end

-- Re-color the selected tab when the accent changes
themed(function()
	if currentTab then selectTab(currentTab) end
end)
themed(function() floatBtn.BackgroundColor3 = C.accent end)

selectTab("Move")
refreshList()
refreshTp()

-- FE invisibility does not survive a respawn: turn it off cleanly
connect(lp.CharacterAdded, function()
	feInvisOff()
	if S.invis and S.invisMode == 2 then controls.invis.set(false, false) end
end)

-- Autoload
do
	local auto = getAuto()
	if auto then
		local json = cfgRead(auto)
		if json and cfgApply(json) then
			nameBox.Text = auto
			setStatus("Autoloaded: " .. auto)
		end
	end
end

----------------------------------------------------------------
-- Minimize / close
----------------------------------------------------------------
local minimized = false
miniBtn.Activated:Connect(function()
	minimized = not minimized
	body.Visible = not minimized
	main.Size = minimized and UDim2.fromOffset(W, 34) or UDim2.fromOffset(W, H)
end)

local function unload()
	S.fly, S.noclip, S.speed, S.jump, S.aim, S.fullbright = false, false, false, false, false, false
	S.invis, S.tpTool = false, false
	S.hitbox, S.killAura, S.trigger = false, false, false
	S.freecam, S.fakeLag, S.infZoom, S.autoClick, S.autoJump, S.autoWalk = false, false, false, false, false, false
	pcall(function()
		doFly()
		doNoclip()
		doHum()
		doLight()
		invisLocalStep()
		tpToolStep()
		hitboxStep()
		anchorStep()
		freecamStep(0)
		zoomStep()
		feInvisOff()
	end)
	pcall(function() RunService:UnbindFromRenderStep("MiniHubAuto") end)
	pcall(function() RunService:UnbindFromRenderStep("MiniHubAim") end)
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	table.clear(conns)
	mainGui:Destroy()
	espGui:Destroy()
	env.__MiniHubUnload = nil
end
env.__MiniHubUnload = unload
closeBtn.Activated:Connect(unload)

print("[MiniHub] loaded")
pcall(function()
	game:GetService("StarterGui"):SetCore("SendNotification", {Title = "Mini Hub", Text = "Loaded. Tap the M button if the menu is hidden.", Duration = 5})
end)

end, function(e)
	-- Any error while loading/running the hub is shown on screen (and in the console) instead of failing silently
	local msg = tostring(e)
	pcall(function()
		if debug and debug.traceback then msg = msg .. "\n" .. debug.traceback() end
	end)
	pcall(function() warn("[MiniHub] " .. msg) end)
	pcall(function()
		local holder
		local ok, h = pcall(function() return (gethui and gethui()) or game:GetService("CoreGui") end)
		if ok and h then holder = h else holder = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui") end
		local old = holder:FindFirstChild("MiniHubError")
		if old then old:Destroy() end
		local gui = Instance.new("ScreenGui")
		gui.Name = "MiniHubError"
		gui.ResetOnSpawn = false
		gui.Parent = holder
		local frame = Instance.new("Frame")
		frame.Size = UDim2.new(0.9, 0, 0.6, 0)
		frame.Position = UDim2.new(0.05, 0, 0.2, 0)
		frame.BackgroundColor3 = Color3.fromRGB(35, 20, 24)
		frame.BorderSizePixel = 0
		frame.Parent = gui
		Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 10)
		local title = Instance.new("TextLabel")
		title.Size = UDim2.new(1, -50, 0, 28)
		title.Position = UDim2.new(0, 10, 0, 4)
		title.BackgroundTransparency = 1
		title.Text = "Mini Hub error (screenshot this and send it)"
		title.TextColor3 = Color3.fromRGB(255, 120, 120)
		title.Font = Enum.Font.GothamBold
		title.TextSize = 14
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.Parent = frame
		local box = Instance.new("TextLabel")
		box.Size = UDim2.new(1, -20, 1, -44)
		box.Position = UDim2.new(0, 10, 0, 36)
		box.BackgroundTransparency = 1
		box.Text = msg
		box.TextColor3 = Color3.new(1, 1, 1)
		box.Font = Enum.Font.Code
		box.TextSize = 12
		box.TextWrapped = true
		box.TextXAlignment = Enum.TextXAlignment.Left
		box.TextYAlignment = Enum.TextYAlignment.Top
		box.Parent = frame
		local close = Instance.new("TextButton")
		close.Size = UDim2.fromOffset(28, 28)
		close.Position = UDim2.new(1, -36, 0, 4)
		close.BackgroundColor3 = Color3.fromRGB(200, 70, 70)
		close.Text = "X"
		close.TextColor3 = Color3.new(1, 1, 1)
		close.Font = Enum.Font.GothamBold
		close.TextSize = 14
		close.Parent = frame
		Instance.new("UICorner", close).CornerRadius = UDim.new(0, 6)
		close.Activated:Connect(function() gui:Destroy() end)
		if setclipboard then pcall(setclipboard, msg) end
	end)
	return e
end)
-- END OF MINI HUB
