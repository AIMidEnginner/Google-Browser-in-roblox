-- Services
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Data Store
local AllSitesData = DataStoreService:GetDataStore("AllSitesData")
local AllServersData = DataStoreService:GetDataStore("AllServersData")

-- Events Folder & RemoteEvents
local SiteEvents = ReplicatedStorage:WaitForChild("SiteEvents")
local HostSiteEvent = SiteEvents:WaitForChild("HostSite")
local CommandServerEvent = SiteEvents:WaitForChild("servercmd")
local DeleteSiteEvent = SiteEvents:WaitForChild("DeleteSite")
local ErrorEvent = game.ReplicatedStorage:WaitForChild("Events"):WaitForChild("Error")

-- Dependencies
local SitesIndex = require(script.Parent.Engine:WaitForChild("SitesIndex"))
local Logs = require(script.Parent.Other.logs)
local Cache = require(script.Parent.Other.Cache)
local Credits = require(script.Parent.Other.Credits)
-- References & Templates
local Template = script:WaitForChild("temp")
local ServerTemplate = script:WaitForChild("ServerTemplate")
local ServerLiveDB = script.Parent:WaitForChild("LiveDataBase")
local ServerLiveDBServers = script.Parent:WaitForChild("LiveServersBase")
local ClientLiveDB = ReplicatedStorage:WaitForChild("LiveDataBase")

-- Recovery settings
local MAX_RECOVERY_RETRIES = 3
local RETRY_DELAY = 2

local Hosting = {}

local ADMINS = {
	["MiloszMistrz2013"] = true,
}

--==================================================
-- GENERAL & ERROR HANDLING
--==================================================

local function HandleError()
	local dat = {
		id = 1000,
		nn = "Critical Server Error while starting server",
		desc = "A critical error occurred while starting the server. Required data could not be loaded correctly, so the server may not operate normally. Automatic recovery systems are currently working to identify the problem and restore the server.",
		client = false,
		Critical = true,
	}

	ErrorEvent:FireAllClients(dat)
end

local function ClearLiveDatabase()
	for _, child in ipairs(ServerLiveDB:GetChildren()) do
		child:Destroy()
	end

	for _, child in ipairs(ClientLiveDB:GetChildren()) do
		child:Destroy()
	end

	for _, child in ipairs(ServerLiveDBServers:GetChildren()) do
		child:Destroy()
	end

	Logs.log({meta = {plrname = "SERVER", plrid = 0, specialtitle = "RecoveryDatabaseCleanup"}, data = HttpService:JSONEncode({message = "Live databases cleared before recovery attempt."})})
end

--==================================================
-- DATA LOADING
--==================================================

-- Ulepszony LoadSites z trybem Safe Mode (ignoruje tylko zepsute rekordy)
local function LoadSites(safeMode)

	
	local success, result = pcall(function()
		return AllSitesData:GetAsync("Data")
	end)

	if not success or typeof(result) ~= "table" then
		return false, "DATASTORE_READ_FAILED"
	end

	local loadedCount = 0
	local skippedCount = 0

	for index, siteData in ipairs(result) do
		local siteSuccess, siteErr = pcall(function()
			if typeof(siteData) ~= "table" then error("Not a table") end

			local pageVisual = siteData.PageVisualData or {}
			local metaData = siteData.MetaData or {}

			-- Podstawowa walidacja rekordu
			if not metaData.ID or not metaData.URL then error("Missing ID or URL") end

			local siteFolder = Template:Clone()
			siteFolder.Name = metaData.ID

			siteFolder.PageVisualData.Structure.Value = pageVisual.Structure or ""
			siteFolder.PageVisualData.Style.Value = pageVisual.Style or ""
			siteFolder.PageVisualData.LS.Value = pageVisual.LS or ""

			siteFolder.MetaData.ID.Value = metaData.ID or ""
			siteFolder.MetaData.Namee.Value = metaData.Namee or ""
			siteFolder.MetaData.Creator.Value = metaData.Creator or ""
			siteFolder.MetaData.Desc.Value = metaData.Desc or ""
			siteFolder.MetaData.URL.Value = metaData.URL or ""
			siteFolder.MetaData.IconID.Value = metaData.IconID or ""

			local publishedVal = siteFolder.MetaData:FindFirstChild("Published") or Instance.new("BoolValue", siteFolder.MetaData)
			publishedVal.Name = "Published"
			publishedVal.Value = (metaData.Published == nil) and true or metaData.Published

			siteFolder.Parent = ServerLiveDB

			local clientFolder = siteFolder:Clone()
			clientFolder.Parent = ClientLiveDB

			loadedCount += 1
		end)

		if not siteSuccess then
			skippedCount += 1
			Logs.log({meta = {plrname = "SERVER", plrid = 0, specialtitle = "CorruptedRecordSkipped"}, data = HttpService:JSONEncode({index = index, error = tostring(siteErr)})})

			-- Jeśli nie jesteśmy w Safe Mode, to przy pierwszym błędzie przerywamy
			if not safeMode then
				return false, "CORRUPTED_RECORD_FOUND"
			end
		end
	end

	return true, {loaded = loadedCount, skipped = skippedCount}
