local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local LocalPlayer = Players.LocalPlayer

local Character = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
LocalPlayer.CharacterAdded:Connect(function(char)
    Character = char
end)

local Settings = {
    AutoParry = true,
    WalnutSkin = false,
    VFX = false,
    Flight = false,
    Noclip = false
}

local parryRemote = nil

local function findParryRemote()
    local remotes = ReplicatedStorage:GetChildren()
    for _, remote in pairs(remotes) do
        if remote:IsA("RemoteEvent") then
            local n = remote.Name:lower()
            if n:find("parry") or n:find("swing") or n:find("hit") or n:find("slash") or n:find("attack") or n:find("block") then
                return remote
            end
        end
    end
    for _, folder in pairs(ReplicatedStorage:GetChildren()) do
        if folder:IsA("Folder") then
            for _, remote in pairs(folder:GetChildren()) do
                if remote:IsA("RemoteEvent") then
                    local n = remote.Name:lower()
                    if n:find("parry") or n:find("swing") or n:find("hit") or n:find("slash") or n:find("attack") or n:find("block") then
                        return remote
                    end
                end
            end
        end
    end
    return nil
end

local function getSword()
    for _, tool in pairs(LocalPlayer.Backpack:GetChildren()) do
        if tool:IsA("Tool") then return tool end
    end
    if Character then
        for _, tool in pairs(Character:GetChildren()) do
            if tool:IsA("Tool") then return tool end
        end
    end
    return nil
end

local function findBall()
    for _, obj in pairs(Workspace:GetChildren()) do
        if obj:IsA("BasePart") and (obj.Name == "Ball" or obj.Name == "BladeBall" or obj.Name:lower():find("ball")) then
            if obj:IsA("BasePart") then return obj end
        end
    end
    for _, folder in pairs(Workspace:GetChildren()) do
        if folder:IsA("Folder") and (folder.Name == "Balls" or folder.Name == "GameBalls") then
            for _, obj in pairs(folder:GetChildren()) do
                if obj:IsA("BasePart") then return obj end
            end
        end
    end
    return nil
end

local lastParry = 0
local function autoParry()
    if not Settings.AutoParry then return end
    if not Character or Character.Humanoid.Health <= 0 then return end

    local ball = findBall()
    if not ball then return end

    local root = Character:FindFirstChild("HumanoidRootPart")
    if not root then return end

    local dist = (ball.Position - root.Position).Magnitude
    if dist > 30 then return end

    local ballVel = ball.Velocity
    if ballVel.Magnitude < 2 then return end

    local toPlayer = (root.Position - ball.Position).Unit
    local ballDir = ballVel.Unit
    local dot = toPlayer:Dot(ballDir)

    if dot < 0.4 then return end

    local now = tick()
    if now - lastParry < 0.1 then return end
    lastParry = now

    if not parryRemote then parryRemote = findParryRemote() end

    if parryRemote then
        pcall(function() parryRemote:FireServer() end)
    else
        local sword = getSword()
        if sword then
            if sword.Parent == LocalPlayer.Backpack then
                local humanoid = Character:FindFirstChildOfClass("Humanoid")
                if humanoid then humanoid:EquipTool(sword) end
            end
            if sword.Parent == Character then
                sword:Activate()
            end
        end
    end
end

local originalMeshes = {}
local function applyWalnutSkin()
    local sword = getSword()
    if not sword then return end
    local function setWalnut(part)
        if part:IsA("MeshPart") then
            table.insert(originalMeshes, {part, part.MeshId})
            part.MeshId = "rbxassetid://156292296"
        elseif part:IsA("Part") or part:IsA("UnionOperation") then
            local mesh = part:FindFirstChildOfClass("SpecialMesh")
            if mesh then
                table.insert(originalMeshes, {mesh, mesh.MeshId})
                mesh.MeshId = "rbxassetid://156292296"
            else
                local newMesh = Instance.new("SpecialMesh")
                newMesh.MeshId = "rbxassetid://156292296"
                newMesh.Parent = part
                table.insert(originalMeshes, {newMesh, nil})
            end
        end
    end
    for _, part in pairs(sword:GetDescendants()) do pcall(setWalnut, part) end
