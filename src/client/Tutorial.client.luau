-- Grow a Bot: Phase 6, first-run interactive tutorial.
-- Standalone client script; does not replace or modify the program editor.
-- Completion is saved server-side; replay from the dock is always possible.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local runRemote = ReplicatedStorage:WaitForChild("RunRobotProgram")
local completeRemote = ReplicatedStorage:WaitForChild("CompleteGrowABotTutorial")

local COLORS = {
    bg = Color3.fromRGB(23, 30, 44),
    panel = Color3.fromRGB(34, 44, 61),
    accent = Color3.fromRGB(64, 174, 116),
    text = Color3.fromRGB(239, 246, 253),
    muted = Color3.fromRGB(181, 198, 215),
    warning = Color3.fromRGB(244, 200, 122),
}

local function create(className, props, parent)
    local inst = Instance.new(className)
    for k, v in pairs(props) do inst[k] = v end
    inst.Parent = parent
    return inst
end
local function corner(inst, radius)
    create("UICorner", {CornerRadius = UDim.new(0, radius)}, inst)
end

local gui = create("ScreenGui", {
    Name = "GrowABotTutorial",
    ResetOnSpawn = false,
    DisplayOrder = 20,
    IgnoreGuiInset = false,
    Enabled = false,
}, playerGui)

local reopen = create("TextButton", {
    Name = "TutorialHelp", AnchorPoint = Vector2.new(0, 1),
    Position = UDim2.new(0, 16, 1, -16), Size = UDim2.fromOffset(120, 36),
    BackgroundColor3 = COLORS.panel, BorderSizePixel = 0,
    Font = Enum.Font.GothamBold, TextSize = 13,
    TextColor3 = COLORS.text, Text = "?  TUTORIAL", Visible = false,
}, gui)
corner(reopen, 8)

local card = create("Frame", {
    Name = "TutorialPanel", AnchorPoint = Vector2.new(0, 1),
    Position = UDim2.new(0, 16, 1, -60),
    Size = UDim2.fromOffset(352, 285),
    BackgroundColor3 = COLORS.bg, BorderSizePixel = 0,
}, gui)
corner(card, 12)
create("UIStroke", {Color = Color3.fromRGB(82, 104, 128), Transparency = 0.3, Thickness = 1}, card)

local title = create("TextLabel", {
    Name = "Heading", Position = UDim2.fromOffset(18, 15),
    Size = UDim2.new(1, -65, 0, 27), BackgroundTransparency = 1,
    Font = Enum.Font.GothamBold, TextSize = 17,
    TextColor3 = COLORS.text, TextXAlignment = Enum.TextXAlignment.Left,
    Text = "WELCOME TO GROW A BOT",
}, card)
local close = create("TextButton", {
    Name = "Close", Position = UDim2.new(1, -43, 0, 13),
    Size = UDim2.fromOffset(28, 28), BackgroundColor3 = COLORS.panel,
    BorderSizePixel = 0, Font = Enum.Font.GothamBold, TextSize = 17,
    Text = "×", TextColor3 = COLORS.text,
}, card)
corner(close, 6)

local progress = create("TextLabel", {
    Name = "Progress", Position = UDim2.fromOffset(18, 49),
    Size = UDim2.new(1, -36, 0, 20), BackgroundTransparency = 1,
    Font = Enum.Font.GothamMedium, TextSize = 12,
    TextColor3 = COLORS.muted, TextXAlignment = Enum.TextXAlignment.Left,
    Text = "STEP 1 OF 4",
}, card)
local track = create("Frame", {
    Position = UDim2.fromOffset(18, 76), Size = UDim2.new(1, -36, 0, 6),
    BackgroundColor3 = COLORS.panel, BorderSizePixel = 0,
}, card)
corner(track, 3)
local fill = create("Frame", {
    Size = UDim2.fromScale(0.25, 1), BackgroundColor3 = COLORS.accent,
    BorderSizePixel = 0,
}, track)
corner(fill, 3)