end

local function LoadServers()
	local success, result = pcall(function()
		return AllServersData:GetAsync("Data")
	end)

	if not success then
		Logs.log({meta = {plrname = "SERVER", plrid = 0, specialtitle = "DataStoreError-SERVER"}, data = HttpService:JSONEncode({error = tostring(result)})})
		return false, "DATASTORE_ERROR"
	end

	if typeof(result) ~= "table" then
		Logs.log({meta = {plrname = "SERVER", plrid = 0, specialtitle = "InvalidDataStoreData-SERVER"}, data = HttpService:JSONEncode({dataType = typeof(result)})})
		return false, "INVALID_DATA"
	end

	local successs, err = xpcall(function()
		for index, siteData in ipairs(result) do
			if typeof(siteData) ~= "table" then
				error("Invalid server record at index " .. tostring(index))
			end

			local ScriptContent = siteData.Script or ""
			local metaData = siteData.MetaData or {}

			local siteFolder = ServerTemplate:Clone()
			siteFolder.Name = HttpService:GenerateGUID(false)

			siteFolder.Script.Script.Value = ScriptContent
			siteFolder.MetaData.ID.Value = metaData.ID or ""
			siteFolder.MetaData.Creator.Value = metaData.Creator or ""
			siteFolder.MetaData.URL.Value = metaData.URL or ""
			siteFolder.MetaData.THPConnAllowed.Value = metaData.THPConnAllowed or false

			siteFolder.Parent = ServerLiveDBServers
		end
	end, debug.traceback)

	if not successs then
		Logs.log({meta = {plrname = "SERVER", plrid = 0, specialtitle = "DataLoadError-SERVER"}, data = HttpService:JSONEncode({error = tostring(err)})})
		return false, "DATA_LOAD_ERROR"
	end

	Logs.log({meta = {plrname = "SERVER", plrid = 0, specialtitle = "DataLoadSuccess-SERVER"}, data = HttpService:JSONEncode({loadedServers = #result})})
	return true
end

--==================================================
-- RECOVERY + INTEGRITY
--==================================================

local function ValidateLiveDatabase()
	Logs.log({meta = {plrname = "SERVER", plrid = 0, specialtitle = "IntegrityCheckStarted"}, data = HttpService:JSONEncode({})})

	local siteCount = 0
	local clientCount = 0
	local serverCount = 0

	for _, siteFolder in ipairs(ServerLiveDB:GetChildren()) do
		local pageVisual = siteFolder:FindFirstChild("PageVisualData")
		local metaData = siteFolder:FindFirstChild("MetaData")

		if not pageVisual or not metaData then return false end

		local structVal = pageVisual:FindFirstChild("Structure")
		local styleVal = pageVisual:FindFirstChild("Style")
		local lsVal = pageVisual:FindFirstChild("LS")

		if not structVal or not styleVal or not lsVal then return false end
		if typeof(structVal.Value) ~= "string" or typeof(styleVal.Value) ~= "string" or typeof(lsVal.Value) ~= "string" then return false end

		if not metaData:FindFirstChild("ID")
			or not metaData:FindFirstChild("URL")
			or not metaData:FindFirstChild("Namee")
			or not metaData:FindFirstChild("Creator")
			or not metaData:FindFirstChild("Desc")
			or not metaData:FindFirstChild("IconID")
			or not metaData:FindFirstChild("Published") then
			return false
		end

		if typeof(metaData.Published.Value) ~= "boolean" then return false end

		siteCount += 1
	end

	for _, _ in ipairs(ClientLiveDB:GetChildren()) do
		clientCount += 1
	end

	if siteCount ~= clientCount then return false end

	for _, serverFolder in ipairs(ServerLiveDBServers:GetChildren()) do
		local scriptFolder = serverFolder:FindFirstChild("Script")
		local metaData = serverFolder:FindFirstChild("MetaData")

		if not scriptFolder or not metaData then return false end
		local scriptValue = scriptFolder:FindFirstChild("Script")
		if not scriptValue or typeof(scriptValue.Value) ~= "string" then return false end

		serverCount += 1
	end

	Logs.log({meta = {plrname = "SERVER", plrid = 0, specialtitle = "IntegrityCheckSuccess"}, data = HttpService:JSONEncode({serverSites = siteCount, clientSites = clientCount, bloxearchServers = serverCount})})
	return true
end

local function RecoverySystem()
	Logs.log({
		meta = {plrname = "SERVER", plrid = 0, specialtitle = "RecoverySystemInitialized"},
		data = HttpService:JSONEncode({maxAttempts = MAX_RECOVERY_RETRIES})
	})

	-- ETAP 1: Standardowy ponowny odczyt (lag sieciowy / DataStore blip)
	Logs.log({
		meta = {plrname = "SERVER", plrid = 0, specialtitle = "RecoveryStage1_Retry"},
		data = HttpService:JSONEncode({status = "Attempting fresh reload"})
	})

	ClearLiveDatabase()
	task.wait(1)

	local okSites, _ = LoadSites(false)
	local okServers, _ = LoadServers()
	if okSites and okServers and ValidateLiveDatabase() then
		Logs.log({
			meta = {plrname = "SERVER", plrid = 0, specialtitle = "RecoveryStage1_Success"},
			data = HttpService:JSONEncode({status = "Recovered on stage 1"})
		})
		return true
	end

	-- ETAP 2: Safe Mode (Izolacja uszkodzonych rekordów i wczytanie reszty)
	Logs.log({
		meta = {plrname = "SERVER", plrid = 0, specialtitle = "RecoveryStage2_SafeMode"},
		data = HttpService:JSONEncode({status = "Enabling Safe Mode to bypass corrupted records"})
	})

	ClearLiveDatabase()
	task.wait(1)

	local safeSites, info = LoadSites(true) -- safeMode = true (pomija zepsute pliki)
	local okServers2 = LoadServers()

	if safeSites and okServers2 then
		Logs.log({
			meta = {plrname = "SERVER", plrid = 0, specialtitle = "RecoveryStage2_Success"},
			data = HttpService:JSONEncode({loadedSites = info.loaded, skippedCorrupted = info.skipped})
		})
		return true
	end

	ClearLiveDatabase()

	-- KRYTYCZNA AWARIA - Wszystko zawiodło
	Logs.log({
		meta = {plrname = "SERVER", plrid = 0, specialtitle = "RecoveryFatalFailure"},
		data = HttpService:JSONEncode({status = "All recovery stages failed completely"})
	})

	return false
end

--==================================================
-- HOST SITE & DELETE SITE LOGIC
--==================================================

local function HostSite(player, data)
	if typeof(data) ~= "table" then return false, "INVALID_DATA" end

	local visual = data.PageVisualData
	local metadata = data.MetaData

	if typeof(visual) ~= "table" or typeof(metadata) ~= "table" then
		return false, "INVALID_STRUCTURE"
	end

	if typeof(visual.Structure) ~= "string"
		or typeof(visual.Style) ~= "string"
		or typeof(visual.LS) ~= "string" then
		return false, "INVALID_PAGE_DATA"
	end

	if typeof(metadata.Namee) ~= "string"
		or typeof(metadata.URL) ~= "string"
		or typeof(metadata.Desc) ~= "string"
		or typeof(metadata.IconID) ~= "string"
		or typeof(metadata.ID) ~= "string" then
		return false, "INVALID_METADATA"
	end

	local clientProvidedID = metadata.ID
	if clientProvidedID == "" then return false, "INVALID_SITE_ID" end

	local isPublished = metadata.Published
	if typeof(isPublished) ~= "boolean" then isPublished = false end

	local url = string.lower(metadata.URL)
	if url == "" or metadata.Namee == "" then return false, "MISSING_REQUIRED_FIELDS" end

	if #metadata.URL > 200
		or #metadata.Namee > 100
		or #metadata.Desc > 1000
		or #visual.Style > 50000
		or #visual.Structure > 100000
		or #visual.LS > 50000 then
		return false, "INVALID_FIELD_LENGTH"
	end

	if Hosting[url] then return false, "HOST_IN_PROGRESS" end
	Hosting[url] = true

	local finalSiteID = clientProvidedID

	local success, result = pcall(function()
		return AllSitesData:UpdateAsync("Data", function(oldData)
			if oldData == nil then oldData = {} end

			local targetIndex = nil

			for i, existing in ipairs(oldData) do
				if existing.MetaData and existing.MetaData.ID == clientProvidedID then
					local isOwner = (existing.MetaData.Creator == player.Name)
					local isDev = ADMINS[player.Name] == true

					if not isOwner and not isDev then
						return oldData
					end

					targetIndex = i
					break
				end
			end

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
				oldData[targetIndex] = recordToSave
			else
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
		return false, "DATASTORE_ERROR"
	else
		Logs.log({meta = {plrname = "SERVER", plrid = 0, specialtitle = "HostSite"}, data = "url " .. metadata.URL})
	end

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

	pcall(function() SitesIndex.Init() end)
	return true, finalSiteID
end

local function DeleteSite(player, siteURL)
	if typeof(siteURL) ~= "string" then return false, "INVALID_URL" end

	local targetURL = string.lower(siteURL)
	local deletedID = nil
	local isDev = ADMINS[player.Name] == true

	local success, result = pcall(function()
		return AllSitesData:UpdateAsync("Data", function(oldData)
			if oldData == nil then return {} end
			local newTable = {}

			for _, site in ipairs(oldData) do
				if site.MetaData and string.lower(site.MetaData.URL or "") == targetURL then
					local isOwner = (site.MetaData.Creator == player.Name)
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

	if not success then return false, "DATASTORE_ERROR" end

	if not deletedID then return false, "SITE_NOT_FOUND_OR_NO_PERMISSION" end

	if ServerLiveDB:FindFirstChild(deletedID) then ServerLiveDB[deletedID]:Destroy() end
	if ClientLiveDB:FindFirstChild(deletedID) then ClientLiveDB[deletedID]:Destroy() end

	pcall(function() SitesIndex.Init() end)
	return true
end

--==================================================
-- COMMAND SERVER
--==================================================

local function CommandServer(player, commandName, args)
	if not ADMINS[player.Name] then
		return "Błąd: Brak uprawnień administratora!"
	end

	if typeof(commandName) ~= "string" then return "Błąd: Nieprawidłowa nazwa komendy!" end
	if typeof(args) ~= "table" then args = {} end

	local cmd = string.lower(commandName)

	if cmd == "reindex" then
		local ok, err = pcall(function() SitesIndex.Init() end)
		return ok and "Sukces: Przeindeksowano bazy danych." or ("Błąd indeksowania: " .. tostring(err))

	elseif cmd == "flushcache" then
		Cache.Cache = {}
		return "Cache wyczyszczona."
	elseif cmd == "ping" then
		return "Pong!"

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

		if not success then return "Błąd DataStore: " .. tostring(result) end
		if not transferred then return "Błąd: Nie znaleziono strony " .. targetURL end

		for _, folders in ipairs({ServerLiveDB, ClientLiveDB}) do
			for _, siteFolder in ipairs(folders:GetChildren()) do
				local meta = siteFolder:FindFirstChild("MetaData")
				if meta and meta:FindFirstChild("URL") and string.lower(meta.URL.Value) == targetURL then
					if meta:FindFirstChild("Creator") then meta.Creator.Value = newOwner end
				end
			end
		end

		pcall(function() SitesIndex.Init() end)
		return "Sukces: Przeniesiono własność strony '" .. targetURL .. "' na gracza " .. newOwner

	elseif cmd == "publish" then
		local targetURL = string.lower(args[1] or "")
		local statusStr = string.lower(args[2] or "")
		local newStatus = (statusStr == "true" or statusStr == "1" or statusStr == "yes")

		if targetURL == "" then return "Użycie: publish <url> <true/false>" end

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

		if not success then return "Błąd DataStore: " .. tostring(result) end
		if not updated then return "Błąd: Nie znaleziono strony " .. targetURL end

		for _, folders in ipairs({ServerLiveDB, ClientLiveDB}) do
			for _, siteFolder in ipairs(folders:GetChildren()) do
				local meta = siteFolder:FindFirstChild("MetaData")
				if meta and meta:FindFirstChild("URL") and string.lower(meta.URL.Value) == targetURL then
					local pub = meta:FindFirstChild("Published")
					if pub then pub.Value = newStatus end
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
		return "Błąd krytyczny serwera przy wykonywaniu komendy."
	end
end


--==================================================
-- AWARIE
--==================================================

local function StartupAwarie()
	local Database = script.Parent:WaitForChild("LiveDataBase")

	local CHECK_INTERVAL = 60
	local FAILURE_CHANCE = 5
	local FAILURE_DURATION = math.random(30, 120)

	local Sites = {}
	local Outages = {}

	-- Rejestracja istniejących stron
	for _, Site in ipairs(Database:GetChildren()) do
		Sites[Site] = true
	end

	-- Nowe strony
	Database.ChildAdded:Connect(function(Site)
		Sites[Site] = true
	end)

	-- Usunięte strony
	Database.ChildRemoved:Connect(function(Site)
		Sites[Site] = nil
		Outages[Site] = nil
	end)


	task.spawn(function()
		while true do
			for Site in pairs(Sites) do

				if Site.Parent ~= Database then
					Sites[Site] = nil
					Outages[Site] = nil
					continue
				end

				local Live = Site:FindFirstChild("Live")
				local Active = Live and Live:FindFirstChild("Active")

				if Active and Active.Value and not Outages[Site] then
					if math.random(1, 100) <= FAILURE_CHANCE then

						local Token = {}
						Outages[Site] = Token

						Active.Value = false


						task.delay(FAILURE_DURATION, function()

							if Outages[Site] ~= Token then
								return
							end

							Outages[Site] = nil

							if Site.Parent == Database
								and Active.Parent then

								Active.Value = true
							end
						end)
					end
				end
			end

			task.wait(CHECK_INTERVAL)
		end
	end)
end


--==================================================
-- STARTUP SEQUENCE
--==================================================

local function MainStartupSequence()
	local success, err = xpcall(function()
		Logs.log({meta = {plrname = "SERVER", plrid = 0, specialtitle = "StartupStarted"}, data = HttpService:JSONEncode({})})

		local isLoaded = LoadSites()
		local isLoadedServers = LoadServers()

		if not isLoaded or not isLoadedServers then
			local recovered = RecoverySystem()
			if not recovered then
				HandleError()
				return
			end
		else
			local integrityValid = ValidateLiveDatabase()
			if not integrityValid then
				ClearLiveDatabase()
				local recovered = RecoverySystem()
				if not recovered then
					HandleError()
					return
				end
			end
		end

		local indexSuccess, indexError = xpcall(function()
			SitesIndex.Init()
		end, debug.traceback)

		if not indexSuccess then
			HandleError()
			return
		end


		Logs.log({meta = {plrname = "SERVER", plrid = 0, specialtitle = "StartupComplete"}, data = HttpService:JSONEncode({loadedSitesCount = SitesIndex.SitesCount, status = "Success"})})
		
		
		StartupAwarie()
		Credits.Init()
		--IPGen.Init()
		
		
	end, debug.traceback)

	if not success then
		HandleError()
	end
	
	
end

--==================================================
-- EVENT CONNECTIONS & INIT
--==================================================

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

task.wait(1)
MainStartupSequence()