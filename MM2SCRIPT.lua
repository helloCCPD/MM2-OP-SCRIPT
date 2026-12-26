-- MM2 Ultimate Script - By HelloCCPD
-- Updated: Fling core v3.1 - asymmetric (Stepped = pin+inject, Heartbeat = pin+freeze).
-- You are teleported, never launched. Auto-grab gun rebuilt with touch interests.

local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

-- Services
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")

local LocalPlayer = Players.LocalPlayer

-- Variables
local ESPenabled = false
local ItemESPenabled = false
local FlyEnabled = false
local NoclipEnabled = false
local AutoFarmEnabled = false
local FullbrightEnabled = false
local SpeedEnabled = false
local JumpEnabled = false
local AutoCollectEnabled = false
local InvisibilityEnabled = false
local AutoGrabGunEnabled = false
local XRayEnabled = false

-- Combat Variables
local KillAuraEnabled = false
local KillAuraRange = 1000

-- ==================== FLING VARIABLES ====================
local FlingMethod = "Classic"       -- Classic | Orbit | CFrame | Velocity | Angular | Weld | Network
local FlingPower = 100000           -- 100k == canonical launch speed
local FlingDuration = 2
local FlingOffsetY = -1.5
local FlingReturnHome = false       -- land back where you started instead of where you drifted
local FlingLoopEnabled = false
local FlingLoopTargetName = "All Players"
local FlingLoopThread = nil
local FlingLoopInterval = 0.6
local ClickFlingEnabled = false
local ClickFlingTool = nil
local ClickFlingConnection = nil
local ClickFlingHighlights = {}
local TouchFlingEnabled = false
local TouchFlingConnection = nil
local TouchFlingCooldown = 0.8
local NextTouchFling = 0
local AntiFlingEnabled = false
local AntiFlingConnection = nil
local AntiFlingThreshold = 300
local CharacterBoostEnabled = false
local IsFlinging = false
local FlingSession = nil
local AutoGrabOnlyIfUnarmed = true
local AutoGrabAnnounced = false
-- ========================================================

-- Aimbot Variables
local AimbotEnabled = false
local AimbotAutoFire = false
local AimbotLockCamera = true
local AimbotTargetMode = "Murderer"
local AimbotKeybind = Enum.KeyCode.E
local AimbotRange = 500
local AimbotCooldown = 0.35
local AimbotConnection = nil
local AimbotLastShot = 0

-- Target Variables
local SelectedPlayerName = ""
local SpectateConnection = nil

local ESPfolder = Instance.new("Folder")
ESPfolder.Name = "MM2_ESP"
ESPfolder.Parent = game.CoreGui

local FlySpeed = 50
local WalkSpeed = 100
local JumpPower = 100
local AutoFarmSpeed = 0.5

-- Fly Variables
local FlyConnection
local FlyBodyGyro, FlyBodyVelocity

-- Role Detection
local Roles = {
    Murderer = nil,
    Sheriff = nil,
    Hero = nil
}

-- ==================== ANTI-KICK ====================
local function SetupAntiKick()
    local oldNamecall
    oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
        local method = getnamecallmethod()
        if method == "Kick" and self == LocalPlayer then
            warn("[Anti-Kick] Blocked kick attempt")
            Rayfield:Notify({
                Title = "Anti-Kick",
                Content = "Blocked kick attempt!",
                Duration = 3,
                Image = "shield",
            })
            return nil
        end
        return oldNamecall(self, ...)
    end)
    
    if LocalPlayer.Kick then
        local oldKick = LocalPlayer.Kick
        LocalPlayer.Kick = function(self, ...)
            if self == LocalPlayer then
                warn("[Anti-Kick] Blocked kick attempt (direct)")
                return nil
            end
            return oldKick(self, ...)
        end
    end
end

pcall(SetupAntiKick)

-- Create Window
local Window = Rayfield:CreateWindow({
    Name = "🔪 MM2 Ultimate Hub",
    Icon = "skull",
    LoadingTitle = "MM2 Ultimate Hub",
    LoadingSubtitle = "By HelloCCPD",
    Theme = "Default",
    ConfigurationSaving = {
        Enabled = true,
        FolderName = "MM2_Ultimate",
        FileName = "Config"
    },
    KeySystem = false,
})

-- Tabs
local MainTab = Window:CreateTab("🏠 Main", "home")
local VisualTab = Window:CreateTab("👁️ Visuals", "eye")
local CombatTab = Window:CreateTab("⚔️ Combat", "sword")
local TeleportTab = Window:CreateTab("🚀 Teleport", "move")
local MiscTab = Window:CreateTab("⚙️ Settings", "settings")

-- Notification
Rayfield:Notify({
    Title = "MM2 Ultimate Loaded!",
    Content = "Fling core v3.1 (asymmetric) + auto-grab rewritten!",
    Duration = 6.5,
    Image = "check",
})

-- ==================== UTILITY FUNCTIONS ====================

local function GetCharacter()
    if not LocalPlayer then return nil end
    local char = LocalPlayer.Character
    if char and char:IsA("Model") then
        local hrp = char:FindFirstChild("HumanoidRootPart")
        local hum = char:FindFirstChild("Humanoid")
        if hrp and hum then
            return char, hrp, hum
        end
    end
    return nil, nil, nil
end

local function GetDistance(position)
    local char, hrp = GetCharacter()
    if hrp and position then
        local refPos = (InvisibilityEnabled and InvisLastMapCFrame) and InvisLastMapCFrame.Position or hrp.Position
        return math.floor((refPos - position).Magnitude)
    end
    return 0
end

-- Safe Teleport
local function SafeTeleport(targetCFrame)
    local char, hrp, hum = GetCharacter()
    if not char or not hrp then
        Rayfield:Notify({ Title = "Error", Content = "Character not ready!", Duration = 3, Image = "x" })
        return false
    end
    
    if not targetCFrame or typeof(targetCFrame) ~= "CFrame" then
        Rayfield:Notify({ Title = "Error", Content = "Invalid teleport location!", Duration = 3, Image = "x" })
        return false
    end
    
    local success = pcall(function()
        local dest = targetCFrame + Vector3.new(0, 3, 0)
        hrp.CFrame = dest
        if InvisibilityEnabled then
            InvisLastMapCFrame = dest
            InvisLastMapVelocity = Vector3.new(0, 0, 0)
        end
    end)
    
    return success
end

-- ==================== INVISIBILITY ====================
local InvisibleConnection = nil
local InvisibleHeartbeatLoop = nil
local InvisOutlineModel = nil
local InvisOutlineLimbs = nil
local InvisOutlineHumanoid = nil
local InvisOutlineHRP = nil
local InvisSavedParts = {}
local InvisSavedDecals = {}
local InvisSavedEffects = {}
local InvisSavedHipHeight = nil
local InvisLastMapCFrame = nil
local InvisLastMapVelocity = Vector3.new(0, 0, 0)
local InvisSkyCFrame = nil

local ValidAvatarLimbs = {
    ["Head"] = true,
    ["Torso"] = true,
    ["UpperTorso"] = true,
    ["LowerTorso"] = true,
    ["Left Arm"] = true,
    ["Right Arm"] = true,
    ["Left Leg"] = true,
    ["Right Leg"] = true,
    ["LeftUpperArm"] = true,
    ["LeftLowerArm"] = true,
    ["LeftHand"] = true,
    ["RightUpperArm"] = true,
    ["RightLowerArm"] = true,
    ["RightHand"] = true,
    ["LeftUpperLeg"] = true,
    ["LeftLowerLeg"] = true,
    ["LeftFoot"] = true,
    ["RightUpperLeg"] = true,
    ["RightLowerLeg"] = true,
    ["RightFoot"] = true
}

local function MaintainCharacterCollision()
    if NoclipEnabled then return end
    if IsFlinging then return end
    local char, hrp = GetCharacter()
    if not char or not hrp then return end

    hrp.CanCollide = true
    hrp.CanTouch = true

    for _, part in pairs(char:GetDescendants()) do
        if part:IsA("BasePart") then
            part.CanTouch = true
            if not InvisibilityEnabled then
                if part.Name == "HumanoidRootPart" or part.Name == "Torso" or part.Name == "UpperTorso" or part.Name == "LowerTorso" or part.Name == "Head" then
                    part.CanCollide = true
                end
            end
        end
    end
end

RunService.Stepped:Connect(MaintainCharacterCollision)

local function CleanupInvisOutline()
    if InvisOutlineModel then
        InvisOutlineModel:Destroy()
        InvisOutlineModel = nil
    end
    InvisOutlineLimbs = nil
    InvisOutlineHumanoid = nil
    InvisOutlineHRP = nil
end

local function BuildAvatarOutline(char, hrp, hum)
    CleanupInvisOutline()

    local outlineModel = Instance.new("Model")
    outlineModel.Name = "MM2_AvatarOutline"

    local outlineHRP = Instance.new("Part")
    outlineHRP.Name = "HumanoidRootPart"
    outlineHRP.Size = Vector3.new(0.05, 0.05, 0.05)
    outlineHRP.CFrame = hrp.CFrame
    outlineHRP.Anchored = true
    outlineHRP.CanCollide = false
    outlineHRP.CanTouch = false
    outlineHRP.CanQuery = false
    outlineHRP.CastShadow = false
    outlineHRP.Massless = true
    outlineHRP.Transparency = 1
    outlineHRP.Parent = outlineModel

    local noCollide = Instance.new("NoCollisionConstraint")
    noCollide.Part0 = outlineHRP
    noCollide.Part1 = hrp
    noCollide.Parent = outlineHRP

    local outlineHum = Instance.new("Humanoid")
    outlineHum.Name = "Humanoid"
    outlineHum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
    outlineHum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
    outlineHum.EvaluateStateMachine = false
    if hum then
        outlineHum.RigType = hum.RigType
        outlineHum.HipHeight = hum.HipHeight
    end
    outlineHum.Parent = outlineModel

    -- Keep visual limb proxies in a child Model and prefixed with "Outline_" so outlineHum
    -- never detects them as Head/UpperTorso/LowerTorso/Torso and never forces CanCollide = true on them
    local limbsContainer = Instance.new("Model")
    limbsContainer.Name = "OutlineLimbs"
    limbsContainer.Parent = outlineModel

    local highlight = Instance.new("Highlight")
    highlight.Name = "AvatarOutlineHighlight"
    highlight.FillColor = Color3.fromRGB(0, 255, 255)
    highlight.OutlineColor = Color3.fromRGB(0, 255, 255)
    highlight.FillTransparency = 1
    highlight.OutlineTransparency = 0
    highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    highlight.Adornee = limbsContainer
    highlight.Parent = limbsContainer

    for _, part in pairs(char:GetChildren()) do
        if part:IsA("BasePart") and ValidAvatarLimbs[part.Name] then
            local proxy = Instance.new("Part")
            proxy.Name = "Outline_" .. part.Name
            proxy.Size = part.Size
            proxy.CFrame = part.CFrame
            proxy.Anchored = true
            proxy.CanCollide = false
            proxy.CanTouch = false
            proxy.CanQuery = false
            proxy.CastShadow = false
            proxy.Massless = true
            proxy.Material = Enum.Material.SmoothPlastic
            proxy.Color = Color3.fromRGB(0, 255, 255)
            proxy.Transparency = 0.95
            proxy.Parent = limbsContainer

            local limbNoCollide = Instance.new("NoCollisionConstraint")
            limbNoCollide.Part0 = proxy
            limbNoCollide.Part1 = hrp
            limbNoCollide.Parent = proxy

            if part:IsA("MeshPart") and part.MeshId ~= "" then
                local specialMesh = Instance.new("SpecialMesh")
                specialMesh.MeshType = Enum.MeshType.FileMesh
                specialMesh.MeshId = part.MeshId
                if part.MeshSize.Magnitude > 0 then
                    specialMesh.Scale = part.Size / part.MeshSize
                end
                specialMesh.Parent = proxy
            else
                local existingMesh = part:FindFirstChildOfClass("SpecialMesh")
                if existingMesh then
                    local meshClone = existingMesh:Clone()
                    meshClone.TextureId = ""
                    meshClone.Parent = proxy
                end
            end
        end
    end

    outlineModel.PrimaryPart = outlineHRP
    outlineModel.Parent = Workspace

    InvisOutlineModel = outlineModel
    InvisOutlineLimbs = limbsContainer
    InvisOutlineHumanoid = outlineHum
    InvisOutlineHRP = outlineHRP
