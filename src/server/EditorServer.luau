-- Grow a Bot: server-side editor bridge. Call EditorServer.Bind(farmService)
-- ONCE from FarmService:Start(), in place of the old RunRobotProgram listener.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local Tokenizer = require(ReplicatedStorage.Shared.Language.Tokenizer)
local Parser = require(ReplicatedStorage.Shared.Language.Parser)
local Interpreter = require(script.Parent.Language.Interpreter)
local EditorServer = {}

local MAX_SOURCE=2000
local store=DataStoreService:GetDataStore("GrowABot_Programs_v1")
local active = nil -- current prototype shares a single robot/farm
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
local function status(remote, player, message, isError, finished)
    if player and player.Parent then
        remote:FireClient(player,{
            Type="ProgramStatus",Message=message,Error=isError==true,Finished=finished==true,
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

    run.OnServerEvent:Connect(function(player,source)
        if active then
            status(run,player,"Robot is already running",true,true)
            return
        end
        if type(source)~="string" or #source>MAX_SOURCE then
            status(run,player,"Invalid program or over 2000 characters",true,true)
            return
        end
        local tokens,tokenError=Tokenizer.Tokenize(source)
        if not tokens then status(run,player,tokenError or "Tokenizer error",true,true);return end
        local ast,parseError=Parser.Parse(tokens)
        if not ast then status(run,player,parseError or "Parser error",true,true);return end
        local job={Owner=player, Cancelled=false}
        active=job
        farmService.IsRunning=true
        task.spawn(function()
            -- Deliberately reset to origin to retain current prototype behavior.
            local ok,success,result=pcall(function()
                farmService.RobotX=0
                farmService.RobotZ=0
                farmService:MoveRobot(0,0)
                return Interpreter.Execute(ast,farmService,function(index,command,line,nodeType)
                    -- A distinct progress message carries the source line, so the
                    -- client highlights source rather than guessing from commands.
                    if active ~= job or job.Cancelled then return end
                    local description
                    if command then
                        description = commandLabel(index,command)
                    else
                        local labels = {
                            Assignment="Assignment",
                            IfStatement="Check condition",
                            ForLoop="For loop",
                            WhileLoop="While loop",
                        }
                        description = labels[nodeType] or "Executing statement"
                    end
                    run:FireClient(player,{
                        Type="ProgramStep",
                        Line=line,
                        Instruction=index,
                        Message=description,
                    })
                end,function()
                    return job.Cancelled or player.Parent==nil
                end)
            end)
            farmService.IsRunning=false
            if active==job then active=nil end
            if not ok then
                warn("[EditorServer] Interpreter internal error:",success)
                status(run,player,"Internal interpreter error",true,true)
            elseif success then
                status(run,player,"Program completed!",false,true)
            elseif result=="Program stopped" then
                status(run,player,"Program stopped",false,true)
            else
                status(run,player,tostring(result or "Program failed"),true,true)
            end
        end)
    end)

    stop.OnServerEvent:Connect(function(player)
        -- Only the owner of the current run may stop it.
        if active and active.Owner==player then
            active.Cancelled=true
        else
            status(run,player,"No owned program to stop",true,false)
        end
    end)

    storage.OnServerInvoke=function(player,action,slot,source)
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
                    data[tostring(slot)]=source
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
        local program=type(data)=="table" and data[tostring(slot)] or nil
        if type(program)~="string" then return false,"Slot is empty" end
        return true,program
    end

    game:GetService("Players").PlayerRemoving:Connect(function(player)
        lastStorageRequest[player.UserId]=nil
        if active and active.Owner==player then active.Cancelled=true end
    end)
end
return EditorServer
