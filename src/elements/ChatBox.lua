local TextService = game:GetService("TextService")

local Creator = require("../modules/Creator")
local New = Creator.New

local Element = {}

local TEXT_SIZE = 15
local PAD = 10

local function corner(radius)
	return New("UICorner", { CornerRadius = UDim.new(0, radius) })
end

local function padding(px)
	return New("UIPadding", {
		PaddingTop = UDim.new(0, px),
		PaddingBottom = UDim.new(0, px),
		PaddingLeft = UDim.new(0, px),
		PaddingRight = UDim.new(0, px),
	})
end

local function list(gap)
	return New("UIListLayout", {
		Padding = UDim.new(0, gap),
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
end

local function label(parent, text, size, color, align)
	return New("TextLabel", {
		Parent = parent,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = "Y",
		TextWrapped = true,
		Text = text,
		TextSize = size,
		TextColor3 = color,
		TextXAlignment = align or Enum.TextXAlignment.Left,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
	})
end

local function textWidth(text, size)
	return TextService:GetTextSize(text, size, Enum.Font.Gotham, Vector2.new(10000, 10000)).X
end

function Element:New(Config)
	local Chat = {
		__type = "ChatBox",
		Title = Config.Title,
		Height = Config.Height or 320,
		MaxMessages = Config.MaxMessages or 100,
		MyColor = Config.MyColor or Color3.fromRGB(0, 92, 75),
		OtherColor = Config.OtherColor or Color3.fromRGB(32, 44, 51),
		Background = Config.Background or Color3.fromRGB(11, 20, 26),
		ShowInput = Config.ShowInput ~= false,
		AutoAdd = Config.AutoAdd ~= false,
		Callback = Config.Callback or function() end,
		Elements = {},
		Messages = {},
	}

	local white = Color3.fromRGB(233, 237, 239)
	local gray = Color3.fromRGB(150, 165, 172)

	local Main = New("Frame", {
		Parent = Config.Parent,
		Size = UDim2.new(1, 0, 0, Chat.Height),
		BackgroundColor3 = Chat.Background,
		ClipsDescendants = true,
	}, { corner(14) })

	local top = Chat.Title and 34 or 0
	local bottom = Chat.ShowInput and 50 or 0

	local TitleLabel
	if Chat.Title then
		TitleLabel = label(Main, Chat.Title, 16, white)
		TitleLabel.AutomaticSize = Enum.AutomaticSize.None
		TitleLabel.Size = UDim2.new(1, -24, 0, top)
		TitleLabel.Position = UDim2.new(0, 12, 0, 0)
	end

	local Scroll = New("ScrollingFrame", {
		Parent = Main,
		Position = UDim2.new(0, 0, 0, top),
		Size = UDim2.new(1, 0, 1, -(top + bottom)),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 3,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = "Y",
		ScrollingDirection = "Y",
	}, { list(6), padding(8) })

	Chat.ElementFrame = Main

	local function atBottom()
		return Scroll.CanvasPosition.Y + Scroll.AbsoluteWindowSize.Y >= Scroll.AbsoluteCanvasSize.Y - 30
	end

	function Chat:ScrollToBottom()
		task.defer(function()
			task.wait()
			if Scroll.Parent then
				Scroll.CanvasPosition = Vector2.new(0, Scroll.AbsoluteCanvasSize.Y)
			end
		end)
	end

	local function maxWidth()
		local width = Scroll.AbsoluteSize.X / (Config.UIScale or 1)
		return width > 0 and math.floor(width * 0.85) or 300
	end

	local function resize(msg)
		local width = maxWidth()
		if not msg.IsSystem and #msg.Elements == 0 then
			local needed = 0
			for _, line in next, string.split(msg.Text, "\n") do
				needed = math.max(needed, textWidth(line, TEXT_SIZE))
			end
			needed = math.max(needed, textWidth(msg.Sender or "", 13), 60)
			width = math.min(width, needed + PAD * 2 + 12)
		end
		msg.Bubble.Size = UDim2.new(0, width, 0, 0)
	end

	local function remove(msg)
		local index = table.find(Chat.Messages, msg)
		if index then
			table.remove(Chat.Messages, index)
		end
		msg.Row:Destroy()
	end

	-- data: { Text, Sender, Side = "Left" | "Right" | "System", Color, TextColor, Time }
	function Chat:AddMessage(data)
		if type(data) == "string" then
			data = { Text = data }
		end
		data = data or {}

		local side = data.Side or "Left"
		local follow = side == "Right" or atBottom()

		local msg = {
			__type = "ChatMessage",
			Elements = {},
			Text = tostring(data.Text or ""),
			Sender = data.Sender,
			IsSystem = side == "System",
		}

		msg.Row = New("Frame", {
			Parent = Scroll,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = "Y",
			BackgroundTransparency = 1,
		})

		local x = side == "Right" and 1 or (side == "System" and 0.5 or 0)

		msg.Bubble = New("Frame", {
			Parent = msg.Row,
			AnchorPoint = Vector2.new(x, 0),
			Position = UDim2.new(x, 0, 0, 0),
			AutomaticSize = "Y",
			BackgroundColor3 = data.Color
				or (side == "Right" and Chat.MyColor or Chat.OtherColor),
		}, { corner(10), padding(PAD), list(4) })

		if data.Sender then
			label(msg.Bubble, data.Sender, 13, Color3.fromRGB(83, 189, 235))
		end

		local Body = label(
			msg.Bubble,
			msg.Text,
			TEXT_SIZE,
			data.TextColor or white,
			msg.IsSystem and Enum.TextXAlignment.Center or nil
		)
		Body.Visible = msg.Text ~= ""

		local Holder = New("Frame", {
			Parent = msg.Bubble,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = "Y",
			BackgroundTransparency = 1,
			Visible = false,
		}, { list(Config.Tab and Config.Tab.Gap or 4) })

		if not msg.IsSystem and data.Time ~= false then
			label(msg.Bubble, data.Time or os.date("%H:%M"), 11, gray, Enum.TextXAlignment.Right)
		end

		-- Permite msg:Button{}, msg:Toggle{}, msg:Code{}, etc.
		Config.ElementsModule.Load(
			msg,
			Holder,
			Config.ElementsModule.Elements,
			Config.Window,
			Config.WindUI,
			function()
				local stick = atBottom()
				Holder.Visible = true
				resize(msg)
				if stick then
					Chat:ScrollToBottom()
				end
			end,
			Config.ElementsModule,
			Config.UIScale,
			Config.Tab
		)

		function msg:SetText(text)
			msg.Text = tostring(text)
			Body.Text = msg.Text
			Body.Visible = msg.Text ~= ""
			resize(msg)
		end

		function msg:Remove()
			remove(msg)
		end

		table.insert(Chat.Messages, msg)
		resize(msg)

		while #Chat.Messages > Chat.MaxMessages do
			remove(Chat.Messages[1])
			task.wait(0.01)
		end

		if follow then
			Chat:ScrollToBottom()
		end

		return msg
	end

	local logColors = {
		info = Color3.fromRGB(32, 44, 51),
		success = Color3.fromRGB(20, 90, 50),
		warn = Color3.fromRGB(120, 90, 20),
		error = Color3.fromRGB(120, 35, 35),
	}

	function Chat:Log(text, kind)
		return Chat:AddMessage({
			Text = "[" .. os.date("%H:%M:%S") .. "] " .. tostring(text),
			Side = "System",
			Color = logColors[kind or "info"] or logColors.info,
		})
	end

	function Chat:Clear()
		local old = Chat.Messages
		Chat.Messages = {}
		for _, msg in next, old do
			msg.Row:Destroy()
			task.wait(0.01)
		end
	end

	function Chat:SetTitle(title)
		Chat.Title = title
		if TitleLabel then
			TitleLabel.Text = title
		end
	end

	function Chat:Destroy()
		Main:Destroy()
	end

	Creator.AddSignal(Scroll:GetPropertyChangedSignal("AbsoluteSize"), function()
		for _, msg in next, Chat.Messages do
			resize(msg)
		end
	end)

	if Chat.ShowInput then
		local Box = New("TextBox", {
			Parent = Main,
			Position = UDim2.new(0, 8, 1, -44),
			Size = UDim2.new(1, -60, 0, 36),
			BackgroundColor3 = Chat.OtherColor,
			TextColor3 = white,
			PlaceholderColor3 = gray,
			PlaceholderText = Config.Placeholder or "Escribe un mensaje",
			Text = "",
			TextSize = TEXT_SIZE,
			TextXAlignment = "Left",
			ClearTextOnFocus = false,
			ClipsDescendants = true,
			FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
		}, { corner(18), padding(8) })

		local SendButton = New("TextButton", {
			Parent = Main,
			Position = UDim2.new(1, -44, 1, -44),
			Size = UDim2.new(0, 36, 0, 36),
			BackgroundColor3 = Color3.fromRGB(0, 168, 132),
			Text = ">",
			TextSize = 18,
			TextColor3 = white,
		}, { corner(18) })

		local function send()
			local text = Box.Text
			if not string.match(text, "%S") then
				return
			end
			Box.Text = ""
			if Chat.AutoAdd then
				Chat:AddMessage({ Text = text, Side = "Right" })
			end
			Creator.SafeCallback(Chat.Callback, text)
		end

		Creator.AddSignal(SendButton.MouseButton1Click, send)
		Creator.AddSignal(Box.FocusLost, function(enterPressed)
			if enterPressed then
				send()
			end
		end)
	end

	return Chat.__type, Chat
end

return Element