end

local function TrackAndHideCharacterObjects(char, hrp, referenceMapCF)
    for _, obj in pairs(char:GetDescendants()) do
        if obj:IsA("BasePart") and obj ~= hrp then
            if InvisSavedParts[obj] == nil then
                InvisSavedParts[obj] = {
                    RelCF = referenceMapCF:ToObjectSpace(obj.CFrame),
                    Transparency = obj.Transparency,
                    LocalTransparencyModifier = obj.LocalTransparencyModifier,
                    CanCollide = obj.CanCollide,
                    CanTouch = obj.CanTouch
                }
            end
            obj.CanCollide = false
            obj.CanTouch = true
            obj.Transparency = 1
            obj.LocalTransparencyModifier = 1
        elseif obj:IsA("Decal") or obj:IsA("Texture") then
            if InvisSavedDecals[obj] == nil then
                InvisSavedDecals[obj] = obj.Transparency
            end
            obj.Transparency = 1
        elseif obj:IsA("Beam") or obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Fire") or obj:IsA("Smoke") or obj:IsA("Sparkles") then
            if InvisSavedEffects[obj] == nil then
                InvisSavedEffects[obj] = obj.Enabled
            end
            obj.Enabled = false
        end
    end
end

local function EnableInvisibility()
    local char, hrp, hum = GetCharacter()
    if not char or not hrp or not hum then return end

    if InvisibleConnection then InvisibleConnection:Disconnect() InvisibleConnection = nil end
    if InvisibleHeartbeatLoop then InvisibleHeartbeatLoop:Disconnect() InvisibleHeartbeatLoop = nil end
    pcall(function() RunService:UnbindFromRenderStep("MM2_InvisRestore") end)

    InvisSavedParts = {}
    InvisSavedDecals = {}
    InvisSavedEffects = {}

    local startMapCFrame = hrp.CFrame
    InvisLastMapCFrame = startMapCFrame
    InvisLastMapVelocity = hrp.Velocity
    InvisSkyCFrame = nil
    InvisSavedHipHeight = hum.HipHeight

    if hum.RigType == Enum.HumanoidRigType.R6 and hum.HipHeight == 0 then
        hum.HipHeight = 2
    end

    TrackAndHideCharacterObjects(char, hrp, startMapCFrame)

    hrp.CanCollide = true
    hrp.CanTouch = true

    BuildAvatarOutline(char, hrp, hum)

    -- Point CameraSubject to the Outline Model's Humanoid in the map:
    -- 1. Keeps the camera right on your blue outline in the map (never up in the sky)
    -- 2. Enables Roblox's native Shift-Lock (which requires a Humanoid CameraSubject)
    if not SpectateConnection and InvisOutlineHumanoid then
        Workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
        Workspace.CurrentCamera.CameraSubject = InvisOutlineHumanoid
    end

    -- STEP 1 (RenderPriority.First): At the start of every frame (after the server network packet was sent),
    -- restore HumanoidRootPart back to the map BEFORE Input, Camera, Animator, and Physics Simulation run.
    RunService:BindToRenderStep("MM2_InvisRestore", Enum.RenderPriority.First.Value, function()
        if not InvisibilityEnabled then return end
        local c, hRoot, hHum = GetCharacter()
        if not c or not hRoot or not hHum then return end

        -- If another script feature (Teleport, AutoFarm, AutoGrabGun) moved hRoot to a map destination, adopt it
        if InvisSkyCFrame and (hRoot.Position - InvisSkyCFrame.Position).Magnitude > 100 and hRoot.Position.Y < (InvisLastMapCFrame and InvisLastMapCFrame.Position.Y + 2500 or 2500) then
            InvisLastMapCFrame = hRoot.CFrame
            InvisLastMapVelocity = hRoot.Velocity
        end

        local mapCF = InvisLastMapCFrame or hRoot.CFrame

        -- Rotate character & outline smoothly when Shift-Lock or First-Person is active
        if UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter and not FlyEnabled then
            local camLook = Workspace.CurrentCamera.CFrame.LookVector
            local flatLook = Vector3.new(camLook.X, 0, camLook.Z)
            if flatLook.Magnitude > 0.001 then
                mapCF = CFrame.new(mapCF.Position, mapCF.Position + flatLook.Unit)
            end
        end

        InvisLastMapCFrame = mapCF
        hRoot.CFrame = mapCF
        -- While flinging, the fling engine owns velocity/rotation - do not stomp them
        if not IsFlinging then
            hRoot.Velocity = InvisLastMapVelocity or Vector3.new(0, 0, 0)
            hRoot.RotVelocity = Vector3.new(0, 0, 0)
        end
    end)

    -- STEP 2 (Stepped / PreSimulation): Right before the Physics step runs, guarantee hRoot is in the map
    -- with CanCollide & CanTouch enabled so walking, jumping, and picking up the dropped gun work natively.
    InvisibleConnection = RunService.Stepped:Connect(function()
        if not InvisibilityEnabled then return end
        local c, hRoot, hHum = GetCharacter()
        if not c or not hRoot or not hHum then return end

        if InvisLastMapCFrame and InvisSkyCFrame and (hRoot.Position - InvisSkyCFrame.Position).Magnitude < 100 then
            hRoot.CFrame = InvisLastMapCFrame
            if not IsFlinging then
                hRoot.Velocity = InvisLastMapVelocity or Vector3.new(0, 0, 0)
                hRoot.RotVelocity = Vector3.new(0, 0, 0)
            end
        end

        -- Ensure no outline part ever has CanCollide enabled during the physics step
        if InvisOutlineModel then
            for _, obj in pairs(InvisOutlineModel:GetDescendants()) do
                if obj:IsA("BasePart") then
                    obj.CanCollide = false
                    obj.CanTouch = false
                    obj.CanQuery = false
                end
            end
        end

        -- Immortality protection
        hHum.MaxHealth = 9e9
        hHum.Health = 9e9
        hHum:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
        hHum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
        hHum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)

        -- Always keep collision and touch enabled on HumanoidRootPart so player can pick up dropped gun while invisible
        if not NoclipEnabled and not IsFlinging then
            hRoot.CanCollide = true
        end
        hRoot.CanTouch = true

        for _, part in pairs(c:GetDescendants()) do
            if part:IsA("BasePart") then
                part.CanTouch = true
                if part ~= hRoot then
                    part.CanCollide = false
                    part.Transparency = 1
                    part.LocalTransparencyModifier = 1
                end
            end
        end

        -- Ensure walking over dropped gun picks it up immediately while invisible
        for _, obj in pairs(Workspace:GetChildren()) do
            if obj:IsA("BasePart") and (obj.Name == "GunDrop" or obj.Name == "DroppedGun" or obj.Name == "Gun") then
                if (hRoot.Position - obj.Position).Magnitude <= 6.5 then
                    if typeof(firetouchinterest) == "function" then
                        pcall(function()
                            firetouchinterest(hRoot, obj, 0)
                            firetouchinterest(hRoot, obj, 1)
                        end)
                    end
                end
            end
        end
    end)

    -- STEP 3 (Heartbeat / PostSimulation): Runs immediately AFTER Physics Simulation and right BEFORE
    -- Roblox's Network Replicator sends your character CFrame to the server!
    -- Captures your real map movement for the outline, then sends your real character 5,000 studs into the sky
    -- so the server and all other players cannot see or hit your character in the map.
    InvisibleHeartbeatLoop = RunService.Heartbeat:Connect(function()
        if not InvisibilityEnabled then return end
        local c, hRoot, hHum = GetCharacter()
        if not c or not hRoot or not hHum then return end

        local mapCF = hRoot.CFrame
        if InvisSkyCFrame and (mapCF.Position - InvisSkyCFrame.Position).Magnitude < 100 then
            mapCF = InvisLastMapCFrame or mapCF
        else
            InvisLastMapCFrame = mapCF
            InvisLastMapVelocity = hRoot.Velocity
        end

        -- Catch any newly added weapons (holstered Knife on back, Gun on waist, equipped tools, etc.)
        TrackAndHideCharacterObjects(c, hRoot, mapCF)

        -- Update avatar outline and its HumanoidRootPart at the player's real map position
        if not InvisOutlineModel or not InvisOutlineModel.Parent or not InvisOutlineHumanoid then
            BuildAvatarOutline(c, hRoot, hHum)
        end

        if InvisOutlineHRP then
            InvisOutlineHRP.CanCollide = false
            InvisOutlineHRP.CFrame = mapCF
        end

        if not SpectateConnection and InvisOutlineHumanoid and Workspace.CurrentCamera.CameraSubject ~= InvisOutlineHumanoid then
            Workspace.CurrentCamera.CameraSubject = InvisOutlineHumanoid
        end

        if InvisOutlineLimbs then
            for part, data in pairs(InvisSavedParts) do
                if part and part.Parent and ValidAvatarLimbs[part.Name] then
                    local proxy = InvisOutlineLimbs:FindFirstChild("Outline_" .. part.Name)
                    if proxy and proxy:IsA("BasePart") then
                        proxy.CanCollide = false
                        if (part.Position - mapCF.Position).Magnitude < 50 then
                            proxy.CFrame = part.CFrame
                        else
                            proxy.CFrame = mapCF * data.RelCF
                        end
                    end
                end
            end
        end

        -- Spoof real character assembly far away into the sky for server network replication.
        -- While a fling is running we keep the real body down at the map position so the fling connects.
        if IsFlinging then
            InvisSkyCFrame = nil
            InvisLastMapCFrame = mapCF
            InvisLastMapVelocity = hRoot.AssemblyLinearVelocity
            hRoot.CFrame = mapCF
        else
            InvisSkyCFrame = CFrame.new(mapCF.Position.X, mapCF.Position.Y + 5000, mapCF.Position.Z) * (mapCF - mapCF.Position)
            hRoot.CFrame = InvisSkyCFrame
            hRoot.Velocity = Vector3.new(0, 0, 0)
            hRoot.RotVelocity = Vector3.new(0, 0, 0)
        end
    end)
end

local function DisableInvisibility()
    if InvisibleConnection then InvisibleConnection:Disconnect() InvisibleConnection = nil end
    if InvisibleHeartbeatLoop then InvisibleHeartbeatLoop:Disconnect() InvisibleHeartbeatLoop = nil end
    pcall(function() RunService:UnbindFromRenderStep("MM2_InvisRestore") end)

    CleanupInvisOutline()

    local char, hrp, hum = GetCharacter()
    if char and hrp then
        local restoreCF = InvisLastMapCFrame or hrp.CFrame
        hrp.Velocity = Vector3.new(0, 0, 0)
        hrp.RotVelocity = Vector3.new(0, 0, 0)
        hrp.CFrame = restoreCF

        -- Restore all body parts & holstered weapons cleanly back to their normal visibility and collision
        for part, data in pairs(InvisSavedParts) do
            if part and part.Parent then
                part.Velocity = Vector3.new(0, 0, 0)
                part.RotVelocity = Vector3.new(0, 0, 0)
                part.Transparency = data.Transparency
                part.LocalTransparencyModifier = data.LocalTransparencyModifier or 0
                part.CanCollide = not NoclipEnabled and data.CanCollide or false
                part.CanTouch = true
            end
        end

        for decal, trans in pairs(InvisSavedDecals) do
            if decal and decal.Parent then
                decal.Transparency = trans
            end
        end

        for effect, enabled in pairs(InvisSavedEffects) do
            if effect and effect.Parent then
                effect.Enabled = enabled
            end
        end

        hrp.CanCollide = not NoclipEnabled
        hrp.CanTouch = true
        hrp.CFrame = restoreCF
    end

    if hum then
        if InvisSavedHipHeight ~= nil then
            hum.HipHeight = InvisSavedHipHeight
        end
        hum:SetStateEnabled(Enum.HumanoidStateType.Dead, true)
        hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
        hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, true)
        hum.MaxHealth = 100
        hum.Health = 100
        hum:ChangeState(Enum.HumanoidStateType.Running)

        if not SpectateConnection then
            Workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
            Workspace.CurrentCamera.CameraSubject = hum
        end
    end

    InvisSavedParts = {}
    InvisSavedDecals = {}
    InvisSavedEffects = {}
    InvisLastMapCFrame = nil
    InvisLastMapVelocity = Vector3.new(0, 0, 0)
    InvisSkyCFrame = nil
end

-- ==================== MAP & LOBBY DETECTION ====================

