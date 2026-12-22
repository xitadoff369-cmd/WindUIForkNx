local TextService = game:GetService("TextService")

local Creator = require("../modules/Creator")
local New = Creator.New

local Element = {}

local TEXT_SIZE = 15
local PAD = 10
local AVATAR = 32
local STICKER = 120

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
		RichText = false,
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

local function button(props, children)
	props.AutoButtonColor = false
	props.BorderSizePixel = 0
	props.Text = props.Text or ""
	props.FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold)
	return New("TextButton", props, children)
end

local assetCache = {}

local function fileName(url)
	local hash = 5381
	for i = 1, #url do
		hash = (hash * 33 + string.byte(url, i)) % 2147483647
	end
	return hash .. "-" .. #url
end

-- Devuelve el asset local de una imagen web, o nil y el motivo del fallo
local function loadWebImage(url)
	if assetCache[url] then
		return assetCache[url]
	end

	local getAsset = getcustomasset or getsynasset
	local request = request or http_request or (syn and syn.request) or Creator.Request
	if not (getAsset and writefile and request) then
		return nil, "tu ejecutor no soporta imagenes web"
	end

	local ok, response = pcall(request, { Url = url, Method = "GET" })
	if not ok or not response then
		return nil, "fallo la descarga: " .. tostring(response)
	end
	if response.StatusCode and response.StatusCode ~= 200 then
		return nil, "HTTP " .. tostring(response.StatusCode)
	end

	local body = response.Body or ""
	local extension
	if string.sub(body, 2, 4) == "PNG" then
		extension = ".png"
	elseif string.sub(body, 1, 3) == "\255\216\255" then
		extension = ".jpg"
	elseif string.sub(body, 1, 3) == "GIF" then
		return nil, "GIF no soportado"
	elseif string.sub(body, 9, 12) == "WEBP" then
		return nil, "WEBP no soportado"
	else
		return nil, "el enlace no es una imagen"
	end

	local success, asset = pcall(function()
		for _, folder in next, { "WindUI", "WindUI/ChatBoxCache" } do
			if makefolder and not (isfolder and isfolder(folder)) then
				makefolder(folder)
			end
		end
		local path = "WindUI/ChatBoxCache/" .. fileName(url) .. extension
		writefile(path, body)
		return getAsset(path)
	end)
	if not success then
		return nil, "no se pudo guardar: " .. tostring(asset)
	end

	assetCache[url] = asset
	return asset
end

