local module = {}

--[[
	Data Schema (Site Record):
	{
		PageVisualData = {
			Structure = table (lub string JSON),
			Style = string,
			LS = string
		},
		MetaData = {
			ID = string,
			URL = string,
			Namee = string,
			IconID = string,
			Creator = string,
			Desc = string
		}
	}
]]

module.Cache = {}

function module.IsURLCached(url)
	return module.Cache[url] ~= nil
end

function module.GetCacheFromURL(url)
	if url == nil then
		return
	end

	return module.Cache[url]
end

function module.SetCache(PageData)
	if not PageData or not PageData.MetaData then
		return
	end

	local url = PageData.MetaData.URL

	if not url or url == "" then
		return
	end

	if module.IsURLCached(url) then
		return
	end

	module.Cache[url] = PageData
end

return module