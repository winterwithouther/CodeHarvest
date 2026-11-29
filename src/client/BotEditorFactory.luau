-- Generated from the user's Git-committed editor by repair_multibot.py.
-- Reusable window factory. Never run automatically; require from init.client.luau.
return function(botId)
    assert(type(botId)=="number" and botId%1==0 and botId>=1)
-- Grow a Bot: editor with line numbers, highlighting, indentation, error feedback,
-- cooperative Stop, and three server-persisted program slots.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local runRemote = ReplicatedStorage:WaitForChild("RunRobotProgram")
local stopRemote = ReplicatedStorage:WaitForChild("StopRobotProgram")
local storageRemote = ReplicatedStorage:WaitForChild("ProgramStorage")
local MAX_SOURCE = 2000 -- keep in sync with Tokenizer and server
local FONT_SIZE, LINE_HEIGHT, INDENT = 16, 20, "    "
local DEFAULT_CODE = table.concat({
    "# Grow a Bot | starter program",
    "for x in range(3):",
    "    for y in range(3):",
    "        robot.move_to(x, y)",
    "        if robot.is_empty():",
    '            robot.plant("Carrot")',
}, "\n")

local function new(class, props, parent)
    local object = Instance.new(class)
    for property, value in pairs(props) do object[property] = value end
    object.Parent = parent
    return object
end
local function rounded(object, radius)
    new("UICorner", {CornerRadius = UDim.new(0, radius)}, object)
end
local gui = new("ScreenGui", {Name="RobotEditor_Bot"..tostring(botId), ResetOnSpawn=false}, player:WaitForChild("PlayerGui"))
local panel = new("Frame", {
    Name="EditorPanel", Size=UDim2.fromOffset(500, 535), Position=UDim2.new(1,-520,0.5,-268),
    BackgroundColor3=Color3.fromRGB(24,30,44), BorderSizePixel=0,
}, gui)
rounded(panel, 12)
-- The title area acts as a drag handle; input is wired below after the shadow exists.
local dragHandle
new("TextLabel", {
    Size=UDim2.new(1,-20,0,42), Position=UDim2.fromOffset(10,8), BackgroundTransparency=1,
    Text="GROW A BOT  |  CODE EDITOR", Font=Enum.Font.GothamBold, TextSize=20,
    TextColor3=Color3.fromRGB(235,245,255), TextXAlignment=Enum.TextXAlignment.Left,
} , panel)
-- A transparent hit target only covers the title, not the code editor or toolbar.
dragHandle = new("TextButton", {
    Name = "DragHandle",
    Size = UDim2.new(1, -20, 0, 43),
    Position = UDim2.fromOffset(10, 7),
    Text = "",
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    AutoButtonColor = false,
    ZIndex = 5,
    Active = true,
}, panel)
local scroll = new("ScrollingFrame", {
    Name="CodeScroll", Size=UDim2.new(1,-20,0,344), Position=UDim2.fromOffset(10,55),
    BackgroundColor3=Color3.fromRGB(14,20,31), BorderSizePixel=0,
    ScrollBarThickness=7, ScrollBarImageColor3=Color3.fromRGB(100,140,160),
    ScrollingDirection=Enum.ScrollingDirection.XY, CanvasSize=UDim2.fromOffset(0,0),
    AutomaticCanvasSize=Enum.AutomaticSize.None, ClipsDescendants=true,
}, panel)
rounded(scroll, 7)
local gutterWidth = 43
local gutter = new("TextLabel", {
    Name="LineNumbers", Position=UDim2.fromOffset(2,8), Size=UDim2.fromOffset(gutterWidth-6,300),
    BackgroundTransparency=1, Font=Enum.Font.Code, TextSize=FONT_SIZE,
    TextColor3=Color3.fromRGB(119,139,162), TextXAlignment=Enum.TextXAlignment.Right,
    TextYAlignment=Enum.TextYAlignment.Top, TextWrapped=false, RichText=false, Text="1",
}, scroll)
local errorStripe = new("Frame", {
    Name="ErrorLineHighlight", Position=UDim2.fromOffset(0,8), Size=UDim2.fromOffset(480,LINE_HEIGHT),
    BackgroundColor3=Color3.fromRGB(110,36,48), BackgroundTransparency=0.28,
    BorderSizePixel=0, Visible=false, ZIndex=1,
}, scroll)
-- Underlay for the currently executing source line (different from red errors).
local executionStripe = new("Frame", {
    Name="ExecutionLineHighlight", Position=UDim2.fromOffset(0,8),
    Size=UDim2.fromOffset(480,LINE_HEIGHT), BackgroundColor3=Color3.fromRGB(45,115,90),
    BackgroundTransparency=0.46, BorderSizePixel=0, Visible=false, ZIndex=1,
}, scroll)
local highlighted = new("TextLabel", {
    Name="SyntaxHighlight", Position=UDim2.fromOffset(gutterWidth+8,8),
    Size=UDim2.fromOffset(425,300), BackgroundTransparency=1,
    Font=Enum.Font.Code, TextSize=FONT_SIZE, TextWrapped=false, RichText=true,
    TextColor3=Color3.fromRGB(224,232,244), TextXAlignment=Enum.TextXAlignment.Left,
    TextYAlignment=Enum.TextYAlignment.Top, Text="", ZIndex=2,
}, scroll)
local editor = new("TextBox", {
    Name="CodeInput", Position=UDim2.fromOffset(gutterWidth+8,8),
    Size=UDim2.fromOffset(425,300), BackgroundTransparency=1, BorderSizePixel=0,
    Font=Enum.Font.Code, TextSize=FONT_SIZE, TextScaled=false, TextWrapped=false,
    TextXAlignment=Enum.TextXAlignment.Left, TextYAlignment=Enum.TextYAlignment.Top,
    TextColor3=Color3.fromRGB(224,232,244), TextTransparency=1,
    PlaceholderText="Write your program here...", PlaceholderColor3=Color3.fromRGB(110,128,145),
    ClearTextOnFocus=false, MultiLine=true, TextEditable=true, Text=DEFAULT_CODE, ZIndex=3,
}, scroll)

