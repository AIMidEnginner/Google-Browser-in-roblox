-- Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")

-- DataStore
local AllSitesData = DataStoreService:GetDataStore("AllSitesData")

local Logs = require(script.Parent.Other.logs)

-- Events Folder & RemoteEvents
local SiteEvents = ReplicatedStorage:WaitForChild("SiteEvents")
local HostSiteEvent = SiteEvents:WaitForChild("HostSite")
local CommandServerEvent = ReplicatedStorage:WaitForChild("SiteEvents"):WaitForChild("servercmd")
local DeleteSiteEvent = SiteEvents:WaitForChild("DeleteSite")

-- Live databases
local ServerLiveDB = script.Parent:WaitForChild("LiveDataBase")
local ClientLiveDB = ReplicatedStorage:WaitForChild("LiveDataBase")


-- Dependencies
local SitesIndex = require(
	script.Parent.Engine:WaitForChild("SitesIndex")
)

-- Template
local Template = script:WaitForChild("temp")

local Hosting = {}

local ADMINS = {
	["MiloszMistrz2013"] = true,
}

--------------------------------------------------
-- HOST SITE (Z OVERWRITE + PUBLISHED + STRING VISUAL DATA)
--------------------------------------------------

local function HostSite(player, data)
	if typeof(data) ~= "table" then
		return false, "INVALID_DATA"
	end

	local visual = data.PageVisualData
	local metadata = data.MetaData

	if typeof(visual) ~= "table"
		or typeof(metadata) ~= "table" then
		return false, "INVALID_STRUCTURE"
	end

	-- Sprawdzenie typów stringów dla kodu
	if typeof(visual.Structure) ~= "string"
		or typeof(visual.Style) ~= "string"
		or typeof(visual.LS) ~= "string" then
		return false, "INVALID_PAGE_DATA"
	end

	if typeof(metadata.Namee) ~= "string"
		or typeof(metadata.URL) ~= "string"
		or typeof(metadata.Desc) ~= "string"
		or typeof(metadata.IconID) ~= "string" 
		or typeof(metadata.ID) ~= "string" then -- Wymagamy też poprawnego ID od klienta!
		return false, "INVALID_METADATA"
	end

	local clientProvidedID = metadata.ID
	if clientProvidedID == "" then
		return false, "INVALID_SITE_ID"
	end

	-- Obsługa pola Published (domyślnie false dla nowych szkiców)
	local isPublished = metadata.Published
	if typeof(isPublished) ~= "boolean" then
		isPublished = false
	end

	local url = string.lower(metadata.URL)

	if url == "" or metadata.Namee == "" then
		return false, "MISSING_REQUIRED_FIELDS"
	end

	if #metadata.URL > 200
		or #metadata.Namee > 100
		or #metadata.Desc > 1000
		or #visual.Style > 50000 
		or #visual.Structure > 100000
		or #visual.LS > 50000 then
		return false, "INVALID_FIELD_LENGTH"
	end

	if Hosting[url] then
		return false, "HOST_IN_PROGRESS"
	end

	Hosting[url] = true

	local finalSiteID = clientProvidedID

	--------------------------------------------------
	-- SAVE TO DATASTORE (OVERWRITE PO ID / INSERT)
	--------------------------------------------------

	local success, result = pcall(function()
		return AllSitesData:UpdateAsync("Data", function(oldData)
			if oldData == nil then
				oldData = {}
			end

			if typeof(oldData) ~= "table" then
				error("AllSitesData contains invalid data")
			end

			local targetIndex = nil

			-- 1. Szukamy, czy projekt o takim ID już istnieje w bazie (Edycja)
			for i, existing in ipairs(oldData) do
				if existing.MetaData and existing.MetaData.ID == clientProvidedID then

					-- Zabezpieczenie: tylko twórca LUB admin/dev może nadpisać
					local isOwner = (existing.MetaData.Creator == player.Name)
					local isDev = ADMINS[player.Name] == true

					if not isOwner and not isDev then
						return oldData
					end

					targetIndex = i
					break
				end
			end

			-- 2. Jeśli to nowy projekt (lub zmieniono URL), musimy sprawdzić, czy podany URL nie jest już ZAJĘTY przez INNĄ opublikowaną stronę
			if isPublished == true then
				for _, existing in ipairs(oldData) do
					if existing.MetaData 
						and string.lower(existing.MetaData.URL or "") == url 
						and existing.MetaData.Published == true 
						and existing.MetaData.ID ~= clientProvidedID then
						error("URL_ALREADY_PUBLISHED")
					end
				end
			end

			local recordToSave = {
				PageVisualData = {
					Structure = visual.Structure,
					Style = visual.Style,
					LS = visual.LS,
				},

				MetaData = {
					ID = finalSiteID,
					URL = metadata.URL,
					Namee = metadata.Namee,
					IconID = metadata.IconID,
					Creator = targetIndex and oldData[targetIndex].MetaData.Creator or player.Name,
					Desc = metadata.Desc,
					Published = isPublished,
				},
			}

			if targetIndex then
				-- Nadpisujemy istniejący rekord
				oldData[targetIndex] = recordToSave
			else
				-- Wstawiamy nowy rekord
				table.insert(oldData, recordToSave)
			end

			return oldData
		end)
	end)

	Hosting[url] = nil

	if not success then
		if result == "URL_ALREADY_PUBLISHED" then
			return false, "URL_ALREADY_PUBLISHED"
		end
		warn("[HostSite] DataStore error:", result)
		return false, "DATASTORE_ERROR"
	else
		Logs.log({meta = {plrname = "SERVER", plrid = 0, specialtitle = "HostSite"}, data = "url " .. metadata.URL})
	end

	--------------------------------------------------
	-- AKTUALIZACJA / TWORZENIE FOLDERU W LIVE DB
	--------------------------------------------------

	local siteFolder = ServerLiveDB:FindFirstChild(finalSiteID)
	local clientFolder = ClientLiveDB:FindFirstChild(finalSiteID)

	if not siteFolder then
		siteFolder = Template:Clone()
		siteFolder.Name = finalSiteID
		siteFolder.Parent = ServerLiveDB
	end

	if not clientFolder then
		clientFolder = siteFolder:Clone()
		clientFolder.Parent = ClientLiveDB
	else
		clientFolder:Destroy()
		clientFolder = siteFolder:Clone()
		clientFolder.Parent = ClientLiveDB
	end

	local pageVisual = siteFolder:WaitForChild("PageVisualData")
	local meta = siteFolder:WaitForChild("MetaData")

	pageVisual.Structure.Value = visual.Structure
	pageVisual.Style.Value = visual.Style
	pageVisual.LS.Value = visual.LS

	meta.ID.Value = finalSiteID
	meta.URL.Value = metadata.URL
	meta.Namee.Value = metadata.Namee
	meta.IconID.Value = metadata.IconID
	meta.Creator.Value = player.Name
	meta.Desc.Value = metadata.Desc

	local publishedValue = meta:FindFirstChild("Published")
	if not publishedValue then
		publishedValue = Instance.new("BoolValue")
		publishedValue.Name = "Published"
		publishedValue.Parent = meta
	end
	publishedValue.Value = isPublished

	pcall(function()
		SitesIndex.Init()
	end)

	print("[HostSite] Saved ID:", finalSiteID, "URL:", metadata.URL, "Status:", isPublished)
	return true, finalSiteID
