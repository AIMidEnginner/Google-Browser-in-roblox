--[[

THIS IS GITHUB VERSION, IN THIS SCRIPT IS ANOTHER +5 SCRIPTS, AND I CANNOT SHARE THEM, BECAUSE THEY ARE PRIVATE AND HARD TO MAKE SCRIPT IN SCRIPT ON GITHUB AND WINDOWS

WebEngine.lua
  - Indev 1.0.0.lua
    - Style.lua
    - Struct.lua
    - Script.lua

]]


local WebEngine = {}

local LocalConfig = require(script.Parent.Data.settings)
local errs = require(script.Parent.Mods.err)

local DEFAULT_ENGINE = LocalConfig.EngineVersion or "Indev 1.0.0"
local Builds = {}

for _, child in ipairs(script:GetChildren()) do
	if child:IsA("ModuleScript") and child ~= script:FindFirstChild("LocalConfig") then
		Builds[child.Name] = require(child)
	end
end

local function extractDoctype(text)
	if type(text) ~= "string" then
		return nil
	end
	return text:match("<%s*[Dd][Oo][Cc][Tt][Yy][Pp][Ee]%s*=%s*[\"']([^\"']+)[\"']%s*/?%s*>")
end

function WebEngine.ResolveEngineVersion(PageData, Settings)
	if type(Settings) == "table" and type(Settings.EngineVersion) == "string" and Settings.EngineVersion ~= "" then
		return Settings.EngineVersion
	end

	if type(PageData) == "table" then
		-- 1. Wersja przypisana do konkretnej strony
		if type(PageData.EngineVersion) == "string" and PageData.EngineVersion ~= "" then
			return PageData.EngineVersion
		end

		if type(PageData.MetaData) == "table"
			and type(PageData.MetaData.EngineVersion) == "string"
			and PageData.MetaData.EngineVersion ~= "" then
			return PageData.MetaData.EngineVersion
		end

		-- 2. Ewentualny doctype w surowym tekście
		local fromRaw = extractDoctype(PageData.RawHTML) or extractDoctype(PageData.HTML)
		if fromRaw then
			return fromRaw
		end
	end

	-- 3. Domyślnie bierzemy aktualny EngineVersion
	return DEFAULT_ENGINE
end

local dat = {
	id = 450,
	nn = "No build version found",
	desc = "The page does not specify a version, and the local engine version could not be determined.",
	client = true,
	Critical = false,
}

function WebEngine.Render(PageData, cont, Settings)
	if not PageData then
		error("WebEngine.Render: PageData is required")
	end

	if not cont then
		error("WebEngine.Render: container is required")
	end

	local version = WebEngine.ResolveEngineVersion(PageData, Settings)
	local buildModule = Builds[version]

	if not buildModule then
		warn(string.format("[WebEngine] Brak modułu '%s', spadam na '%s'", tostring(version), DEFAULT_ENGINE))

		buildModule = Builds[DEFAULT_ENGINE]
	end

	if not buildModule or type(buildModule.Render) ~= "function" then
		errs.err(dat)
		error("[WebEngine] Nie znaleziono modułu builda do renderowania!")

	end

	return buildModule.Render(PageData, cont, Settings)
end

return WebEngine