end

local function removeWalnutSkin()
    for _, entry in pairs(originalMeshes) do
        local obj, oldId = entry[1], entry[2]
        if oldId then obj.MeshId = oldId else obj:Destroy() end
    end
    originalMeshes = {}
end

local vfxParticle, vfxTrail
local function enableVFX()
    if not Character then return end
    local root = Character:FindFirstChild("HumanoidRootPart")
    if not root then return end
    local attachment = Instance.new("Attachment", root)
    local particle = Instance.new("ParticleEmitter", attachment)
    particle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
    particle.Rate = 30
    particle.Lifetime = NumberRange.new(0.5, 1)
    particle.SpreadAngle = Vector2.new(360, 360)
    particle.VelocityInheritance = 0
    particle.Color = ColorSequence.new(Color3.fromRGB(180,100,255), Color3.fromRGB(255,255,255))
    particle.Size = NumberSequence.new(0.2)
    particle.Transparency = NumberSequence.new(0,1)
    vfxParticle = particle
    local sword = getSword()
    if sword then
        local blade = sword:FindFirstChild("Blade") or sword:FindFirstChild("Handle")
        if blade and blade:IsA("BasePart") then
            local trail = Instance.new("Trail")
            trail.Parent = blade
            local att0 = blade:FindFirstChildOfClass("Attachment") or Instance.new("Attachment", blade)
            trail.Attachment0 = att0
            trail.Attachment1 = att0
            trail.Color = ColorSequence.new(Color3.fromRGB(180,100,255))
            trail.Lifetime = 0.3
            trail.WidthScale = NumberSequence.new(0.5)
            trail.Enabled = true
            vfxTrail = trail
        end
    end
end

local function disableVFX()
    if vfxParticle then vfxParticle:Destroy(); vfxParticle = nil end
    if vfxTrail then vfxTrail:Destroy(); vfxTrail = nil end
end

local bodyGyro, bodyVelocity
local flightControls = { forward = 0, right = 0, up = 0 }

local function enableFlight()
    if not Character then return end
    local root = Character:FindFirstChild("HumanoidRootPart")
    if not root then return end
    bodyGyro = Instance.new("BodyGyro")
    bodyGyro.MaxTorque = Vector3.new(9e5,9e5,9e5)
    bodyGyro.CFrame = root.CFrame
    bodyGyro.Parent = root
    bodyVelocity = Instance.new("BodyVelocity")
    bodyVelocity.MaxForce = Vector3.new(9e5,9e5,9e5)
    bodyVelocity.Velocity = Vector3.zero
    bodyVelocity.Parent = root
end

local function disableFlight()
    if bodyGyro then bodyGyro:Destroy(); bodyGyro = nil end
    if bodyVelocity then bodyVelocity:Destroy(); bodyVelocity = nil end
    flightControls = { forward = 0, right = 0, up = 0 }
end

local noclipConnection
local function enableNoclip()
    if noclipConnection then return end
    noclipConnection = RunService.Stepped:Connect(function()
        if not Settings.Noclip then return end
        if Character then
            for _, part in pairs(Character:GetDescendants()) do
                if part:IsA("BasePart") then part.CanCollide = false end
            end
        end
    end)
end

local function disableNoclip()
    if noclipConnection then noclipConnection:Disconnect(); noclipConnection = nil end
end

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "BladeBallMenu"
screenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")
screenGui.ResetOnSpawn = false