local function TeleportToLobby()
    local lobbyObj = Workspace:FindFirstChild("Lobby") or Workspace:FindFirstChild("LOBBY")
    if lobbyObj then
        local spawnPart = lobbyObj:FindFirstChildWhichIsA("SpawnLocation", true) or lobbyObj:FindFirstChildWhichIsA("BasePart", true)
        if spawnPart then
            return SafeTeleport(spawnPart.CFrame)
        end
    end

    for _, obj in pairs(Workspace:GetDescendants()) do
        if obj:IsA("SpawnLocation") and not obj:FindFirstAncestor("Map") then
            return SafeTeleport(obj.CFrame)
        end
    end

    return SafeTeleport(CFrame.new(0, 50, 0))
end

local function TeleportToMap()
    local mapObj = Workspace:FindFirstChild("Map") or Workspace:FindFirstChild("CurrentMap")
    if mapObj then
        local spawnPart = mapObj:FindFirstChildWhichIsA("SpawnLocation", true) or mapObj:FindFirstChildWhichIsA("BasePart", true)
        if spawnPart then
            return SafeTeleport(spawnPart.CFrame)
        end
    end

    for _, obj in pairs(Workspace:GetDescendants()) do
        if (obj.Name == "Coin" or obj.Name == "Coin_Server") and obj:IsA("BasePart") then
            return SafeTeleport(obj.CFrame + Vector3.new(0, 3, 0))
        end
    end

    for _, obj in pairs(Workspace:GetChildren()) do
        if obj:IsA("Model") and obj.Name ~= "Lobby" and obj ~= LocalPlayer.Character then
            local spawns = {}
            for _, child in pairs(obj:GetDescendants()) do
                if child:IsA("SpawnLocation") or child.Name:lower():find("spawn") then
                    table.insert(spawns, child)
                end
            end
            if #spawns > 0 then
                local chosen = spawns[math.random(1, #spawns)]
                return SafeTeleport(chosen.CFrame)
            end
        end
    end

    Rayfield:Notify({ Title = "Error", Content = "No active map detected! Wait for round start.", Duration = 3, Image = "x" })
    return false
end

-- ==================== ROLES ====================
local function UpdateRoles()
    Roles.Murderer = nil
    Roles.Sheriff = nil
    Roles.Hero = nil
    
    for _, player in pairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            local backpack = player:FindFirstChild("Backpack")
            local character = player.Character
            
            if backpack then
                if backpack:FindFirstChild("Knife") or (character and character:FindFirstChild("Knife")) then
                    Roles.Murderer = player
                elseif backpack:FindFirstChild("Gun") or (character and character:FindFirstChild("Gun")) then
                    Roles.Sheriff = player
                elseif backpack:FindFirstChild("Hero") or (character and character:FindFirstChild("Hero")) then
                    Roles.Hero = player
                end
            end
        end
    end
end

-- ==================== GUN DETECTION & GRAB ====================
-- MM2 puts the drop directly under Workspace as a part named "GunDrop" and
-- removes it the moment the server processes a TouchInterest, so a CFrame
-- write alone is not enough - every grab also fires touchinterest.

local GUN_NAMES = {
    GunDrop = true,
    DroppedGun = true,
    GunPart = true,
    DroppedGunPart = true,
}

local function IsGunPart(obj)
    return obj ~= nil and obj.Parent ~= nil and obj:IsA("BasePart") and GUN_NAMES[obj.Name] == true
end

local function FindDroppedGun()
    for _, obj in pairs(Workspace:GetChildren()) do
        if IsGunPart(obj) then return obj end
    end
    for _, obj in pairs(Workspace:GetDescendants()) do
        if IsGunPart(obj) then return obj end
    end
    return nil
end

local function IsArmed()
    local char = LocalPlayer.Character
    if char and (char:FindFirstChild("Gun") or char:FindFirstChild("GunDrop")) then return true end
    local pack = LocalPlayer:FindFirstChildOfClass("Backpack")
    if pack and pack:FindFirstChild("Gun") then return true end
    return false
end

local function FireTouch(gun, hRoot)
    if typeof(firetouchinterest) ~= "function" or not gun or not gun.Parent or not hRoot then return end
    pcall(function()
        firetouchinterest(hRoot, gun, 0)
        firetouchinterest(hRoot, gun, 1)
    end)
end

local function MoveOntoGun(gun)
    local char, hRoot = GetCharacter()
    if not char or not hRoot or not gun or not gun.Parent then return false end
    local dest = gun.CFrame * CFrame.new(0, 1.5, 0)
    hRoot.CFrame = dest
    hRoot.AssemblyLinearVelocity = Vector3.zero
    hRoot.AssemblyAngularVelocity = Vector3.zero
    if InvisibilityEnabled then
        InvisLastMapCFrame = dest
        InvisLastMapVelocity = Vector3.zero
    end
    FireTouch(gun, hRoot)
    return true
end

local function GrabGun(quiet)
    local gun = FindDroppedGun()
    if not gun then
        if not quiet then
            Rayfield:Notify({ Title = "Error", Content = "No dropped gun found on the map!", Duration = 3, Image = "x" })
        end
        return false
    end
    if not MoveOntoGun(gun) then
        if not quiet then
            Rayfield:Notify({ Title = "Error", Content = "Character not ready!", Duration = 3, Image = "x" })
        end
        return false
    end
    -- re-touch one frame later in case the first interest was dropped
    task.delay(0.12, function()
        local _, hRoot = GetCharacter()
        if hRoot and gun.Parent then FireTouch(gun, hRoot) end
    end)
    if not quiet then
        Rayfield:Notify({ Title = "Gun Grab", Content = "Moved onto the dropped gun!", Duration = 3, Image = "crosshair" })
    end
    return true
end

local AutoGrabConnection = nil
local LastAutoGrab = 0

local function StartAutoGrabGun()
    if AutoGrabConnection then
        AutoGrabConnection:Disconnect()
        AutoGrabConnection = nil
    end
    AutoGrabAnnounced = false

    AutoGrabConnection = RunService.Heartbeat:Connect(function()
        if not AutoGrabGunEnabled then return end
        if IsFlinging or FlyEnabled then return end
        if os.clock() - LastAutoGrab < 0.1 then return end
        LastAutoGrab = os.clock()

        local gun = FindDroppedGun()
        if not gun then
            AutoGrabAnnounced = false
            return
        end
        if AutoGrabOnlyIfUnarmed and IsArmed() then return end
        if not MoveOntoGun(gun) then return end

        if not AutoGrabAnnounced then
            AutoGrabAnnounced = true
            Rayfield:Notify({ Title = "Auto Grab", Content = "Dropped gun detected - locking on!", Duration = 2.5, Image = "crosshair" })
        end

        task.defer(function()
            local _, hRoot = GetCharacter()
            if AutoGrabGunEnabled and gun.Parent and hRoot then FireTouch(gun, hRoot) end
        end)
    end)
end

local function StopAutoGrabGun()
    if AutoGrabConnection then
        AutoGrabConnection:Disconnect()
        AutoGrabConnection = nil
    end
    AutoGrabAnnounced = false
end

-- ==================== COMBAT: KNIFE KILL AURA & FLING KILLING ====================

local function TriggerKnifeAttack(targetChar)
    local char, hrp = GetCharacter()
    if not char then return end
    
    local knife = char:FindFirstChild("Knife") or LocalPlayer.Backpack:FindFirstChild("Knife")
    if knife then
        if knife.Parent == LocalPlayer.Backpack then
            knife.Parent = char
        end
        
        knife:Activate()
        
        local targetHrp = targetChar:FindFirstChild("HumanoidRootPart")
        if targetHrp then
            local knifeServer = knife:FindFirstChild("Stab") or knife:FindFirstChild("KnifeServer") or knife:FindFirstChild("Server")
            if knifeServer and knifeServer:IsA("RemoteEvent") then
                knifeServer:FireServer(targetHrp)
            end
            local handle = knife:FindFirstChild("Handle")
            if handle and typeof(firetouchinterest) == "function" then
                pcall(function()
                    firetouchinterest(handle, targetHrp, 0)
                    firetouchinterest(handle, targetHrp, 1)
                end)
            end
        end
    end
end

-- ---------------------------------------------------------------
-- FLING CORE v3.1 (asymmetric)
-- Stepped   = pin + inject  (creates the overlap that ejects them)
-- Heartbeat = pin + freeze  (deletes the overlap's effect on us)
-- Our velocity is wiped at both ends of every frame, so we cannot
-- be flung: we are teleported, never launched.
-- ---------------------------------------------------------------

local FlingMethods = {"Classic", "Orbit", "CFrame", "Velocity", "Angular", "Weld", "Network"}

local FlingMethodSet = {}
for _, m in pairs(FlingMethods) do FlingMethodSet[m] = true end

local Fling = {
    active = false, token = 0, tick = 0,
    anchor = nil, targetPlayer = nil,
    returnCF = nil, launched = false, fastFrames = 0,
    pre = nil, post = nil, weld = nil, bv = nil, bav = nil,
    offsets = CFrame.new(), lin = Vector3.zero, ang = Vector3.zero,
    mode = "Classic", power = 100000,
    savedFallen = -500, savedHipHeight = nil, savedAutoRotate = true,
}

local function GetOtherPlayersList(requireAlive)
    local list = {}
    for _, plr in pairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and plr.Character then
            local h = plr.Character:FindFirstChildOfClass("Humanoid")
            if plr.Character:FindFirstChild("HumanoidRootPart") and (not requireAlive or (h and h.Health > 0)) then
                table.insert(list, plr)
            end
        end
    end
    return list
end

local function GetFlingAnchor(tChar)
    if not tChar or not tChar.Parent then return nil end
    local tHum = tChar:FindFirstChildOfClass("Humanoid")
    if tHum and tHum.Health <= 0 then return nil end
    local tRoot = (tHum and tHum.RootPart) or tChar:FindFirstChild("HumanoidRootPart") or tChar:FindFirstChild("Head")
    if not tRoot or not tRoot.Parent or not tRoot:IsA("BasePart") then return nil end
    return tRoot
end

local function ZeroAssembly(char)
    if not char then return end
    for _, p in pairs(char:GetDescendants()) do
        if p:IsA("BasePart") then
            p.AssemblyLinearVelocity = Vector3.zero
            p.AssemblyAngularVelocity = Vector3.zero
        end
    end
end

local function GroundCF(cf)
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    local char = LocalPlayer.Character
    params.FilterDescendantsInstances = char and { char } or {}
    local res = Workspace:Raycast(cf.Position + Vector3.new(0, 12, 0), Vector3.new(0, -4000, 0), params)
    if res then
        return CFrame.new(res.Position + Vector3.new(0, 3.5, 0)) * (cf - cf.Position)
    end
    return cf
end

local function SetFlingCollision(char, hRoot, during)
    if not char then return end
    for _, p in pairs(char:GetDescendants()) do
        if p:IsA("BasePart") then
            if during then
                p.CanCollide = (p == hRoot)
            else
                p.CanCollide = not NoclipEnabled
            end
            p.CanTouch = true
        end
    end
end

local function EnterFlingState(hum)
    if not hum then return end
    pcall(function()
        Fling.savedHipHeight = hum.HipHeight
        Fling.savedAutoRotate = hum.AutoRotate
        hum.AutoRotate = false
        hum:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
        hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
        hum:SetStateEnabled(Enum.HumanoidStateType.Seated, false)
        hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
        hum.PlatformStand = true
        hum:ChangeState(Enum.HumanoidStateType.PlatformStanding)
    end)
end

local function TouchKnifeWith(char, targetRoot)
    if typeof(firetouchinterest) ~= "function" or not targetRoot or not targetRoot.Parent then return end
    local knife = char and char:FindFirstChild("Knife")
    local handle = knife and knife:FindFirstChild("Handle")
    if not handle then return end
    pcall(function()
        firetouchinterest(handle, targetRoot, 0)
        firetouchinterest(handle, targetRoot, 1)
    end)
end

local function ApplyVel(hRoot, lin, ang)
    if Fling.bv then Fling.bv.Velocity = lin else hRoot.AssemblyLinearVelocity = lin end
    if Fling.bav then Fling.bav.AngularVelocity = ang else hRoot.AssemblyAngularVelocity = ang end
end

local FlingModes = {}

FlingModes.Classic = function(tick)
    local y = (tick % 2 == 1) and 2.5 or -2.5
    return CFrame.new(0, y, 0) * CFrame.Angles(math.rad(tick * 45), 0, 0),
        Vector3.new(0, Fling.power, 0), Vector3.new(0, Fling.power * 2, 0)
end

FlingModes.Orbit = function(tick)
    local a = math.rad(tick * 60)
    return CFrame.new(math.cos(a) * 3, 0.5, math.sin(a) * 3) * CFrame.Angles(a, a * 2, a),
        Vector3.zero, Vector3.new(Fling.power * 8, Fling.power * 8, Fling.power * 8)
end

FlingModes.CFrame = function(tick)
    return CFrame.new((math.random() - 0.5) * 5, (tick % 2 == 1) and 3 or -3, (math.random() - 0.5) * 5)
        * CFrame.Angles(math.rad(math.random(0, 360)), math.rad(tick * 90), math.rad(math.random(0, 360))),
        Vector3.zero, Vector3.zero
end

FlingModes.Velocity = function(tick)
    return CFrame.new(0, 2, 0),
        Vector3.new(Fling.power * 0.6, Fling.power * 0.6, Fling.power * 0.6), Vector3.zero
end

FlingModes.Angular = function(tick)
    return CFrame.new(0, 2.5, 0),
        Vector3.zero, Vector3.new(Fling.power * 10, Fling.power * 10, Fling.power * 10)
end

FlingModes.Weld = function(tick)
    return CFrame.new(0, 2, 0),
        Vector3.new(Fling.power * 0.35, Fling.power * 0.35, Fling.power * 0.35),
        Vector3.new(Fling.power, Fling.power, Fling.power)
end

FlingModes.Network = function(tick)
    return CFrame.new(0, (tick % 3 == 0) and 2.5 or -1.5, 0),
        Vector3.new(0, Fling.power, 0), Vector3.new(0, Fling.power, 0)
end

local function ResolveAnchor()
    local tp = Fling.targetPlayer
    if not tp then return nil end
    local root = GetFlingAnchor(tp.Character)
    if root then Fling.anchor = root end
    local a = Fling.anchor
    if a and a.Parent then return a end
    return nil
end

local function FlingPreStep()
    if not Fling.active or Fling.launched then return end
    local char, hRoot = GetCharacter()
    if not char or not hRoot then return end
    local anchor = ResolveAnchor()
    if not anchor then return end

    Fling.tick += 1
    local off, lin, ang = FlingModes[Fling.mode](Fling.tick)
    Fling.offsets, Fling.lin, Fling.ang = off, lin, ang

    hRoot.CFrame = anchor.CFrame * off
    ApplyVel(hRoot, lin, ang)

    if Fling.mode == "Weld" and not Fling.weld then
        local w = Instance.new("WeldConstraint")
        w.Name = "FlingWeld"
        w.Part0 = hRoot
        w.Part1 = anchor
        w.Parent = hRoot
        Fling.weld = w
    end
end

local function FlingPostStep()
    if not Fling.active then return end
    local char, hRoot = GetCharacter()
    if not char or not hRoot then return end
    local anchor = ResolveAnchor()
    if not anchor then return end

    if Fling.launched then
        local hold = Fling.returnCF or hRoot.CFrame
        hRoot.CFrame = hold
        hRoot.AssemblyLinearVelocity = Vector3.zero
        hRoot.AssemblyAngularVelocity = Vector3.zero
    else
        hRoot.CFrame = anchor.CFrame * Fling.offsets
        -- hand the whole ejection impulse to them, keep none of it
        hRoot.AssemblyLinearVelocity = Vector3.zero
        hRoot.AssemblyAngularVelocity = Vector3.zero

        if anchor.AssemblyLinearVelocity.Magnitude > 220 then
            Fling.fastFrames += 1
        else
            Fling.fastFrames = 0
        end
        if Fling.fastFrames >= 3 then
            Fling.launched = true
        end
    end

    TouchKnifeWith(char, anchor)
end

local function EndFling(silent)
    if not Fling.active then return end
    Fling.active = false
    Fling.token += 1

    if Fling.pre then Fling.pre:Disconnect() Fling.pre = nil end
    if Fling.post then Fling.post:Disconnect() Fling.post = nil end
    if Fling.weld and Fling.weld.Parent then Fling.weld:Destroy() end
    Fling.weld = nil
    if Fling.bv and Fling.bv.Parent then Fling.bv:Destroy() end
    Fling.bv = nil
    if Fling.bav and Fling.bav.Parent then Fling.bav:Destroy() end
    Fling.bav = nil

    local char, hRoot, hum = GetCharacter()
    if char then SetFlingCollision(char, hRoot, false) end
    if hRoot and hRoot.Parent then
        hRoot.AssemblyLinearVelocity = Vector3.zero
        hRoot.AssemblyAngularVelocity = Vector3.zero
    end

    if hum then
        pcall(function()
            hum.PlatformStand = false
            if Fling.savedHipHeight ~= nil then hum.HipHeight = Fling.savedHipHeight end
            hum.AutoRotate = Fling.savedAutoRotate
            hum:SetStateEnabled(Enum.HumanoidStateType.Climbing, true)
            hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
            hum:SetStateEnabled(Enum.HumanoidStateType.Seated, true)
            hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, true)
            hum:ChangeState(Enum.HumanoidStateType.GettingUp)
        end)
    end

    -- land on the floor, never in orbit
    if hRoot and hRoot.Parent then
        local base = Fling.returnCF
        if not FlingReturnHome then base = hRoot.CFrame end
        local dest = base
        if base then
            local ok, grounded = pcall(GroundCF, base)
            if ok and grounded then dest = grounded end
        end
        if dest then
            local deadline = os.clock() + 1.5
            repeat
                if not hRoot.Parent then break end
                hRoot.CFrame = dest
                if char and char.Parent then pcall(function() char:PivotTo(dest) end) end
                hRoot.AssemblyLinearVelocity = Vector3.zero
                hRoot.AssemblyAngularVelocity = Vector3.zero
                if InvisibilityEnabled then
                    InvisLastMapCFrame = dest
                    InvisLastMapVelocity = Vector3.zero
                end
                task.wait()
            until (hRoot.Position - dest.Position).Magnitude < 6 or os.clock() > deadline
        end
    end

    if hum then
        pcall(function() hum:ChangeState(Enum.HumanoidStateType.GettingUp) end)
        if not SpectateConnection then
            Workspace.CurrentCamera.CameraSubject = (InvisibilityEnabled and InvisOutlineHumanoid) or hum
        end
    end

    Workspace.FallenPartsDestroyHeight = Fling.savedFallen

    Fling.anchor = nil
    Fling.targetPlayer = nil
    Fling.launched = false
    Fling.fastFrames = 0
    Fling.offsets = CFrame.new()
    Fling.lin = Vector3.zero
    Fling.ang = Vector3.zero
    IsFlinging = false
    FlingSession = nil

    if not silent then
        Rayfield:Notify({ Title = "Fling", Content = "Fling finished.", Duration = 1.5, Image = "check" })
    end
end

local function DoFling(targetPlayer, method, power, duration, silent)
    if Fling.active or IsFlinging then return false end
    if not targetPlayer or targetPlayer == LocalPlayer or targetPlayer.Name == LocalPlayer.Name then return false end

    local char, hRoot, hum = GetCharacter()
    if not char or not hRoot or not hum then
        Rayfield:Notify({ Title = "Fling", Content = "Character not ready!", Duration = 2, Image = "x" })
        return false
    end

    local initialAnchor = GetFlingAnchor(targetPlayer.Character)
    if not initialAnchor then
        Rayfield:Notify({ Title = "Fling", Content = (targetPlayer.Name or "Target") .. " cannot be flung right now.", Duration = 2, Image = "x" })
        return false
    end

    method = method or FlingMethod
    if not FlingMethodSet[method] then method = "Classic" end
    power = math.clamp(tonumber(power) or FlingPower, 10000, 1000000)
    duration = math.clamp(tonumber(duration) or FlingDuration, 0.4, 15)

    Fling.token += 1
    local token = Fling.token

    Fling.active = true
    IsFlinging = true
    FlingSession = true
    Fling.mode = method
    Fling.power = power
    Fling.targetPlayer = targetPlayer
    Fling.anchor = initialAnchor
    Fling.tick = 0
    Fling.launched = false
    Fling.fastFrames = 0
    Fling.returnCF = hRoot.CFrame
    Fling.savedFallen = Workspace.FallenPartsDestroyHeight

    -- knife must be in hand or the pin never registers as a kill
    local knife = char:FindFirstChild("Knife") or (LocalPlayer.Backpack and LocalPlayer.Backpack:FindFirstChild("Knife"))
    if knife then
        if knife.Parent ~= char then knife.Parent = char end
        pcall(function() knife:Activate() end)
    end

    if method == "Velocity" or method == "Network" then
        local bv = Instance.new("BodyVelocity")
        bv.Name = "FlingBV"
        bv.MaxForce = Vector3.new(9e9, 9e9, 9e9)
        bv.Velocity = Vector3.zero
        bv.Parent = hRoot
        Fling.bv = bv
    end
    if method == "Angular" then
        local bav = Instance.new("BodyAngularVelocity")
        bav.Name = "FlingBAV"
        bav.MaxTorque = Vector3.new(9e9, 9e9, 9e9)
        bav.AngularVelocity = Vector3.zero
        bav.Parent = hRoot
        Fling.bav = bav
    end

    Workspace.FallenPartsDestroyHeight = -1e9
    SetFlingCollision(char, hRoot, true)
    EnterFlingState(hum)

    if not SpectateConnection and not InvisibilityEnabled then
        Workspace.CurrentCamera.CameraSubject = initialAnchor
    end

    Fling.pre = RunService.Stepped:Connect(FlingPreStep)
    Fling.post = RunService.Heartbeat:Connect(FlingPostStep)

    -- driver: verification, escalation, deadline. Never blocks the caller.
    task.spawn(function()
        local startPos = initialAnchor.Position
        local attempts = 0
        local passEnd = os.clock() + duration

        while Fling.active and token == Fling.token do
            if not GetCharacter() then break end
            local anchor = ResolveAnchor()
            if not anchor then break end
            local tChar = targetPlayer.Character
            local tHum = tChar and tChar:FindFirstChildOfClass("Humanoid")
            if not tHum then break end

            if os.clock() >= passEnd then
                local moved = (anchor.Position - startPos).Magnitude
                if moved > 40 or tHum.Health <= 0 then break end
                attempts += 1
                if attempts > 3 then break end
                Fling.power = math.min(Fling.power * 2, 1000000)
                Fling.launched = false
                Fling.fastFrames = 0
                Fling.tick = 0
                startPos = anchor.Position
                passEnd = os.clock() + math.min(duration * 1.5, 6)
            end

            task.wait(0.1)
        end

        if token ~= Fling.token then return end
        EndFling(silent)
    end)

    task.delay(duration * 5 + 8, function()
        if token == Fling.token and Fling.active then EndFling(true) end
    end)

    return true
end

local function FlingTargetModel(targetPlayer, methodOverride, powerOverride, durationOverride)
    return DoFling(targetPlayer, methodOverride, powerOverride, durationOverride)
end

local function StopFling(silent)
    if Fling.active then
        EndFling(silent)
    else
        local char, hRoot = GetCharacter()
        if char then SetFlingCollision(char, hRoot, false) end
        if hRoot and hRoot.Parent then ZeroAssembly(char) end
    end
end

-- ---------------------------------------------------------------
-- FEATURES
-- ---------------------------------------------------------------

local function FlingAllPlayers()
    local list = GetOtherPlayersList(true)
    if #list == 0 then
        Rayfield:Notify({ Title = "Fling All", Content = "No players to fling!", Duration = 3, Image = "x" })
        return
    end
    Rayfield:Notify({ Title = "Fling All", Content = "Flinging " .. #list .. " player(s), one at a time.", Duration = 3, Image = "skull" })
    task.spawn(function()
        for _, plr in pairs(list) do
            if plr.Character and plr.Character:FindFirstChild("HumanoidRootPart") then
                DoFling(plr, FlingMethod, FlingPower, FlingDuration)
                while Fling.active do task.wait(0.1) end
            end
            task.wait(0.1)
        end
    end)
end

local function FlingNearestPlayer()
    local char, hrp = GetCharacter()
    if not hrp then return end
    local myPos = (InvisibilityEnabled and InvisLastMapCFrame) and InvisLastMapCFrame.Position or hrp.Position
    local best, bestDist = nil, math.huge
    for _, plr in pairs(GetOtherPlayersList(true)) do
        local tHrp = plr.Character.HumanoidRootPart
        local d = (tHrp.Position - myPos).Magnitude
        if d < bestDist then best, bestDist = plr, d end
    end
    if best then
        Rayfield:Notify({ Title = "Fling", Content = "Flung nearest: " .. best.Name .. " (" .. math.floor(bestDist) .. "m)", Duration = 3, Image = "skull" })
        task.spawn(function() DoFling(best) end)
    else
        Rayfield:Notify({ Title = "Fling", Content = "No players found!", Duration = 3, Image = "x" })
    end
end

local function StartFlingLoop()
    if FlingLoopThread then
        pcall(function() task.cancel(FlingLoopThread) end)
        FlingLoopThread = nil
    end
    FlingLoopThread = task.spawn(function()
        while FlingLoopEnabled do
            if FlingLoopTargetName ~= "" and FlingLoopTargetName ~= "All Players" then
                local t = Players:FindFirstChild(FlingLoopTargetName)
                if t and t.Character and t.Character:FindFirstChild("HumanoidRootPart") then
                    DoFling(t, FlingMethod, FlingPower, FlingLoopInterval)
                    while Fling.active and FlingLoopEnabled do task.wait(0.1) end
                end
            else
                for _, plr in pairs(GetOtherPlayersList(true)) do
                    if not FlingLoopEnabled then break end
                    DoFling(plr, FlingMethod, FlingPower, FlingLoopInterval)
                    while Fling.active and FlingLoopEnabled do task.wait(0.1) end
                end
            end
            task.wait(0.05)
        end
    end)
end

local function StopFlingLoop()
    FlingLoopEnabled = false
    if FlingLoopThread then
        pcall(function() task.cancel(FlingLoopThread) end)
        FlingLoopThread = nil
    end
end

local function ForceStopFling()
    StopFlingLoop()
    StopFling(true)
    Rayfield:Notify({ Title = "Fling", Content = "Force stopped fling & reset character!", Duration = 3, Image = "check" })
end

-- Click Fling Tool
local function ClearClickFlingHighlights()
    for _, hl in pairs(ClickFlingHighlights) do
        if hl and hl.Parent then hl:Destroy() end
    end
    ClickFlingHighlights = {}
end

local function StartClickFling()
    if ClickFlingConnection then ClickFlingConnection:Disconnect() ClickFlingConnection = nil end
    ClearClickFlingHighlights()

    local char = LocalPlayer.Character
    if not char then return end

    local tool = char:FindFirstChild("MM2_FlingTool")
    if not tool then
        tool = Instance.new("Tool")
        tool.Name = "MM2_FlingTool"
        tool.RequiresHandle = false
        tool.CanBeDropped = false
        tool.Parent = char
    end
    ClickFlingTool = tool

    for _, plr in pairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and plr.Character then
            local hl = Instance.new("Highlight")
            hl.Name = "MM2_ClickFlingHL"
            hl.FillColor = Color3.fromRGB(255, 80, 80)
            hl.OutlineColor = Color3.fromRGB(255, 255, 255)
            hl.FillTransparency = 0.6
            hl.OutlineTransparency = 0
            hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            hl.Adornee = plr.Character
            hl.Parent = plr.Character
            ClickFlingHighlights[plr] = hl
        end
    end

    ClickFlingConnection = tool.Activated:Connect(function()
        local char2 = LocalPlayer.Character
        if not char2 then return end
        local mouse = LocalPlayer:GetMouse()
        local unitRay = Workspace.CurrentCamera:ScreenPointToRay(mouse.X, mouse.Y)
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = { char2 }
        local result = Workspace:Raycast(unitRay.Origin, unitRay.Direction * 2000, params)

        local targetPlr = nil
        if result and result.Instance then
            local model = result.Instance:FindFirstAncestorOfClass("Model")
            targetPlr = model and Players:GetPlayerFromCharacter(model)
        end

        if targetPlr and targetPlr ~= LocalPlayer then
            task.spawn(function() DoFling(targetPlr) end)
        else
            Rayfield:Notify({ Title = "Click Fling", Content = "No player under cursor!", Duration = 2, Image = "x" })
        end
    end)
end

local function StopClickFling()
    if ClickFlingConnection then ClickFlingConnection:Disconnect() ClickFlingConnection = nil end
    ClearClickFlingHighlights()
    local char = LocalPlayer.Character
    if char then
        local tool = char:FindFirstChild("MM2_FlingTool") or (LocalPlayer.Backpack and LocalPlayer.Backpack:FindFirstChild("MM2_FlingTool"))
        if tool then tool:Destroy() end
    end
    ClickFlingTool = nil
end

local function StartTouchFling()
    if TouchFlingConnection then TouchFlingConnection:Disconnect() end
    TouchFlingConnection = RunService.Heartbeat:Connect(function()
        if not TouchFlingEnabled or IsFlinging then return end
        if os.clock() < NextTouchFling then return end
        local char, hrp = GetCharacter()
        if not hrp then return end
        local myPos = (InvisibilityEnabled and InvisLastMapCFrame) and InvisLastMapCFrame.Position or hrp.Position
        for _, plr in pairs(GetOtherPlayersList(true)) do
            local tHrp = plr.Character.HumanoidRootPart
            if tHrp and (myPos - tHrp.Position).Magnitude <= 5 then
                NextTouchFling = os.clock() + TouchFlingCooldown
                task.spawn(function() DoFling(plr, FlingMethod, FlingPower, math.min(FlingDuration, 1)) end)
                break
            end
        end
    end)
end

local function StartAntiFling()
    if AntiFlingConnection then AntiFlingConnection:Disconnect() end
    AntiFlingConnection = RunService.Heartbeat:Connect(function()
        if not AntiFlingEnabled then return end
        if FlyEnabled or IsFlinging then return end
        local char, hrp = GetCharacter()
        if not hrp then return end
        if hrp.AssemblyLinearVelocity.Magnitude > AntiFlingThreshold then
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.AssemblyAngularVelocity = Vector3.zero
            if InvisibilityEnabled and InvisLastMapCFrame then
                hrp.CFrame = InvisLastMapCFrame
            end
        end
    end)
end

local function SetCharacterBoost(enabled)
    local char = LocalPlayer.Character
    if not char then return end
    for _, part in pairs(char:GetDescendants()) do
        if part:IsA("BasePart") then
            if enabled then
                part.CustomPhysicalProperties = PhysicalProperties.new(2, 0.7, 0.5, 1, 100)
            else
                part.CustomPhysicalProperties = nil
            end
        end
    end
end

-- ---------------------------------------------------------------

local function KillMurdererAnywhere()
    UpdateRoles()
    if not Roles.Murderer or not Roles.Murderer.Character then
        Rayfield:Notify({ Title = "Error", Content = "No Murderer found in server!", Duration = 3, Image = "x" })
        return
    end
    task.spawn(function()
        if DoFling(Roles.Murderer) then
            Rayfield:Notify({ Title = "Murderer Eliminated", Content = "Fling-killed Murderer from distance!", Duration = 3, Image = "skull" })
        end
    end)
end

local function KillSheriffAnywhere()
    UpdateRoles()
    local targetSheriff = Roles.Sheriff or Roles.Hero
    if not targetSheriff or not targetSheriff.Character then
        Rayfield:Notify({ Title = "Error", Content = "No Sheriff/Hero found in server!", Duration = 3, Image = "x" })
        return
    end
    task.spawn(function()
        if DoFling(targetSheriff) then
            Rayfield:Notify({ Title = "Sheriff Eliminated", Content = "Fling-killed Sheriff from distance!", Duration = 3, Image = "skull" })
        end
    end)
end

RunService.Heartbeat:Connect(function()
    if not KillAuraEnabled then return end
    local char, hrp = GetCharacter()
    if not char or not hrp then return end
    local myPos = (InvisibilityEnabled and InvisLastMapCFrame) and InvisLastMapCFrame.Position or hrp.Position
    
    for _, player in pairs(Players:GetPlayers()) do
        if player ~= LocalPlayer and player.Character then
            local targetHrp = player.Character:FindFirstChild("HumanoidRootPart")
            local targetHum = player.Character:FindFirstChild("Humanoid")
            
            if targetHrp and targetHum and targetHum.Health > 0 then
                local dist = (myPos - targetHrp.Position).Magnitude
                if dist <= KillAuraRange then
                    TriggerKnifeAttack(player.Character)
                end
            end
        end
    end
end)

-- ==================== AIMBOT (REBUILT) ====================

local function GetGunTool()
    local char = LocalPlayer.Character
    if not char then return nil end
    local gun = char:FindFirstChild("Gun")
    if not gun then
        gun = LocalPlayer.Backpack:FindFirstChild("Gun")
        if gun then gun.Parent = char end
    end
    return gun
end

local function GetAimbotTarget()
    UpdateRoles()
    local _, hrp = GetCharacter()
    if not hrp then return nil end
    local myPos = (InvisibilityEnabled and InvisLastMapCFrame) and InvisLastMapCFrame.Position or hrp.Position

    local candidates = {}
    if AimbotTargetMode == "Murderer" then
        if Roles.Murderer then table.insert(candidates, Roles.Murderer) end
    elseif AimbotTargetMode == "Sheriff" then
        local s = Roles.Sheriff or Roles.Hero
        if s then table.insert(candidates, s) end
    else
        for _, plr in pairs(Players:GetPlayers()) do
            if plr ~= LocalPlayer then table.insert(candidates, plr) end
        end
    end

    local best, bestDist = nil, AimbotRange
    for _, plr in pairs(candidates) do
        if plr ~= LocalPlayer and plr.Character then
            local th = plr.Character:FindFirstChild("HumanoidRootPart")
            local hh = plr.Character:FindFirstChild("Humanoid")
            if th and hh and hh.Health > 0 then
                local d = (th.Position - myPos).Magnitude
                if d <= bestDist then
                    best, bestDist = plr, d
                end
            end
        end
    end
    return best
end

local function GetAimPosition()
    local _, hrp = GetCharacter()
    if not hrp then return nil end
    local myPos = (InvisibilityEnabled and InvisLastMapCFrame) and InvisLastMapCFrame.Position or hrp.Position
    local target = GetAimbotTarget()
    if not target or not target.Character then return nil end
    local th = target.Character:FindFirstChild("HumanoidRootPart")
    local hh = target.Character:FindFirstChild("Humanoid")
    if not th or not hh or hh.Health <= 0 then return nil end

    local bulletSpeed = 250
    local timeToHit = (th.Position - myPos).Magnitude / bulletSpeed
    return th.Position + (th.Velocity * timeToHit)
end

local function AimbotAim()
    local aimPos = GetAimPosition()
    if not aimPos then return nil end
    local _, hrp = GetCharacter()
    if not hrp then return nil end

    if AimbotLockCamera then
        Workspace.CurrentCamera.CFrame = CFrame.new(Workspace.CurrentCamera.CFrame.Position, aimPos)
    end
    if InvisibilityEnabled and InvisLastMapCFrame then
        local pos = InvisLastMapCFrame.Position
        InvisLastMapCFrame = CFrame.new(pos, Vector3.new(aimPos.X, pos.Y, aimPos.Z))
        hrp.CFrame = InvisLastMapCFrame
    else
        hrp.CFrame = CFrame.new(hrp.Position, Vector3.new(aimPos.X, hrp.Position.Y, aimPos.Z))
    end
    return aimPos
end

local function AimbotFire()
    local aimPos = AimbotAim()
    if not aimPos then
        Rayfield:Notify({ Title = "Aimbot", Content = "No target found!", Duration = 2.5, Image = "x" })
        return
    end

    local gun = GetGunTool()
    if not gun then
        Rayfield:Notify({ Title = "Aimbot", Content = "You do not have the Gun!", Duration = 2.5, Image = "x" })
        return
    end

    local shootRemote = gun:FindFirstChild("ShootGun") or ReplicatedStorage:FindFirstChild("ShootGun", true)
    if shootRemote and shootRemote:IsA("RemoteEvent") then
        pcall(function() shootRemote:FireServer(aimPos) end)
    end
    pcall(function() gun:Activate() end)

    AimbotLastShot = os.clock()
end

local function StartAimbotLoop()
    if AimbotConnection then AimbotConnection:Disconnect() end
    AimbotConnection = RunService.RenderStepped:Connect(function()
        if not AimbotEnabled then return end
        if AimbotLockCamera then AimbotAim() end
        if AimbotAutoFire and (os.clock() - AimbotLastShot >= AimbotCooldown) then
            AimbotFire()
        end
    end)
end

local function StopAimbotLoop()
    if AimbotConnection then
        AimbotConnection:Disconnect()
        AimbotConnection = nil
    end
end

-- ==================== SPECTATE ====================

local function FlingPlayer(targetName)
    local target = Players:FindFirstChild(targetName)
    if not target then
        Rayfield:Notify({ Title = "Error", Content = "Target player missing!", Duration = 3, Image = "x" })
        return
    end
    task.spawn(function() DoFling(target) end)
end

local function SpectatePlayer(targetName)
    local target = Players:FindFirstChild(targetName)
    if not target or not target.Character or not target.Character:FindFirstChild("Humanoid") then
        Rayfield:Notify({ Title = "Error", Content = "Cannot spectate player!", Duration = 3, Image = "x" })
        return
    end

    if SpectateConnection then SpectateConnection:Disconnect() end

    local cam = Workspace.CurrentCamera
    cam.CameraType = Enum.CameraType.Custom

    SpectateConnection = RunService.RenderStepped:Connect(function()
        if target and target.Character and target.Character:FindFirstChild("Humanoid") then
            cam.CameraSubject = target.Character.Humanoid
        else
            if SpectateConnection then SpectateConnection:Disconnect() end
            local _, _, hum = GetCharacter()
            if hum then cam.CameraSubject = hum end
        end
    end)

    Rayfield:Notify({ Title = "Spectating", Content = "Now spectating " .. targetName, Duration = 3, Image = "eye" })
end

local function StopSpectating()
    if SpectateConnection then
        SpectateConnection:Disconnect()
        SpectateConnection = nil
    end
    local char, hrp, hum = GetCharacter()
    if hum then
        Workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
        if InvisibilityEnabled and InvisOutlineHumanoid then
            Workspace.CurrentCamera.CameraSubject = InvisOutlineHumanoid
        else
            Workspace.CurrentCamera.CameraSubject = hum
        end
        Rayfield:Notify({ Title = "Spectate Stopped", Content = "Camera reset to local character.", Duration = 3, Image = "check" })
    end
end

-- ==================== ESP ====================
local function CreateESP(player)
    if player == LocalPlayer then return end
    
    local roleText = "Innocent"
    local roleColor = Color3.fromRGB(0, 255, 0)
    
    if Roles.Murderer == player then
        roleText = "Murderer"
        roleColor = Color3.fromRGB(255, 0, 0)
    elseif Roles.Sheriff == player then
        roleText = "Sheriff"
        roleColor = Color3.fromRGB(0, 100, 255)
    elseif Roles.Hero == player then
        roleText = "Hero"
        roleColor = Color3.fromRGB(255, 215, 0)
    end
    
    local billboard = Instance.new("BillboardGui")
    billboard.Name = player.Name .. "_ESP"
    billboard.AlwaysOnTop = true
    billboard.Size = UDim2.new(0, 150, 0, 50)
    billboard.StudsOffset = Vector3.new(0, 2.5, 0)
    
    local roleLabel = Instance.new("TextLabel")
    roleLabel.Name = "RoleLabel"
    roleLabel.Parent = billboard
    roleLabel.BackgroundTransparency = 1
    roleLabel.Size = UDim2.new(1, 0, 0.5, 0)
    roleLabel.Text = roleText
    roleLabel.TextColor3 = roleColor
    roleLabel.TextStrokeTransparency = 0
    roleLabel.TextSize = 14
    roleLabel.Font = Enum.Font.GothamBold
    
    local nameLabel = Instance.new("TextLabel")
    nameLabel.Name = "NameLabel"
    nameLabel.Parent = billboard
    nameLabel.BackgroundTransparency = 1
    nameLabel.Size = UDim2.new(1, 0, 0.5, 0)
    nameLabel.Position = UDim2.new(0, 0, 0.5, 0)
    nameLabel.Text = player.Name .. " [0m]"
    nameLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
    nameLabel.TextStrokeTransparency = 0
    nameLabel.TextSize = 12
    nameLabel.Font = Enum.Font.Gotham
    
    local box = Instance.new("BoxHandleAdornment")
    box.Name = player.Name .. "_Box"
    box.Size = Vector3.new(4, 5, 4)
    box.Color3 = roleColor
    box.AlwaysOnTop = true
    box.ZIndex = 5
    box.Transparency = 0.6
    
    return billboard, box
end

local function UpdateESP()
    for _, v in pairs(ESPfolder:GetChildren()) do
        v:Destroy()
    end
    
    if not ESPenabled then return end
    
    UpdateRoles()
    
    for _, player in pairs(Players:GetPlayers()) do
        if player ~= LocalPlayer and player.Character then
            local hrp = player.Character:FindFirstChild("HumanoidRootPart")
            if hrp then
                local billboard, box = CreateESP(player)
                if billboard and box then
                    billboard.Parent = ESPfolder
                    billboard.Adornee = hrp
                    box.Parent = ESPfolder
                    box.Adornee = hrp
                    
                    task.spawn(function()
                        while billboard.Parent and player.Character and player.Character:FindFirstChild("HumanoidRootPart") do
                            local dist = GetDistance(player.Character.HumanoidRootPart.Position)
                            local nameLabel = billboard:FindFirstChild("NameLabel")
                            if nameLabel then
                                nameLabel.Text = player.Name .. " [" .. dist .. "m]"
                            end
                            task.wait(0.2)
                        end
                    end)
                end
            end
        end
    end
end

local function UpdateItemESP()
    for _, v in pairs(ESPfolder:GetChildren()) do
        if v.Name:match("Item_") then
            v:Destroy()
        end
    end
    
    if not ItemESPenabled then return end
    
    for _, item in pairs(Workspace:GetDescendants()) do
        if item:IsA("BasePart") and (item.Name == "GunDrop" or item.Name == "DroppedGun" or item.Name == "Gun") then
            local billboard = Instance.new("BillboardGui")
            billboard.Name = "Item_Gun"
            billboard.AlwaysOnTop = true
            billboard.Size = UDim2.new(0, 120, 0, 35)
            billboard.StudsOffset = Vector3.new(0, 1.5, 0)
            billboard.Parent = ESPfolder
            billboard.Adornee = item
            
            local label = Instance.new("TextLabel")
            label.Parent = billboard
            label.BackgroundTransparency = 1
            label.Size = UDim2.new(1, 0, 1, 0)
            label.Text = "🔫 GUN [0m]"
            label.TextColor3 = Color3.fromRGB(0, 255, 255)
            label.TextStrokeTransparency = 0
            label.TextSize = 12
            label.Font = Enum.Font.GothamBold
            
            task.spawn(function()
                while billboard.Parent and item.Parent do
                    local dist = GetDistance(item.Position)
                    label.Text = "🔫 GUN [" .. dist .. "m]"
                    task.wait(0.2)
                end
            end)
        end
    end
end

-- ==================== X-RAY ====================
local XRayTransparency = 0.8
local XRaySaved = {}
local XRayAddedConnection = nil
local XRayHighlightConnections = {}
local XRayHighlights = {}

local function XRayIsCharacterPart(part)
    local model = part:FindFirstAncestorOfClass("Model")
    if model and model.Name == "MM2_AvatarOutline" then return true end
    return model ~= nil and Players:GetPlayerFromCharacter(model) ~= nil
end

local function XRayApplyPart(part)
    if not XRayEnabled then return end
    if not part:IsA("BasePart") then return end
    if XRayIsCharacterPart(part) then return end
    if XRaySaved[part] == nil then
        XRaySaved[part] = part.Transparency
    end
    part.Transparency = XRayTransparency
end

local function XRayAddHighlight(character)
    if not character or XRayHighlights[character] then return end
    local highlight = Instance.new("Highlight")
    highlight.Name = "MM2_XRayHighlight"
    highlight.FillColor = Color3.fromRGB(0, 255, 130)
    highlight.OutlineColor = Color3.fromRGB(255, 255, 255)
    highlight.FillTransparency = 0.6
    highlight.OutlineTransparency = 0
    highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    highlight.Adornee = character
    highlight.Parent = character
    XRayHighlights[character] = highlight
end

local function XRayHookPlayer(player)
    if player == LocalPlayer then return end
    if XRayHighlightConnections[player] then return end
    local connection = player.CharacterAdded:Connect(function(character)
        if XRayEnabled then
            task.wait(0.2)
            XRayAddHighlight(character)
        end
    end)
    XRayHighlightConnections[player] = connection
end

local function EnableXRay()
    XRayEnabled = true
    for _, obj in pairs(Workspace:GetDescendants()) do
        if obj:IsA("BasePart") then
            XRayApplyPart(obj)
        end
    end
    for _, player in pairs(Players:GetPlayers()) do
        if player ~= LocalPlayer and player.Character then
            XRayAddHighlight(player.Character)
        end
        XRayHookPlayer(player)
    end
    if XRayAddedConnection then XRayAddedConnection:Disconnect() end
    XRayAddedConnection = Workspace.DescendantAdded:Connect(function(obj)
        if obj:IsA("BasePart") then
            task.defer(function() XRayApplyPart(obj) end)
        end
    end)
end

local function DisableXRay()
    XRayEnabled = false
    if XRayAddedConnection then XRayAddedConnection:Disconnect() XRayAddedConnection = nil end
    for _, connection in pairs(XRayHighlightConnections) do
        connection:Disconnect()
    end
    XRayHighlightConnections = {}
    for _, highlight in pairs(XRayHighlights) do
        if highlight and highlight.Parent then
            highlight:Destroy()
        end
    end
    XRayHighlights = {}
    for part, transparency in pairs(XRaySaved) do
        if part and part.Parent then
            part.Transparency = transparency
        end
    end
    XRaySaved = {}
end

Players.PlayerAdded:Connect(function(player)
    if XRayEnabled then
        XRayHookPlayer(player)
    end
end)

-- ==================== FLY ====================
local function StopFly()
    FlyEnabled = false
    if FlyConnection then FlyConnection:Disconnect() FlyConnection = nil end
    if FlyBodyGyro then FlyBodyGyro:Destroy() FlyBodyGyro = nil end
    if FlyBodyVelocity then FlyBodyVelocity:Destroy() FlyBodyVelocity = nil end
end

local function StartFly()
    if FlyEnabled then return end
    local char, hrp = GetCharacter()
    if not hrp then
        Rayfield:Notify({ Title = "Error", Content = "Character not ready!", Duration = 3, Image = "x" })
        return
    end
    
    FlyEnabled = true
    
    FlyBodyGyro = Instance.new("BodyGyro")
    FlyBodyGyro.P = 9e4
    FlyBodyGyro.MaxTorque = Vector3.new(9e9, 9e9, 9e9)
    FlyBodyGyro.CFrame = hrp.CFrame
    FlyBodyGyro.Parent = hrp
    
    FlyBodyVelocity = Instance.new("BodyVelocity")
    FlyBodyVelocity.Velocity = Vector3.new(0, 0, 0)
    FlyBodyVelocity.MaxForce = Vector3.new(9e9, 9e9, 9e9)
    FlyBodyVelocity.Parent = hrp
    
    FlyConnection = RunService.RenderStepped:Connect(function()
        if not FlyEnabled then return end
        local camera = Workspace.CurrentCamera
        local moveDir = Vector3.new(0, 0, 0)
        if UserInputService:IsKeyDown(Enum.KeyCode.W) then moveDir = moveDir + camera.CFrame.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.S) then moveDir = moveDir - camera.CFrame.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.A) then moveDir = moveDir - camera.CFrame.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.D) then moveDir = moveDir + camera.CFrame.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.Space) then moveDir = moveDir + Vector3.new(0, 1, 0) end
        if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then moveDir = moveDir - Vector3.new(0, 1, 0) end
        
        FlyBodyVelocity.Velocity = moveDir * FlySpeed
        FlyBodyGyro.CFrame = camera.CFrame
    end)
