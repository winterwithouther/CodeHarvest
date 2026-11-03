
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Assets = ReplicatedStorage:WaitForChild("Assets")

local CropVisuals = {}

local Templates = {
    Carrot = "carrot",
    Corn = "corn",
    Pumpkin = "pumpkin",
}

function CropVisuals.Create(cropType)
    local templateName = Templates[cropType]

    if not templateName then
        warn("[CropVisuals] Unknown crop:", cropType)
        return nil
    end

    local template = Assets:FindFirstChild(templateName)

    if not template then
        warn("[CropVisuals] Missing asset:", templateName)
        return nil
    end

    local crop = template:Clone()
    crop.Name = cropType

    assert(crop:IsA("Model"), "Crop asset must be a Model")

    for _, part in ipairs(crop:GetDescendants()) do
        if part:IsA("BasePart") then
            part.Anchored = true
            part.CanCollide = false
        end
    end

    return crop
end

-- Position a crop with its bottom on the soil
function CropVisuals.Position(crop, tilePosition, tileHeight)
    local soilTop = tilePosition.Y + tileHeight / 2

    crop:PivotTo(CFrame.new(tilePosition))

    local boxCFrame, boxSize = crop:GetBoundingBox()
    local bottomY = boxCFrame.Position.Y - boxSize.Y / 2

    crop:PivotTo(
        crop:GetPivot() +
        Vector3.new(0, soilTop - bottomY, 0)
    )
end

-- Grow crops without changing their shape
function CropVisuals.SetGrowth(
    crop,
    progress,
    tilePosition,
    tileHeight
)
    local scale = 0.15 + math.clamp(progress, 0, 1) * 0.30

    crop:ScaleTo(scale)

    CropVisuals.Position(
        crop,
        tilePosition,
        tileHeight
    )
end

return CropVisuals