local mainFrame = Instance.new("Frame")
mainFrame.Name = "Main"
mainFrame.Size = UDim2.new(0, 280, 0, 420)
mainFrame.Position = UDim2.new(0.5, -140, 0.5, -210)
mainFrame.BackgroundColor3 = Color3.fromRGB(75, 0, 130)
mainFrame.BorderSizePixel = 0
mainFrame.Active = true
mainFrame.Draggable = true
mainFrame.Parent = screenGui

Instance.new("UICorner", mainFrame).CornerRadius = UDim.new(0, 8)

local snowFrame = Instance.new("Frame")
snowFrame.Name = "Snow"
snowFrame.Size = UDim2.new(1, 0, 1, 0)
snowFrame.BackgroundTransparency = 1
snowFrame.ClipsDescendants = true
snowFrame.Parent = mainFrame

spawn(function()
    while true do
        if mainFrame.Visible then
            local flake = Instance.new("TextLabel")
            flake.Text = "❄"
            flake.TextSize = 18
            flake.TextColor3 = Color3.fromRGB(255,255,255)
            flake.BackgroundTransparency = 1
            flake.Size = UDim2.new(0, 24, 0, 24)
            flake.Position = UDim2.new(math.random(), 0, -0.1, 0)
            flake.Parent = snowFrame
            TweenService:Create(flake, TweenInfo.new(3 + math.random()*2), {Position = UDim2.new(math.random(), 0, 1.1, 0)}):Play()
            task.delay(5, function() flake:Destroy() end)
        end
        task.wait(0.3)
    end
end)

local title = Instance.new("TextLabel", mainFrame)
title.Size = UDim2.new(1, -40, 0, 30)
title.Position = UDim2.new(0, 15, 0, 10)
title.Text = "Blade Ball"
title.Font = Enum.Font.GothamBold
title.TextSize = 20
title.TextColor3 = Color3.fromRGB(255,255,255)
title.BackgroundTransparency = 1

local closeBtn = Instance.new("ImageButton", mainFrame)
closeBtn.Size = UDim2.new(0, 32, 0, 32)
closeBtn.Position = UDim2.new(1, -36, 0, 8)
closeBtn.BackgroundTransparency = 1
closeBtn.Image = "rbxassetid://7072725342"
closeBtn.MouseButton1Click:Connect(function() mainFrame.Visible = false end)

local scroll = Instance.new("ScrollingFrame", mainFrame)
scroll.Size = UDim2.new(1, -20, 1, -55)
scroll.Position = UDim2.new(0, 10, 0, 48)
scroll.BackgroundTransparency = 1
scroll.ScrollBarThickness = 5
scroll.ScrollBarImageColor3 = Color3.fromRGB(255,255,255)
scroll.CanvasSize = UDim2.new(0, 0, 0, 320)
local uiList = Instance.new("UIListLayout", scroll)
uiList.Padding = UDim.new(0, 10)

local function createToggle(name, settingName)
    local frame = Instance.new("Frame", scroll)
    frame.Size = UDim2.new(1, 0, 0, 44)
    frame.BackgroundColor3 = Color3.fromRGB(120,50,180)
    frame.BorderSizePixel = 0
    Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 6)

    local label = Instance.new("TextLabel", frame)
    label.Size = UDim2.new(0.6, 0, 1, 0)
    label.Position = UDim2.new(0, 12, 0, 0)
    label.Text = name
    label.TextColor3 = Color3.fromRGB(255,255,255)
    label.Font = Enum.Font.GothamSemibold
    label.TextSize = 15
    label.BackgroundTransparency = 1
    label.TextXAlignment = Enum.TextXAlignment.Left

    local btn = Instance.new("TextButton", frame)
    btn.Size = UDim2.new(0, 70, 0, 32)
    btn.Position = UDim2.new(0.72, 0, 0.5, -16)
    btn.Text = Settings[settingName] and "ON" or "OFF"
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 15
    btn.BackgroundColor3 = Settings[settingName] and Color3.fromRGB(80,180,80) or Color3.fromRGB(180,80,80)
    btn.TextColor3 = Color3.fromRGB(255,255,255)
    btn.BorderSizePixel = 0
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

    btn.MouseButton1Click:Connect(function()
        Settings[settingName] = not Settings[settingName]
        local state = Settings[settingName]
        btn.Text = state and "ON" or "OFF"
        btn.BackgroundColor3 = state and Color3.fromRGB(80,180,80) or Color3.fromRGB(180,80,80)
        if settingName == "WalnutSkin" then
            if state then applyWalnutSkin() else removeWalnutSkin() end
        elseif settingName == "VFX" then
            if state then enableVFX() else disableVFX() end
        elseif settingName == "Flight" then
            if state then enableFlight(); flightJoystick.Visible = true; upBtn.Visible = true; downBtn.Visible = true
            else disableFlight(); flightJoystick.Visible = false; upBtn.Visible = false; downBtn.Visible = false end
        elseif settingName == "Noclip" then
            if state then enableNoclip() else disableNoclip() end
        end
    end)
