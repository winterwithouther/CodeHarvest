-- Server-owned robots sharing ONE player's crop grid, but each with its own
-- position, model, movement, and interpreter execution context.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local FarmGridConfig = require(ReplicatedStorage.Shared.Config.FarmGridConfig)
local GridUtils = require(ReplicatedStorage.Shared.Utils.GridUtils)
local TileState = require(ReplicatedStorage.Shared.Config.TileState)
local RobotModel = require(script.Parent.RobotModel)
local BotFleet = {}
local MAX_BOTS = 3
BotFleet.Maximum = MAX_BOTS
BotFleet.Prices = {[2] = 500, [3] = 1250}

local function createExtra(farm, id)
    local model = RobotModel.Create()
    model.Name = string.format("FarmRobot_%02d", id)
    model:SetAttribute("BotId", id)
    model:SetAttribute("OwnerUserId", farm.Player.UserId)
    model.Parent = farm.PlayerFarmFolder
    local box, size = model:GetBoundingBox()
    local offset = model:GetPivot().Position.Y - (box.Position.Y-size.Y/2)
    local bot = {Id=id, Model=model, X=0, Z=0, BottomOffset=offset, Moving=false}
    bot.PropellerConnection = RobotModel.StartPropellers(model)
    farm.Bots[id] = bot
    task.spawn(function()
        while farm.Alive and model.Parent do
            if not bot.Moving and bot.IdleCFrame then
                model:PivotTo(bot.IdleCFrame*CFrame.new(0,math.sin(os.clock()*2+id)*0.18,0))
            end
            task.wait(0.05)
        end
    end)
    return bot
end

local function move(farm, bot, x, z)
    if not farm.FarmState:GetTile(x,z) then return false end
    bot.Moving = true
    local position = GridUtils.GridToWorld(x,z,FarmGridConfig.TileSize,farm.Origin)
    local hover = FarmGridConfig.TileHeight/2 + 2.5 + bot.BottomOffset
    local target = CFrame.new(position+Vector3.new(0,hover,0))
    local start = bot.Model:GetPivot()
    local tier = farm.RobotUpgradeConfig.Movement[farm.MovementLevel+1]
    local mult = tier and tier.SpeedMultiplier or 1
    local duration=math.clamp((start.Position-target.Position).Magnitude/(12*mult),0.15,1.5)
    local alpha=Instance.new("NumberValue")
    local conn=alpha.Changed:Connect(function(n)
        if bot.Model.Parent then bot.Model:PivotTo(start:Lerp(target,n)) end
    end)
    local tween=TweenService:Create(alpha,TweenInfo.new(duration,Enum.EasingStyle.Quad,Enum.EasingDirection.InOut),{Value=1})
    tween:Play()
    tween.Completed:Wait()
    conn:Disconnect()
    alpha:Destroy()
    if bot.Model.Parent then bot.Model:PivotTo(target) end
    bot.IdleCFrame=target
    bot.X,bot.Z=x,z
    bot.Moving=false
    return true
end

function BotFleet.Initialize(farm, count)
    farm.Bots = {}
    farm.BotCount=1
    farm.Robot:SetAttribute("BotId",1)
    for id=2,math.clamp(math.floor(count or 1),1,MAX_BOTS) do
        BotFleet.Add(farm,id)
    end
end
function BotFleet.Add(farm,id)
    if not farm.Alive or not farm.Bots or id~=farm.BotCount+1 or id>MAX_BOTS then
        return false,"Invalid bot unlock order"
    end
    local bot=createExtra(farm,id)
    move(farm,bot,0,0)
    farm.BotCount=id
    if farm.BotCountValue then farm.BotCountValue.Value=id end
    return true
end
function BotFleet.Context(farm,id)
    if id==1 then
        return {
            ExecuteCommand=function(_,command) return farm:ExecuteCommand(command) end,
            IsTileEmpty=function() return farm:IsTileEmpty() end,
            IsCropReady=function() return farm:IsCropReady() end,
            Reset=function()
                farm.RobotX,farm.RobotZ=0,0
                farm:MoveRobot(0,0)
            end,
        }
    end
    local bot=farm.Bots and farm.Bots[id]
    if not bot then return nil end
    local ctx={}
    function ctx:Reset() move(farm,bot,0,0) end
    function ctx:IsTileEmpty()
        local tile=farm.FarmState:GetTile(bot.X,bot.Z)
        return tile~=nil and tile.State==TileState.Empty
    end
    function ctx:IsCropReady()
        local tile=farm.FarmState:GetTile(bot.X,bot.Z)
        return tile~=nil and tile.State==TileState.Ready
    end
    function ctx:ExecuteCommand(command)
        if command.Action=="MOVE" then
            return move(farm,bot,command.X,command.Z)
        elseif command.Action=="PLANT" or command.Action=="HARVEST" then
            local tier=farm.RobotUpgradeConfig.Farming[farm.FarmingLevel+1]
            task.wait(0.4*(tier and tier.ActionMultiplier or 1))
            if command.Action=="PLANT" then return farm:PlantCrop(bot.X,bot.Z,command.Crop) end
            return farm:HarvestCrop(bot.X,bot.Z)
        elseif command.Action=="WAIT" then
            if type(command.Seconds)~="number" or command.Seconds<0 or command.Seconds>60 then return false end
            task.wait(command.Seconds)
            return true
        end
        return false
    end
    return ctx
end
function BotFleet.Destroy(farm)
    for id,bot in pairs(farm.Bots or {}) do
        if id~=1 then
            if bot.PropellerConnection then bot.PropellerConnection:Disconnect() end
            if bot.Model then bot.Model:Destroy() end
        end
    end
    farm.Bots={}
end
return BotFleet
