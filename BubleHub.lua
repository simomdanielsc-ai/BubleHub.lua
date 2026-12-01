-- MM2 Hub: ESP + Aimbot + Noclip + Emotes (GUI arrastável, funciona em mobile)
-- Reexecutar recarrega o script. Botão "Fechar" remove tudo.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local lp = Players.LocalPlayer

if getgenv().MM2Hub_Stop then
	pcall(getgenv().MM2Hub_Stop)
end

local conns = {}
local function track(c)
	table.insert(conns, c)
	return c
end

local state = {
	esp = false,
	aim = false,
	noclip = false,
	murdererOnly = false,
	wallCheck = true,
	fov = 150,
	smooth = 0.35,
}

----------------------------------------------------------------
-- Funções
----------------------------------------------------------------
local COLORS = {
	Murderer = Color3.fromRGB(255, 60, 60),
	Sheriff = Color3.fromRGB(60, 140, 255),
	Innocent = Color3.fromRGB(70, 220, 110),
}

local function hasTool(player: Player, name: string): boolean
	local char = player.Character
	local backpack = player:FindFirstChildOfClass("Backpack")
	return (char and char:FindFirstChild(name) ~= nil) or (backpack and backpack:FindFirstChild(name) ~= nil) or false
end

local function getRole(player: Player): string
	if hasTool(player, "Knife") then
		return "Murderer"
	elseif hasTool(player, "Gun") then
		return "Sheriff"
	end
	return "Innocent"
end

-- ESP
local highlights: { [Player]: Highlight } = {}
local labels: { [Player]: BillboardGui } = {}

local function clearESP(player: Player)
	if highlights[player] then
		highlights[player]:Destroy()
		highlights[player] = nil
	end
	if labels[player] then
		labels[player]:Destroy()
		labels[player] = nil
	end
end

local function applyESP(player: Player)
	if player == lp then
		return
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not char or not root then
		clearESP(player)
		return
	end

	local role = getRole(player)
	local color = COLORS[role]

	local hl = highlights[player]
	if not hl or hl.Parent ~= char then
		if hl then
			hl:Destroy()
		end
		hl = Instance.new("Highlight")
		hl.Name = "MM2HubESP"
		hl.FillTransparency = 0.5
		hl.OutlineTransparency = 0
		hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		hl.Parent = char
		highlights[player] = hl
	end
	hl.FillColor = color
	hl.OutlineColor = color

	local gui = labels[player]
	if not gui or gui.Adornee ~= root then
		if gui then
			gui:Destroy()
		end
		gui = Instance.new("BillboardGui")
		gui.Name = "MM2HubLabel"
		gui.Adornee = root
		gui.Size = UDim2.fromOffset(130, 24)
		gui.StudsOffset = Vector3.new(0, 3, 0)
		gui.AlwaysOnTop = true
		gui.Parent = root

		local t = Instance.new("TextLabel")
		t.Name = "T"
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 1)
		t.Font = Enum.Font.GothamBold
		t.TextSize = 14
		t.TextStrokeTransparency = 0.4
		t.Parent = gui
		labels[player] = gui
	end
	local label = gui:FindFirstChild("T")
	if label then
		label.TextColor3 = color
		label.Text = player.DisplayName .. " [" .. role .. "]"
	end
end

local lastESP = 0
track(RunService.Heartbeat:Connect(function()
	local now = os.clock()
	if now - lastESP < 0.4 then
		return
	end
	lastESP = now

	if state.esp then
		for _, p in ipairs(Players:GetPlayers()) do
			pcall(applyESP, p)
		end
	else
		for p in pairs(highlights) do
			clearESP(p)
		end
		for p in pairs(labels) do
			clearESP(p)
		end
	end
end))

track(Players.PlayerRemoving:Connect(clearESP))

-- Noclip
track(RunService.Stepped:Connect(function()
	if not state.noclip then
		return
	end
	local char = lp.Character
	if not char then
		return
	end
	for _, part in ipairs(char:GetDescendants()) do
		if part:IsA("BasePart") and part.CanCollide then
			part.CanCollide = false
		end
	end
end))

-- Aimbot
local function isVisible(cam: Camera, targetPart: BasePart, targetChar: Model): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { lp.Character, targetChar }
	local origin = cam.CFrame.Position
	local result = Workspace:Raycast(origin, targetPart.Position - origin, params)
	return result == nil
end

local function getTarget(cam: Camera): BasePart?
	local viewport = cam.ViewportSize
	local center = Vector2.new(viewport.X / 2, viewport.Y / 2)
	local best: BasePart? = nil
	local bestDist = state.fov

	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= lp then
			local char = p.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local head = char and char:FindFirstChild("Head")
			if hum and head and hum.Health > 0 then
				if not state.murdererOnly or getRole(p) == "Murderer" then
					local screenPos, onScreen = cam:WorldToViewportPoint(head.Position)
					if onScreen then
						local dist = (Vector2.new(screenPos.X, screenPos.Y) - center).Magnitude
						if dist < bestDist and (not state.wallCheck or isVisible(cam, head, char)) then
							bestDist = dist
							best = head
						end
					end
				end
			end
		end
	end
	return best
end

track(RunService.RenderStepped:Connect(function()
	if not state.aim then
		return
	end
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local target = getTarget(cam)
	if target then
		local goal = CFrame.new(cam.CFrame.Position, target.Position)
		cam.CFrame = cam.CFrame:Lerp(goal, state.smooth)
	end
end))

-- Emotes
local function playEmote(name: string)
	local char = lp.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		pcall(function()
			hum:PlayEmote(name)
		end)
	end
end