end

createToggle("Auto Parry (100%)", "AutoParry")
createToggle("Walnut Skin", "WalnutSkin")
createToggle("Visual Effects", "VFX")
createToggle("Flight", "Flight")
createToggle("Noclip", "Noclip")

local ezBtn = Instance.new("TextButton", screenGui)
ezBtn.Size = UDim2.new(0, 64, 0, 64)
ezBtn.Position = UDim2.new(1, -74, 1, -74)
ezBtn.BackgroundColor3 = Color3.fromRGB(130, 50, 200)
ezBtn.Text = "EZ"
ezBtn.Font = Enum.Font.GothamBlack
ezBtn.TextSize = 28
ezBtn.TextColor3 = Color3.fromRGB(255,255,255)
ezBtn.BorderSizePixel = 0
Instance.new("UICorner", ezBtn).CornerRadius = UDim.new(1, 0)
ezBtn.MouseButton1Click:Connect(function() mainFrame.Visible = not mainFrame.Visible end)

local flightJoystick = Instance.new("Frame", screenGui)
flightJoystick.Size = UDim2.new(0, 180, 0, 180)
flightJoystick.Position = UDim2.new(0, 30, 1, -210)
flightJoystick.BackgroundColor3 = Color3.fromRGB(255,255,255)
flightJoystick.BackgroundTransparency = 0.7
flightJoystick.BorderSizePixel = 0
flightJoystick.Visible = false
Instance.new("UICorner", flightJoystick).CornerRadius = UDim.new(1, 0)

local joystickKnob = Instance.new("Frame", flightJoystick)
joystickKnob.Size = UDim2.new(0, 70, 0, 70)
joystickKnob.Position = UDim2.new(0.5, -35, 0.5, -35)
joystickKnob.BackgroundColor3 = Color3.fromRGB(180,100,255)
joystickKnob.BorderSizePixel = 0
Instance.new("UICorner", joystickKnob).CornerRadius = UDim.new(1, 0)

local joystickCenter = Vector2.new(flightJoystick.AbsoluteSize.X/2, flightJoystick.AbsoluteSize.Y/2)
flightJoystick:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
    joystickCenter = Vector2.new(flightJoystick.AbsoluteSize.X/2, flightJoystick.AbsoluteSize.Y/2)
end)

local function updateJoystickKnob(input)
    local pos = Vector2.new(input.Position.X, input.Position.Y) - flightJoystick.AbsolutePosition - joystickCenter
    local maxDist = flightJoystick.AbsoluteSize.X/2 - joystickKnob.AbsoluteSize.X/2
    if pos.Magnitude > maxDist then pos = pos.Unit * maxDist end
    joystickKnob.Position = UDim2.new(0, pos.X + joystickCenter.X - joystickKnob.AbsoluteSize.X/2, 0, pos.Y + joystickCenter.Y - joystickKnob.AbsoluteSize.Y/2)
    local normalized = pos / maxDist
    flightControls.forward = math.clamp(normalized.Y, -1, 1)
    flightControls.right = math.clamp(normalized.X, -1, 1)