local function makeButton(name, text, x, y, w, color)
    local button = new("TextButton", {
        Name=name, Position=UDim2.fromOffset(x,y), Size=UDim2.fromOffset(w,35),
        BackgroundColor3=color, BorderSizePixel=0, Text=text,
        TextColor3=Color3.fromRGB(255,255,255), TextSize=12, Font=Enum.Font.GothamBold,
    }, panel)
    rounded(button,6)
    return button
end
local runButton = makeButton("Run", "RUN", 10, 409, 95, Color3.fromRGB(43,142,87))
local stopButton = makeButton("Stop", "STOP", 112, 409, 95, Color3.fromRGB(146,62,67))
local unindentButton = makeButton("Unindent", "UNINDENT", 214, 409, 90, Color3.fromRGB(62,81,104))
local saveButton = makeButton("Save", "SAVE", 311, 409, 82, Color3.fromRGB(57,90,154))
local loadButton = makeButton("Load", "LOAD", 400, 409, 87, Color3.fromRGB(57,90,154))
new("TextLabel", {
    Position=UDim2.fromOffset(12,451), Size=UDim2.fromOffset(42,26), BackgroundTransparency=1,
    Font=Enum.Font.Gotham, TextSize=13, Text="Slot:", TextColor3=Color3.fromRGB(220,229,240),
}, panel)
local slotInput = new("TextBox", {
    Name="SlotInput", Position=UDim2.fromOffset(58,452), Size=UDim2.fromOffset(50,25),
    BackgroundColor3=Color3.fromRGB(13,20,30), Text="1", Font=Enum.Font.Code,
    TextSize=15, TextColor3=Color3.fromRGB(240,244,248), ClearTextOnFocus=false,
}, panel)
rounded(slotInput,4)
local status = new("TextLabel", {
    Name="Status", Position=UDim2.fromOffset(119,450), Size=UDim2.new(1,-131,0,32),
    BackgroundTransparency=1, Text="Ready", Font=Enum.Font.Gotham,
    TextSize=12, TextWrapped=true, TextXAlignment=Enum.TextXAlignment.Left,
    TextColor3=Color3.fromRGB(235,239,244),
}, panel)
local positionLabel = new("TextLabel", {
    Position=UDim2.fromOffset(12,488), Size=UDim2.new(1,-24,0,23),
    BackgroundTransparency=1, Text="Ln 1, Col 1   |   Shift+Tab: unindent   |   2000 char max",
    Font=Enum.Font.Code, TextSize=12, TextXAlignment=Enum.TextXAlignment.Left,
    TextColor3=Color3.fromRGB(155,174,193),
}, panel)
local harvestCounter = new("TextLabel", {
    Name="HarvestCounter", Size=UDim2.fromOffset(210,28), Position=UDim2.fromOffset(10,6),
    BackgroundTransparency=1, Font=Enum.Font.GothamBold, TextSize=16,
    TextColor3=Color3.fromRGB(255,215,100), TextXAlignment=Enum.TextXAlignment.Left,
    Text="Harvested: 0",
}, gui)

