local Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local CoreGui = game:GetService("CoreGui")
local Camera = workspace.CurrentCamera
local LocalPlayer = Players.LocalPlayer

local Settings = {
    Enabled = true,
    MaxDistance = 1500,
    TargetFPS = 120,
    Chams = true,
    BodyOutline = true,
    BoxOutline = true,
    CornerBox = true,
    Skeleton = true,
    Tracer = true,
    TeamCheck = false,
    RemoveFog = false,
    Fullbright = false,
    WalkSpeed = 16,
    JumpPower = 50,
    Noclip = false,
    ColorR = 255,
    ColorG = 65,
    ColorB = 65,
    TeamColor = Color3.fromRGB(65, 255, 130),
    HighlightFillTransparency = 0.65,
    HighlightOutlineTransparency = 0
}

local OriginalLighting = {
    Brightness = Lighting.Brightness,
    ClockTime = Lighting.ClockTime,
    FogEnd = Lighting.FogEnd,
    FogStart = Lighting.FogStart,
    GlobalShadows = Lighting.GlobalShadows,
    Ambient = Lighting.Ambient,
    OutdoorAmbient = Lighting.OutdoorAmbient
}

local SavedAtmosphere = {}
local ESPObjects = {}
local SavedCollisions = {}

local function getCustomColor()
    return Color3.fromRGB(
        math.clamp(Settings.ColorR, 0, 255),
        math.clamp(Settings.ColorG, 0, 255),
        math.clamp(Settings.ColorB, 0, 255)
    )
end

local function applyFPS(fps)
    Settings.TargetFPS = fps
    if type(setfpscap) == "function" then
        pcall(setfpscap, fps)
    elseif type(set_fps_cap) == "function" then
        pcall(set_fps_cap, fps)
    end
end

applyFPS(Settings.TargetFPS)

local function updateWorldVisuals()
    pcall(function()
        if Settings.Fullbright then
            Lighting.Brightness = 2.5
            Lighting.ClockTime = 14
            Lighting.GlobalShadows = false
            Lighting.Ambient = Color3.fromRGB(200, 200, 200)
            Lighting.OutdoorAmbient = Color3.fromRGB(200, 200, 200)
        else
            Lighting.Brightness = OriginalLighting.Brightness
            Lighting.ClockTime = OriginalLighting.ClockTime
            Lighting.GlobalShadows = OriginalLighting.GlobalShadows
            Lighting.Ambient = OriginalLighting.Ambient
            Lighting.OutdoorAmbient = OriginalLighting.OutdoorAmbient
        end

        if Settings.RemoveFog then
            Lighting.FogStart = 0
            Lighting.FogEnd = 100000
            for _, obj in ipairs(Lighting:GetDescendants()) do
                if obj:IsA("Atmosphere") then
                    if SavedAtmosphere[obj] == nil then
                        SavedAtmosphere[obj] = { Density = obj.Density, Haze = obj.Haze }
                    end
                    obj.Density = 0
                    obj.Haze = 0
                end
            end
        else
            Lighting.FogStart = OriginalLighting.FogStart
            Lighting.FogEnd = OriginalLighting.FogEnd
            for obj, vals in pairs(SavedAtmosphere) do
                if obj and obj.Parent then
                    obj.Density = vals.Density
                    obj.Haze = vals.Haze
                end
            end
        end
    end)
end

local function applyMovement(character)
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if not humanoid then return end

    pcall(function()
        humanoid.WalkSpeed = math.max(16, Settings.WalkSpeed)
        if humanoid.UseJumpPower then
            humanoid.JumpPower = math.max(50, Settings.JumpPower)
        else
            humanoid.JumpPower = math.max(50, Settings.JumpPower)
            humanoid.JumpHeight = math.max(7.2, math.max(50, Settings.JumpPower) * 0.144)
        end
    end)
end

local function setNoclipState(enabled)
    local char = LocalPlayer.Character
    if not char then return end

    if enabled then
        for _, part in ipairs(char:GetDescendants()) do
            if part:IsA("BasePart") then
                if SavedCollisions[part] == nil then
                    SavedCollisions[part] = part.CanCollide
                end
                part.CanCollide = false
            end
        end
    else
        for part, oldCollide in pairs(SavedCollisions) do
            if part and part.Parent then
                pcall(function()
                    part.CanCollide = oldCollide
                end)
            end
        end
        table.clear(SavedCollisions)
    end
end

