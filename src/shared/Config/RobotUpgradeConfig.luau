-- Upgrade tiers are authoritative on the server. Client reads this for display only.
local RobotUpgradeConfig = {}
RobotUpgradeConfig.Movement = {
    {Level = 0, SpeedMultiplier = 1, Price = 0},
    {Level = 1, SpeedMultiplier = 1.2, Price = 150},
    {Level = 2, SpeedMultiplier = 1.4, Price = 400},
}
RobotUpgradeConfig.Farming = {
    {Level = 0, ActionMultiplier = 1, Price = 0},
    {Level = 1, ActionMultiplier = 0.8, Price = 300},
}
return RobotUpgradeConfig
