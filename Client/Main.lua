local Evs = game:GetService("ReplicatedStorage"):WaitForChild("Events"):WaitForChild("Search")
local Evs2 = game:GetService("ReplicatedStorage"):WaitForChild("Events"):WaitForChild("URL")
local Evs3 = game:GetService("ReplicatedStorage"):WaitForChild("Events"):WaitForChild("Error")

local search = script.Parent.Parent.FirstPage
local requestHandler = require(script.Parent.RequestsHandler2)

local URLAutocomplete = require(script.Parent.URLAutoComplete)

local ResetHandler = require(script.Parent.Mods.ResetHandler)
local Logs = require(script.Parent.Data.Handler)

local arrows = require(script.Parent.Mods.Arrows)
local ErrorModule = require(script.Parent.Mods.err)

local URLbox = script.Parent.Parent.Core.Up.URL 
local SearchBox = search.Search.Box.TextBox

local m = require(script.ModuleScript)

---------------------------------------------------------------------
-- FUNKCJA OBSŁUGUJĄCA ZMIANĘ WIDOKÓW
---------------------------------------------------------------------
local function RenderTarget(target)
	if not target then return end

	if target.State == "Website" then
			script.Parent.Parent.FirstPage.Visible = false
			script.Parent.Parent.Website.web.Frame.Visible = true
			script.Parent.Parent.Create.Visible = false
			script.Parent.Parent.errs.err.Visible = false
			script.Parent.Parent.Website.Documentary.Visible = false

			URLbox.Text = target.Url
			Evs2:FireServer({
				userid = game.Players.LocalPlayer.UserId,
				URL = target.Url
			})
	elseif target.State == "FirstPage" then
		script.Parent.Parent.Website.web.Frame.Visible = false
		script.Parent.Parent.FirstPage.Visible = true
		script.Parent.Parent.Create.Visible = false
		script.Parent.Parent.errs.err.Visible = false
		script.Parent.Parent.Website.Documentary.Visible = false
		SearchBox.Text = ""
		URLbox.Text = "system://firstpage"
		m.SearchAnim(false)
	elseif target.State == "Err" then
		script.Parent.Parent.FirstPage.Visible = false
		script.Parent.Parent.Website.web.Frame.Visible = false
		script.Parent.Parent.Create.Visible = false
		script.Parent.Parent.errs.err.Visible = true
		script.Parent.Parent.Website.Documentary.Visible = false
		URLbox.Text = "system://error"

	elseif target.State == "Editor" then
		script.Parent.Parent.FirstPage.Visible = false
		script.Parent.Parent.Website.web.Frame.Visible = false
		script.Parent.Parent.Create.Visible = true
		script.Parent.Parent.errs.err.Visible = false
		script.Parent.Parent.Website.Documentary.Visible = false
		URLbox.Text = "system://editor"
	elseif target.State == "Doc" then
		script.Parent.Parent.FirstPage.Visible = false
		script.Parent.Parent.Website.web.Frame.Visible = false
		script.Parent.Parent.Create.Visible = false
		script.Parent.Parent.errs.err.Visible = false
		script.Parent.Parent.Website.Documentary.Visible = true
		URLbox.Text = "system://editor"
	end
end

---------------------------------------------------------------------
-- WYSYŁANIE ZAPYTAŃ
---------------------------------------------------------------------
local function PerformSearch(queryText)
	if queryText ~= "" then
		local data = {
			userid = game.Players.LocalPlayer.UserId,
			search = queryText
		}
		
		Logs.Log("PerformSearch", "searched: " .. queryText)

		Evs:FireServer(data)
		m.SearchAnim(true)
	end
end

local function PerformURL(urlText)
	if urlText ~= "" then
		if urlText == "system://firstpage" then
			script.Parent.Parent.Website.web.Frame.Visible = false
			script.Parent.Parent.FirstPage.Visible = true
			script.Parent.Parent.COP.Visible = false
			script.Parent.Parent.Create.Visible = false
			script.Parent.Parent.errs.err.Visible = false
			SearchBox.Text = ""
			URLbox.Text = "system://firstpage"
			m.SearchAnim(false)
			arrows.SetState("FirstPage")
		elseif urlText == "system://error" then
			script.Parent.Parent.FirstPage.Visible = false
			script.Parent.Parent.Website.web.Frame.Visible = false
			script.Parent.Parent.COP.Visible = false
			script.Parent.Parent.Create.Visible = false
			script.Parent.Parent.errs.err.Visible = true
			SearchBox.Text = ""
			URLbox.Text = "system://error"
			arrows.SetState("Err")
			m.SearchAnim(false)
		elseif urlText == "system://editor" then
			script.Parent.Parent.FirstPage.Visible = false
			script.Parent.Parent.Website.web.Frame.Visible = false
			script.Parent.Parent.COP.Visible = false
			script.Parent.Parent.Create.Visible = true
			script.Parent.Parent.errs.err.Visible = false
			URLbox.Text = "system://editor"
			arrows.SetState("Editor")
			m.SearchAnim(false)
		else
			URLbox.Text = urlText 
			arrows.NavigateUrl(urlText) -- Zapisuje w historii nowy URL
			
			Logs.Log("PerformURL", "directedsearch: " .. urlText)

			Evs2:FireServer({
				userid = game.Players.LocalPlayer.UserId,
				URL = urlText
			})
		end
	end
end

local Suggestions = script.Parent.Parent.Core:WaitForChild("Suggestions")

URLAutocomplete.Init(URLbox, Suggestions, PerformURL)

---------------------------------------------------------------------
-- EVENTY UI
---------------------------------------------------------------------
URLbox.FocusLost:Connect(function(enterPressed)
	if enterPressed then
		PerformURL(URLbox.Text)
	end
end)

SearchBox.FocusLost:Connect(function(enterPressed)
	if enterPressed and search.Visible == true then
		PerformSearch(SearchBox.Text) 
	end
end)

-- Przycisk W TYŁ
script.Parent.Parent.Core.Up.back.Activated:Connect(function()
	local target = arrows.Back()
	if target then
		RenderTarget(target)
	end
end)

-- Przycisk DALEJ
script.Parent.Parent.Core.Up.front.Activated:Connect(function()
	local target = arrows.Forward()
	if target then
		RenderTarget(target)
	end
end)

-- Przycisk RESET
script.Parent.Parent.Core.Up.Reset.Activated:Connect(function()
	ResetHandler.Reset()
end)

Evs3.OnClientEvent:Connect(function(data)
	ErrorModule.err(data)
end)

requestHandler.Init()

