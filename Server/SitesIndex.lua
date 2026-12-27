local SitesIndex = {}

SitesIndex.SitesIndexs = {}
SitesIndex.SitesIndexsWithStruc = {}
SitesIndex.SitesCount = 0

--------------------------------------------------
-- HELPER FUNCTIONS
--------------------------------------------------

local function getValue(parent, childName, fallback)
	if not parent then return fallback end
	local child = parent:FindFirstChild(childName)
	return (child and child.Value) or fallback
end

--------------------------------------------------
-- INITIALIZATION
--------------------------------------------------

function SitesIndex.Init()
	SitesIndex.SitesIndexs = {}
	SitesIndex.SitesIndexsWithStruc = {}
	SitesIndex.SitesCount = 0

	local liveDataBase = script.Parent.Parent:FindFirstChild("LiveDataBase")
	if not liveDataBase then return end

	for _, folder in ipairs(liveDataBase:GetChildren()) do
		if not folder:IsA("Folder") then continue end

		local visualDataFolder = folder:FindFirstChild("PageVisualData")
		local metaDataFolder = folder:FindFirstChild("MetaData")

		local extractedVisualData = {
			Structure = getValue(visualDataFolder, "Structure", ""),
			Style     = getValue(visualDataFolder, "Style", ""),
			LS        = getValue(visualDataFolder, "LS", ""),
		}

		local extractedMetaData = {
			ID      = getValue(metaDataFolder, "ID", ""),
			Namee   = getValue(metaDataFolder, "Namee", ""),
			Creator = getValue(metaDataFolder, "Creator", ""),
			Desc    = getValue(metaDataFolder, "Desc", ""),
			URL     = getValue(metaDataFolder, "URL", ""),
		}

		-- 1. Lekki indeks z samymi metadanymi
		SitesIndex.SitesIndexs[folder.Name] = {
			MetaData = extractedMetaData,
		}

		-- 2. Pełny indeks zawierający dodatkowo dane wizualne
		SitesIndex.SitesIndexsWithStruc[folder.Name] = {
			MetaData = extractedMetaData,
			PageVisualData = extractedVisualData,
		}

		SitesIndex.SitesCount += 1
	end
end

--------------------------------------------------
-- QUERIES
--------------------------------------------------

-- Szuka stron pasujących po adresie URL
-- includeVisual = true -> zwraca pełne dane (Structure, Style, LS)
-- includeVisual = false -> zwraca wyłącznie MetaData
function SitesIndex.GetSite(searchQuery, includeVisual)
	local query = string.lower(searchQuery or "")
	local results = {}

	for siteID, siteData in SitesIndex.SitesIndexs do
		local url = string.lower(siteData.MetaData.URL or "")

		if string.find(url, query, 1, true) then
			local entry = includeVisual 
				and SitesIndex.SitesIndexsWithStruc[siteID] 
				or siteData

			table.insert(results, entry)

			if #results >= 10 then
				break
			end
		end
	end

	return results
end

return SitesIndex