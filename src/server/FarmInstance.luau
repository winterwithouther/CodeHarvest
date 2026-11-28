
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local FarmGrid = require(script.Parent.FarmGrid)
local FarmState = require(script.Parent.FarmState)

local Config = ReplicatedStorage.Shared.Config
local FarmGridConfig = require(Config.FarmGridConfig)

local RobotModel = require(script.Parent.RobotModel)
local CropVisuals = require(script.Parent.CropVisuals)

-- Tokenization, parsing, and interpretation are now handled by EditorServer.

local CropConfig = require(
    ReplicatedStorage.Shared.Config.CropConfig
)

local TileState = require(
    ReplicatedStorage.Shared.Config.TileState
)

local GridUtils = require(
    ReplicatedStorage.Shared.Utils.GridUtils
)

local FarmInstance = {}
FarmInstance.__index = FarmInstance

-- Each FarmInstance has its own server-owned coin balance and harvest count.
local SELL_PRICES = {
    Carrot = 5,
    Corn = 12,
    Pumpkin = 25,
}

-- The farm manager validates server-side expansion prices.
local EXPANSION_LEVELS = {
    {Size = 5, Price = 0},
    {Size = 7, Price = 250},
    {Size = 10, Price = 750},
    {Size = 15, Price = 2000},
}

local function getExpansionIndex(size)
    for index, tier in ipairs(EXPANSION_LEVELS) do
        if tier.Size == size then
            return index
        end
    end
    return nil
end

local CropColors = {
    Carrot = Color3.fromRGB(255, 140, 0),
    Corn = Color3.fromRGB(255, 220, 60),
    Pumpkin = Color3.fromRGB(230, 110, 20),
}

local function tileKey(x, z)
    return x .. "_" .. z
end

function FarmInstance.new(player, origin, stored)
    local self = setmetatable({}, FarmInstance)
    self.Player = player
    self.Origin = origin
    self.FarmState = FarmState.new()
    self.CropModels = {}
    self.HarvestCount = 0
    self.IsRunning = false
    self.ExpansionPurchaseBusy = false
    self.MovementLevel = 0
    self.FarmingLevel = 0
    self.RobotUpgradeConfig = require(ReplicatedStorage.Shared.Config.RobotUpgradeConfig)
    self.RobotX, self.RobotZ = 0, 0
    self.StoredCrops = stored and stored.Crops or nil
    return self
end

function FarmInstance:Start()
    self.FarmModel = FarmGrid.Generate(self.FarmState.Width, self.FarmState.Depth, self.Origin)
    self.FarmModel.Name = "FarmGrid"
    self.FarmModel:SetAttribute("OwnerUserId", self.Player.UserId)
    self.FarmModel.Parent = self.PlayerFarmFolder
    self:CreateRobot()
    self:MoveRobot(0, 0)
    self.PropellerConnection = RobotModel.StartPropellers(self.Robot)
    task.spawn(function()
        while self.Robot and self.Robot.Parent do
            if not self.IsMoving and self.RobotIdleBase then
                local offset = math.sin(os.clock() * 2) * 0.18
                self.Robot:PivotTo(self.RobotIdleBase * CFrame.new(0, offset, 0))
            end
            task.wait(0.05)
        end
    end)
    task.spawn(function()
        while self.Alive do
            self:UpdateCrops()
            task.wait(1)
        end
    end)
end

function FarmInstance:PlantCrop(x, z, cropType)
    local crop = CropVisuals.Create(cropType)

    if not crop then
        return false
    end

    if not self.FarmState:PlantCrop(x, z, cropType) then
        crop:Destroy()
        return false
    end

    local tilePosition = GridUtils.GridToWorld(
        x,
        z,
        FarmGridConfig.TileSize,
        self.Origin
    )

    crop.Parent = self.FarmModel

    CropVisuals.SetGrowth(
        crop,
        0,
        tilePosition,
        FarmGridConfig.TileHeight
    )

    self.CropModels[tileKey(x, z)] = crop

    print("[FarmService] Planted", cropType, x, z)

    return true
end



