local ServiceLoader = {}

function ServiceLoader:Init(servicesFolder)
    local services = {}

    -- Stage 1: Load all services
    for _, module in ipairs(servicesFolder:GetChildren()) do
        if module:IsA("ModuleScript") then
            local service = require(module)
            table.insert(services, service)
        end
    end

    -- Stage 2: Initialize all services
    for _, service in ipairs(services) do
        if type(service.Init) == "function" then
            service:Init()
        end
    end

    -- Stage 3: Start all services
    for _, service in ipairs(services) do
        if type(service.Start) == "function" then
            service:Start()
        end
    end

end

return ServiceLoader