end

--------------------------------------------------
-- DELETE SITE (Z WARUNKIEM DEV)
--------------------------------------------------

local function DeleteSite(player, siteURL)
	if typeof(siteURL) ~= "string" then
		return false, "INVALID_URL"
	end

	local targetURL = string.lower(siteURL)
	local deletedID = nil
	local isDev = ADMINS[player.Name] == true

	local success, result = pcall(function()
		return AllSitesData:UpdateAsync("Data", function(oldData)
			if oldData == nil then
				return {}
			end

			local newTable = {}

			for _, site in ipairs(oldData) do
				if site.MetaData and string.lower(site.MetaData.URL or "") == targetURL then
					local isOwner = (site.MetaData.Creator == player.Name)

					-- Jeśli gracz jest twórcą LUB ma rangę DEV/Admin -> kasujemy bez pytania
					if isOwner or isDev then
						deletedID = site.MetaData.ID
					else
						table.insert(newTable, site)
					end
				else
					table.insert(newTable, site)
				end
			end

			return newTable
		end)
	end)

	if not success then
		warn("[DeleteSite] DataStore error:", result)
		return false, "DATASTORE_ERROR"
	else
		Logs.log({meta = {plrname = "SERVER", plrid = 0, specialtitle = "DeleteSite"}, data = "url " .. siteURL})
	end

	if not deletedID then
		return false, "SITE_NOT_FOUND_OR_NO_PERMISSION"
	end

	if ServerLiveDB:FindFirstChild(deletedID) then
		ServerLiveDB[deletedID]:Destroy()
	end

	if ClientLiveDB:FindFirstChild(deletedID) then
		ClientLiveDB[deletedID]:Destroy()
	end

	pcall(function()
		SitesIndex.Init()
	end)

	print("[DeleteSite] Deleted:", targetURL, "by", player.Name)
	return true