end

-- Noclip
local NoclipConnection
local function EnableNoclip()
    NoclipConnection = RunService.Stepped:Connect(function()
        if not NoclipEnabled then return end
        if IsFlinging then return end
        local char = LocalPlayer.Character
        if char then
            for _, part in pairs(char:GetDescendants()) do
                if part:IsA("BasePart") then
                    part.CanCollide = false
                end
            end
        end
    end)
end

-- ==================== AUTO FEATURES ====================
local function GetCoins()
    local coins = {}
    for _, v in pairs(Workspace:GetDescendants()) do
        if (v.Name == "Coin" or v.Name == "Coin_Server") and v:IsA("BasePart") then
            table.insert(coins, v)
        end
    end
    return coins
end

local function AutoFarm()
    while AutoFarmEnabled do
        local coins = GetCoins()
        for _, coin in pairs(coins) do
            if not AutoFarmEnabled then break end
            if coin and coin.Parent then
                local char, hrp = GetCharacter()
                if hrp then
                    local tween = TweenService:Create(hrp, TweenInfo.new(AutoFarmSpeed), {CFrame = coin.CFrame + Vector3.new(0, 2, 0)})
                    tween:Play()
                    tween.Completed:Wait()
                    task.wait(0.1)
                end
            end
        end
        task.wait(0.5)
    end