local function newDrawing(className, props)
    if not Drawing or not Drawing.new then
        return nil
    end
    local ok, obj = pcall(Drawing.new, className)
    if not ok or not obj then
        return nil
    end
    for k, v in pairs(props) do
        pcall(function()
            obj[k] = v
        end)
    end
    return obj
end

local function createSkeletonLines()
    local lines = {}
    for _ = 1, 14 do
        local line = newDrawing("Line", {
            Visible = false,
            Thickness = 1.2,
            Transparency = 1
        })
        if line then
            table.insert(lines, line)
        end
    end
    return lines
end

local function getGuiParent()
    local target = CoreGui
    pcall(function()
        if type(gethui) == "function" then
            target = gethui()
        end
    end)
    return target
end

local function createESP(player)
    if player == LocalPlayer or ESPObjects[player] then
        return
    end

    local boxLines = {}
    for _ = 1, 4 do
        local l = newDrawing("Line", { Visible = false, Thickness = 1.2, Transparency = 1 })
        if l then table.insert(boxLines, l) end
    end

    local cornerLines = {}
    for _ = 1, 8 do
        local l = newDrawing("Line", { Visible = false, Thickness = 1.5, Transparency = 1 })
        if l then table.insert(cornerLines, l) end
    end

    local tracerLine = newDrawing("Line", {
        Visible = false,
        Thickness = 1.2,
        Transparency = 1
    })

    ESPObjects[player] = {
        Box = boxLines,
        Corners = cornerLines,
        Tracer = tracerLine,
        Skeleton = createSkeletonLines(),
        Highlight = nil,
        LastChar = nil
    }
end

local function hide2D(data)
    for _, l in ipairs(data.Box) do pcall(function() l.Visible = false end) end
    for _, l in ipairs(data.Corners) do pcall(function() l.Visible = false end) end
    if data.Tracer then pcall(function() data.Tracer.Visible = false end) end
    for _, l in ipairs(data.Skeleton) do pcall(function() l.Visible = false end) end
end

local function hideESP(data)
    if not data then return end
    hide2D(data)
    if data.Highlight then
        pcall(function()
            data.Highlight.Enabled = false
        end)
    end
end

local function removeESP(player)
    local data = ESPObjects[player]
    if not data then return end
    for _, l in ipairs(data.Box) do pcall(function() l:Remove() end) end
    for _, l in ipairs(data.Corners) do pcall(function() l:Remove() end) end
    if data.Tracer then pcall(function() data.Tracer:Remove() end) end
    for _, l in ipairs(data.Skeleton) do pcall(function() l:Remove() end) end
    if data.Highlight then pcall(function() data.Highlight:Destroy() end) end
    ESPObjects[player] = nil
end

local function updateHighlight(character, data, color, showChams, showBodyOutline)
    if not showChams and not showBodyOutline then
        if data.Highlight and data.Highlight.Enabled then
            pcall(function() data.Highlight.Enabled = false end)
        end
        return
    end

    if not data.Highlight or not data.Highlight.Parent then
        local ok, hl = pcall(function()
            local h = Instance.new("Highlight")
            h.Name = "CleanESP_Highlight"
            h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            h.Adornee = character
            h.Parent = getGuiParent()
            return h
        end)
        if ok and hl then
            data.Highlight = hl
            data.LastChar = character
        end
    end

    local hl = data.Highlight
    if hl then
        pcall(function()
            if data.LastChar ~= character or hl.Adornee ~= character then
                hl.Adornee = character
                data.LastChar = character
            end
            hl.Enabled = true
            hl.FillColor = color
            hl.OutlineColor = color
            hl.FillTransparency = showChams and Settings.HighlightFillTransparency or 1
            hl.OutlineTransparency = showBodyOutline and Settings.HighlightOutlineTransparency or 1
        end)
    end
end

local function getSkeletonPairs(character)
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if not humanoid then return {} end

    if humanoid.RigType == Enum.HumanoidRigType.R15 then
        return {
            {"Head", "UpperTorso"},
            {"UpperTorso", "LowerTorso"},
            {"UpperTorso", "LeftUpperArm"},
            {"LeftUpperArm", "LeftLowerArm"},
            {"LeftLowerArm", "LeftHand"},
            {"UpperTorso", "RightUpperArm"},
            {"RightUpperArm", "RightLowerArm"},
            {"RightLowerArm", "RightHand"},
            {"LowerTorso", "LeftUpperLeg"},
            {"LeftUpperLeg", "LeftLowerLeg"},
            {"LeftLowerLeg", "LeftFoot"},
            {"LowerTorso", "RightUpperLeg"},
            {"RightUpperLeg", "RightLowerLeg"},
            {"RightLowerLeg", "RightFoot"}
        }
    else
        return {
            {"Head", "Torso"},
            {"Torso", "Left Arm"},
            {"Torso", "Right Arm"},
            {"Torso", "Left Leg"},
            {"Torso", "Right Leg"}
        }
    end