end

--------------------------------------------------
-- COMMAND SERVER (TRANSFER, PUBLISH & REINDEX)
--------------------------------------------------

local Cache = require(script.Parent.Other.Cache)

local function CommandServer(player, commandName, args)
	if not ADMINS[player.Name] then
		return "Błąd: Brak uprawnień administratora!"
	end

	if typeof(commandName) ~= "string" then
		return "Błąd: Nieprawidłowa nazwa komendy!"
	end

	if typeof(args) ~= "table" then
		args = {}
	end

	local cmd = string.lower(commandName)

	if cmd == "reindex" then
		local ok, err = pcall(function()
			SitesIndex.Init()
		end)
		if ok then
			return "Sukces: Przeindeksowano bazy danych."
		else
			return "Błąd indeksowania: " .. tostring(err)
		end

	elseif cmd == "flushcache" then
		Cache.Cache = {}
		return "Cache wyczyszczona."
	elseif cmd == "deleteall" then
		local confirmCode = args[1]
		if confirmCode ~= "Aren90210" then
			return "Użycie: deleteall <AdminPin> (WARNING: COMMAND DELETES ALL SITES!)"
		end

		local deletedCount = 0

		local success, result = pcall(function()
			return AllSitesData:UpdateAsync("Data", function(oldData)
				if typeof(oldData) == "table" then
					deletedCount = #oldData
				else
					deletedCount = 0
				end
				return {}
			end)
		end)

		if not success then
			return "Błąd DataStore przy usuwaniu wszystkich stron: " .. tostring(result)
		end

		for _, folder in ipairs({ServerLiveDB, ClientLiveDB}) do
			for _, child in ipairs(folder:GetChildren()) do
				child:Destroy()
			end
		end

		if Cache and typeof(Cache.Cache) == "table" then
			Cache.Cache = {}
		end

		pcall(function()
			SitesIndex.Init()
		end)

		Logs.log({
			meta = {plrname = player.Name, plrid = player.UserId, specialtitle = "DeleteAll"},
			data = "deleted " .. tostring(deletedCount) .. " sites"
		})

		return "Sukces: Usunięto wszystkie strony (" .. tostring(deletedCount) .. ") oraz wyczyszczono LiveDB, Cache i indeks."

	elseif cmd == "gsl" then
		local logsss = script.Parent.Logs
		local listt = {}
		for _, v in logsss:GetChildren() do
			local dataObj = v:FindFirstChild("Data")
			local dataStr = dataObj and dataObj.Value or "brak"

			local plrObj = v:FindFirstChild("PlrName")
			local plrStr = plrObj and plrObj.Value or "unk"

			table.insert(listt, "LN: " .. v.Name .. " | Data: " .. dataStr .. " | Plr: " .. plrStr)
		end

		return table.concat(listt, "\n")
		
	elseif cmd == "resetallservers" then
		if args[1] ~= "Aren90210" then return end
		local Players = game:GetService("Players")
		local TeleportService = game:GetService("TeleportService")

		local PLACE_ID = game.PlaceId 

		local players = Players:GetPlayers()
		if #players == 0 then
			return
		end

		local success, result = pcall(function()
			return TeleportService:TeleportAsync(PLACE_ID, players)
		end)

		if not success then
			warn("Failed to reset server:", result)
		end

	elseif cmd == "transfer" then
		local targetURL = string.lower(args[1] or "")
		local newOwner = args[2]

		if targetURL == "" or not newOwner then
			return "Użycie: transfer <url> <nowy_gracz>"
		end

		local transferred = false

		local success, result = pcall(function()
			return AllSitesData:UpdateAsync("Data", function(oldData)
				if oldData == nil then return {} end

				for _, site in ipairs(oldData) do
					if site.MetaData and string.lower(site.MetaData.URL or "") == targetURL then
						site.MetaData.Creator = newOwner
						transferred = true
						break
					end
				end

				return oldData
			end)
		end)

		if not success then
			return "Błąd DataStore przy transferze: " .. tostring(result)
		end

		if not transferred then
			return "Błąd: Nie znaleziono strony " .. targetURL .. " w DataStore."
		end

		for _, siteFolder in ipairs(ServerLiveDB:GetChildren()) do
			local meta = siteFolder:FindFirstChild("MetaData")
			if meta and meta:FindFirstChild("URL") and string.lower(meta.URL.Value) == targetURL then
				if meta:FindFirstChild("Creator") then
					meta.Creator.Value = newOwner
				end
			end
		end

		for _, clientFolder in ipairs(ClientLiveDB:GetChildren()) do
			local meta = clientFolder:FindFirstChild("MetaData")
			if meta and meta:FindFirstChild("URL") and string.lower(meta.URL.Value) == targetURL then
				if meta:FindFirstChild("Creator") then
					meta.Creator.Value = newOwner
				end
			end
		end

		pcall(function() SitesIndex.Init() end)
		return "Sukces: Przeniesiono własność strony '" .. targetURL .. "' na gracza " .. newOwner

	elseif cmd == "publish" then
		local targetURL = string.lower(args[1] or "")
		local statusStr = string.lower(args[2] or "")
		local newStatus = (statusStr == "true" or statusStr == "1" or statusStr == "yes")

		if targetURL == "" then
			return "Użycie: publish <url> <true/false>"
		end

		local updated = false

		local success, result = pcall(function()
			return AllSitesData:UpdateAsync("Data", function(oldData)
				if oldData == nil then return {} end

				for _, site in ipairs(oldData) do
					if site.MetaData and string.lower(site.MetaData.URL or "") == targetURL then
						site.MetaData.Published = newStatus
						updated = true
						break
					end
				end

				return oldData
			end)
		end)

		if not success then
			return "Błąd DataStore: " .. tostring(result)
		end

		if not updated then
			return "Błąd: Nie znaleziono strony " .. targetURL
		end

		-- Aktualizacja w pamięci
		for _, folders in ipairs({ServerLiveDB, ClientLiveDB}) do
			for _, siteFolder in ipairs(folders:GetChildren()) do
				local meta = siteFolder:FindFirstChild("MetaData")
				if meta and meta:FindFirstChild("URL") and string.lower(meta.URL.Value) == targetURL then
					local pub = meta:FindFirstChild("Published")
					if pub then
						pub.Value = newStatus
					end
				end
			end
		end

		pcall(function() SitesIndex.Init() end)
		return "Sukces: Zmieniono status Published strony '" .. targetURL .. "' na " .. tostring(newStatus)

	else
		return "Błąd: Nieznana komenda '" .. cmd .. "'."
	end
end

CommandServerEvent.OnServerInvoke = function(player, commandName, args)
	local success, response = pcall(CommandServer, player, commandName, args)
	if success then
		return response
	else
		warn("[CommandServer Error] ", response)
		return "Błąd krytyczny serwera przy wykonywaniu komendy."
	end
end

--------------------------------------------------
-- EVENTS CONNECTION
--------------------------------------------------

HostSiteEvent.OnServerEvent:Connect(function(player, data)
	local success, result = HostSite(player, data)
	if not success then
		warn("[HostSite] Failed:", result)
	end
end)

DeleteSiteEvent.OnServerEvent:Connect(function(player, siteURL)
	local success, result = DeleteSite(player, siteURL)
	if not success then
		warn("[DeleteSite] Failed:", result)
	end
end)