local body = create("TextLabel", {
    Name = "Instructions", Position = UDim2.fromOffset(18, 93),
    Size = UDim2.new(1, -36, 0, 100), BackgroundTransparency = 1,
    Font = Enum.Font.Gotham, TextSize = 14, TextWrapped = true,
    TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    TextColor3 = COLORS.text, Text = "",
}, card)
local feedback = create("TextLabel", {
    Name = "Feedback", Position = UDim2.fromOffset(18, 197),
    Size = UDim2.new(1, -36, 0, 32), BackgroundTransparency = 1,
    Font = Enum.Font.Gotham, TextSize = 12, TextWrapped = true,
    TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    TextColor3 = COLORS.warning, Text = "",
}, card)
local action = create("TextButton", {
    Name = "TutorialAction", Position = UDim2.new(0, 18, 1, -45),
    Size = UDim2.new(1, -36, 0, 32), BackgroundColor3 = COLORS.accent,
    BorderSizePixel = 0, Font = Enum.Font.GothamBold, TextSize = 13,
    TextColor3 = Color3.new(1, 1, 1), Text = "NEXT",
}, card)
corner(action, 7)

local stage = 1
local finished = false
local hasLoadedExample = false
local runningObserved = false
local runStartedAt = 0
local harvestAtStart = 0

local function getHarvestCount()
    local data = player:FindFirstChild("FarmData")
    local count = data and data:FindFirstChild("HarvestCount")
    return (count and count:IsA("IntValue")) and count.Value or 0
end
local function editorBox()
    -- Multi-bot editor windows have per-bot names. Teach Bot 01 by default.
    local editorGui = playerGui:FindFirstChild("RobotEditor_Bot1")
        or playerGui:FindFirstChild("RobotEditor")
    if not editorGui then return nil end
    editorGui.Enabled = true
    local input = editorGui:FindFirstChild("CodeInput", true)
    if input and input:IsA("TextBox") then return input end
    return nil
end
local function sampleProgram()
    -- Grow time is sourced from the shared config; keep wait in accepted range.
    local seconds = 25
    local ok, config = pcall(function()
        return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("CropConfig"))
    end)
    if ok and type(config) == "table" and type(config.Carrot) == "table" then
        local ticks = tonumber(config.Carrot.GrowthTicks)
        if ticks then seconds = math.clamp(math.ceil(ticks) + 2, 1, 60) end
    end
    return table.concat({
        "# Tutorial: plant a carrot and harvest it when ready",
        "robot.move_to(0, 0)",
        "if robot.is_empty():",
        '    robot.plant("Carrot")',
        "robot.wait(" .. tostring(seconds) .. ")",
        "if robot.is_ready():",
        "    robot.harvest()",
    }, "\n")
end

local steps = {
    {
        heading = "MEET YOUR ROBOT",
        description = "Your drone follows programs to work on your own farm. Each tile has an [x, z] coordinate. Let's teach it to grow a carrot.",
        button = "LET'S BEGIN",
    },
    {
        heading = "LOAD YOUR FIRST PROGRAM",
        description = "Open the code editor on the right. Tap below to load a safe example that plants a carrot at [0, 0], waits for growth, and harvests when ready.",
        button = "LOAD EXAMPLE CODE",
    },
    {
        heading = "RUN THE PROGRAM",
        description = "Click RUN in the code editor. Watch your drone move and execute instructions. We'll detect when the server starts running it.",
        button = "CHECK RUN STATUS",
    },
    {
        heading = "HARVEST A CROP",
        description = "Wait for the program to finish. The tutorial completes when your drone successfully harvests a crop. If it isn't ready yet, click RUN again.",
        button = "CHECK HARVEST",
    },
}

local function render()
    if finished then
        title.Text = "TUTORIAL COMPLETE!"
        progress.Text = "4 OF 4 STEPS COMPLETED"
        fill.Size = UDim2.fromScale(1, 1)
        body.Text = "You programmed your first harvest! Keep growing crops, earn coins, expand your farm, and upgrade your drone."
        feedback.Text = "You can replay this tutorial using the ? TUTORIAL button."
        feedback.TextColor3 = COLORS.muted
        action.Text = "FINISH"
        return
    end
    local step = steps[stage]
    title.Text = step.heading
    progress.Text = "STEP " .. stage .. " OF 4"
    fill.Size = UDim2.fromScale(stage / 4, 1)
    body.Text = step.description
    action.Text = step.button
end
local function hide()
    card.Visible = false
    reopen.Visible = false -- reopen from the bottom React toolbar
