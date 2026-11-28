local ReplicatedStorage = game:GetService("ReplicatedStorage")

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

    local grass = Instance.new("Part")
    grass.Name = "GrassPlatform"

    grass.Size = Vector3.new(
        FarmGridConfig.Width * FarmGridConfig.TileSize + 8,
        1,
        FarmGridConfig.Depth * FarmGridConfig.TileSize + 8
    )

    grass.Position = Vector3.new(
        FarmGridConfig.Origin.X
            + (FarmGridConfig.Width - 1)
            * FarmGridConfig.TileSize / 2,

        FarmGridConfig.Origin.Y
            - FarmGridConfig.TileHeight / 2 - 0.5,

        FarmGridConfig.Origin.Z
            + (FarmGridConfig.Depth - 1)
            * FarmGridConfig.TileSize / 2
    )

    grass.Anchored = true
    grass.Color = Color3.fromRGB(90, 170, 75)
    grass.Material = Enum.Material.Grass
    grass.Parent = farm

    for x = 0, FarmGridConfig.Width - 1 do
        for z = 0, FarmGridConfig.Depth - 1 do
            local tile = Instance.new("Part")

            tile.Name = string.format("Tile_%d_%d", x, z)

            local gap = 0.25

            tile.Size = Vector3.new(
                FarmGridConfig.TileSize - gap,
                FarmGridConfig.TileHeight,
                FarmGridConfig.TileSize - gap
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
            tile.TopSurface = Enum.SurfaceType.Smooth
            tile.BottomSurface = Enum.SurfaceType.Smooth

            tile.CastShadow = true

            tile.Parent = farm
        end
    end

    return farm
end

return FarmGrid