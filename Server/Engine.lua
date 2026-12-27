-- Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

-- Dependencies
local SitesIndex = require(script.SitesIndex)
local Logs = require(script.Parent.Other.logs)
local Cache = require(script.Parent.Other.Cache)

-- Events

local EventsFolder = ReplicatedStorage:WaitForChild("Events")
local SearchEvent = EventsFolder:WaitForChild("Search")
local UrlEvent = EventsFolder:WaitForChild("URL")
local ErrorEvent = EventsFolder:WaitForChild("Error")


--------------------------------------------------
-- Err
--------------------------------------------------

function HandleError(player, err)
	if not player or not player:IsA("Player") then return end
	if not err or typeof(err) ~= "number" then return end

	local dat = {
		id = 500,
		nn = "Internal Server Error",
		desc = "The server encountered an unexpected error while processing your request.",
		client = false,
	}

	ErrorEvent:FireClient(player, dat)
end

--------------------------------------------------
-- SEARCH EVENT
--------------------------------------------------

SearchEvent.OnServerEvent:Connect(function(player, data)
	local success, err = xpcall(function()
		-- Validation Guard Clauses
		if typeof(data) ~= "table" then return end
		if typeof(data.search) ~= "string" then return end
		if typeof(data.userid) ~= "number" or data.userid ~= player.UserId then return end

		local searchQuery = string.lower(data.search)
		local results = {}

		for _, siteData in SitesIndex.SitesIndexs do
			local meta = siteData.MetaData

			if meta and meta.Published == false then
				continue
			end

			local name = string.lower(meta.Namee or "")
			local desc = string.lower(meta.Desc or "")
			local url = string.lower(meta.URL or "")
			local creator = string.lower(meta.Creator or "")

			local isMatch = string.find(name, searchQuery) 
				or string.find(desc, searchQuery) 
				or string.find(url, searchQuery) 
				or string.find(creator, searchQuery)

			if isMatch then
				table.insert(results, siteData)

				if #results >= 10 then
					break
				end
			end
		end

		-- Zapis do logów
		Logs.log({
			meta = {
				plrname = player.Name,
				plrid = player.UserId,
				specialtitle = "SearchQuery",
			},
			data = HttpService:JSONEncode({
				query = data.search,
				resultsCount = #results,
			}),
		})

		SearchEvent:FireClient(player, {
			results = results,
			err = nil,
		})
	end, debug.traceback)

	if not success then
		warn("SearchEvent error: " .. tostring(err))
		HandleError(player, 500)
	end
end)

--------------------------------------------------
-- URL EVENT
--------------------------------------------------

UrlEvent.OnServerEvent:Connect(function(player, data)
	local success, err = xpcall(function()
		if typeof(data) ~= "table" then return end

		local urlToSearch = data.URL or ""
		if urlToSearch == "" then return end

		--------------------------------------------------
		-- CACHE
		--------------------------------------------------

		local cachedData = Cache.GetCacheFromURL(urlToSearch)

		
		if cachedData then
			local meta = cachedData.MetaData
			if meta and meta.Published == false then
				return
			end

			Logs.log({
				meta = {
					plrname = player.Name,
					plrid = player.UserId,
					specialtitle = "UrlCacheHit",
				},
				data = HttpService:JSONEncode({
					requestedUrl = urlToSearch,
				}),
			})

			UrlEvent:FireClient(player, {cachedData})
			return
		end

		--------------------------------------------------
		-- INDEX SEARCH
		--------------------------------------------------

		local results = SitesIndex.GetSite(urlToSearch, true)
		local siteData = results and results[1]

		--------------------------------------------------
		-- RESULT & PUBLISHED CHECK
		--------------------------------------------------

		if siteData and siteData.MetaData and siteData.MetaData.Published == false then
			siteData = nil
		end

		--------------------------------------------------
		-- LOG
		--------------------------------------------------

		Logs.log({
			meta = {
				plrname = player.Name,
				plrid = player.UserId,
				specialtitle = "UrlRequest",
			},
			data = HttpService:JSONEncode({
				requestedUrl = urlToSearch,
				success = siteData ~= nil,
			}),
		})

		--------------------------------------------------
		-- FIRE CLIENT
		--------------------------------------------------

		if siteData then
			Cache.SetCache(siteData)
			UrlEvent:FireClient(player, {siteData})
		end
	end, debug.traceback)

	if not success then
		warn("UrlEvent error: " .. tostring(err))
		HandleError(player, 500)
	end
end)