end

flightJoystick.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.Touch then
        updateJoystickKnob(input)
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                joystickKnob.Position = UDim2.new(0.5, -35, 0.5, -35)
                flightControls.forward = 0
                flightControls.right = 0
            end
        end)
        local moveCon
        moveCon = RunService.RenderStepped:Connect(function()
            if input.UserInputState == Enum.UserInputState.Change then
                updateJoystickKnob(input)
            else
                moveCon:Disconnect()
            end
        end)
    end
end)

local upBtn = Instance.new("TextButton", screenGui)
upBtn.Size = UDim2.new(0, 60, 0, 60)
upBtn.Position = UDim2.new(1, -80, 0.7, -30)
upBtn.Text = "▲"
upBtn.TextSize = 30
upBtn.TextColor3 = Color3.new(1,1,1)
upBtn.BackgroundColor3 = Color3.fromRGB(130,50,200)
upBtn.BorderSizePixel = 0
upBtn.Visible = false
Instance.new("UICorner", upBtn).CornerRadius = UDim.new(1,0)
upBtn.MouseButton1Down:Connect(function() flightControls.up = 1 end)
upBtn.MouseButton1Up:Connect(function() flightControls.up = 0 end)
upBtn.MouseLeave:Connect(function() flightControls.up = 0 end)

local downBtn = Instance.new("TextButton", screenGui)
downBtn.Size = UDim2.new(0, 60, 0, 60)
downBtn.Position = UDim2.new(1, -80, 0.7, 40)
downBtn.Text = "▼"
downBtn.TextSize = 30
downBtn.TextColor3 = Color3.new(1,1,1)
downBtn.BackgroundColor3 = Color3.fromRGB(130,50,200)
downBtn.BorderSizePixel = 0
downBtn.Visible = false
Instance.new("UICorner", downBtn).CornerRadius = UDim.new(1,0)
downBtn.MouseButton1Down:Connect(function() flightControls.up = -1 end)
downBtn.MouseButton1Up:Connect(function() flightControls.up = 0 end)
downBtn.MouseLeave:Connect(function() flightControls.up = 0 end)

RunService.RenderStepped:Connect(function()
    if not Settings.Flight or not bodyGyro or not bodyVelocity or not Character then return end
    local root = Character:FindFirstChild("HumanoidRootPart")
    if not root then return end
    local camCFrame = Workspace.CurrentCamera.CFrame
    bodyGyro.CFrame = CFrame.new(root.Position, root.Position + camCFrame.LookVector)
    local moveDir = camCFrame.LookVector * flightControls.forward + camCFrame.RightVector * flightControls.right + Vector3.new(0, flightControls.up, 0)
    bodyVelocity.Velocity = moveDir * 60
end)

RunService.Heartbeat:Connect(autoParry)

LocalPlayer.CharacterAdded:Connect(function(char)
    Character = char
    task.wait(0.5)
    if Settings.WalnutSkin then applyWalnutSkin() end
    if Settings.VFX then disableVFX(); enableVFX() end
    if Settings.Flight then disableFlight(); enableFlight(); flightJoystick.Visible = true; upBtn.Visible = true; downBtn.Visible = true end
    if Settings.Noclip then disableNoclip(); enableNoclip() end
end)

LocalPlayer.CharacterRemoving:Connect(function()
    if Settings.VFX then disableVFX() end
    if Settings.Flight then disableFlight() end
    if Settings.Noclip then disableNoclip() end
end)

if Character and Character:FindFirstChild("HumanoidRootPart") then
    if Settings.Flight then enableFlight(); flightJoystick.Visible = true; upBtn.Visible = true; downBtn.Visible = true end
    if Settings.Noclip then enableNoclip() end
end