end

local function AutoCollect()
    while AutoCollectEnabled do
        local char, hrp = GetCharacter()
        if hrp then
            local myPos = (InvisibilityEnabled and InvisLastMapCFrame) and InvisLastMapCFrame.Position or hrp.Position
            for _, coin in pairs(GetCoins()) do
                if coin and coin.Parent then
                    if (myPos - coin.Position).Magnitude < 15 then
                        hrp.CFrame = coin.CFrame
                        if InvisibilityEnabled then
                            InvisLastMapCFrame = coin.CFrame
                        end
                    end
                end
            end
        end
        task.wait(0.1)
    end
end

local function SetFullbright(enabled)
    if enabled then
        Lighting.Brightness = 10
        Lighting.GlobalShadows = false
        Lighting.Ambient = Color3.fromRGB(255, 255, 255)
        Lighting.OutdoorAmbient = Color3.fromRGB(255, 255, 255)
    else
        Lighting.Brightness = 2
        Lighting.GlobalShadows = true
        Lighting.Ambient = Color3.fromRGB(127, 127, 127)
        Lighting.OutdoorAmbient = Color3.fromRGB(127, 127, 127)
    end
end

-- ==================== UI ====================

-- MAIN TAB
MainTab:CreateSection("Character Mods")

MainTab:CreateToggle({
    Name = "Invisibility",
    CurrentValue = false,
    Flag = "InvisibilityToggle",
    Callback = function(Value)
        InvisibilityEnabled = Value
        if Value then
            EnableInvisibility()
            Rayfield:Notify({ Title = "Invisibility", Content = "Body parts moved far away! Avatar outline & immortality active.", Duration = 3, Image = "eye-off" })
        else
            DisableInvisibility()
            Rayfield:Notify({ Title = "Invisibility", Content = "Body parts restored to normal position!", Duration = 3, Image = "eye" })
        end
    end,
})

