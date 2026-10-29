local ReplicatedStorage = game:getService("ReplicatedStorage")

local FarmGridConfig = require(
    ReplicatedStorage.Shared.Config.FarmGridConfig
)

local GridUtils = require(
    ReplicatedStorage.Shared.Utils.GridUtils
)

local FarmGrid = {}

function FarmGrid.Generate(): Model
    local farm = Instance.new("Model")
    farm.Name = "FarmGrid"

    for x = 0, FarmGridConfig.Width - 1 do
        for z = 0, FarmGridConfig.Depth - 1 do
            local tile = Instance.new("Part")

            tile.Name = string.format("Tile_%d_%d", x, z)

            tile.Size = Vector3.new(
                FarmGridConfig.TileSize,
                FarmGridConfig.TileHeight,
                FarmGridConfig.TileSize
            )

            tile.Position = GridUtils.GridToWorld(
                x,
                z,
                FarmGridConfig.TileSize,
                FarmGridConfig.Origin
            )

            tile.Anchored = true
            tile.Color = FarmGridConfig.TileColor
            tile.Material = FarmGridConfig.TileMaterial

            tile.Parent = farm
        end
    end

    return farm
end

return FarmGrid