end

local function drawLine(lineObj, p1, p2, color, visible)
    if not lineObj then return end
    if not visible then
        pcall(function() lineObj.Visible = false end)
        return
    end
    pcall(function()
        lineObj.From = p1
        lineObj.To = p2
        lineObj.Color = color
        lineObj.Visible = true
    end)
end

local Window = Rayfield:CreateWindow({
    Name = "ESP, World & Movement Hub",
    LoadingTitle = "ESP, World & Movement Hub",
    LoadingSubtitle = "Clean Edition",
    ConfigurationSaving = {
        Enabled = false
    },
    KeySystem = false
})
local MainTab = Window:CreateTab("ESP", 4483362458)

MainTab:CreateToggle({
    Name = "Master ESP",
    CurrentValue = Settings.Enabled,
    Flag = "MasterESP",
    Callback = function(Value)
        Settings.Enabled = Value
        if not Value then
            for _, data in pairs(ESPObjects) do
                hideESP(data)
            end
        end
    end
})

MainTab:CreateToggle({
    Name = "Chams (Full Body)",
    CurrentValue = Settings.Chams,
    Flag = "ChamsToggle",
    Callback = function(Value)
        Settings.Chams = Value
    end
})

MainTab:CreateToggle({
    Name = "Body Outline",
    CurrentValue = Settings.BodyOutline,
    Flag = "BodyOutlineToggle",
    Callback = function(Value)
        Settings.BodyOutline = Value
    end
})

MainTab:CreateToggle({
    Name = "Box Outline",
    CurrentValue = Settings.BoxOutline,
    Flag = "BoxToggle",
    Callback = function(Value)
        Settings.BoxOutline = Value
    end
})

MainTab:CreateToggle({
    Name = "Corner Box",
    CurrentValue = Settings.CornerBox,
    Flag = "CornerToggle",
    Callback = function(Value)
        Settings.CornerBox = Value
    end
})

MainTab:CreateToggle({
    Name = "Skeleton",
    CurrentValue = Settings.Skeleton,
    Flag = "SkeletonToggle",
    Callback = function(Value)
        Settings.Skeleton = Value
    end
})

MainTab:CreateToggle({
    Name = "Tracer Line",
    CurrentValue = Settings.Tracer,
    Flag = "TracerToggle",
    Callback = function(Value)
        Settings.Tracer = Value
    end
})

MainTab:CreateToggle({
    Name = "Team Check",
    CurrentValue = Settings.TeamCheck,
    Flag = "TeamCheckToggle",
    Callback = function(Value)
        Settings.TeamCheck = Value
    end
})

MainTab:CreateSlider({
    Name = "Max Distance",
    Range = {100, 3000},
    Increment = 50,
    Suffix = " studs",
    CurrentValue = Settings.MaxDistance,
    Flag = "MaxDistanceSlider",
    Callback = function(Value)
        Settings.MaxDistance = Value
    end
})

MainTab:CreateSlider({
    Name = "FPS Cap",
    Range = {30, 240},
    Increment = 10,
    Suffix = " FPS",
    CurrentValue = Settings.TargetFPS,
    Flag = "FPSCapSlider",
    Callback = function(Value)
        applyFPS(Value)
    end
})

local WorldTab = Window:CreateTab("World / Visuals", 4483362458)

WorldTab:CreateToggle({
    Name = "Remove Fog (কুয়াশা রিমুভ)",
    CurrentValue = Settings.RemoveFog,
    Flag = "RemoveFogToggle",
    Callback = function(Value)
        Settings.RemoveFog = Value
        updateWorldVisuals()
    end
})

WorldTab:CreateToggle({
    Name = "Fullbright / Day Mode (অন্ধকার দূর)",
    CurrentValue = Settings.Fullbright,
    Flag = "FullbrightToggle",
    Callback = function(Value)
        Settings.Fullbright = Value
        updateWorldVisuals()
    end
})