MainTab:CreateToggle({
    Name = "Fly",
    CurrentValue = false,
    Flag = "FlyToggle",
    Callback = function(Value)
        if Value then StartFly() else StopFly() end
    end,
})

MainTab:CreateSlider({
    Name = "Fly Speed",
    Range = {10, 200},
    Increment = 5,
    Suffix = " studs/s",
    CurrentValue = 50,
    Flag = "FlySpeedSlider",
    Callback = function(Value) FlySpeed = Value end,
})

MainTab:CreateToggle({
    Name = "Noclip",
    CurrentValue = false,
    Flag = "NoclipToggle",
    Callback = function(Value)
        NoclipEnabled = Value
        if Value then EnableNoclip() elseif NoclipConnection then NoclipConnection:Disconnect() end
    end,
})

MainTab:CreateSection("Speed & Jump")

MainTab:CreateToggle({
    Name = "Speed Hack",
    CurrentValue = false,
    Flag = "SpeedToggle",
    Callback = function(Value)
        SpeedEnabled = Value
        local _, _, hum = GetCharacter()
        if hum then hum.WalkSpeed = Value and WalkSpeed or 16 end
    end,
})

MainTab:CreateSlider({
    Name = "Walk Speed",
    Range = {16, 200},
    Increment = 5,
    Suffix = " studs/s",
    CurrentValue = 100,
    Flag = "WalkSpeedSlider",
    Callback = function(Value)
        WalkSpeed = Value
        local _, _, hum = GetCharacter()
        if hum and SpeedEnabled then hum.WalkSpeed = Value end
    end,
})