end
local function show()
    card.Visible = true
    reopen.Visible = false
end
local function markFinished()
    finished = true
    feedback.Text = ""
    render()
    -- The server independently checks whether the player harvested a crop.
    -- Replaying later never clears this saved completion flag.
    completeRemote:FireServer()
end
local function setStage(nextStage)
    if finished or nextStage <= stage then return end
    stage = nextStage
    feedback.Text = ""
    render()
end

close.MouseButton1Click:Connect(hide)
reopen.MouseButton1Click:Connect(function()
    -- After finishing, help button replays the walkthrough.
    if finished then
        finished = false
        stage = 1
        hasLoadedExample = false
        runningObserved = false
        render()
    end
    show()
end)

action.MouseButton1Click:Connect(function()
    if finished then hide(); return end
    if stage == 1 then
        setStage(2)
    elseif stage == 2 then
        local input = editorBox()
        if not input then
            feedback.Text = "Editor not found. Make sure the RobotEditor LocalScript is running."
            return
        end
        input.Text = sampleProgram()
        hasLoadedExample = true
        harvestAtStart = getHarvestCount()
        feedback.Text = "Example loaded. Read it, then press RUN in the editor."
        setStage(3)
    elseif stage == 3 then
        if runningObserved then
            setStage(4)
        else
            feedback.Text = "Press RUN in the editor first. Don't press this button to run code."
        end
    elseif stage == 4 then
        if getHarvestCount() > harvestAtStart then
            markFinished()
        else
            feedback.Text = "No successful harvest yet. Let the carrot grow, then run the program again."
        end
    end
end)

-- Server program events, already sent to the existing editor.
-- We only listen; we do not create any new remote or trust the client for rewards.
runRemote.OnClientEvent:Connect(function(message)
    if type(message) ~= "table" then return end
    if message.Type == "ProgramStep" and stage >= 3 and not finished then
        runningObserved = true
        runStartedAt = os.clock()
        setStage(4)
    elseif message.Type == "HarvestUpdate" and stage >= 3 and not finished then
        local count = tonumber(message.Count)
        if count and count > harvestAtStart then
            markFinished()
        end
    elseif message.Type == "ProgramStatus" and stage >= 3 and not finished then
        if message.Error then
            feedback.Text = "Program error: " .. tostring(message.Message or "Check the editor")
        elseif message.Finished and stage == 4 and not finished then
            feedback.Text = "Run finished. If no harvest occurred, wait for growth and run again."
        end
    end
end)

-- Also observe the replicated player-owned harvest count as a fallback.
task.spawn(function()
    local data = player:WaitForChild("FarmData", 30)
    if not data then return end
    local harvestValue = data:WaitForChild("HarvestCount", 30)
    if not harvestValue or not harvestValue:IsA("IntValue") then return end
    harvestValue.Changed:Connect(function()
        if stage >= 3 and not finished and harvestValue.Value > harvestAtStart then
            markFinished()
        end
    end)
end)

render()


-- React Dock compatibility: its tutorial icon increments this attribute on
-- TutorialHelp instead of clicking the (hidden) legacy launcher.
reopen:GetAttributeChangedSignal("DockToggleRequest"):Connect(function()
    if card.Visible then
        hide()
    else
        if finished then
            finished = false
            stage = 1
            hasLoadedExample = false
            runningObserved = false
            render()
        end
        show()
    end
end)

-- Read the player's true saved completion state before showing any tutorial,
-- so returning players do not see a brief welcome flash.
task.spawn(function()
    local data = player:WaitForChild("FarmData", 30)
    if not data then
        warn("[Tutorial] FarmData did not load; tutorial hidden for now")
        return
    end
    local completion = data:WaitForChild("TutorialCompleted", 30)
    if not completion or not completion:IsA("BoolValue") then
        warn("[Tutorial] TutorialCompleted missing; tutorial hidden for now")
        return
    end
    if not data:GetAttribute("TutorialDataReady") then
        data:GetAttributeChangedSignal("TutorialDataReady"):Wait()
    end
    gui.Enabled = true
    if completion.Value then
        card.Visible = false
        reopen.Visible = false -- dock icon remains available
    else
        card.Visible = true
        reopen.Visible = false
    end
end)
