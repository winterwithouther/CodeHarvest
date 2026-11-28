-- Multiplayer manager: owns individual FarmInstance objects and save/load.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local FarmGridConfig = require(ReplicatedStorage.Shared.Config.FarmGridConfig)
local CropConfig = require(ReplicatedStorage.Shared.Config.CropConfig)
local TileState = require(ReplicatedStorage.Shared.Config.TileState)
local FarmInstance = require(script.Parent.Parent.FarmInstance)
local EditorServer = require(script.Parent.Parent.EditorServer)

local FarmService = {}
local STORE = DataStoreService:GetDataStore("GrowABot_PlayerFarms_v1")
local TIERS = {{Size=5, Price=0},{Size=7, Price=250},{Size=10, Price=750},{Size=15, Price=2000}}
local MAX_CROPS = 225
local function getOrMake(class,name,parent)
    local item=parent:FindFirstChild(name)
    if not item then item=Instance.new(class);item.Name=name;item.Parent=parent end
    assert(item:IsA(class),name.." has unexpected class")
    return item
end
local function findTier(size)
    for i,tier in ipairs(TIERS) do
        if tier.Size==size then return i end
    end
end
local function key(player) return "farm_"..tostring(player.UserId) end
local function safeSize(data)
    local size=type(data)=="table" and data.Size or nil
    if type(size)=="number" and findTier(size) then return size end
    return 5
end
local function safeCoins(data)
    local coins=type(data)=="table" and data.Coins or 0
    if type(coins)~="number" or coins~=coins then return 0 end
    return math.clamp(math.floor(coins),0,1000000000)
end

function FarmService:Init()
    self.Farms={}
    self.JoinCounter=0
    self.LoadOk={}
    self.Saving={}
    self.FarmRoot=getOrMake("Folder","PlayerFarms",workspace)
    self.ProgramRemote=getOrMake("RemoteEvent","RunRobotProgram",ReplicatedStorage)
    self.PurchaseFarmExpansionRemote=getOrMake("RemoteFunction","PurchaseFarmExpansion",ReplicatedStorage)
end

function FarmService:GetFarm(player)
    return self.Farms[player]
end

function FarmService:GetSpawnOrigin(index)
    -- Separate farm footprints by 110 studs, enough for a 15x15 grid.
    local column=(index-1)%4
    local row=math.floor((index-1)/4)
    return FarmGridConfig.Origin+Vector3.new(column*110,0,row*110)
end

function FarmService:Load(player)
    local ok,result=pcall(function() return STORE:GetAsync(key(player)) end)
    if not ok then warn("[FarmService] Load failed for",player.UserId,result) end
    return ok, (ok and type(result)=="table") and result or {}
end

function FarmService:Join(player)
    if self.Farms[player] or not player.Parent then return end
    local ok,data=self:Load(player)
    if not player.Parent then return end
    self.JoinCounter+=1
    local origin=self:GetSpawnOrigin(self.JoinCounter)
    local farm=FarmInstance.new(player,origin,data)
    farm.ProgramRemote=self.ProgramRemote
    farm.CoinsValue=getOrMake("IntValue","FarmCoins",getOrMake("Folder","FarmData",player))
    farm.FarmSizeValue=getOrMake("IntValue","FarmSize",player.FarmData)
    farm.HarvestValue=getOrMake("IntValue","HarvestCount",player.FarmData)
    farm.CoinsValue.Value=safeCoins(data)
    farm.HarvestValue.Value=math.max(0,math.floor(tonumber(data.HarvestCount) or 0))
    farm.HarvestCount=farm.HarvestValue.Value
    farm.LoadSucceeded=ok
    local folder=Instance.new("Folder")
    folder.Name="Farm_"..player.UserId
    folder:SetAttribute("OwnerUserId",player.UserId)
    folder.Parent=self.FarmRoot
    farm.PlayerFarmFolder=folder
    self.Farms[player]=farm
    farm.Alive=true
    farm:Start()
    local size=safeSize(data)
    if size>farm.FarmState.Width then
        local changed,reason=farm:ExpandFarm(size,size)
        if not changed then warn("[FarmService] Restore size failed:",reason) end
    end
    farm.FarmSizeValue.Value=farm.FarmState.Width
    -- Restore crops only after expanding the farm.
    if type(data.Crops)=="table" then
        for i,entry in ipairs(data.Crops) do
            if i>MAX_CROPS then break end
            if type(entry)=="table" and type(entry.x)=="number" and type(entry.z)=="number"
                and type(entry.crop)=="string" and CropConfig[entry.crop]
                and farm.FarmState:GetTile(entry.x,entry.z) then
                if farm:PlantCrop(entry.x,entry.z,entry.crop) then
                    local tile=farm.FarmState:GetTile(entry.x,entry.z)
                    local maxTicks=CropConfig[entry.crop].GrowthTicks
                    tile.GrowthProgress=math.clamp(math.floor(tonumber(entry.growth) or 0),0,maxTicks)
                    tile.State=tile.GrowthProgress>=maxTicks and TileState.Ready or TileState.Growing
                    local crop=farm.CropModels[tostring(entry.x).."_"..tostring(entry.z)]
                    if crop then
                        local pos=require(ReplicatedStorage.Shared.Utils.GridUtils).GridToWorld(entry.x,entry.z,FarmGridConfig.TileSize,origin)
                        require(script.Parent.Parent.CropVisuals).SetGrowth(crop,tile.GrowthProgress/maxTicks,pos,FarmGridConfig.TileHeight)
                    end
                end
            end
        end
    end
    local function placeCharacter(character)
        local root=character:WaitForChild("HumanoidRootPart",8)
        if root and self.Farms[player]==farm then
            root.CFrame=CFrame.new(origin+Vector3.new(0,7,-8))
        end
    end
    farm.CharacterConnection=player.CharacterAdded:Connect(placeCharacter)
    if player.Character then task.spawn(placeCharacter,player.Character) end
    print("[FarmService] Created private farm for",player.UserId)
