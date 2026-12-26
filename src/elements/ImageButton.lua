local Creator = require("../modules/Creator")
local New = Creator.New

local Element = {}

function Element:New(Config)
	local Module = {
		__type = "ImageButton",
		Image = Config.Image or "",
		Callback = Config.Callback or function() end,
		Locked = Config.Locked or false,
	}

	-- Misma altura que un Button normal (sin descripcion), multiplicada por 2.5
	local Window = Config.Window
	local Padding = Window.ElementConfig.UIPadding
	local SizePadding = Config.Size == "Small" and -8 or Config.Size == "Large" and 8 or 0
	local ButtonHeight = math.max(20, 17 + (Window.NewElements and Padding or 0) + SizePadding) + Padding * 2
	local Height = math.floor(ButtonHeight * 2.5)
	local Radius = Config.Radius or Window.ElementConfig.UICorner

	-- Contenedor: ancho completo, igual que un Button (tambien funciona en HStack)
	local Holder = New("Frame", {
		Size = UDim2.new(1, 0, 0, Height),
		AutomaticSize = "Y",
		BackgroundTransparency = 1,
		Parent = Config.Parent,
	})

	local Button = New("ImageButton", {
		Size = UDim2.new(1, 0, 0, Height),
		BackgroundTransparency = 1,
		Parent = Holder,
	})

	local Picture
	local function SetPicture(image)
		if Picture then
			Picture:Destroy()
		end
		Picture = Creator.Image(image, image, Radius, Window.Folder, "ImageButton", false)
		Picture.Size = UDim2.new(1, 0, 1, 0)
		local Label = Picture:FindFirstChild("ImageLabel")
		if Label then
			-- "Fit": imagen completa sin deformar | "Stretch": llena todo el boton
			Label.ScaleType = Enum.ScaleType[Config.ScaleType or "Fit"]
		end
		Picture.Parent = Button
	end
	SetPicture(Module.Image)

	Module.ElementFrame = Holder

	function Module:SetImage(image)
		Module.Image = image
		SetPicture(image)
	end

	function Module:Lock()
		Module.Locked = true
	end

	function Module:Unlock()
		Module.Locked = false
	end

	function Module:Destroy()
		Holder:Destroy()
	end

	Creator.AddSignal(Button.MouseButton1Click, function()
		if not Module.Locked then
			task.spawn(function()
				Creator.SafeCallback(Module.Callback)
			end)
		end
	end)

	return Module.__type, Module
end

return Element
