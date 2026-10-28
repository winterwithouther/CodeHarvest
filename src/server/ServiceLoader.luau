local ServiceLoader = {}

function ServiceLoader:Init(servicesFolder)
    for _, module in ipairs(servicesFolder:GetChildren()) do
        if module:IsA("ModuleScript") then
            local service = require(module)

            if type(service.Init) == "function" then
                service:Init()
            end
        end
    end
end

return ServiceLoader