----------------------------------------------------------------
-- GUI
----------------------------------------------------------------
local parent = (gethui and gethui()) or game:GetService("CoreGui")
local ok = pcall(function()
	return parent.Name
end)
if not ok then
	parent = lp:WaitForChild("PlayerGui")
end

local gui = Instance.new("ScreenGui")
gui.Name = "MM2Hub"
gui.ResetOnSpawn = false
gui.Parent = parent

local fovCircle = Instance.new("Frame")
fovCircle.AnchorPoint = Vector2.new(0.5, 0.5)
fovCircle.Position = UDim2.fromScale(0.5, 0.5)
fovCircle.Size = UDim2.fromOffset(state.fov * 2, state.fov * 2)
fovCircle.BackgroundTransparency = 1
fovCircle.Visible = false
fovCircle.Parent = gui
Instance.new("UICorner", fovCircle).CornerRadius = UDim.new(1, 0)
local fovStroke = Instance.new("UIStroke", fovCircle)
fovStroke.Color = Color3.fromRGB(255, 255, 255)
fovStroke.Thickness = 1
fovStroke.Transparency = 0.5

local main = Instance.new("Frame")
main.Size = UDim2.fromOffset(190, 0)
main.AutomaticSize = Enum.AutomaticSize.Y
main.Position = UDim2.fromOffset(20, 80)
main.BackgroundColor3 = Color3.fromRGB(24, 24, 28)
main.BorderSizePixel = 0
main.Parent = gui
Instance.new("UICorner", main).CornerRadius = UDim.new(0, 10)

local pad = Instance.new("UIPadding", main)
pad.PaddingTop = UDim.new(0, 8)
pad.PaddingBottom = UDim.new(0, 8)
pad.PaddingLeft = UDim.new(0, 8)
pad.PaddingRight = UDim.new(0, 8)

local list = Instance.new("UIListLayout", main)
list.Padding = UDim.new(0, 6)
list.SortOrder = Enum.SortOrder.LayoutOrder

local order = 0
local function nextOrder()
	order += 1
	return order
end

local title = Instance.new("TextLabel")
title.LayoutOrder = nextOrder()
title.Size = UDim2.new(1, 0, 0, 24)
title.BackgroundTransparency = 1
title.Font = Enum.Font.GothamBold
title.TextSize = 15
title.TextColor3 = Color3.fromRGB(235, 235, 240)
title.Text = "MM2 Hub (arraste aqui)"
title.Parent = main

-- arrastar
local dragging, dragStart, startPos
track(title.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		dragStart = input.Position
		startPos = main.Position
	end
end))
track(UIS.InputChanged:Connect(function(input)
	if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		local d = input.Position - dragStart
		main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
	end
end))
track(UIS.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = false
	end
end))

local OFF = Color3.fromRGB(48, 48, 56)
local ON = Color3.fromRGB(60, 140, 90)

local function makeButton(text: string, callback)
	local b = Instance.new("TextButton")
	b.LayoutOrder = nextOrder()
	b.Size = UDim2.new(1, 0, 0, 30)
	b.BackgroundColor3 = OFF
	b.BorderSizePixel = 0
	b.Font = Enum.Font.Gotham
	b.TextSize = 14
	b.TextColor3 = Color3.fromRGB(235, 235, 240)
	b.Text = text
	b.AutoButtonColor = true
	b.Parent = main
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
	track(b.MouseButton1Click:Connect(function()
		callback(b)
	end))
	return b
end

local function makeToggle(text: string, key: string, onChange)
	local b
	b = makeButton(text .. ": OFF", function()
		state[key] = not state[key]
		b.Text = text .. ": " .. (state[key] and "ON" or "OFF")
		b.BackgroundColor3 = state[key] and ON or OFF
		if onChange then
			onChange(state[key])
		end
	end)
	return b
end

local function makeLabel(text: string)
	local l = Instance.new("TextLabel")
	l.LayoutOrder = nextOrder()
	l.Size = UDim2.new(1, 0, 0, 18)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.GothamBold
	l.TextSize = 12
	l.TextColor3 = Color3.fromRGB(150, 150, 160)
	l.Text = text
	l.Parent = main
end

makeLabel("FUNÇÕES")
makeToggle("ESP", "esp")
makeToggle("Aimbot", "aim", function(v)
	fovCircle.Visible = v
end)
makeToggle("Aim só assassino", "murdererOnly")
makeToggle("Checar parede", "wallCheck").Text = "Checar parede: OFF"
-- wallCheck começa ligado
do
	state.wallCheck = true
	for _, c in ipairs(main:GetChildren()) do
		if c:IsA("TextButton") and c.Text:find("Checar parede") then
			c.Text = "Checar parede: ON"
			c.BackgroundColor3 = ON
		end
	end
end
makeToggle("Noclip", "noclip")

makeLabel("ANIMAÇÕES")
for _, e in ipairs({
	{ "Dançar", "dance" },
	{ "Dançar 2", "dance2" },
	{ "Dançar 3", "dance3" },
	{ "Acenar", "wave" },
	{ "Comemorar", "cheer" },
	{ "Rir", "laugh" },
	{ "Apontar", "point" },
}) do
	makeButton(e[1], function()
		playEmote(e[2])
	end)
end

local function stop()
	for _, c in ipairs(conns) do
		pcall(function()
			c:Disconnect()
		end)
	end
	conns = {}
	for p in pairs(highlights) do
		clearESP(p)
	end
	for p in pairs(labels) do
		clearESP(p)
	end
	gui:Destroy()
	getgenv().MM2Hub_Stop = nil
end
getgenv().MM2Hub_Stop = stop

local close = makeButton("Fechar", stop)
close.BackgroundColor3 = Color3.fromRGB(150, 55, 55)