MainTab:CreateToggle({
    Name = "Jump Power",
    CurrentValue = false,
    Flag = "JumpToggle",
    Callback = function(Value)
        JumpEnabled = Value
        local _, _, hum = GetCharacter()
        if hum then hum.JumpPower = Value and JumpPower or 50 end
    end,
})

MainTab:CreateSlider({
    Name = "Jump Power",
    Range = {50, 200},
    Increment = 5,
    Suffix = " power",
    CurrentValue = 100,
    Flag = "JumpPowerSlider",
    Callback = function(Value)
        JumpPower = Value
        local _, _, hum = GetCharacter()
        if hum and JumpEnabled then hum.JumpPower = Value end
    end,
})

-- VISUAL TAB
VisualTab:CreateSection("Player ESP")

VisualTab:CreateToggle({
    Name = "Player ESP + Distance",
    CurrentValue = false,
    Flag = "ESPToggle",
    Callback = function(Value)
        ESPenabled = Value
        if Value then
            task.spawn(function()
                while ESPenabled do
                    UpdateESP()
                    task.wait(1)
                end
            end)
        else
            for _, v in pairs(ESPfolder:GetChildren()) do v:Destroy() end
        end
    end,
})

VisualTab:CreateParagraph({
    Title = "ESP Layout",
    Content = "🔴 Murderer\n🔵 Sheriff\n🟢 Innocent\n\nName + Distance below"
})

VisualTab:CreateToggle({
    Name = "Item ESP (Gun Drops)",
    CurrentValue = false,
    Flag = "ItemESPToggle",
    Callback = function(Value)
        ItemESPenabled = Value
        if Value then
            task.spawn(function()
                while ItemESPenabled do
                    UpdateItemESP()
                    task.wait(1)
                end
            end)
        else
            for _, v in pairs(ESPfolder:GetChildren()) do
                if v.Name:match("Item_") then v:Destroy() end
            end
        end
    end,
})

VisualTab:CreateSection("X-Ray")

VisualTab:CreateToggle({
    Name = "X-Ray (See Through Walls)",
    CurrentValue = false,
    Flag = "XRayToggle",
    Callback = function(Value)
        if Value then
            EnableXRay()
            Rayfield:Notify({ Title = "X-Ray", Content = "X-Ray Enabled! Walls are see-through.", Duration = 3, Image = "eye" })
        else
            DisableXRay()
        end
    end,
})

VisualTab:CreateSlider({
    Name = "X-Ray Transparency",
    Range = {0.3, 0.95},
    Increment = 0.05,
    Suffix = "",
    CurrentValue = 0.8,
    Flag = "XRayTransparencySlider",
    Callback = function(Value)
        XRayTransparency = Value
        if XRayEnabled then
            for part in pairs(XRaySaved) do
                if part and part.Parent then
                    part.Transparency = Value
                end
            end
        end
    end,
})

VisualTab:CreateSection("World")

VisualTab:CreateToggle({
    Name = "Fullbright",
    CurrentValue = false,
    Flag = "FullbrightToggle",
    Callback = function(Value)
        FullbrightEnabled = Value
        SetFullbright(Value)
    end,
})

-- COMBAT TAB
CombatTab:CreateSection("Auto Features")

CombatTab:CreateToggle({
    Name = "Auto Farm Coins",
    CurrentValue = false,
    Flag = "AutoFarmToggle",
    Callback = function(Value)
        AutoFarmEnabled = Value
        if Value then task.spawn(AutoFarm) end
    end,
})

CombatTab:CreateSlider({
    Name = "Auto Farm Speed",
    Range = {0.1, 2},
    Increment = 0.1,
    Suffix = "s",
    CurrentValue = 0.5,
    Flag = "FarmSpeedSlider",
    Callback = function(Value) AutoFarmSpeed = Value end,
})

CombatTab:CreateToggle({
    Name = "Auto Collect",
    CurrentValue = false,
    Flag = "AutoCollectToggle",
    Callback = function(Value)
        AutoCollectEnabled = Value
        if Value then task.spawn(AutoCollect) end
    end,
})

CombatTab:CreateSection("Gun Features")

CombatTab:CreateToggle({
    Name = "Auto-Grab Dropped Gun",
    CurrentValue = false,
    Flag = "AutoGrabGunToggle",
    Callback = function(Value)
        AutoGrabGunEnabled = Value
        if Value then
            StartAutoGrabGun()
            Rayfield:Notify({ Title = "Auto Grab", Content = "Auto-grab dropped gun active!", Duration = 3, Image = "crosshair" })
        else
            StopAutoGrabGun()
        end
    end,
})

CombatTab:CreateToggle({
    Name = "  ↳ Only grab when unarmed",
    CurrentValue = true,
    Flag = "AutoGrabUnarmedToggle",
    Callback = function(Value) AutoGrabOnlyIfUnarmed = Value end,
})

CombatTab:CreateButton({
    Name = "Instant Teleport to Dropped Gun",
    Callback = function()
        GrabGun()
    end,
})

CombatTab:CreateSection("Fling Combat")

CombatTab:CreateButton({
    Name = "Fling-Kill Murderer From Anywhere",
    Callback = function()
        KillMurdererAnywhere()
    end,
})

CombatTab:CreateButton({
    Name = "Fling-Kill Sheriff From Anywhere",
    Callback = function()
        KillSheriffAnywhere()
    end,
})

-- ==================== FLING UI ====================
CombatTab:CreateDropdown({
    Name = "Fling Method",
    Options = FlingMethods,
    CurrentOption = "Classic",
    Flag = "FlingMethodDropdown",
    Callback = function(Option)
        if typeof(Option) == "table" then
            FlingMethod = Option[1] or "Classic"
        else
            FlingMethod = Option or "Classic"
        end
        if not FlingMethodSet[FlingMethod] then FlingMethod = "Classic" end
    end,
})

CombatTab:CreateParagraph({
    Title = "Fling Methods",
    Content = "CFrame: pure positional jitter, most reliable vs any state.\nClassic: alternating vertical pin, strong overall.\nOrbit: circles the target, breaks tracking.\nVelocity: straight diagonal shove, no spin.\nAngular: spin-only, good vs grounded targets.\nWeld: constraint-driven, stickiest.\nNetwork: fewest writes, best on high ping.\n\nYou are never launched - your velocity is wiped every frame."
})

CombatTab:CreateSlider({
    Name = "Fling Duration",
    Range = {0.5, 5},
    Increment = 0.1,
    Suffix = "s",
    CurrentValue = 2,
    Flag = "FlingDurationSlider",
    Callback = function(Value) FlingDuration = Value end,
})

CombatTab:CreateSlider({
    Name = "Fling Power",
    Range = {10000, 1000000},
    Increment = 5000,
    Suffix = "",
    CurrentValue = 100000,
    Flag = "FlingPowerSlider",
    Callback = function(Value) FlingPower = Value end,
})

CombatTab:CreateButton({
    Name = "Fling All Players",
    Callback = function()
        FlingAllPlayers()
    end,
})

CombatTab:CreateButton({
    Name = "Fling Nearest Player",
    Callback = function()
        FlingNearestPlayer()
    end,
})

local FlingTargetDropdown = CombatTab:CreateDropdown({
    Name = "Loop Fling Target",
    Options = {"All Players"},
    CurrentOption = "All Players",
    Flag = "FlingLoopTargetDropdown",
    Callback = function(Option)
        if typeof(Option) == "table" then
            FlingLoopTargetName = Option[1] or "All Players"
        else
            FlingLoopTargetName = Option or "All Players"
        end
    end,
})

task.spawn(function()
    while task.wait(2.5) do
        local names = {"All Players"}
        for _, p in pairs(Players:GetPlayers()) do
            if p ~= LocalPlayer then table.insert(names, p.Name) end
        end
        pcall(function() FlingTargetDropdown:Refresh(names) end)
    end
end)

CombatTab:CreateToggle({
    Name = "Loop Fling (continuous)",
    CurrentValue = false,
    Flag = "FlingLoopToggle",
    Callback = function(Value)
        FlingLoopEnabled = Value
        if Value then
            StartFlingLoop()
            Rayfield:Notify({ Title = "Loop Fling", Content = "Loop flinging: " .. FlingLoopTargetName, Duration = 3, Image = "refresh" })
        else
            StopFlingLoop()
        end
    end,
})