function FarmInstance:UpdateCrops()
    for x = 0, self.FarmState.Width - 1 do
        for z = 0, self.FarmState.Depth - 1 do
            local tile = self.FarmState:GetTile(x, z)

            -- Only update crops that haven't fully grown
            if tile.CropType
                and tile.State ~= TileState.Ready then

                -- Increase growth progress each tick
                tile.GrowthProgress += 1

                local requiredTicks =
                    CropConfig[tile.CropType].GrowthTicks

                -- Calculate growth percentage (0 to 1)
                local progress = math.clamp(
                    tile.GrowthProgress / requiredTicks,
                    0,
                    1
                )

                -- Retrieve the imported crop model
                local crop = self.CropModels[tileKey(x, z)]

                if crop then
                    -- Calculate the tile's world position
                    local tilePosition = GridUtils.GridToWorld(
                        x,
                        z,
                        FarmGridConfig.TileSize,
                        self.Origin
                    )

                    -- Scale and position the 3D crop model
                    CropVisuals.SetGrowth(
                        crop,
                        progress,
                        tilePosition,
                        FarmGridConfig.TileHeight
                    )
                end

                -- Check if the crop has finished growing
                if tile.GrowthProgress >= requiredTicks then
                    tile.State = TileState.Ready

                    -- Highlight fully grown crops
                    if crop and not crop:FindFirstChild("ReadyHighlight") then
                        local highlight = Instance.new("Highlight")
                        highlight.Name = "ReadyHighlight"
                        highlight.FillColor = Color3.fromRGB(
                            255, 230, 100
                        )
                        highlight.OutlineColor = Color3.fromRGB(
                            255, 215, 60
                        )
                        highlight.FillTransparency = 0.8
                        highlight.OutlineTransparency = 0
                        highlight.Parent = crop
                    end

                    print(
                        "[FarmService]",
                        tile.CropType,
                        "ready at",
                        x,
                        z
                    )
                else
                    tile.State = TileState.Growing
                end
            end
        end
    end
end


function FarmInstance:HarvestCrop(x, z)
    local tile = self.FarmState:GetTile(x, z)

    if not tile or tile.State ~= TileState.Ready then
        return false
    end

    local cropType = tile.CropType

    local crop = self.CropModels[tileKey(x, z)]
    if crop then
        crop:Destroy()
    end

    self.CropModels[tileKey(x, z)] = nil
    self.FarmState:ClearTile(x, z)

    -- Award coins only after a ready crop was successfully removed.
    -- A second harvest on the same tile cannot award coins again.
    local reward = SELL_PRICES[cropType] or 0
    self.CoinsValue.Value += reward

    self.HarvestCount += 1
    if self.HarvestValue then self.HarvestValue.Value = self.HarvestCount end
    print("[Economy] Earned", reward, "coins from", cropType,
        "| Balance:", self.CoinsValue.Value)
    self.ProgramRemote:FireClient(self.Player, {
        Type = "HarvestUpdate",
        Count = self.HarvestCount,
    })
    print(
        "[FarmService] Harvested",
        cropType,
        "| Total:",
        self.HarvestCount
    )

    return true
end

function FarmInstance:CreateRobot()
    self.Robot = RobotModel.Create()
    self.Robot.Name = "FarmRobot"
    self.Robot:SetAttribute("OwnerUserId", self.Player.UserId)
    self.Robot.Parent = self.PlayerFarmFolder

    local boxCFrame, boxSize = self.Robot:GetBoundingBox()
    local bottomY = boxCFrame.Position.Y - boxSize.Y / 2

    self.RobotBottomOffset =
        self.Robot:GetPivot().Position.Y - bottomY

    self.IsMoving = false
end


function FarmInstance:MoveRobot(x, z)
    self.IsMoving = true

    local position = GridUtils.GridToWorld(
        x, z,
        FarmGridConfig.TileSize,
        self.Origin
    )

    local hoverHeight =
        FarmGridConfig.TileHeight / 2 + 2.5

    local targetCFrame = CFrame.new(
        position + Vector3.new(
            0,
            hoverHeight + self.RobotBottomOffset,
            0
        )
    )

    local startCFrame = self.Robot:GetPivot()

    local distance = (
        startCFrame.Position - targetCFrame.Position
    ).Magnitude

    local movementTier = self.RobotUpgradeConfig.Movement[self.MovementLevel + 1]
    local speedMultiplier = movementTier and movementTier.SpeedMultiplier or 1
    local duration = math.clamp(distance / (12 * speedMultiplier), 0.15, 1.5)

    local progress = Instance.new("NumberValue")
    local connection = progress.Changed:Connect(function(alpha)
        self.Robot:PivotTo(
            startCFrame:Lerp(targetCFrame, alpha)
        )
    end)

    local tween = TweenService:Create(
        progress,
        TweenInfo.new(
            duration,
            Enum.EasingStyle.Quad,
            Enum.EasingDirection.InOut
        ),
        {Value = 1}
    )

    tween:Play()
    tween.Completed:Wait()

    connection:Disconnect()
    progress:Destroy()

    self.Robot:PivotTo(targetCFrame)
    self.RobotIdleBase = targetCFrame
    self.IsMoving = false