function Element:New(Config)
	local Chat = {
		__type = "ChatBox",
		Version = 4,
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
		Stickers = {},
		MessageActions = {},
		MenuTitle = Config.MenuTitle or "Opciones del mensaje",
		OnSticker = Config.OnSticker or function() end,
	}

	local white = Color3.fromRGB(233, 237, 239)
	local gray = Color3.fromRGB(150, 165, 172)

	local Main = New("Frame", {
		Parent = Config.Parent,
		Size = UDim2.new(1, 0, 0, Chat.Height),
		BackgroundColor3 = Chat.Background,
		ClipsDescendants = true,
	}, { corner(14) })

	-- Imagen desde rbxassetid, rbxthumb, URL http o UserId (número)
	local function picture(source, size, radius, parent)
		if type(source) == "number" then
			source = "rbxthumb://type=AvatarHeadShot&id=" .. source .. "&w=150&h=150"
		end
		if string.match(source, "^https?://") and not string.find(source, "roblox.com", 1, true) then
			local image = New("ImageLabel", {
				Parent = parent,
				Size = size,
				BackgroundTransparency = 1,
				ScaleType = "Fit",
			}, { corner(radius) })

			local status = label(image, "Cargando...", 11, white, Enum.TextXAlignment.Center)
			status.AutomaticSize = Enum.AutomaticSize.None
			status.Size = UDim2.new(1, 0, 1, 0)

			task.spawn(function()
				local asset, reason = loadWebImage(source)
				if asset then
					image.Image = asset
					status:Destroy()
				else
					warn("[ ChatBox ] " .. reason .. " -> " .. source)
					status.Text = reason
				end
			end)
			return image
		end

		local frame = Creator.Image(source, source, radius, Config.Window.Folder, "Chat", false)
		if frame then
			frame.Size = size
			frame.Parent = parent
		end
		return frame
	end

	local function copy(value)
		local fn = setclipboard or toclipboard
		local ok = fn and pcall(fn, value)
		Config.WindUI:Notify({
			Title = ok and "Copiado" or "No se pudo copiar",
			Content = ok and "Copiado al portapapeles" or "Tu ejecutor no soporta el portapapeles",
			Duration = 2,
		})
	end

	local top = 38
	local bottom = Chat.ShowInput and 50 or 0

	local TitleLabel = label(Main, Chat.Title or "Chat", 16, white)
	TitleLabel.AutomaticSize = Enum.AutomaticSize.None
	TitleLabel.Size = UDim2.new(1, -56, 0, top)
	TitleLabel.Position = UDim2.new(0, 12, 0, 0)

	-- Interruptor opcional en la cabecera: Config.HeaderSwitch = { Value, Callback }
	if Config.HeaderSwitch then
		local state = Config.HeaderSwitch.Value ~= false
		TitleLabel.Size = UDim2.new(1, -134, 0, top)

		local Track = button({
			Parent = Main,
			Position = UDim2.new(1, -122, 0, 9),
			Size = UDim2.new(0, 40, 0, 20),
		}, { corner(10) })

		local Knob = New("Frame", {
			Parent = Track,
			Size = UDim2.new(0, 16, 0, 16),
			BackgroundColor3 = Color3.new(1, 1, 1),
		}, { corner(8) })

		local function paint()
			Track.BackgroundColor3 = state and Color3.fromRGB(40, 170, 100) or Color3.fromRGB(90, 95, 110)
			Knob.Position = state and UDim2.new(1, -18, 0, 2) or UDim2.new(0, 2, 0, 2)
		end
		paint()

		Creator.AddSignal(Track.MouseButton1Click, function()
			state = not state
			paint()
			Creator.SafeCallback(Config.HeaderSwitch.Callback, state)
		end)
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
		return width > 0 and math.floor(width * 0.85) - AVATAR or 260
	end

	local function resize(msg)
		local width = maxWidth()
		if msg.StickerOnly and #msg.Elements == 0 then
			msg.Bubble.Size = UDim2.new(0, STICKER + PAD * 2, 0, 0)
			return
		end
		if not msg.IsSystem and #msg.Elements == 0 then
			local needed = 0
			for _, line in next, string.split(msg.Text, "\n") do
				needed = math.max(needed, textWidth(line, TEXT_SIZE))
			end
			local nameWidth = textWidth(msg.Sender or "", 13)
			if msg.Tag then
				nameWidth = nameWidth + textWidth(msg.Tag.Text, 13) + 14
			end
			if msg.Reply then
				nameWidth = math.max(
					nameWidth,
					textWidth(msg.Reply.Sender, 12) + 16,
					math.min(textWidth(msg.Reply.Text, 12) + 16, 220)
				)
			end
			needed = math.max(needed, nameWidth, 60)
			needed = math.max(needed, msg.Sticker and STICKER or 0)
			width = math.min(width, needed + PAD * 2 + 12)
		end
		msg.Bubble.Size = UDim2.new(0, width, 0, 0)
	end

	local Menu, menuTarget

	local function closeMenu()
		menuTarget = nil
		if Menu then
			Menu:Destroy()
			Menu = nil
		end
	end

	-- action: { Title, Callback = function(msg) end, Visible = function(msg) return true end }
	function Chat:AddMessageAction(action)
		table.insert(Chat.MessageActions, action)
		return action
	end

	function Chat:RemoveMessageAction(title)
		for i = #Chat.MessageActions, 1, -1 do
			if Chat.MessageActions[i].Title == title then
				table.remove(Chat.MessageActions, i)
			end
		end
	end

	Chat:AddMessageAction({
		Title = "Copiar texto",
		Visible = function(msg)
			return msg.Text ~= ""
		end,
		Callback = function(msg)
			copy(msg.Text)
		end,
	})

	Chat:AddMessageAction({
		Title = "Copiar URL del sticker",
		Visible = function(msg)
			return msg.Sticker ~= nil
		end,
		Callback = function(msg)
			copy(tostring(msg.Sticker))
		end,
	})

	local function openMenu(msg)
		closeMenu()
		menuTarget = msg

		Menu = button({
			Parent = Main,
			Size = UDim2.new(1, 0, 1, 0),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = 0.45,
			ZIndex = 20,
		})

		local Card = New("Frame", {
			Parent = Menu,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -6),
			Size = UDim2.new(1, -12, 0.82, 0),
			BackgroundColor3 = Chat.OtherColor,
			Active = true,
		}, { corner(12) })

		local Title = label(Card, Chat.MenuTitle, 15, white, Enum.TextXAlignment.Center)
		Title.AutomaticSize = Enum.AutomaticSize.None
		Title.Size = UDim2.new(1, 0, 0, 36)

		local Options = New("ScrollingFrame", {
			Parent = Card,
			Position = UDim2.new(0, 0, 0, 36),
			Size = UDim2.new(1, 0, 1, -80),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ScrollBarThickness = 3,
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = "Y",
			ScrollingDirection = "Y",
		}, { list(4), padding(6) })

		local function option(text, color, parent, onClick)
			local item = button({
				Parent = parent,
				Size = UDim2.new(1, 0, 0, 34),
				BackgroundColor3 = color,
				Text = text,
				TextSize = 14,
				TextColor3 = white,
			}, { corner(8) })
			Creator.AddSignal(item.MouseButton1Click, onClick)
			return item
		end

		-- action.Section agrupa las opciones; action.Color cambia el color del botón
		local sections, order = {}, {}
		for _, action in next, Chat.MessageActions do
			if not action.Visible or action.Visible(msg) then
				local name = action.Section or ""
				if not sections[name] then
					sections[name] = {}
					table.insert(order, name)
				end
				table.insert(sections[name], action)
			end
		end

		for _, name in next, order do
			if name ~= "" then
				label(Options, "— " .. name .. " —", 12, gray, Enum.TextXAlignment.Center)
			end
			for _, action in next, sections[name] do
				option(action.Title, action.Color or Chat.Background, Options, function()
					closeMenu()
					Creator.SafeCallback(action.Callback, msg)
				end)
			end
		end

		local Close = option("Cancel", Color3.fromRGB(120, 35, 35), Card, closeMenu)
		Close.AnchorPoint = Vector2.new(0.5, 1)
		Close.Position = UDim2.new(0.5, 0, 1, -6)
		Close.Size = UDim2.new(1, -12, 0, 34)
	end

	local function remove(msg)
		if menuTarget == msg then
			closeMenu()
		end
		local index = table.find(Chat.Messages, msg)
		if index then
			table.remove(Chat.Messages, index)
		end
		msg.Row:Destroy()
	end

	-- data: { Text, Sender, Avatar, Sticker, Side = "Left" | "Right" | "System", Color, TextColor, Time }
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
			Avatar = data.Avatar,
			Sticker = data.Sticker,
			Tag = data.Tag, -- { Text = "Owner", Color = Color3 }
			Reply = data.Reply, -- { Sender, Text } del mensaje citado
		}
		msg.StickerOnly = msg.Sticker ~= nil and msg.Text == ""

		msg.Row = New("Frame", {
			Parent = Scroll,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = "Y",
			BackgroundTransparency = 1,
		})

		local x = side == "Right" and 1 or (side == "System" and 0.5 or 0)

		local offset = 0
		if msg.Avatar and not msg.IsSystem then
			offset = side == "Right" and -(AVATAR + 6) or AVATAR + 6
			local holder = New("Frame", {
				Parent = msg.Row,
				AnchorPoint = Vector2.new(x, 0),
				Position = UDim2.new(x, 0, 0, 0),
				Size = UDim2.new(0, AVATAR, 0, AVATAR),
				BackgroundTransparency = 1,
			})
			picture(msg.Avatar, UDim2.new(1, 0, 1, 0), AVATAR / 2, holder)
		end

		msg.Bubble = button({
			Parent = msg.Row,
			AnchorPoint = Vector2.new(x, 0),
			Position = UDim2.new(x, offset, 0, 0),
			AutomaticSize = "Y",
			BackgroundTransparency = msg.StickerOnly and 1 or 0,
			BackgroundColor3 = data.Color
				or (side == "Right" and Chat.MyColor or Chat.OtherColor),
		}, { corner(10), padding(PAD), list(4) })

		if data.Sender then
			if data.Tag then
				local NameRow = New("Frame", {
					Parent = msg.Bubble,
					Size = UDim2.new(1, 0, 0, 0),
					AutomaticSize = "Y",
					BackgroundTransparency = 1,
					LayoutOrder = 1,
				}, {
					New("UIListLayout", {
						FillDirection = "Horizontal",
						Padding = UDim.new(0, 6),
						SortOrder = Enum.SortOrder.LayoutOrder,
					}),
				})

				local function inline(text, color, order)
					local item = label(NameRow, text, 13, color)
					item.TextWrapped = false
					item.AutomaticSize = Enum.AutomaticSize.XY
					item.Size = UDim2.new(0, 0, 0, 0)
					item.LayoutOrder = order
					return item
				end

				inline(data.Sender, Color3.fromRGB(83, 189, 235), 1)

				local color = data.Tag.Color or Color3.fromRGB(255, 215, 0)
				local tag = inline(data.Tag.Text, color, 2)
				tag.FontFace = Font.new(Creator.Font, Enum.FontWeight.Bold)
				New("UIStroke", { Parent = tag, Color = color, Thickness = 1.5, Transparency = 0.6 })
			else
				label(msg.Bubble, data.Sender, 13, Color3.fromRGB(83, 189, 235)).LayoutOrder = 1
			end
		end

		if msg.Reply then
			local quote = New("Frame", {
				Parent = msg.Bubble,
				Size = UDim2.new(1, 0, 0, 36),
				BackgroundColor3 = Color3.new(0, 0, 0),
				BackgroundTransparency = 0.7,
				LayoutOrder = 2,
			}, { corner(6) })

			local function quoteLine(text, color, y)
				local line = label(quote, text, 12, color)
				line.AutomaticSize = Enum.AutomaticSize.None
				line.TextWrapped = false
				line.TextTruncate = Enum.TextTruncate.AtEnd
				line.Size = UDim2.new(1, -12, 0, 15)
				line.Position = UDim2.new(0, 8, 0, y)
			end

			quoteLine(msg.Reply.Sender, Color3.fromRGB(129, 212, 250), 3)
			quoteLine(msg.Reply.Text, gray, 18)
		end

		if msg.Sticker then
			local holder = New("Frame", {
				Parent = msg.Bubble,
				Size = UDim2.new(0, STICKER, 0, STICKER),
				BackgroundTransparency = 1,
				LayoutOrder = 3,
			})
			picture(msg.Sticker, UDim2.new(1, 0, 1, 0), 8, holder)
		end

		local Body = label(
			msg.Bubble,
			msg.Text,
			TEXT_SIZE,
			data.TextColor or white,
			msg.IsSystem and Enum.TextXAlignment.Center or nil
		)
		Body.LayoutOrder = 4
		Body.Visible = msg.Text ~= ""

		local Holder = New("Frame", {
			Parent = msg.Bubble,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = "Y",
			BackgroundTransparency = 1,
			Visible = false,
			LayoutOrder = 5,
		}, { list(Config.Tab and Config.Tab.Gap or 4) })

		if not msg.IsSystem and data.Time ~= false then
			label(msg.Bubble, data.Time or os.date("%H:%M"), 11, gray, Enum.TextXAlignment.Right).LayoutOrder = 6
		end

		if not msg.IsSystem then
			Creator.AddSignal(msg.Bubble.MouseButton1Click, function()
				openMenu(msg)
			end)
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
				msg.Bubble.BackgroundTransparency = 0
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
		elseif Chat.CountUnread and not msg.IsSystem then
			Chat:CountUnread()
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
		closeMenu()
		local old = Chat.Messages
		Chat.Messages = {}
		for _, msg in next, old do
			msg.Row:Destroy()
			task.wait(0.01)
		end
	end

	-- Barra "respondiendo a..." encima de la caja de texto
	local ReplyBar

	function Chat:SetReplyBar(name, text, onCancel)
		if ReplyBar then
			ReplyBar:Destroy()
			ReplyBar = nil
		end
		Scroll.Size = UDim2.new(1, 0, 1, -(top + bottom + (name and 42 or 0)))
		if not name then
			return
		end

		ReplyBar = New("Frame", {
			Parent = Main,
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 8, 1, -bottom),
			Size = UDim2.new(1, -16, 0, 40),
			BackgroundColor3 = Chat.OtherColor,
			ZIndex = 4,
		}, { corner(8) })

		local function barLine(content, color, y)
			local line = label(ReplyBar, content, 12, color)
			line.AutomaticSize = Enum.AutomaticSize.None
			line.TextWrapped = false
			line.TextTruncate = Enum.TextTruncate.AtEnd
			line.Size = UDim2.new(1, -48, 0, 16)
			line.Position = UDim2.new(0, 10, 0, y)
		end

		barLine("Replying to " .. name, Color3.fromRGB(129, 212, 250), 4)
		barLine(text, gray, 20)

		local Cancel = button({
			Parent = ReplyBar,
			Position = UDim2.new(1, -36, 0, 4),
			Size = UDim2.new(0, 32, 0, 32),
			BackgroundTransparency = 1,
			Text = "X",
			TextSize = 14,
			TextColor3 = white,
		})
		Creator.AddSignal(Cancel.MouseButton1Click, function()
			Chat:SetReplyBar(nil)
			if onCancel then
				Creator.SafeCallback(onCancel)
			end
		end)
		Chat:ScrollToBottom()
	end

	-- Notificación de la ventana
	function Chat:Notify(title, content, duration)
		Config.WindUI:Notify({ Title = title, Content = content, Duration = duration or 4 })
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

	local unread = 0
	local Down = button({
		Parent = Main,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -10, 1, -(bottom + 48)),
		Size = UDim2.new(0, 38, 0, 38),
		BackgroundColor3 = Chat.OtherColor,
		Text = "↓",
		TextSize = 18,
		TextColor3 = white,
		Visible = false,
		ZIndex = 3,
	}, { corner(19) })

	local Empty = label(Main, "No messages yet 👋\nWrite below, or tap 😊 to send a sticker.\nTap any message to reply or copy.", 13, gray, Enum.TextXAlignment.Center)
	Empty.AnchorPoint = Vector2.new(0.5, 0.5)
	Empty.Position = UDim2.new(0.5, 0, 0.45, 0)
	Empty.Size = UDim2.new(1, -40, 0, 0)

	local emptyText = Empty.Text

	-- Cambia el aviso del chat vacío; sin argumento vuelve al normal
	function Chat:SetEmptyText(text)
		Empty.Text = text or emptyText
	end

	local function updateDown()
		local away = #Chat.Messages > 0 and not atBottom()
		if not away then
			unread = 0
		end
		Down.Visible = away
		Down.Text = unread > 0 and ("↓ " .. math.min(unread, 99)) or "↓"
		Empty.Visible = #Chat.Messages == 0
	end

	Creator.AddSignal(Scroll:GetPropertyChangedSignal("CanvasPosition"), updateDown)
	Creator.AddSignal(Scroll:GetPropertyChangedSignal("AbsoluteCanvasSize"), updateDown)

	Creator.AddSignal(Down.MouseButton1Click, function()
		Chat:ScrollToBottom()
	end)

	function Chat:CountUnread()
		if Down.Visible then
			unread = unread + 1
			updateDown()
		end
	end

	Creator.AddSignal(Scroll:GetPropertyChangedSignal("AbsoluteSize"), function()
		for _, msg in next, Chat.Messages do
			resize(msg)
		end
	end)

	-- Panel de configuración: Chat.Settings:Toggle{}, Chat.Settings:Button{}, etc.
	local SettingsPanel = button({
		Parent = Main,
		Position = UDim2.new(0, 0, 0, top),
		Size = UDim2.new(1, 0, 1, -top),
		BackgroundColor3 = Chat.Background,
		Visible = false,
		ZIndex = 10,
	})

	local SettingsList = New("ScrollingFrame", {
		Parent = SettingsPanel,
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 3,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = "Y",
		ScrollingDirection = "Y",
	}, { list(Config.Tab and Config.Tab.Gap or 6), padding(8) })

	Chat.Settings = { __type = "ChatSettings", Elements = {} }
	Config.ElementsModule.Load(
		Chat.Settings,
		SettingsList,
		Config.ElementsModule.Elements,
		Config.Window,
		Config.WindUI,
		nil,
		Config.ElementsModule,
		Config.UIScale,
		Config.Tab
	)

	local Gear = button({
		Parent = Main,
		Position = UDim2.new(1, -38, 0, 3),
		Size = UDim2.new(0, 32, 0, 32),
		BackgroundTransparency = 1,
		Text = "⚙️",
		TextSize = 18,
		TextColor3 = white,
	})

	function Chat:ToggleSettings(state)
		if state == nil then
			state = not SettingsPanel.Visible
		end
		SettingsPanel.Visible = state
		Gear.Text = state and "X" or "⚙️"
	end

	Creator.AddSignal(Gear.MouseButton1Click, function()
		Chat:ToggleSettings()
	end)

	-- Panel de stickers
	local StickerPanel = New("Frame", {
		Parent = Main,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 6, 1, -bottom),
		Size = UDim2.new(1, -12, 0, 178),
		BackgroundColor3 = Chat.OtherColor,
		Active = true,
		Visible = false,
		ZIndex = 5,
	}, { corner(14) })

	local StickerTitle = label(StickerPanel, "Stickers", 14, white)
	StickerTitle.AutomaticSize = Enum.AutomaticSize.None
	StickerTitle.Size = UDim2.new(1, -90, 0, 30)
	StickerTitle.Position = UDim2.new(0, 12, 0, 2)

	local EditButton = button({
		Parent = StickerPanel,
		Position = UDim2.new(1, -74, 0, 5),
		Size = UDim2.new(0, 66, 0, 24),
		BackgroundColor3 = Chat.Background,
		Text = "Edit",
		TextSize = 13,
		TextColor3 = white,
		Visible = Config.OnRemoveSticker ~= nil,
	}, { corner(12) })

	local Grid = New("ScrollingFrame", {
		Parent = StickerPanel,
		Position = UDim2.new(0, 0, 0, 34),
		Size = UDim2.new(1, 0, 1, -34),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 3,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = "Y",
		ScrollingDirection = "Y",
	}, {
		padding(8),
		New("UIGridLayout", {
			CellSize = UDim2.new(0, 62, 0, 62),
			CellPadding = UDim2.new(0, 6, 0, 6),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})

	local editing = false
	local badges = {}

	local function setEditing(state)
		editing = state
		EditButton.Text = state and "Done" or "Edit"
		StickerTitle.Text = state and "Tap a sticker to delete it" or "Stickers"
		for _, badge in next, badges do
			badge.Visible = state
		end
	end

	Creator.AddSignal(EditButton.MouseButton1Click, function()
		setEditing(not editing)
	end)

	-- Ventana para pegar el enlace de un sticker nuevo
	local AddDialog

	local function closeAddDialog()
		if AddDialog then
			AddDialog:Destroy()
			AddDialog = nil
		end
	end

	local function openAddDialog()
		closeAddDialog()
		Chat:ToggleStickers(false)

		AddDialog = button({
			Parent = Main,
			Size = UDim2.new(1, 0, 1, 0),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = 0.4,
			ZIndex = 25,
		})

		local Card = New("Frame", {
			Parent = AddDialog,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, 0),
			Size = UDim2.new(0.9, 0, 0, 236),
			BackgroundColor3 = Chat.OtherColor,
			Active = true,
		}, { corner(14) })

		local function line(content, size, color, y, height)
			local item = label(Card, content, size, color)
			item.AutomaticSize = Enum.AutomaticSize.None
			item.Size = UDim2.new(1, -24, 0, height)
			item.Position = UDim2.new(0, 12, 0, y)
			return item
		end

		line("New sticker", 16, white, 8, 22)
		line("1. Open a picture (Pinterest, Imgur...)\n2. Hold it and copy the image address\n3. Paste it below", 12, gray, 34, 58)

		local Link = New("TextBox", {
			Parent = Card,
			Position = UDim2.new(0, 12, 0, 98),
			Size = UDim2.new(1, -24, 0, 36),
			BackgroundColor3 = Chat.Background,
			TextColor3 = white,
			PlaceholderColor3 = gray,
			PlaceholderText = "Paste the link here",
			Text = "",
			TextSize = 13,
			ClearTextOnFocus = false,
			ClipsDescendants = true,
			FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
		}, { corner(10), padding(8) })

		local status = line("PNG or JPG only", 12, gray, 138, 30)

		local function action(content, color, x, onClick)
			local item = button({
				Parent = Card,
				Position = UDim2.new(x, x == 0 and 12 or 4, 1, -46),
				Size = UDim2.new(0.5, -16, 0, 34),
				BackgroundColor3 = color,
				Text = content,
				TextSize = 14,
				TextColor3 = white,
			}, { corner(17) })
			Creator.AddSignal(item.MouseButton1Click, onClick)
		end

		local adding = false
		action("Cancel", Chat.Background, 0, closeAddDialog)
		action("Add", Color3.fromRGB(0, 168, 132), 0.5, function()
			if adding then
				return
			end
			adding = true
			status.Text = "Adding..."
			local dialog = AddDialog
			local ok, added, message = pcall(Config.OnAddSticker, (string.gsub(Link.Text, "%s", "")))
			adding = false
			if AddDialog ~= dialog then
				return
			end
			if ok and added then
				closeAddDialog()
				Chat:ToggleStickers(true)
			else
				status.Text = ok and tostring(message or "Could not add it") or "Could not add it"
				status.TextColor3 = Color3.fromRGB(255, 130, 130)
			end
		end)
	end

	if Config.OnAddSticker then
		local Plus = button({
			Parent = Grid,
			BackgroundColor3 = Chat.Background,
			LayoutOrder = 0,
			Text = "+\nAdd",
			TextSize = 18,
			TextColor3 = white,
		}, { corner(10) })
		Creator.AddSignal(Plus.MouseButton1Click, openAddDialog)
	end

	local stickerButtons = {}
	local InputBox

	function Chat:ToggleStickers(state)
		if state == nil then
			state = not StickerPanel.Visible
		end
		StickerPanel.Visible = state
		if not state then
			setEditing(false)
		end
	end

	function Chat:SendSticker(source, data)
		data = table.clone(data or {})
		data.Sticker = source
		data.Side = data.Side or "Right"
		return Chat:AddMessage(data)
	end

	-- Datos que acompañan a los mensajes que escribes tú
	local function mine(data)
		data.Side = "Right"
		data.Sender = Config.MyName
		data.Avatar = Config.MyAvatar
		return data
	end

	function Chat:AddSticker(source)
		if stickerButtons[source] then
			return
		end
		table.insert(Chat.Stickers, source)

		local cell = button({
			Parent = Grid,
			BackgroundColor3 = Chat.Background,
			LayoutOrder = #Chat.Stickers,
		}, { corner(8) })
		picture(source, UDim2.new(1, 0, 1, 0), 8, cell)
		stickerButtons[source] = cell

		local badge = New("TextLabel", {
			Parent = cell,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 0, 0, 0),
			Size = UDim2.new(0, 20, 0, 20),
			BackgroundColor3 = Color3.fromRGB(200, 50, 60),
			Text = "X",
			TextSize = 12,
			TextColor3 = Color3.new(1, 1, 1),
			Visible = editing,
			ZIndex = 2,
		}, { corner(10) })
		badges[source] = badge

		Creator.AddSignal(cell.MouseButton1Click, function()
			if editing then
				Chat:RemoveSticker(source)
				Creator.SafeCallback(Config.OnRemoveSticker, source)
				return
			end
			Chat:ToggleStickers(false)
			-- Si hay texto escrito, se envía junto al sticker
			local text = InputBox and InputBox.Text or ""
			if not string.match(text, "%S") then
				text = ""
			elseif InputBox then
				InputBox.Text = ""
			end
			if Chat.AutoAdd then
				Chat:SendSticker(source, mine({ Text = text }))
			end
			Creator.SafeCallback(Chat.OnSticker, source, text)
		end)
	end

	function Chat:RemoveSticker(source)
		local cell = stickerButtons[source]
		if cell then
			cell:Destroy()
			stickerButtons[source] = nil
			badges[source] = nil
			table.remove(Chat.Stickers, table.find(Chat.Stickers, source))
		end
	end

	for _, source in next, Config.Stickers or {} do
		Chat:AddSticker(source)
		task.wait(0.01)
	end

	if Chat.ShowInput then
		local Pill = New("Frame", {
			Parent = Main,
			Position = UDim2.new(0, 6, 1, -45),
			Size = UDim2.new(1, -58, 0, 40),
			BackgroundColor3 = Chat.OtherColor,
		}, { corner(20) })

		local StickerButton = button({
			Parent = Pill,
			Position = UDim2.new(0, 4, 0, 4),
			Size = UDim2.new(0, 32, 0, 32),
			BackgroundTransparency = 1,
			Text = "😊",
			TextSize = 20,
			TextColor3 = white,
		})

		local Box = New("TextBox", {
			Parent = Pill,
			Position = UDim2.new(0, 40, 0, 0),
			Size = UDim2.new(1, -50, 1, 0),
			BackgroundTransparency = 1,
			TextColor3 = white,
			PlaceholderColor3 = gray,
			PlaceholderText = Config.Placeholder or "Message",
			Text = "",
			TextSize = TEXT_SIZE,
			TextXAlignment = "Left",
			ClearTextOnFocus = false,
			ClipsDescendants = true,
			FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
		})

		local SendButton = button({
			Parent = Main,
			Position = UDim2.new(1, -46, 1, -45),
			Size = UDim2.new(0, 40, 0, 40),
			BackgroundColor3 = Color3.fromRGB(0, 168, 132),
			Text = "➤",
			TextSize = 18,
			TextColor3 = white,
		}, { corner(20) })

		InputBox = Box

		Creator.AddSignal(StickerButton.MouseButton1Click, function()
			Chat:ToggleStickers()
		end)

		-- Tocar la caja de texto cierra los stickers
		Creator.AddSignal(Box.Focused, function()
			Chat:ToggleStickers(false)
		end)

		local function send()
			local text = Box.Text
			if not string.match(text, "%S") then
				return
			end
			Box.Text = ""
			if Chat.AutoAdd then
				Chat:AddMessage(mine({ Text = text }))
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