local ColorTab = Window:CreateTab("Colors", 4483362458)

ColorTab:CreateSlider({
    Name = "Red (R)",
    Range = {0, 255},
    Increment = 1,
    Suffix = "",
    CurrentValue = Settings.ColorR,
    Flag = "ColorRSlider",
    Callback = function(Value)
        Settings.ColorR = Value
    end
})

ColorTab:CreateSlider({
    Name = "Green (G)",
    Range = {0, 255},
    Increment = 1,
    Suffix = "",
    CurrentValue = Settings.ColorG,
    Flag = "ColorGSlider",
    Callback = function(Value)
        Settings.ColorG = Value
    end
})

ColorTab:CreateSlider({
    Name = "Blue (B)",
    Range = {0, 255},
    Increment = 1,
    Suffix = "",
    CurrentValue = Settings.ColorB,
    Flag = "ColorBSlider",
    Callback = function(Value)
        Settings.ColorB = Value
    end
})

ColorTab:CreateButton({
    Name = "Preset: Red",
    Callback = function()
        Settings.ColorR, Settings.ColorG, Settings.ColorB = 255, 65, 65
    end
})

ColorTab:CreateButton({
    Name = "Preset: Cyan",
    Callback = function()
        Settings.ColorR, Settings.ColorG, Settings.ColorB = 0, 240, 255
    end
})

ColorTab:CreateButton({
    Name = "Preset: Green",
    Callback = function()
        Settings.ColorR, Settings.ColorG, Settings.ColorB = 65, 255, 130
    end
})

ColorTab:CreateButton({
    Name = "Preset: Yellow",
    Callback = function()
        Settings.ColorR, Settings.ColorG, Settings.ColorB = 255, 225, 45
    end
})

local MoveTab = Window:CreateTab("Movement", 4483362458)

MoveTab:CreateSlider({
    Name = "Speed Slider",
    Range = {16, 400},
    Increment = 1,
    Suffix = " speed",
    CurrentValue = Settings.WalkSpeed,
    Flag = "SpeedSlider",
    Callback = function(Value)
        Settings.WalkSpeed = math.clamp(Value, 16, 400)
        applyMovement(LocalPlayer.Character)
    end
})

MoveTab:CreateSlider({
    Name = "Jump Slider",
    Range = {50, 400},
    Increment = 1,
    Suffix = " jump",
    CurrentValue = Settings.JumpPower,
    Flag = "JumpSlider",
    Callback = function(Value)
        Settings.JumpPower = math.clamp(Value, 50, 400)
        applyMovement(LocalPlayer.Character)
    end
})

MoveTab:CreateToggle({
    Name = "Noclip",
    CurrentValue = Settings.Noclip,
    Flag = "NoclipToggle",
    Callback = function(Value)
        Settings.Noclip = Value
        setNoclipState(Value)
    end
})

LocalPlayer.CharacterAdded:Connect(function(char)
    table.clear(SavedCollisions)
    task.wait(0.2)
    applyMovement(char)
    if Settings.Noclip then
        setNoclipState(true)
    end
end)

for _, plr in ipairs(Players:GetPlayers()) do
    createESP(plr)
end

Players.PlayerAdded:Connect(createESP)
Players.PlayerRemoving:Connect(removeESP)

RunService.Stepped:Connect(function()
    local char = LocalPlayer.Character
    if char then
        applyMovement(char)
        if Settings.Noclip then
            for _, part in ipairs(char:GetDescendants()) do
                if part:IsA("BasePart") and part.CanCollide then
                    if SavedCollisions[part] == nil then
                        SavedCollisions[part] = true
                    end
                    part.CanCollide = false
                end
            end
        end
    end

    if Settings.RemoveFog or Settings.Fullbright then
        updateWorldVisuals()
    end
end)

