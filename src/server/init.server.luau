
print("[CodeHarvest] Starting server...")

local ServiceLoader = require(script.ServiceLoader)

ServiceLoader:Init(script.Services)

print("[CodeHarvest] Server initialization complete!")


local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Language = ReplicatedStorage.Shared.Language
local Tokenizer = require(Language.Tokenizer)
local Parser = require(Language.Parser)

local source = [[for i in range(3):
    robot.move_to(i, 0)
    robot.plant("Carrot")
robot.move_to(4, 4)]]

local tokens, tokenError = Tokenizer.Tokenize(source)

if not tokens then
    warn("[Tokenizer]", tokenError)
else
    local ast, parseError = Parser.Parse(tokens)

    if not ast then
        warn("[Parser]", parseError)
    else
        print("[Parser] Successfully parsed program!")

        for _, node in ipairs(ast.Body) do
            print("[Parser] Node:", node.Type)

            if node.Type == "ForLoop" then
                print("Variable:", node.Variable)
                print("Iterations:", node.Count)
                print("Body statements:", #node.Body)

                for _, statement in ipairs(node.Body) do
                    print("  Method:", statement.Method)
                end
            end
        end
    end
end
