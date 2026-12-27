local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")

local CreditsStore = DataStoreService:GetDataStore("BloxearchCredits_v1")

local Credits = {}
local LoadedPlayers = {} -- zabezpieczenie przed zapisem, jeśli dane się nie wczytały

local STARTING_CREDITS = 0
local MAX_RETRIES = 3

--------------------------------------------------
-- DATASTORE HELPERS
--------------------------------------------------

local function loadPlayerCredits(player)
	local key = "Plr_" .. tostring(player.UserId)

	for attempt = 1, MAX_RETRIES do
		local ok, result = pcall(function()
			return CreditsStore:GetAsync(key)
		end)

		if ok then
			return true, (typeof(result) == "number" and result or STARTING_CREDITS)
		end

		warn(string.format("[Credits] Błąd odczytu dla %s (próba %d/%d): %s", player.Name, attempt, MAX_RETRIES, tostring(result)))
		task.wait(1)
	end

	return false, STARTING_CREDITS
end

local function savePlayerCredits(player)
	if not LoadedPlayers[player.UserId] then
		return false
	end

	local leaderstats = player:FindFirstChild("leaderstats")
	local creditsVal = leaderstats and leaderstats:FindFirstChild("Credits")
	if not creditsVal then
		return false
	end

	local amount = creditsVal.Value
	local key = "Plr_" .. tostring(player.UserId)

	for attempt = 1, MAX_RETRIES do
		local ok, err = pcall(function()
			CreditsStore:SetAsync(key, amount)
		end)

		if ok then
			return true
		end

		warn(string.format("[Credits] Błąd zapisu dla %s (próba %d/%d): %s", player.Name, attempt, MAX_RETRIES, tostring(err)))
		task.wait(1)
	end

	return false
end

--------------------------------------------------
-- PUBLIC API (do użycia w innych skryptach)
--------------------------------------------------

function Credits.Get(player)
	local leaderstats = player and player:FindFirstChild("leaderstats")
	local creditsVal = leaderstats and leaderstats:FindFirstChild("Credits")
	return creditsVal and creditsVal.Value or 0
end

function Credits.Add(player, amount)
	if typeof(amount) ~= "number" or amount <= 0 then return false end

	local leaderstats = player and player:FindFirstChild("leaderstats")
	local creditsVal = leaderstats and leaderstats:FindFirstChild("Credits")
	if not creditsVal then return false end

	creditsVal.Value += math.floor(amount)
	return true
end

function Credits.Take(player, amount)
	if typeof(amount) ~= "number" or amount <= 0 then return false end

	local leaderstats = player and player:FindFirstChild("leaderstats")
	local creditsVal = leaderstats and leaderstats:FindFirstChild("Credits")
	if not creditsVal then return false end

	amount = math.floor(amount)
	if creditsVal.Value < amount then
		return false -- za mało kredytów
	end

	creditsVal.Value -= amount
	return true
end

--------------------------------------------------
-- PLAYER EVENTS & INIT
--------------------------------------------------

local function onPlayerAdded(player)
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	leaderstats.Parent = player

	local creditsVal = Instance.new("IntValue")
	creditsVal.Name = "Credits"
	creditsVal.Value = STARTING_CREDITS
	creditsVal.Parent = leaderstats

	local ok, savedCredits = loadPlayerCredits(player)
	if ok then
		creditsVal.Value = savedCredits
		LoadedPlayers[player.UserId] = true
	else
		LoadedPlayers[player.UserId] = false
		warn("[Credits] Nie udało się wczytać danych dla " .. player.Name .. " - zapis zablokowany dla bezpieczeństwa.")
	end
end

local function onPlayerRemoving(player)
	savePlayerCredits(player)
	LoadedPlayers[player.UserId] = nil
end

function Credits.Init()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)

	
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(onPlayerAdded, player)
	end

	
	game:BindToClose(function()
		for _, player in ipairs(Players:GetPlayers()) do
			savePlayerCredits(player)
		end
	end)
end

return Credits