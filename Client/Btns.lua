local arrs = require(script.Parent.Mods.Arrows)
local URLbox = script.Parent.Parent.Core.Up.URL 

script.Parent.Parent.FirstPage.Widgets.CW.TextButton.Activated:Connect(function()
	arrs.SetState("Editor")
	script.Parent.Parent.FirstPage.Visible = false
	script.Parent.Parent.Website.web.Frame.Visible = false
	script.Parent.Parent.Create.Visible = true
	
	require(script.Parent.Tutorial.Tutorial).Signal()

	URLbox.Text = "system://editor"
end)

-----------------------------------


local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Root = script.Parent.Parent
local Core = Root.Core
local FirstPage = Root.FirstPage

local Pages = Core.op
local PlayerGui = Root.Parent

local Pos = {
	Open = UDim2.new(0.795, 0, 0.093, 0),
	Hidden = UDim2.new(1, 0, 0.093, 0)
}

local Info = TweenInfo.new(
	0.3,
	Enum.EasingStyle.Sine,
	Enum.EasingDirection.Out
)

local Current = nil
local Tweens = {}

local function OpenPage(Name)
	if Current == Name then
		return
	end

	Current = Name

	for _, Page in ipairs(Pages:GetChildren()) do
		if not Page:IsA("Frame") then
			continue
		end

		local IsTarget = Page.Name == Name

		if Tweens[Page] then
			Tweens[Page]:Cancel()
		end

		if IsTarget then
			Page.Visible = true
		end

		local Tween = TweenService:Create(Page, Info, {
			Position = IsTarget and Pos.Open or Pos.Hidden
		})

		Tweens[Page] = Tween

		Tween.Completed:Once(function()
			if Tweens[Page] ~= Tween then
				return
			end

			if not IsTarget then
				Page.Visible = false
			end

			Tweens[Page] = nil
		end)

		Tween:Play()
	end
end

local function ClosePage()
	if not Current then
		return
	end

	local Page = Pages:FindFirstChild(Current)
	if not Page then
		Current = nil
		return
	end

	Current = nil

	if Tweens[Page] then
		Tweens[Page]:Cancel()
	end

	local Tween = TweenService:Create(Page, Info, {
		Position = Pos.Hidden
	})

	Tweens[Page] = Tween

	Tween.Completed:Once(function()
		if Tweens[Page] ~= Tween then
			return
		end

		Page.Visible = false
		Tweens[Page] = nil
	end)

	Tween:Play()
end

-- Click Outside to Close
UserInputService.InputBegan:Connect(function(Input)
	if Input.UserInputType ~= Enum.UserInputType.MouseButton1 then
		return
	end

	if not Current then
		return
	end

	local Mouse = UserInputService:GetMouseLocation()
	local Objects = PlayerGui:GetGuiObjectsAtPosition(Mouse.X, Mouse.Y)

	local ClickedInside = false
	local Page = Pages:FindFirstChild(Current)

	for _, Object in ipairs(Objects) do
		if Page and (Object == Page or Object:IsDescendantOf(Page)) then
			ClickedInside = true
			break
		end
	end

	if not ClickedInside then
		ClosePage()
	end
end)

-- Buttons
Core.Up.profil.Activated:Connect(function()
	OpenPage("menu")
end)

FirstPage.Widgets.Comm.TextButton.Activated:Connect(function()
	OpenPage("comm")
end)

FirstPage.Widgets.UPD.TextButton.Activated:Connect(function()
	OpenPage("Change")
end)

----------------------------


local config = require(script.Parent.Data.settings)
local upd = script.Parent.Parent.Core.op.Change.ScrollingFrame
local template = script:WaitForChild("TextLabel")

template.TextWrapped = true
template.AutomaticSize = Enum.AutomaticSize.Y
template.Size = UDim2.new(1, 0, 0, 20) 
upd.AutomaticCanvasSize = Enum.AutomaticSize.Y

for _, child in ipairs(upd:GetChildren()) do
	if child:IsA("TextLabel") then
		child:Destroy()
	end
end

local con = config.ChangeLog[config.Version]
if con then
	for _, v in ipairs(con) do
		local abc = template:Clone()
		abc.Text = v
		abc.Visible = true
		abc.Parent = upd
	end
end