end


function FarmInstance:ExecuteCommand(command)
    local action = command.Action

    if action == "MOVE" then
        local tile = self.FarmState:GetTile(
            command.X,
            command.Z
        )

        if not tile then
            warn("[Robot] Invalid destination")
            return false
        end

        self:MoveRobot(command.X, command.Z)

        self.RobotX = command.X
        self.RobotZ = command.Z

        print("[Robot] Moved to", command.X, command.Z)

    elseif action == "PLANT" then
        local farmTier = self.RobotUpgradeConfig.Farming[self.FarmingLevel + 1]
        task.wait(0.4 * (farmTier and farmTier.ActionMultiplier or 1))
        local success = self:PlantCrop(
            self.RobotX,
            self.RobotZ,
            command.Crop
        )

        print("[Robot] Plant:", command.Crop, success)
        return success

    elseif action == "HARVEST" then
        local farmTier = self.RobotUpgradeConfig.Farming[self.FarmingLevel + 1]
        task.wait(0.4 * (farmTier and farmTier.ActionMultiplier or 1))
        local success = self:HarvestCrop(
            self.RobotX,
            self.RobotZ
        )

        print("[Robot] Harvest:", success)
        return success

    elseif action == "WAIT" then
        local seconds = command.Seconds

        if type(seconds) ~= "number"
            or seconds < 0
            or seconds > 60 then
            return false
        end

        print("[Robot] Waiting", seconds, "seconds")
        task.wait(seconds)

    else
        warn("[Robot] Unknown command:", action)
        return false
    end

    return true
end

function FarmInstance:IsTileEmpty(): boolean
    local tile = self.FarmState:GetTile(
        self.RobotX,
        self.RobotZ
    )

    if not tile then
        return false
    end

    return tile.State == TileState.Empty
end

function FarmInstance:IsCropReady(): boolean
    local tile = self.FarmState:GetTile(
        self.RobotX,
        self.RobotZ
    )

    if not tile then
        return false
    end

    return tile.State == TileState.Ready
end

-- Expand the shared farm without resetting existing crops or the economy.
-- Used by the upcoming server-authorized expansion purchase handler.
function FarmInstance:ExpandFarm(newWidth: number, newDepth: number): (boolean, string?)
    if not self.FarmModel then
        return false, "Farm model has not been created."
    end

    -- Expand visible tiles first, then the backing state. Both modules validate
    -- dimensions; no existing tiles or crop models are destroyed.
    local visualSuccess, visualError = FarmGrid.Expand(
        self.FarmModel,
        newWidth,
        newDepth,
        self.Origin
    )

    if not visualSuccess then
        return false, visualError
    end

    local stateSuccess, stateError = self.FarmState:Expand(
        newWidth,
        newDepth
    )
    if not stateSuccess then
        warn("[FarmService] Farm state expansion failed:", stateError)
        return false, stateError
    end

    print(string.format(
        "[FarmService] Expanded farm to %dx%d",
        self.FarmState.Width,
        self.FarmState.Depth
    ))
    return true
end

-- Purchase only the next configured upgrade. This is one shared balance/farm;
-- purchases affect every player in this server, pending player-owned farms.
function FarmInstance:Destroy()
    self.Alive = false
    if self.PropellerConnection then
        self.PropellerConnection:Disconnect()
        self.PropellerConnection = nil
    end
    if self.PlayerFarmFolder then
        self.PlayerFarmFolder:Destroy()
        self.PlayerFarmFolder = nil
    end
end

return FarmInstance
