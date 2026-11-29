-- Grow a Bot: server-side editor bridge. Call EditorServer.Bind(farmService)
-- ONCE from FarmService:Start(), in place of the old RunRobotProgram listener.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local Tokenizer = require(ReplicatedStorage.Shared.Language.Tokenizer)
local Parser = require(ReplicatedStorage.Shared.Language.Parser)
local Interpreter = require(script.Parent.Language.Interpreter)
local BotFleet = require(script.Parent.BotFleet)
local EditorServer = {}

local MAX_SOURCE=2000
local store=DataStoreService:GetDataStore("GrowABot_Programs_v1")
local active = {} -- [Player] = {[BotId] = current program}
local lastStorageRequest = {}

local function getOrMake(class, name)
    local instance=ReplicatedStorage:FindFirstChild(name)
    if instance then
        assert(instance:IsA(class), name .. " is not a " .. class)
        return instance
    end
    instance=Instance.new(class)
    instance.Name=name
    instance.Parent=ReplicatedStorage
    return instance
end
local function status(remote, player, botId, message, isError, finished)
    if player and player.Parent then
        remote:FireClient(player,{
            Type="ProgramStatus",BotId=botId,Message=message,Error=isError==true,Finished=finished==true,
        })
    end
end
local function commandLabel(index,command)
    if command.Action=="MOVE" then return ("%d: MOVE %s, %s"):format(index,tostring(command.X),tostring(command.Z)) end
    if command.Action=="PLANT" then return ("%d: PLANT %s"):format(index,tostring(command.Crop)) end
    if command.Action=="WAIT" then return ("%d: WAIT %s"):format(index,tostring(command.Seconds)) end
    return ("%d: %s"):format(index,tostring(command.Action))
end
function EditorServer.Bind(farmService)
    assert(not EditorServer._bound,"EditorServer.Bind called more than once")
    EditorServer._bound=true
    local run=getOrMake("RemoteEvent","RunRobotProgram")
    local stop=getOrMake("RemoteEvent","StopRobotProgram")
    local storage=getOrMake("RemoteFunction","ProgramStorage")

    run.OnServerEvent:Connect(function(player, botId, source)
        -- Legacy clients that send only source are treated as Bot 1.
        if type(botId)=="string" and source==nil then source,botId=botId,1 end
        if type(botId)~="number" or botId%1~=0 or botId<1 then return end
        local farm=farmService:GetFarm(player)
        if not farm or botId>(farm.BotCount or 1) then
            status(run,player,botId,"Bot unavailable",true,true)
            return
        end
        local jobs=active[player]
        if not jobs then jobs={};active[player]=jobs end
        if jobs[botId] then
            status(run,player,botId,"This bot is already running",true,true)
            return
        end
        if type(source)~="string" or #source>MAX_SOURCE then
            status(run,player,botId,"Invalid program or over 2000 characters",true,true)
            return
        end
        local tokens,tokenError=Tokenizer.Tokenize(source)
        if not tokens then status(run,player,botId,tokenError or "Tokenizer error",true,true);return end
        local ast,parseError=Parser.Parse(tokens)
        if not ast then status(run,player,botId,parseError or "Parser error",true,true);return end
        local context=BotFleet.Context(farm,botId)
        if not context then status(run,player,botId,"Bot unavailable",true,true);return end
        local job={Owner=player,BotId=botId,Cancelled=false}
        jobs[botId]=job
        if botId==1 then farm.IsRunning=true end
        task.spawn(function()
            local ok,success,result=pcall(function()
                context:Reset()
                return Interpreter.Execute(ast,context,function(index,command,line,nodeType)
                    if active[player]~=jobs or jobs[botId]~=job or job.Cancelled then return end
                    local description
                    if command then description=commandLabel(index,command)
                    else
                        local labels={Assignment="Assignment",IfStatement="Check condition",
                            ForLoop="For loop",WhileLoop="While loop"}
                        description=labels[nodeType] or "Executing statement"
                    end
                    if player.Parent then
                        run:FireClient(player,{Type="ProgramStep",BotId=botId,
                            Line=line,Instruction=index,Message=description})
                    end
                end,function()
                    return job.Cancelled or player.Parent==nil
                end)
            end)
            if botId==1 then farm.IsRunning=false end
            if jobs[botId]==job then jobs[botId]=nil end
            if not ok then
                warn("[EditorServer] Interpreter error:",success)
                status(run,player,botId,"Internal interpreter error",true,true)
            elseif success then status(run,player,botId,"Program completed!",false,true)
            elseif result=="Program stopped" then status(run,player,botId,"Program stopped",false,true)
            else status(run,player,botId,tostring(result or "Program failed"),true,true) end
        end)
    end)

    stop.OnServerEvent:Connect(function(player,botId)
        if botId==nil then botId=1 end
        if type(botId)~="number" or botId%1~=0 then return end
        local job=active[player] and active[player][botId]
        if job then job.Cancelled=true
        else status(run,player,botId,"No running program for this bot",true,false) end
    end)

    storage.OnServerInvoke=function(player,action,botId,slot,source)
        -- Backward compatible: old editor sent (action,slot,source).
        if type(slot)~="number" then source,slot,botId=slot,botId,1 end
        local farm=farmService:GetFarm(player)
        if type(botId)~="number" or botId%1~=0 or botId<1 or not farm or botId>(farm.BotCount or 1) then
            return false,"Bot unavailable"
        end
        if action~="Save" and action~="Load" then return false,"Invalid storage action" end
        if type(slot)~="number" or slot%1~=0 or slot<1 or slot>3 then
            return false,"Slot must be 1, 2, or 3"
        end
        if action=="Save" and (type(source)~="string" or #source>MAX_SOURCE) then
            return false,"Program exceeds 2000 characters"
        end
        local now=os.clock()
        if lastStorageRequest[player.UserId] and now-lastStorageRequest[player.UserId]<2 then
            return false,"Wait two seconds between save/load requests"
        end
        lastStorageRequest[player.UserId]=now
        local key="player_"..tostring(player.UserId)
        if action=="Save" then
            local ok,err=pcall(function()
                store:UpdateAsync(key,function(old)
                    local data=type(old)=="table" and old or {}
                    if botId==1 then data[tostring(slot)]=source end
                    local botKey="bot_"..tostring(botId)
                    if type(data[botKey])~="table" then data[botKey]={} end
                    data[botKey][tostring(slot)]=source
                    return data
                end)
            end)
            if not ok then
                warn("[EditorServer] Save failed:",err)
                return false,"Save failed: DataStore unavailable"
            end
            return true,"Saved"
        end
        local ok,data=pcall(function() return store:GetAsync(key) end)
        if not ok then
            warn("[EditorServer] Load failed:",data)
            return false,"Load failed: DataStore unavailable"
        end
        local botKey="bot_"..tostring(botId)
        local botData=type(data)=="table" and data[botKey] or nil
        local program=type(botData)=="table" and botData[tostring(slot)] or nil
        if program==nil and botId==1 and type(data)=="table" then program=data[tostring(slot)] end
        if type(program)~="string" then return false,"Slot is empty" end
        return true,program
    end

    game:GetService("Players").PlayerRemoving:Connect(function(player)
        lastStorageRequest[player.UserId]=nil
        if active[player] then
            for _,job in pairs(active[player]) do job.Cancelled=true end
            active[player]=nil
        end
    end)
end
return EditorServer
