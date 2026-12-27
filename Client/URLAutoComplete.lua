local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Database = ReplicatedStorage:WaitForChild("LiveDataBase")

local URLAutocomplete = {}

local MAX_SUGGESTIONS = 5

function URLAutocomplete.Init(URLbox, Suggestions, PerformURL)
	local buttons = {}

	for _, object in ipairs(Suggestions:GetChildren()) do
		if object:IsA("TextButton") then
			table.insert(buttons, object)
			object.Visible = false
		end
	end

	Suggestions.Visible = false

	local function HideSuggestions()
		Suggestions.Visible = false

		for _, button in ipairs(buttons) do
			button.Visible = false
		end
	end

	local function GetMatches(query)
		local matches = {}
		local queryLower = string.lower(query)

		for _, site in ipairs(Database:GetChildren()) do
			local metadata = site:FindFirstChild("MetaData")

			if metadata then
				-- Omijamy strony, które mają Published ustawione na false
				local publishedValue = metadata:FindFirstChild("Published")
				if publishedValue and publishedValue:IsA("BoolValue") and publishedValue.Value == false then
					continue
				end

				local urlValue = metadata:FindFirstChild("URL")
				local nameValue = metadata:FindFirstChild("Namee")

				if urlValue and urlValue:IsA("StringValue") then
					local url = urlValue.Value
					local name = ""

					if nameValue and nameValue:IsA("StringValue") then
						name = nameValue.Value
					end

					local urlLower = string.lower(url)
					local nameLower = string.lower(name)

					local priority

					if string.sub(urlLower, 1, #queryLower) == queryLower then
						priority = 1
					elseif string.sub(nameLower, 1, #queryLower) == queryLower then
						priority = 2
					elseif string.find(urlLower, queryLower, 1, true)
						or string.find(nameLower, queryLower, 1, true) then
						priority = 3
					end

					if priority then
						table.insert(matches, {
							URL = url,
							Name = name,
							Priority = priority,
						})
					end
				end
			end
		end

		table.sort(matches, function(a, b)
			if a.Priority == b.Priority then
				return string.lower(a.Name) < string.lower(b.Name)
			end

			return a.Priority < b.Priority
		end)

		return matches
	end

	local function UpdateSuggestions()
		local query = URLbox.Text

		if not URLbox:IsFocused()
			or query == ""
			or string.sub(string.lower(query), 1, 9) == "system://" then
			HideSuggestions()
			return
		end

		local matches = GetMatches(query)

		if #matches == 0 then
			HideSuggestions()
			return
		end

		Suggestions.Visible = true

		for index, button in ipairs(buttons) do
			local match = matches[index]

			if match and index <= MAX_SUGGESTIONS then
				button.Text = match.Name ~= ""
					and (match.Name .. "  —  " .. match.URL)
					or match.URL

				button.Visible = true
				button.LayoutOrder = index

				-- Disconnect old click connection before assigning a new one.
				if button:GetAttribute("AutocompleteConnected") then
					-- Connections are managed below; this attribute is only a marker.
				end
			else
				button.Visible = false
			end
		end
	end

	-- Connect each button once. Its current URL is stored as an attribute.
	for _, button in ipairs(buttons) do
		button.Activated:Connect(function()
			local url = button:GetAttribute("SuggestionURL")

			if typeof(url) == "string" and url ~= "" then
				URLbox.Text = url
				HideSuggestions()
				PerformURL(url)
			end
		end)
	end

	-- Store the URL associated with each button whenever suggestions update.
	local originalUpdateSuggestions = UpdateSuggestions

	UpdateSuggestions = function()
		originalUpdateSuggestions()

		if not Suggestions.Visible then
			return
		end

		local matches = GetMatches(URLbox.Text)

		for index, button in ipairs(buttons) do
			local match = matches[index]

			if match and index <= MAX_SUGGESTIONS then
				button:SetAttribute("SuggestionURL", match.URL)
			else
				button:SetAttribute("SuggestionURL", nil)
			end
		end
	end

	URLbox:GetPropertyChangedSignal("Text"):Connect(UpdateSuggestions)

	URLbox.Focused:Connect(UpdateSuggestions)

	URLbox.FocusLost:Connect(function(enterPressed)
		if enterPressed then
			HideSuggestions()
		else
			-- Give the clicked suggestion time to activate before hiding it.
			task.delay(0.2, function()
				if not URLbox:IsFocused() then
					HideSuggestions()
				end
			end)
		end
	end)

	-- Refresh if sites are added or removed from the replicated database.
	Database.ChildAdded:Connect(UpdateSuggestions)
	Database.ChildRemoved:Connect(UpdateSuggestions)

	return {
		Refresh = UpdateSuggestions,
		Hide = HideSuggestions,
	}
end

return URLAutocomplete