RunService.RenderStepped:Connect(function()
    Camera = workspace.CurrentCamera
    if not Camera then return end

    local myChar = LocalPlayer.Character
    local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
    local activeColor = getCustomColor()

    for player, data in pairs(ESPObjects) do
        local isTeammate = (LocalPlayer.Team ~= nil and player.Team == LocalPlayer.Team)
        if not Settings.Enabled or (Settings.TeamCheck and isTeammate) then
            hideESP(data)
        else
            local char = player.Character
            local root = char and char:FindFirstChild("HumanoidRootPart")
            local head = char and char:FindFirstChild("Head")
            local humanoid = char and char:FindFirstChildOfClass("Humanoid")

            if not char or not root or not head or not humanoid or humanoid.Health <= 0 then
                hideESP(data)
            else
                local dist = myRoot and (root.Position - myRoot.Position).Magnitude or (root.Position - Camera.CFrame.Position).Magnitude
                if dist > Settings.MaxDistance then
                    hideESP(data)
                else
                    local color = isTeammate and Settings.TeamColor or activeColor
                    updateHighlight(char, data, color, Settings.Chams, Settings.BodyOutline)

                    local rootPos, onScreen = Camera:WorldToViewportPoint(root.Position)
                    if not onScreen then
                        hide2D(data)
                    else
                        local topPos = Camera:WorldToViewportPoint((head.CFrame * CFrame.new(0, 0.8, 0)).Position)
                        local bottomPos = Camera:WorldToViewportPoint((root.CFrame * CFrame.new(0, -3.2, 0)).Position)

                        local height = math.clamp(math.abs(bottomPos.Y - topPos.Y), 18, 1000)
                        local width = height * 0.58
                        local centerX = rootPos.X
                        local topY = topPos.Y
                        local left = centerX - width / 2
                        local right = centerX + width / 2
                        local bottom = topY + height

                        if Settings.BoxOutline and #data.Box >= 4 then
                            drawLine(data.Box[1], Vector2.new(left, topY), Vector2.new(right, topY), color, true)
                            drawLine(data.Box[2], Vector2.new(right, topY), Vector2.new(right, bottom), color, true)
                            drawLine(data.Box[3], Vector2.new(right, bottom), Vector2.new(left, bottom), color, true)
                            drawLine(data.Box[4], Vector2.new(left, bottom), Vector2.new(left, topY), color, true)
                        else
                            for _, l in ipairs(data.Box) do pcall(function() l.Visible = false end) end
                        end

                        if Settings.CornerBox and #data.Corners >= 8 then
                            local cw = width * 0.25
                            local ch = height * 0.22
                            drawLine(data.Corners[1], Vector2.new(left, topY), Vector2.new(left + cw, topY), color, true)
                            drawLine(data.Corners[2], Vector2.new(left, topY), Vector2.new(left, topY + ch), color, true)
                            drawLine(data.Corners[3], Vector2.new(right, topY), Vector2.new(right - cw, topY), color, true)
                            drawLine(data.Corners[4], Vector2.new(right, topY), Vector2.new(right, topY + ch), color, true)
                            drawLine(data.Corners[5], Vector2.new(left, bottom), Vector2.new(left + cw, bottom), color, true)
                            drawLine(data.Corners[6], Vector2.new(left, bottom), Vector2.new(left, bottom - ch), color, true)
                            drawLine(data.Corners[7], Vector2.new(right, bottom), Vector2.new(right - cw, bottom), color, true)
                            drawLine(data.Corners[8], Vector2.new(right, bottom), Vector2.new(right, bottom - ch), color, true)
                        else
                            for _, l in ipairs(data.Corners) do pcall(function() l.Visible = false end) end
                        end

                        if Settings.Tracer and data.Tracer then
                            drawLine(data.Tracer, Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y), Vector2.new(centerX, bottom), color, true)
                        elseif data.Tracer then
                            pcall(function() data.Tracer.Visible = false end)
                        end

                        if Settings.Skeleton then
                            local pairsList = getSkeletonPairs(char)
                            for idx, lineObj in ipairs(data.Skeleton) do
                                local pair = pairsList[idx]
                                local pA = pair and char:FindFirstChild(pair[1])
                                local pB = pair and char:FindFirstChild(pair[2])
                                if pA and pB then
                                    local vA, okA = Camera:WorldToViewportPoint(pA.Position)
                                    local vB, okB = Camera:WorldToViewportPoint(pB.Position)
                                    if okA and okB then
                                        drawLine(lineObj, Vector2.new(vA.X, vA.Y), Vector2.new(vB.X, vB.Y), color, true)
                                    else
                                        drawLine(lineObj, Vector2.new(), Vector2.new(), color, false)
                                    end
                                else
                                    drawLine(lineObj, Vector2.new(), Vector2.new(), color, false)
                                end
                            end
                        else
                            for _, l in ipairs(data.Skeleton) do pcall(function() l.Visible = false end) end
                        end
                    end
                end
            end
        end
    end
end)
