local ReplicatedStorage = game:getService("ReplicatedStorage")

local FarmGrid = require(script.Parent.Parent.FarmGrid)

local CropConfig = require(
    ReplicatedStorage.Shared.Config.CropConfig
)

local RobotConfig = require(
    ReplicatedStorage.Shared.Config.RobotConfig
)

local FarmService = {}

function FarmService:Init()
    print("[FarmService] Initialized successfully")
end

function FarmService:Start()
    print("[FarmService] Started successfully!")

    local farm = FarmGrid.Generate()
    farm.Parent = workspace

    print("[FarmService] Generated", #farm:GetChildren(), "tiles!")
end

return FarmService