-- Highlight using a parallel, noninteractive RichText TextLabel, not the TextBox itself.
-- Both share the exact same font, size, position and unwrapped layout.
local palette = {
    keyword="#C79BF2", string="#E8BE83", number="#A8D9FF",
    comment="#77918B", method="#81DDB8", normal="#DCE8F4",
}
local KEYWORDS = { ["for"]=true,["in"]=true,["range"]=true,["if"]=true,["elif"]=true,
    ["else"]=true,["while"]=true,["not"]=true,["and"]=true,["or"]=true,
    ["True"]=true,["False"]=true }
local function xmlEscape(s)
    return s:gsub("&","&amp;"):gsub("<","&lt;"):gsub(">","&gt;"):gsub('"',"&quot;")
end
local function color(s, category)
    return '<font color="' .. palette[category] .. '">' .. xmlEscape(s) .. '</font>'
end
local function highlightLine(line)
    local result = {}
    local i = 1
    while i <= #line do
        local char = line:sub(i,i)
        local category, segment
        if char == "#" then
            segment, category = line:sub(i), "comment"
        elseif char == '"' or char == "'" then
            local j = i + 1
            while j <= #line do
                if line:sub(j,j) == "\\" then j += 2
                elseif line:sub(j,j) == char then j += 1; break
                else j += 1 end
            end
            segment, category = line:sub(i,j-1), "string"
        elseif char:match("[%a_]") then
            local j=i+1
            while j<=#line and line:sub(j,j):match("[%w_]") do j+=1 end
            segment=line:sub(i,j-1)
            category = KEYWORDS[segment] and "keyword" or (line:sub(1,i-1):match("robot%.$") and "method" or "normal")
        elseif char:match("%d") then
            local j=i+1
            while j<=#line and line:sub(j,j):match("[%d%.]") do j+=1 end
            segment, category = line:sub(i,j-1), "number"
        else
            segment, category = char, "normal"
        end
        table.insert(result, color(segment,category))
        i += #segment
    end
    return table.concat(result)
end
local function countLinesAndWidth(text)
    local lines, longest = {}, 0
    for line in (text .. "\n"):gmatch("(.-)\n") do
        table.insert(lines, line)
        local size = TextService:GetTextSize(line=="" and " " or line,FONT_SIZE,Enum.Font.Code,Vector2.new(10000,LINE_HEIGHT))
        longest = math.max(longest,size.X)
    end
    return lines, longest
end
local lastErrorLine = nil
local activeExecutionLine = nil
-- Empty lines and comment-only lines are not executable instructions.
local function isExecutableLine(line)
    if type(line) ~= "number" or line % 1 ~= 0 or line < 1 then
        return false
    end
    local index = 1
    for sourceLine in (editor.Text .. "\n"):gmatch("(.-)\n") do
        if index == line then
            return sourceLine:match("^%s*$") == nil
                and sourceLine:match("^%s*#") == nil
        end
        index += 1
    end
    return false
end