end

function FarmService:Snapshot(farm)
    local crops={}
    for x=0,farm.FarmState.Width-1 do
        for z=0,farm.FarmState.Depth-1 do
            local tile=farm.FarmState:GetTile(x,z)
            if tile and tile.CropType then
                table.insert(crops,{x=x,z=z,crop=tile.CropType,growth=tile.GrowthProgress})
            end
        end
    end
    return {Version=1,Coins=farm.CoinsValue.Value,Size=farm.FarmState.Width,
        HarvestCount=farm.HarvestCount,Crops=crops}
end

function FarmService:Save(player)
    local farm=self.Farms[player]
    if not farm or not farm.LoadSucceeded or self.Saving[player] then return end
    self.Saving[player]=true
    local snapshot=self:Snapshot(farm)
    local ok,err=pcall(function()
        STORE:UpdateAsync(key(player),function() return snapshot end)
    end)
    if not ok then warn("[FarmService] Save failed for",player.UserId,err) end
    self.Saving[player]=nil
end

function FarmService:Leave(player)
    local farm=self.Farms[player]
    if not farm then return end
    self:Save(player)
    if farm.CharacterConnection then farm.CharacterConnection:Disconnect() end
    farm:Destroy()
    self.Farms[player]=nil
end

function FarmService:PurchaseNextExpansion(player)
    local farm=self.Farms[player]
    if not farm then return {Success=false,Message="Your farm is still loading."} end
    if farm.ExpansionPurchaseBusy then return {Success=false,Message="Purchase already in progress."} end
    farm.ExpansionPurchaseBusy=true
    local ok,result=pcall(function()
        local current=farm.FarmState.Width
        local index=findTier(current)
        local nextTier=index and TIERS[index+1]
        if not nextTier then return {Success=false,Message="Maximum farm size reached."} end
        if farm.CoinsValue.Value<nextTier.Price then
            return {Success=false,Message="Need "..(nextTier.Price-farm.CoinsValue.Value).." more coins."}
        end
        local expanded,reason=farm:ExpandFarm(nextTier.Size,nextTier.Size)
        if not expanded then return {Success=false,Message=reason or "Expansion failed."} end
        farm.CoinsValue.Value-=nextTier.Price
        farm.FarmSizeValue.Value=nextTier.Size
        return {Success=true,Message="Farm expanded to "..nextTier.Size.."x"..nextTier.Size.."!"}
    end)
    farm.ExpansionPurchaseBusy=false
    if not ok then warn("[FarmService] Purchase failed:",result) end
    return ok and result or {Success=false,Message="Server purchase error."}
end

function FarmService:Start()
    EditorServer.Bind(self)
    self.PurchaseFarmExpansionRemote.OnServerInvoke=function(player,action)
        if action~="purchase" then return {Success=false,Message="Invalid shop action."} end
        return self:PurchaseNextExpansion(player)
    end
    Players.PlayerAdded:Connect(function(player) task.spawn(function() self:Join(player) end) end)
    Players.PlayerRemoving:Connect(function(player) self:Leave(player) end)
    for _,player in ipairs(Players:GetPlayers()) do
        task.spawn(function() self:Join(player) end)
    end
    game:BindToClose(function()
        for _,player in ipairs(Players:GetPlayers()) do task.spawn(function() self:Save(player) end) end
        task.wait(2)
    end)
    print("[FarmService] Multiplayer farm manager ready")
end
return FarmService