CombatTab:CreateToggle({
    Name = "Click Fling Tool (equip & click players)",
    CurrentValue = false,
    Flag = "ClickFlingToggle",
    Callback = function(Value)
        ClickFlingEnabled = Value
        if Value then
            StartClickFling()
            Rayfield:Notify({ Title = "Click Fling", Content = "Tool equipped! Click a player to fling them.", Duration = 4, Image = "mouse-pointer" })
        else
            StopClickFling()
        end
    end,
})

CombatTab:CreateToggle({
    Name = "Touch Fling (auto fling on contact)",
    CurrentValue = false,
    Flag = "TouchFlingToggle",
    Callback = function(Value)
        TouchFlingEnabled = Value
        if Value then
            StartTouchFling()
            Rayfield:Notify({ Title = "Touch Fling", Content = "Walk into players to fling them!", Duration = 3, Image = "move" })
        elseif TouchFlingConnection then
            TouchFlingConnection:Disconnect()
            TouchFlingConnection = nil
        end
    end,
})

CombatTab:CreateToggle({
    Name = "Anti-Fling (protect me)",
    CurrentValue = false,
    Flag = "AntiFlingToggle",
    Callback = function(Value)
        AntiFlingEnabled = Value
        if Value then
            StartAntiFling()
            Rayfield:Notify({ Title = "Anti-Fling", Content = "Anti-Fling protection active!", Duration = 3, Image = "shield" })
        elseif AntiFlingConnection then
            AntiFlingConnection:Disconnect()
            AntiFlingConnection = nil
        end
    end,
})

CombatTab:CreateSlider({
    Name = "Anti-Fling Threshold",
    Range = {100, 2000},
    Increment = 50,
    Suffix = "",
    CurrentValue = 300,
    Flag = "AntiFlingThresholdSlider",
    Callback = function(Value) AntiFlingThreshold = Value end,
})

CombatTab:CreateToggle({
    Name = "Character Boost (density)",
    CurrentValue = false,
    Flag = "CharacterBoostToggle",
    Callback = function(Value)
        CharacterBoostEnabled = Value
        SetCharacterBoost(Value)
    end,
})

CombatTab:CreateToggle({
    Name = "Return To Start After Fling",
    CurrentValue = false,
    Flag = "FlingReturnHomeToggle",
    Callback = function(Value) FlingReturnHome = Value end,
})

CombatTab:CreateButton({
    Name = "Force Stop Fling",
    Callback = function()
        ForceStopFling()
    end,
})
-- =======================================================

CombatTab:CreateToggle({
    Name = "Knife Kill Aura",
    CurrentValue = false,
    Flag = "KillAuraToggle",
    Callback = function(Value)
        KillAuraEnabled = Value
        if Value then
            Rayfield:Notify({ Title = "Kill Aura", Content = "Knife Kill Aura Active!", Duration = 3, Image = "sword" })
        end
    end,
})

CombatTab:CreateSlider({
    Name = "Kill Aura Range",
    Range = {5, 1000},
    Increment = 5,
    Suffix = " studs",
    CurrentValue = 1000,
    Flag = "KillAuraRangeSlider",
    Callback = function(Value)
        KillAuraRange = Value
    end,
})

CombatTab:CreateSection("Aimbot")

CombatTab:CreateToggle({
    Name = "Aimbot",
    CurrentValue = false,
    Flag = "AimbotToggle",
    Callback = function(Value)
        AimbotEnabled = Value
        if Value then
            StartAimbotLoop()
            Rayfield:Notify({ Title = "Aimbot", Content = "Aimbot Active! Targets: " .. AimbotTargetMode, Duration = 3, Image = "crosshair" })
        else
            StopAimbotLoop()
        end
    end,
})

CombatTab:CreateDropdown({
    Name = "Aimbot Target",
    Options = {"Murderer", "Sheriff", "Nearest"},
    CurrentOption = "Murderer",
    Flag = "AimbotTargetDropdown",
    Callback = function(Option)
        if typeof(Option) == "table" then
            AimbotTargetMode = Option[1] or "Murderer"
        else
            AimbotTargetMode = Option or "Murderer"
        end
    end,
})

CombatTab:CreateToggle({
    Name = "Aimbot Auto-Fire",
    CurrentValue = false,
    Flag = "AimbotAutoFireToggle",
    Callback = function(Value)
        AimbotAutoFire = Value
    end,
})

CombatTab:CreateToggle({
    Name = "Aimbot Lock Camera",
    CurrentValue = true,
    Flag = "AimbotLockCameraToggle",
    Callback = function(Value)
        AimbotLockCamera = Value
    end,
})

CombatTab:CreateSlider({
    Name = "Aimbot Range",
    Range = {50, 1000},
    Increment = 25,
    Suffix = " studs",
    CurrentValue = 500,
    Flag = "AimbotRangeSlider",
    Callback = function(Value)
        AimbotRange = Value
    end,
})

CombatTab:CreateKeybind({
    Name = "Aimbot Fire Keybind",
    CurrentKeybind = "E",
    HoldToInteract = false,
    Flag = "AimbotKeybind",
    Callback = function(Keybind)
        if typeof(Keybind) == "table" then
            AimbotKeybind = Keybind[1] or Enum.KeyCode.E
        elseif typeof(Keybind) == "EnumItem" then
            AimbotKeybind = Keybind
        elseif typeof(Keybind) == "string" and Enum.KeyCode[Keybind] then
            AimbotKeybind = Enum.KeyCode[Keybind]
        end
        if AimbotEnabled then
            AimbotFire()
        end
    end,
})

CombatTab:CreateButton({
    Name = "Fire At Target (Manual)",
    Callback = function()
        AimbotFire()
    end,
})

-- TELEPORT TAB
TeleportTab:CreateSection("Location Teleports")

TeleportTab:CreateButton({
    Name = "Teleport to Lobby",
    Callback = function()
        local success = TeleportToLobby()
        if success then
            Rayfield:Notify({ Title = "Teleport", Content = "Teleported to Lobby!", Duration = 3, Image = "check" })
        end
    end,
})

TeleportTab:CreateButton({
    Name = "Teleport to Map",
    Callback = function()
        local success = TeleportToMap()
        if success then
            Rayfield:Notify({ Title = "Teleport", Content = "Teleported to Active Map!", Duration = 3, Image = "check" })
        end
    end,
})

TeleportTab:CreateSection("Player Actions")

local PlayerDropdown = TeleportTab:CreateDropdown({
    Name = "Select Player",
    Options = {},
    CurrentOption = "",
    Flag = "PlayerDropdown",
    Callback = function(Option)
        if typeof(Option) == "table" then
            SelectedPlayerName = Option[1] or ""
        else
            SelectedPlayerName = Option or ""
        end
    end,
})

local function RefreshPlayerDropdown()
    local names = {}
    for _, p in pairs(Players:GetPlayers()) do
        if p ~= LocalPlayer then
            table.insert(names, p.Name)
        end
    end
    PlayerDropdown:Refresh(names)
end

task.spawn(function()
    while task.wait(2.5) do
        pcall(RefreshPlayerDropdown)
    end
end)

TeleportTab:CreateButton({
    Name = "Teleport to Selected Player",
    Callback = function()
        if SelectedPlayerName ~= "" then
            local target = Players:FindFirstChild(SelectedPlayerName)
            if target and target.Character and target.Character:FindFirstChild("HumanoidRootPart") then
                SafeTeleport(target.Character.HumanoidRootPart.CFrame + Vector3.new(0, 3, 0))
                Rayfield:Notify({ Title = "Teleported", Content = "Teleported to " .. SelectedPlayerName, Duration = 3, Image = "check" })
            else
                Rayfield:Notify({ Title = "Error", Content = "Target player model not found!", Duration = 3, Image = "x" })
            end
        else
            Rayfield:Notify({ Title = "Error", Content = "Select a player from the dropdown first!", Duration = 3, Image = "x" })
        end
    end,
})

TeleportTab:CreateButton({
    Name = "Fling Selected Player",
    Callback = function()
        if SelectedPlayerName ~= "" then
            FlingPlayer(SelectedPlayerName)
        else
            Rayfield:Notify({ Title = "Error", Content = "Select a player from the dropdown first!", Duration = 3, Image = "x" })
        end
    end,
})

TeleportTab:CreateButton({
    Name = "Spectate Selected Player",
    Callback = function()
        if SelectedPlayerName ~= "" then
            SpectatePlayer(SelectedPlayerName)
        else
            Rayfield:Notify({ Title = "Error", Content = "Select a player from the dropdown first!", Duration = 3, Image = "x" })
        end
    end,
})

TeleportTab:CreateButton({
    Name = "Stop Spectating",
    Callback = function()
        StopSpectating()
    end,
})

TeleportTab:CreateSection("Role Teleports")

TeleportTab:CreateButton({
    Name = "Teleport to Murderer",
    Callback = function()
        UpdateRoles()
        if Roles.Murderer and Roles.Murderer.Character then
            SafeTeleport(Roles.Murderer.Character.HumanoidRootPart.CFrame + Vector3.new(0, 3, 0))
        else
            Rayfield:Notify({ Title = "Error", Content = "No murderer found!", Duration = 3, Image = "x" })
        end
    end,
})

TeleportTab:CreateButton({
    Name = "Teleport to Sheriff",
    Callback = function()
        UpdateRoles()
        if Roles.Sheriff and Roles.Sheriff.Character then
            SafeTeleport(Roles.Sheriff.Character.HumanoidRootPart.CFrame + Vector3.new(0, 3, 0))
        else
            Rayfield:Notify({ Title = "Error", Content = "No sheriff found!", Duration = 3, Image = "x" })
        end
    end,
})

-- MISC TAB
MiscTab:CreateSection("Protection")

MiscTab:CreateParagraph({
    Title = "Anti-Kick",
    Content = "✅ Active - Blocks client kicks"
})

MiscTab:CreateParagraph({
    Title = "Invisibility",
    Content = "Toggle in Main tab"
})

MiscTab:CreateSection("Utilities")

MiscTab:CreateToggle({
    Name = "Anti-AFK",
    CurrentValue = false,
    Flag = "AntiAFK",
    Callback = function(Value)
        if Value then
            local vu = game:GetService("VirtualUser")
            LocalPlayer.Idled:Connect(function()
                vu:Button2Down(Vector2.new(0,0), Workspace.CurrentCamera.CFrame)
                task.wait(1)
                vu:Button2Up(Vector2.new(0,0), Workspace.CurrentCamera.CFrame)
            end)
        end
    end,
})

MiscTab:CreateButton({
    Name = "Respawn",
    Callback = function()
        local char = LocalPlayer.Character
        if char then char:BreakJoints() end
    end,
})

MiscTab:CreateButton({
    Name = "Rejoin Server",
    Callback = function()
        game:GetService("TeleportService"):Teleport(game.PlaceId, LocalPlayer)
    end,
})

-- Character handler
LocalPlayer.CharacterAdded:Connect(function(char)
    CleanupInvisOutline()
    pcall(function() RunService:UnbindFromRenderStep("MM2_InvisRestore") end)
    InvisSavedParts = {}
    InvisSavedDecals = {}
    InvisSavedEffects = {}
    InvisLastMapCFrame = nil
    InvisLastMapVelocity = Vector3.new(0, 0, 0)
    InvisSkyCFrame = nil
    StopFling(true)
    AutoGrabAnnounced = false

    task.wait(0.5)
    local hrp = char:WaitForChild("HumanoidRootPart")
    local hum = char:WaitForChild("Humanoid")
    
    if SpeedEnabled then hum.WalkSpeed = WalkSpeed end
    if JumpEnabled then hum.JumpPower = JumpPower end
    if InvisibilityEnabled then EnableInvisibility() end
    if FlyEnabled then task.wait(0.5) StartFly() end
    if AutoGrabGunEnabled then StartAutoGrabGun() end
    if CharacterBoostEnabled then task.wait(0.1) SetCharacterBoost(true) end
    if ClickFlingEnabled then task.wait(0.1) StartClickFling() end
    if FlingLoopEnabled then task.wait(0.1) StartFlingLoop() end
end)

-- Role loop
task.spawn(function()
    while task.wait(2) do
        UpdateRoles()
    end
end)

-- Final notification
Rayfield:Notify({
    Title = "Ready!",
    Content = "Script Ready!",
    Duration = 5,
    Image = "check",
})