local function redraw()
    local lines, width = countLinesAndWidth(editor.Text)
    local contentWidth = math.max(scroll.AbsoluteSize.X-65, width+20)
    local contentHeight = math.max(scroll.AbsoluteSize.Y-20, #lines*LINE_HEIGHT+20)
    editor.Size=UDim2.fromOffset(contentWidth,contentHeight)
    highlighted.Size=editor.Size
    gutter.Size=UDim2.fromOffset(gutterWidth-6,contentHeight)
    errorStripe.Size=UDim2.fromOffset(contentWidth+gutterWidth+8,LINE_HEIGHT)
    executionStripe.Size=UDim2.fromOffset(contentWidth+gutterWidth+8,LINE_HEIGHT)
    scroll.CanvasSize=UDim2.fromOffset(contentWidth+gutterWidth+25,contentHeight+18)
    local nums, formatted={},{}
    for index,line in ipairs(lines) do
        nums[index]=tostring(index)
        formatted[index]=highlightLine(line)
    end
    gutter.Text=table.concat(nums,"\n")
    highlighted.Text=table.concat(formatted,"\n")
    errorStripe.Visible = lastErrorLine~=nil and lastErrorLine>=1 and lastErrorLine<=#lines
    if errorStripe.Visible then
        errorStripe.Position=UDim2.fromOffset(0,8+(lastErrorLine-1)*LINE_HEIGHT)
    end
    executionStripe.Visible = not errorStripe.Visible
        and activeExecutionLine ~= nil
        and activeExecutionLine >= 1 and activeExecutionLine <= #lines
    if executionStripe.Visible then
        executionStripe.Position = UDim2.fromOffset(
            0, 8 + (activeExecutionLine - 1) * LINE_HEIGHT
        )
    end
end

-- Bring the executing statement into view without changing the typing caret.
local function showExecutingLine(line)
    if not isExecutableLine(line) then return end
    activeExecutionLine = line
    redraw()
    local y = 8 + (line - 1) * LINE_HEIGHT
    local top = scroll.CanvasPosition.Y
    local height = scroll.AbsoluteSize.Y
    if y < top + LINE_HEIGHT or y + LINE_HEIGHT > top + height - LINE_HEIGHT then
        scroll.CanvasPosition = Vector2.new(
            scroll.CanvasPosition.X,
            math.max(0, y - math.floor(height * 0.35))
        )
    end
end

local previousText=editor.Text
local changing=false
local function setTextAndCursor(text,cursor,selection)
    changing=true
    editor.Text=text
    previousText=text
    changing=false
    redraw()
    if cursor and editor:IsFocused() then
        task.defer(function()
            if editor:IsFocused() then
                editor.CursorPosition=math.clamp(cursor,1,#editor.Text+1)
                editor.SelectionStart=selection or -1
            end
        end)
    end
end
local function cursorLineColumn()
    local cursor=editor.CursorPosition
    if cursor < 1 then return 1,1 end
    local before=editor.Text:sub(1,cursor-1)
    local _, line=before:gsub("\n","\n")
    local last=before:match("([^\n]*)$") or ""
    return line+1,#last+1
end
local function updateCursor()
    local line,column=cursorLineColumn()
    positionLabel.Text=("Ln %d, Col %d  |  Shift+Tab: unindent  |  %d/%d chars"):format(
        line,column,#editor.Text,MAX_SOURCE)
    if editor:IsFocused() then
        local y=(line-1)*LINE_HEIGHT
        local viewport=scroll.AbsoluteSize.Y
        local top=scroll.CanvasPosition.Y
        if y<top then scroll.CanvasPosition=Vector2.new(scroll.CanvasPosition.X,math.max(y-10,0))
        elseif y+LINE_HEIGHT>top+viewport then
            scroll.CanvasPosition=Vector2.new(scroll.CanvasPosition.X,y+LINE_HEIGHT-viewport+10)
        end
    end
end
editor:GetPropertyChangedSignal("Text"):Connect(function()
    if changing then return end
    local text=editor.Text
    local prefix=0
    while prefix<math.min(#text,#previousText) and text:sub(prefix+1,prefix+1)==previousText:sub(prefix+1,prefix+1) do
        prefix+=1
    end
    local beforeRemainder=previousText:sub(prefix+1)
    local afterRemainder=text:sub(prefix+1)
    local insertedNewline=afterRemainder:sub(1,1)=="\n" and afterRemainder:sub(2)==beforeRemainder
    local nextCursor=nil
    if insertedNewline then
        local previousLine=text:sub(1,prefix):match("([^\n]*)$") or ""
        local spaces=previousLine:match("^( *)") or ""
        if previousLine:match(":%s*$") then spaces ..= INDENT end
        text=text:sub(1,prefix+1)..spaces..text:sub(prefix+2)
        nextCursor=prefix+2+#spaces
    end
    if text:find("\t",1,true) then
        local oldLength=#text
        text=text:gsub("\t",INDENT)
        if nextCursor then nextCursor+=#text-oldLength end
    end
    if text~=editor.Text then setTextAndCursor(text,nextCursor)
    else previousText=text; redraw() end
    if lastErrorLine then lastErrorLine=nil; redraw() end
    updateCursor()
end)
editor:GetPropertyChangedSignal("CursorPosition"):Connect(updateCursor)
scroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(redraw)

-- Native TextBox cursor/selection while focused; highlighted preview otherwise.
-- Roblox does not reliably show its caret on a fully transparent TextBox.
local function updateTextLayers()
    local focused = editor:IsFocused()
    editor.TextTransparency = focused and 0 or 1
    highlighted.Visible = not focused
end
editor.Focused:Connect(updateTextLayers)
editor.FocusLost:Connect(updateTextLayers)
updateTextLayers()

-- Unindent the current line, or each line touched by a text selection.
local function unindentSelection()
    if not editor:IsFocused() then editor:CaptureFocus() end
    local text=editor.Text
    local cursor=editor.CursorPosition
    if cursor<1 then cursor=#text+1 end
    local selection=editor.SelectionStart
    local first=selection>=1 and math.min(cursor,selection) or cursor
    local last=selection>=1 and math.max(cursor,selection) or cursor
    local firstStart=(text:sub(1,first-1):match(".*()\n") or 0)+1
    local lastStart=(text:sub(1,math.max(last-1,0)):match(".*()\n") or 0)+1
    local prefix=text:sub(1,firstStart-1)
    local range=text:sub(firstStart,last-1)
    local suffix=text:sub(last)
    -- If no selection, extend to end of the current line.
    if selection<1 then
        local ending=text:find("\n",firstStart,true) or (#text+1)
        range=text:sub(firstStart,ending-1)
        suffix=text:sub(ending)
    end
    local removed=0
    local processed={}
    for line in (range.."\n"):gmatch("(.-)\n") do
        local n=math.min(4,#(line:match("^ *") or ""))
        removed+=n
        table.insert(processed,line:sub(n+1))
    end
    local updated=prefix..table.concat(processed,"\n")..suffix
    setTextAndCursor(updated,math.max(firstStart,cursor-removed))
end
unindentButton.MouseButton1Click:Connect(unindentSelection)
UserInputService.InputBegan:Connect(function(input,processed)
    if input.KeyCode~=Enum.KeyCode.Tab or not editor:IsFocused() then return end
    if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift) then
        unindentSelection()
    elseif not processed then
        local pos=editor.CursorPosition
        if pos<1 then return end
        setTextAndCursor(editor.Text:sub(1,pos-1)..INDENT..editor.Text:sub(pos),pos+4)
    end
end)

local running=false
local clearExecutionHighlight -- installed by the animation section below
local function finishExecution()
    running=false
    editor.TextEditable=true
    if clearExecutionHighlight then
        clearExecutionHighlight()
    else
        activeExecutionLine=nil
        redraw()
    end
end
local function report(message, isError)
    status.Text=tostring(message)
    status.TextColor3=isError and Color3.fromRGB(255,140,146) or Color3.fromRGB(221,238,233)
    if isError then
        local line=tostring(message):match("[Ll]ine%s*[:#]?%s*(%d+)")
        lastErrorLine=line and tonumber(line) or nil
    else lastErrorLine=nil end
    redraw()
    if lastErrorLine then
        scroll.CanvasPosition=Vector2.new(scroll.CanvasPosition.X,math.max(0,(lastErrorLine-2)*LINE_HEIGHT))
    end
end
runButton.MouseButton1Click:Connect(function()
    if running then return end
    if #editor.Text>MAX_SOURCE then report("Program exceeds 2000 characters",true);return end
    running=true
    activeExecutionLine=nil
    editor:ReleaseFocus()
    editor.TextEditable=false -- keep source lines stable during the run
    redraw()
    report("Submitting...",false)
    runRemote:FireServer(botId,editor.Text)
end)
stopButton.MouseButton1Click:Connect(function()
    stopRemote:FireServer(botId)
    report("Stop requested...",false)
end)
local function slotNumber()
    local n=tonumber(slotInput.Text)
    if not n or n%1~=0 or n<1 or n>3 then
        report("Choose slot 1, 2 or 3",true)
        return nil
    end
    return n
end
local storing=false
local function storage(action)
    if storing then return end
    if running and action == "Load" then
        report("Stop the program before loading another file",true)
        return
    end
    local slot=slotNumber()
    if not slot then return end
    if action=="Save" and #editor.Text>MAX_SOURCE then
        report("Program exceeds 2000 characters",true);return
    end
    storing=true
    report(action.." slot "..slot.."...",false)
    task.spawn(function()
        local ok,success,result=pcall(function()
            return storageRemote:InvokeServer(action,botId,slot,action=="Save" and editor.Text or nil)
        end)
        storing=false
        if not ok then report("Storage request failed",true)
        elseif not success then report(result or "Storage failed",true)
        elseif action=="Load" then
            setTextAndCursor(result)
            report("Loaded slot "..slot,false)
        else report("Saved slot "..slot,false) end
    end)
end
saveButton.MouseButton1Click:Connect(function() storage("Save") end)
loadButton.MouseButton1Click:Connect(function() storage("Load") end)
runRemote.OnClientEvent:Connect(function(message)
    if type(message)=="table" and (message.Type=="ProgramStep" or message.Type=="ProgramStatus")
        and message.BotId~=botId then return end
    if type(message)=="table" then
        if message.Type=="HarvestUpdate" then
            harvestCounter.Text="Harvested: "..tostring(message.Count)
        elseif message.Type=="ProgramStep" then
            if running and isExecutableLine(message.Line) then
                showExecutingLine(message.Line)
                status.Text = ("Line %s  |  %s"):format(
                    tostring(message.Line or "?"),
                    tostring(message.Message or "Executing")
                )
                status.TextColor3=Color3.fromRGB(133,239,179)
            end
        elseif message.Type=="ProgramStatus" then
            report(message.Message or "",message.Error==true)
            if message.Finished then finishExecution() end
        end
    else
        local text=tostring(message)
        report(text,text:lower():find("error",1,true)~=nil or text:lower():find("line",1,true)~=nil)
        if text=="Program completed!" or text=="Program stopped" then
            finishExecution()
        end
    end
end)
redraw()
updateCursor()
updateTextLayers()

-- ==========================================
-- VISUAL POLISH (presentation only)
-- All input, remote, execution, and storage logic above is unchanged.
-- ==========================================

local UI_THEME = {
    panel = Color3.fromRGB(23, 31, 45),
    editor = Color3.fromRGB(12, 20, 31),
    border = Color3.fromRGB(66, 85, 105),
    text = Color3.fromRGB(234, 242, 250),
    muted = Color3.fromRGB(145, 164, 185),
    green = Color3.fromRGB(36, 146, 97),
    red = Color3.fromRGB(158, 67, 78),
    blue = Color3.fromRGB(54, 94, 152),
    slate = Color3.fromRGB(61, 82, 105),
}

-- Shadow sits behind the existing panel, leaving its layout unchanged.
local shadow = new("Frame", {
    Name = "EditorShadow",
    Position = panel.Position + UDim2.fromOffset(0, 9),
    Size = panel.Size + UDim2.fromOffset(0, 5),
    BackgroundColor3 = Color3.fromRGB(4, 9, 16),
    BackgroundTransparency = 0.45,
    BorderSizePixel = 0,
    ZIndex = 0,
    Active = false,
}, gui)
rounded(shadow, 16)

-- ==========================================
-- DRAGGABLE EDITOR WINDOW
-- Drag using the title bar, with mouse or touch.
-- The shadow follows the panel as it moves.
-- ==========================================
local dragging = false
local dragStart = nil
local panelStart = nil
local dragInput = nil

local function keepPanelInView(x, y)
    local camera = workspace.CurrentCamera
    if not camera then
        return x, y
    end
    local viewport = camera.ViewportSize
    local width = panel.AbsoluteSize.X
    local height = panel.AbsoluteSize.Y
    -- Keep the title bar reachable even on smaller viewports.
    local minX, maxX = -width + 100, viewport.X - 100
    local minY, maxY = 0, math.max(0, viewport.Y - 52)
    return math.clamp(x, minX, maxX), math.clamp(y, minY, maxY)
end

local function positionShadow()
    shadow.Position = panel.Position + UDim2.fromOffset(0, 9)
end
panel:GetPropertyChangedSignal("Position"):Connect(positionShadow)

local function updateDrag(input)
    if not dragging or not dragStart or not panelStart then
        return
    end
    local delta = input.Position - dragStart
    local x = panelStart.X.Offset + delta.X
    local y = panelStart.Y.Offset + delta.Y
    -- Offset coordinates give consistent positioning after the first drag.
    if panelStart.X.Scale ~= 0 or panelStart.Y.Scale ~= 0 then
        local camera = workspace.CurrentCamera
        if camera then
            local size = camera.ViewportSize
            x += panelStart.X.Scale * size.X
            y += panelStart.Y.Scale * size.Y
        end
    end
    x, y = keepPanelInView(x, y)
    panel.Position = UDim2.fromOffset(x, y)
end

dragHandle.InputBegan:Connect(function(input)
    if input.UserInputType ~= Enum.UserInputType.MouseButton1
        and input.UserInputType ~= Enum.UserInputType.Touch then
        return
    end
    dragging = true
    dragInput = input
    dragStart = input.Position
    panelStart = panel.Position
end)

UserInputService.InputChanged:Connect(function(input)
    if not dragging then
        return
    end
    if dragInput and dragInput.UserInputType == Enum.UserInputType.Touch then
        if input == dragInput then
            updateDrag(input)
        end
    elseif input.UserInputType == Enum.UserInputType.MouseMovement then
        updateDrag(input)
    end
end)

UserInputService.InputEnded:Connect(function(input)
    if not dragging then
        return
    end
    if input == dragInput or (
        dragInput
        and dragInput.UserInputType == Enum.UserInputType.MouseButton1
        and input.UserInputType == Enum.UserInputType.MouseButton1
    ) then
        dragging = false
        dragInput = nil
        dragStart = nil
        panelStart = nil
    end
end)

panel.BackgroundColor3 = UI_THEME.panel
scroll.BackgroundColor3 = UI_THEME.editor
scroll.ScrollBarImageColor3 = Color3.fromRGB(100, 155, 160)
scroll.ScrollBarThickness = 6

new("UIStroke", {
    Name = "PanelOutline",
    Color = UI_THEME.border,
    Thickness = 1,
    Transparency = 0.28,
    ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
}, panel)

new("UIStroke", {
    Name = "CodeOutline",
    Color = UI_THEME.border,
    Thickness = 1,
    Transparency = 0.34,
    ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
}, scroll)

new("UIGradient", {
    Name = "PanelShading",
    Rotation = 90,
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(32, 43, 60)),
        ColorSequenceKeypoint.new(1, UI_THEME.panel),
    }),
}, panel)

-- Accent bar at the top of the editor panel.
new("Frame", {
    Name = "AccentBar",
    Size = UDim2.new(1, -28, 0, 3),
    Position = UDim2.fromOffset(14, 2),
    BackgroundColor3 = Color3.fromRGB(91, 214, 154),
    BackgroundTransparency = 0.12,
    BorderSizePixel = 0,
    ZIndex = 2,
}, panel)

-- Modernize existing labels and inputs without replacing them.
gutter.TextColor3 = UI_THEME.muted
positionLabel.TextColor3 = UI_THEME.muted
slotInput.BackgroundColor3 = Color3.fromRGB(13, 23, 35)
new("UIStroke", {
    Name = "SlotOutline", Color = UI_THEME.border,
    Thickness = 1, Transparency = 0.4,
}, slotInput)

runButton.BackgroundColor3 = UI_THEME.green
stopButton.BackgroundColor3 = UI_THEME.red
saveButton.BackgroundColor3 = UI_THEME.blue
loadButton.BackgroundColor3 = UI_THEME.blue
unindentButton.BackgroundColor3 = UI_THEME.slate

local function addButtonMotion(button)
    local baseColor = button.BackgroundColor3
    local hoverColor = baseColor:Lerp(Color3.new(1, 1, 1), 0.13)
    local pressColor = baseColor:Lerp(Color3.fromRGB(7, 12, 20), 0.18)
    local quick = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    local isHovering = false
    local isPressed = false
    local scale = new("UIScale", {Scale = 1}, button)

    new("UIStroke", {
        Name = "ButtonOutline", Color = baseColor:Lerp(Color3.new(1,1,1), 0.24),
        Thickness = 1, Transparency = 0.62,
    }, button)

    local function animate()
        local targetColor = isPressed and pressColor
            or (isHovering and hoverColor or baseColor)
        local targetScale = isPressed and 0.97
            or (isHovering and 1.025 or 1)
        TweenService:Create(button, quick, {BackgroundColor3 = targetColor}):Play()
        TweenService:Create(scale, quick, {Scale = targetScale}):Play()
    end

    button.MouseEnter:Connect(function()
        isHovering = true
        animate()
    end)
    button.MouseLeave:Connect(function()
        isHovering = false
        isPressed = false
        animate()
    end)
    button.MouseButton1Down:Connect(function()
        isPressed = true
        animate()
    end)
    button.MouseButton1Up:Connect(function()
        isPressed = false
        animate()
    end)
end

for _, button in ipairs({
    runButton, stopButton, unindentButton, saveButton, loadButton,
}) do
    addButtonMotion(button)
end

-- Smoothly follow the active execution line without interfering with the caret.
-- We call the existing highlighter and tween only its scroll movement.
local originalShowExecutingLine = showExecutingLine
local canvasTween = nil
showExecutingLine = function(line)
    local oldPosition = scroll.CanvasPosition
    originalShowExecutingLine(line)
    local newPosition = scroll.CanvasPosition

    if canvasTween then
        canvasTween:Cancel()
        canvasTween = nil
    end

    if (newPosition - oldPosition).Magnitude > 2 then
        scroll.CanvasPosition = oldPosition
        canvasTween = TweenService:Create(
            scroll,
            TweenInfo.new(0.19, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
            {CanvasPosition = newPosition}
        )
        canvasTween:Play()
    end
end

-- ==========================================
-- EXECUTION HIGHLIGHT: FADE OUT / FADE IN
-- Keep the smooth scrolling wrapper above. The highlight transitions
-- only on actual code statements, never blank or comment-only lines.
-- ==========================================
local scrollToExecutionLine = showExecutingLine
-- Ghost of the previous line fades out while the next one fades in.
-- Two overlays ensure fast loops never get stuck waiting for a tween.
local previousLineStripe = executionStripe:Clone()
previousLineStripe.Name = "PreviousExecutionLineFade"
previousLineStripe.Visible = false
previousLineStripe.Parent = scroll
local previousLineTween = nil
local highlightTween = nil
local highlightTransition = 0
local FADE_OUT = TweenInfo.new(0.075, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local FADE_IN = TweenInfo.new(0.17, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local HIGHLIGHT_VISIBLE = 0.43

local function cancelHighlightTween()
    if highlightTween then
        highlightTween:Cancel()
        highlightTween = nil
    end
end

showExecutingLine = function(line)
    if not isExecutableLine(line) then
        return
    end

    highlightTransition += 1
    cancelHighlightTween()

    if activeExecutionLine == line and executionStripe.Visible then
        -- Repeated loop iterations on the same line shouldn't flicker.
        scrollToExecutionLine(line)
        return
    end

    -- Copy the outgoing line so it can fade away independently.
    if previousLineTween then
        previousLineTween:Cancel()
        previousLineTween = nil
    end
    if executionStripe.Visible and activeExecutionLine ~= nil then
        previousLineStripe.Position = executionStripe.Position
        previousLineStripe.Size = executionStripe.Size
        previousLineStripe.BackgroundTransparency = executionStripe.BackgroundTransparency
        previousLineStripe.Visible = true
        previousLineTween = TweenService:Create(
            previousLineStripe, FADE_OUT,
            {BackgroundTransparency = 1}
        )
        previousLineTween.Completed:Once(function(state)
            if state == Enum.PlaybackState.Completed then
                previousLineStripe.Visible = false
            end
        end)
        previousLineTween:Play()
    else
        previousLineStripe.Visible = false
    end

    -- Immediately follow the incoming statement, even during rapid loops.
    scrollToExecutionLine(line)
    executionStripe.BackgroundTransparency = 1
    executionStripe.Visible = true
    highlightTween = TweenService:Create(
        executionStripe, FADE_IN,
        {BackgroundTransparency = HIGHLIGHT_VISIBLE}
    )
    highlightTween:Play()
end

clearExecutionHighlight = function()
    highlightTransition += 1
    local currentTransition = highlightTransition
    cancelHighlightTween()
    if previousLineTween then
        previousLineTween:Cancel()
        previousLineTween = nil
    end
    previousLineStripe.Visible = false
    activeExecutionLine = nil

    if not executionStripe.Visible then
        redraw()
        return
    end

    highlightTween = TweenService:Create(
        executionStripe, FADE_OUT,
        {BackgroundTransparency = 1}
    )
    highlightTween.Completed:Once(function(state)
        if state == Enum.PlaybackState.Completed
            and currentTransition == highlightTransition then
            executionStripe.Visible = false
            redraw()
        end
    end)
    highlightTween:Play()
end

print("[GrowABot] Editor visual polish initialized")

print("[GrowABot] Enhanced code editor initialized")

    gui:SetAttribute("BotId", botId)
    panel.Position=UDim2.new(1,-520-(botId-1)*36,0.5,-268+(botId-1)*36)
    local title=panel:FindFirstChildWhichIsA("TextLabel")
    if title then title.Text=string.format("BOT %02d  |  CODE EDITOR",botId) end
    if not panel:FindFirstChild("MinimizeEditor") then
        local minimize=Instance.new("TextButton")
        minimize.Name="MinimizeEditor"
        minimize.AnchorPoint=Vector2.new(1,0)
        minimize.Position=UDim2.new(1,-12,0,12)
        minimize.Size=UDim2.fromOffset(32,28)
        minimize.Text="−"
        minimize.TextSize=22
        minimize.Font=Enum.Font.GothamBold
        minimize.TextColor3=Color3.fromRGB(235,245,252)
        minimize.BackgroundColor3=Color3.fromRGB(52,68,86)
        minimize.BorderSizePixel=0
        minimize.ZIndex=20
        minimize.Parent=panel
        local corner=Instance.new("UICorner")
        corner.CornerRadius=UDim.new(0,7)
        corner.Parent=minimize
        minimize.Activated:Connect(function() gui.Enabled=false end)
    end
    return gui
end
