local ReplicatedStorage = game:getService("ReplicatedStorage")

local FarmGrid = require(script.Parent.Parent.FarmGrid)
local FarmState = require(script.Parent.Parent.FarmState)
local TileState = require(ReplicatedStorage.Shared.Config.TileState)


local FarmService = {}

function FarmService:Init()
    self.FarmState = FarmState.new()

    print("[FarmService] Initialized successfully!")
end

function FarmService:Start()
    print("[FarmService] Starting farm generation...")

    local farm = FarmGrid.Generate()
    farm.Parent = workspace

    print("[FarmService] Generated", #farm:GetChildren(), "tiles!")
end


return FarmService