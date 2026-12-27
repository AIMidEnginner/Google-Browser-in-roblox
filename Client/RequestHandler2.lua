local module = {}

local Evs2 = game:GetService("ReplicatedStorage"):WaitForChild("Events"):WaitForChild("URL")

local webtemp = script.webTempUi
local https = game:GetService("HttpService")

local WebEngine = require(script.Parent.WebEngine)
local CSSEncoder = require(script.Parent.Mods.CSSEncoder)
local HTMLEncoder = require(script.Parent.Mods.HTMLEncoder)
local LSEncoder = require(script.Parent.Mods.LSEncoder)

local arrows = require(script.Parent.Mods.Arrows)

local conns = {}

function Search(responde)
	if responde.err == 500 then
		warn("Error 500: " .. responde.message)
		return
	end

	for _, v in script.Parent.Parent.FirstPage.ScrollingFrame:GetChildren() do
		if v:IsA("Frame") then v:Destroy() end
	end

	for _, v in responde.results do
		local n = webtemp:Clone()
		n.URL.Value = v.MetaData.URL or ""
		n.nn.Text = v.MetaData.Namee or ""
		n.nn1.Text = v.MetaData.URL or ""
		n.nn2.Text = v.MetaData.Desc or ""
		n.Parent = script.Parent.Parent.FirstPage.ScrollingFrame

		conns[n] = n.TextButton.Activated:Connect(function()
			arrows.NavigateUrl(n.URL.Value)

			local data = {
				userid = game.Players.LocalPlayer.UserId,
				URL = n.URL.Value
			}

			Evs2:FireServer(data)
		end)
	end
end

function URLHandle(data)
	if not data or not data[1] or not data[1].PageVisualData then
		warn("URLHandle: Otrzymano niepełne lub puste dane!")
		return
	end

	local pageData = data[1].PageVisualData

	-- Structure (Surowy string HTML -> Parsowanie przez HTMLEncoder na tabelę dla WebEngine)
	local structureTable = {}
	local rawStructure = pageData.Structure or ""

	if rawStructure ~= "" then
		local success, result = pcall(function()
			return HTMLEncoder.Parse(rawStructure)
		end)
		if success and typeof(result) == "table" then
			structureTable = result
		else
			local jsonSuccess, jsonResult = pcall(function()
				return https:JSONDecode(rawStructure)
			end)
			if jsonSuccess and typeof(jsonResult) == "table" then
				structureTable = jsonResult
			end
		end
	end

    -- style
	local styleTable = {}
	local rawStyle = pageData.Style or ""

	if rawStyle ~= "" then
		local success, result = pcall(function()
			return CSSEncoder.Parse(rawStyle)
		end)
		if success and typeof(result) == "table" then
			styleTable = result
		else
			local jsonSuccess, jsonResult = pcall(function()
				return https:JSONDecode(rawStyle)
			end)
			if jsonSuccess and typeof(jsonResult) == "table" then
				styleTable = jsonResult
			end
		end
	end

    -- ls

	local lsTable = {}
	local rawLS = pageData.LS or ""

	if rawLS ~= "" then
		local success, result = pcall(function()
			return LSEncoder.Encode(rawLS)
		end)
		if success and typeof(result) == "table" then
			lsTable = result
		else
			local jsonSuccess, jsonResult = pcall(function()
				return https:JSONDecode(rawLS)
			end)
			if jsonSuccess and typeof(jsonResult) == "table" then
				lsTable = jsonResult
			end
		end
	end

	local ActualData = {
		Structure = structureTable,
		Style = styleTable,
		LS = lsTable
	}

	script.Parent.Parent.inspect.struct.ScrollingFrame.TextLabel.Text = rawStructure
	script.Parent.Parent.inspect.style.ScrollingFrame.TextLabel.Text = rawStyle
	script.Parent.Parent.inspect.lscript.ScrollingFrame.TextLabel.Text = rawLS

	local browserContainer = script.Parent.Parent.Website.web.Frame
	script.Parent.Parent.Core.Up.URL.Text = data[1].MetaData.URL

	WebEngine.Render(ActualData, browserContainer)
end

function module.Init()
	game.ReplicatedStorage.Events.Search.OnClientEvent:Connect(function(responde)
		Search(responde)
	end)

	game.ReplicatedStorage.Events.URL.OnClientEvent:Connect(function(responde)
		URLHandle(responde)
	end)
end

return module