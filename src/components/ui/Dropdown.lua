local DropdownMenu = {}

local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

local UserInputService = cloneref(game:GetService("UserInputService"))
local Mouse = cloneref(game:GetService("Players")).LocalPlayer:GetMouse()
local Camera = cloneref(game:GetService("Workspace")).CurrentCamera

local CreateInput = require("./Input").New

local Creator = require("../../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween

local TabBackgroundTransparency = 0.67

function DropdownMenu.New(Config, Dropdown, Element, Type)
	local DropdownModule = {}

	if not Dropdown.Callback then
		Type = "Menu"
	end

	Dropdown.UIElements.UIListLayout = New("UIListLayout", {
		Padding = UDim.new(0, Element.MenuPadding / 1.5),
		FillDirection = "Vertical",
		HorizontalAlignment = "Center",
		SortOrder = Enum.SortOrder.LayoutOrder,
	})

	Dropdown.UIElements.Menu = Creator.NewRoundFrame(Element.MenuCorner, "Squircle", {
		ThemeTag = {
			ImageColor3 = "DropdownBackground",
		},
		ImageTransparency = 1, -- 0.05
		Size = UDim2.new(1, 0, 1, 0),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
	}, {
		New("UIPadding", {
			PaddingTop = UDim.new(0, Element.MenuPadding),
			PaddingLeft = UDim.new(0, Element.MenuPadding),
			PaddingRight = UDim.new(0, Element.MenuPadding),
			PaddingBottom = UDim.new(0, Element.MenuPadding),
		}),
		New("UIListLayout", {
			FillDirection = "Vertical",
			Padding = UDim.new(0, Element.MenuPadding),
		}),
		New("Frame", {
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 1, Dropdown.SearchBarEnabled and -Element.MenuPadding - Element.SearchBarHeight),
			ClipsDescendants = true,
			LayoutOrder = 999,
			Name = "Frame",
		}, {
			New("UICorner", {
				CornerRadius = UDim.new(0, Element.MenuCorner - Element.MenuPadding),
			}),
			New("ScrollingFrame", {
				Size = UDim2.new(1, 0, 1, 0),
				ScrollBarThickness = 0,
				ScrollingDirection = "Y",
				AutomaticCanvasSize = "Y",
				CanvasSize = UDim2.new(0, 0, 0, 0),
				BackgroundTransparency = 1,
				ScrollBarImageTransparency = 1,
			}, {
				Dropdown.UIElements.UIListLayout,
			}),
		}),
	})

	Dropdown.UIElements.MenuCanvas = New("Frame", {
		Size = UDim2.new(0, Dropdown.MenuWidth, 0, 300),
		BackgroundTransparency = 1,
		Position = UDim2.new(-10, 0, -10, 0),
		Visible = false,
		Active = false,
		Parent = Config.WindUI.DropdownGui,
		AnchorPoint = Vector2.new(1, 0),
	}, {
		Dropdown.UIElements.Menu,
		New("UISizeConstraint", {
			MinSize = Vector2.new(170, 0),
			MaxSize = Vector2.new(300, 400),
		}),
	})

	local function RecalculateCanvasSize()
		Dropdown.UIElements.Menu.Frame.ScrollingFrame.CanvasSize =
			UDim2.fromOffset(0, Dropdown.UIElements.UIListLayout.AbsoluteContentSize.Y)
	end

	local function RecalculateListSize()
		local MaxHeight = Config.WindUI.DropdownGui.AbsoluteSize.Y

		local ContentY = Dropdown.UIElements.UIListLayout.AbsoluteContentSize.Y / Config.UIScale
		local SearchBarOffset = Dropdown.SearchBarEnabled and (Element.SearchBarHeight + (Element.MenuPadding * 3))
			or (Element.MenuPadding * 2)
		local TotalY = ContentY + SearchBarOffset

		Dropdown.UIElements.MenuCanvas.Size =
			UDim2.fromOffset(Dropdown.UIElements.MenuCanvas.AbsoluteSize.X, math.min(TotalY, MaxHeight))
	end

	local function UpdateSizes()
		RecalculateListSize()
		RecalculateCanvasSize()
	end

	-- local: antes era global y cada dropdown pisaba la de los demás
	local function UpdatePosition()
		local button = Dropdown.UIElements.Dropdown or Dropdown.DropdownFrame.UIElements.Main
		local menu = Dropdown.UIElements.MenuCanvas

		local availableSpaceBelow = Camera.ViewportSize.Y
			- (button.AbsolutePosition.Y + button.AbsoluteSize.Y)
			- Element.MenuPadding
			- 54
		local requiredSpace = menu.AbsoluteSize.Y + Element.MenuPadding

		local offset = -54 -- topbar offset
		if availableSpaceBelow < requiredSpace then
			offset = requiredSpace - availableSpaceBelow - 54
		end

		menu.Position = UDim2.new(
			0,
			button.AbsolutePosition.X + button.AbsoluteSize.X,
			0,
			button.AbsolutePosition.Y + button.AbsoluteSize.Y - offset + (Element.MenuPadding * 2)
		)
	end

	local SearchLabel
	local SearchText = ""
	local Cache = {} -- clave -> elemento ya creado
	local Generation = 0 -- cancela construcciones viejas
	local LockedSet = nil

	function DropdownModule:Display()
		local Values = Dropdown.Values
		local Str = ""

		if Dropdown.Multi then
			local selected = {}
			if typeof(Dropdown.Value) == "table" then
				for _, item in ipairs(Dropdown.Value) do
					local title = typeof(item) == "table" and item.Title or item
					selected[title] = true
				end
			end

			local parts = {}
			for _, value in ipairs(Values) do
				local title = typeof(value) == "table" and value.Title or value
				if selected[title] then
					table.insert(parts, title)
				end
			end
			Str = table.concat(parts, ", ")
		else
			Str = typeof(Dropdown.Value) == "table" and (Dropdown.Value.Title or Dropdown.Value[1])
				or Dropdown.Value
				or ""
		end

		if Dropdown.UIElements.Dropdown then
			Dropdown.UIElements.Dropdown.Frame.Frame.TextLabel.Text = (Str == "" and "--" or Str)
		end
	end

	local function Callback(customCallback)
		DropdownModule:Display()
		if Dropdown.Locked then
			return
		end

		task.spawn(function()
			if Dropdown.Locked then
				return
			end
			if Dropdown.Callback then
				Creator.SafeCallback(Dropdown.Callback, Dropdown.Value)
			else
				Creator.SafeCallback(customCallback)
			end
		end)
	end

	local function MatchesSearch(Name)
		return string.find(string.lower(Name), string.lower(SearchText), 1, true) ~= nil
	end

	local function IsSelected(Name)
		local Value = Dropdown.Value
		if Dropdown.Multi then
			if typeof(Value) == "table" then
				for _, item in ipairs(Value) do
					if (typeof(item) == "table" and item.Title or item) == Name then
						return true
					end
				end
			end
			return false
		end
		return (typeof(Value) == "table" and Value.Title or Value) == Name
	end

	-- Actualiza datos y apariencia sin recrear nada
	local function ApplyState(TabMain, Data, Index)
		local IsTable = typeof(Data) == "table"
		TabMain.Original = Data
		if LockedSet then
			TabMain.Locked = LockedSet[TabMain.Name] == true
		else
			TabMain.Locked = IsTable and Data.Locked or false
		end
		TabMain.Selected = IsSelected(TabMain.Name)

		local Item = TabMain.UIElements.TabItem
		local Label = Item.Frame.Title.TextLabel
		local Icon = TabMain.UIElements.TabIcon
		local Highlighted = TabMain.Selected and not TabMain.Locked

		Item.LayoutOrder = Index
		Item.Active = not TabMain.Locked
		Item.Visible = MatchesSearch(TabMain.Name)
		Item.ImageTransparency = Highlighted and TabBackgroundTransparency or 1
		Label.TextTransparency = TabMain.Locked and 0.6 or Highlighted and 0 or Type == "Dropdown" and 0.4 or 0.05
		if Icon then
			Icon.ImageLabel.ImageTransparency = TabMain.Locked and 0.6
				or Highlighted and 0
				or Type == "Dropdown" and 0.2
				or 0
		end
	end

	function DropdownModule:LockValues(lockedItems)
		if not lockedItems then
			return
		end

		LockedSet = {} -- también afecta a los que aún no se han creado
		for _, name in next, lockedItems do
			LockedSet[name] = true
		end

		for _, tab in next, Dropdown.Tabs do
			ApplyState(tab, tab.Original, tab.UIElements.TabItem.LayoutOrder)
		end
	end

	local function OnClick(TabMain)
		if Dropdown.Locked or TabMain.Locked then
			return
		end

		if Type == "Menu" then
			local Data = TabMain.Original
			Callback(typeof(Data) == "table" and Data.Callback or function() end)
			return
		end

		local Changed = { TabMain }

		if Dropdown.Multi then
			if typeof(Dropdown.Value) ~= "table" then
				Dropdown.Value = {}
			end
			if not TabMain.Selected then
				TabMain.Selected = true
				table.insert(Dropdown.Value, TabMain.Original)
			else
				if not Dropdown.AllowNone and #Dropdown.Value == 1 then
					return
				end
				TabMain.Selected = false
				for i, v in ipairs(Dropdown.Value) do
					if (typeof(v) == "table" and v.Title or v) == TabMain.Name then
						table.remove(Dropdown.Value, i)
						break
					end
				end
			end
		else
			-- solo anima el que estaba seleccionado y el nuevo
			for _, Other in next, Dropdown.Tabs do
				if Other.Selected and Other ~= TabMain then
					Other.Selected = false
					table.insert(Changed, Other)
				end
			end
			TabMain.Selected = true
			Dropdown.Value = TabMain.Original
		end

		for _, Tab in ipairs(Changed) do
			local On = Tab.Selected
			Tween(Tab.UIElements.TabItem, 0.1, { ImageTransparency = On and TabBackgroundTransparency or 1 }):Play()
			Tween(Tab.UIElements.TabItem.Frame.Title.TextLabel, 0.1, { TextTransparency = On and 0 or 0.4 }):Play()
			if Tab.UIElements.TabIcon then
				Tween(Tab.UIElements.TabIcon.ImageLabel, 0.1, { ImageTransparency = On and 0 or 0.2 }):Play()
			end
		end

		Callback()
	end

	local function TextLine(Text, Name, Weight, Transparency, Wrapped, Visible)
		return New("TextLabel", {
			Name = Name,
			Text = Text,
			TextXAlignment = "Left",
			FontFace = Font.new(Creator.Font, Weight),
			ThemeTag = {
				TextColor3 = "Text",
				BackgroundColor3 = "Text",
			},
			TextSize = 15,
			BackgroundTransparency = 1,
			TextTransparency = Transparency,
			LayoutOrder = 999,
			AutomaticSize = "Y",
			TextWrapped = Wrapped,
			Size = UDim2.new(1, 0, 0, 0),
			Visible = Visible,
		})
	end

	local function CreateItem(Info)
		local TabMain = {
			Name = Info.Name,
			Desc = Info.Desc,
			Icon = Info.Icon,
			IconSize = Info.IconSize,
			UIElements = {},
		}
		local Radius = Element.MenuCorner - Element.MenuPadding

		local TabIcon
		if TabMain.Icon then
			TabIcon = Creator.Image(TabMain.Icon, TabMain.Icon, 0, Config.Window.Folder, "Dropdown", true)
			TabIcon.Size = UDim2.new(0, TabMain.IconSize or Element.TabIcon, 0, TabMain.IconSize or Element.TabIcon)
			TabMain.UIElements.TabIcon = TabIcon
		end

		TabMain.UIElements.TabItem = Creator.NewRoundFrame(Radius, "Squircle", {
			Size = UDim2.new(1, 0, 0, 36),
			AutomaticSize = TabMain.Desc and "Y",
			ImageTransparency = 1,
			Parent = Dropdown.UIElements.Menu.Frame.ScrollingFrame,
			ThemeTag = {
				ImageColor3 = "DropdownTabBackground",
			},
		}, {
			Creator.NewRoundFrame(Radius, "Glass-1.4", {
				Size = UDim2.new(1, 0, 1, 0),
				ThemeTag = {
					ImageColor3 = "DropdownTabBorder",
				},
				ImageTransparency = 1,
				Name = "Highlight",
			}),
			New("Frame", {
				Size = UDim2.new(1, 0, 1, 0),
				BackgroundTransparency = 1,
			}, {
				New("UIListLayout", {
					Padding = UDim.new(0, Element.TabPadding),
					FillDirection = "Horizontal",
					VerticalAlignment = "Center",
				}),
				New("UIPadding", {
					PaddingTop = UDim.new(0, Element.TabPadding),
					PaddingLeft = UDim.new(0, Element.TabPadding),
					PaddingRight = UDim.new(0, Element.TabPadding),
					PaddingBottom = UDim.new(0, Element.TabPadding),
				}),
				New("UICorner", {
					CornerRadius = UDim.new(0, Radius),
				}),
				TabIcon,
				New("Frame", {
					Size = UDim2.new(1, TabIcon and -Element.TabPadding - Element.TabIcon or 0, 0, 0),
					BackgroundTransparency = 1,
					AutomaticSize = "Y",
					Name = "Title",
				}, {
					TextLine(TabMain.Name, "TextLabel", Enum.FontWeight.Medium, 0.4, false, true),
					TextLine(
						TabMain.Desc or "",
						"Desc",
						Enum.FontWeight.Regular,
						Type == "Dropdown" and 0.6 or 0.35,
						true,
						TabMain.Desc ~= nil
					),
					New("UIListLayout", {
						Padding = UDim.new(0, Element.TabPadding / 3),
						FillDirection = "Vertical",
					}),
				}),
			}),
		}, true)

		-- las conexiones se hacen UNA sola vez por elemento
		local Item = TabMain.UIElements.TabItem
		Creator.AddSignal(Item.MouseButton1Click, function()
			OnClick(TabMain)
		end)
		if Type == "Menu" then
			Creator.AddSignal(Item.MouseEnter, function()
				if not TabMain.Locked then
					Tween(Item, 0.08, { ImageTransparency = TabBackgroundTransparency }):Play()
				end
			end)
			Creator.AddSignal(Item.InputEnded, function()
				if not TabMain.Locked then
					Tween(Item, 0.08, { ImageTransparency = 1 }):Play()
				end
			end)
		end

		return TabMain
	end

	local function CreateDivider()
		local Scroll = Dropdown.UIElements.Menu.Frame.ScrollingFrame
		local Before = {}
		for _, child in ipairs(Scroll:GetChildren()) do
			Before[child] = true
		end
		require("../../elements/Divider"):New({ Parent = Scroll })
		for _, child in ipairs(Scroll:GetChildren()) do
			if not Before[child] then
				return { Frame = child }
			end
		end
		return nil
	end

	function DropdownModule:Refresh(Values)
		if Config.Window.Destroyed then
			return
		end

		Generation += 1
		local MyGeneration = Generation
		LockedSet = nil
		Dropdown.Values = Values

		if Dropdown.SearchBarEnabled and not SearchLabel then
			SearchLabel = CreateInput("Search...", "search", Dropdown.UIElements.Menu, nil, function(val)
				SearchText = val
				for _, tab in next, Dropdown.Tabs do
					tab.UIElements.TabItem.Visible = MatchesSearch(tab.Name)
				end
				UpdateSizes() -- una vez, no por cada elemento
			end, true)
			SearchLabel.Size = UDim2.new(1, 0, 0, Element.SearchBarHeight)
			SearchLabel.Position = UDim2.new(0, 0, 0, 0)
			SearchLabel.Name = "SearchBar"
		end

		if Dropdown.Multi and typeof(Dropdown.Value) == "string" then
			local Selected = Dropdown.Value
			for _, v in next, Values do
				if typeof(v) == "table" and v.Title == Selected then
					Selected = v
					break
				end
			end
			Dropdown.Value = { Selected }
		end

		-- 1) Calcular qué elementos debe haber
		local Wanted, Keys, Repeated = {}, {}, {}
		for Index, Data in ipairs(Values) do
			local Info = { Index = Index, Data = Data }
			local Base
			if typeof(Data) == "table" and Data.Type == "Divider" then
				Info.Divider = true
				Base = "divider"
			else
				local IsTable = typeof(Data) == "table"
				Info.Name = IsTable and Data.Title or Data
				Info.Desc = IsTable and Data.Desc or nil
				Info.Icon = IsTable and Data.Icon or nil
				Info.IconSize = IsTable and Data.IconSize or nil
				Base = table.concat({
					"item",
					tostring(Info.Name),
					tostring(Info.Desc),
					tostring(Info.Icon),
					tostring(Info.IconSize),
				}, "\0")
			end
			Repeated[Base] = (Repeated[Base] or 0) + 1
			Info.Key = Base .. "\0" .. Repeated[Base] -- soporta duplicados
			Keys[Info.Key] = true
			table.insert(Wanted, Info)
		end

		-- 2) Borrar solo los que dejaron de existir
		for Key, Entry in pairs(Cache) do
			if not Keys[Key] then
				if Entry.Frame then
					Entry.Frame:Destroy()
				else
					Entry.UIElements.TabItem:Destroy()
				end
				Cache[Key] = nil
			end
		end

		-- 3) Reutilizar al instante los que ya existen
		Dropdown.Tabs = {}
		local Missing = {}
		for _, Info in ipairs(Wanted) do
			local Entry = Cache[Info.Key]
			if not Entry then
				table.insert(Missing, Info)
			elseif Entry.Frame then
				Entry.Frame.LayoutOrder = Info.Index
			else
				Dropdown.Tabs[Info.Index] = Entry
				ApplyState(Entry, Info.Data, Info.Index)
			end
		end

		Dropdown.UIElements.MenuCanvas.Size = UDim2.new(
			0,
			Dropdown.MenuWidth + 6 + 6 + 5 + 5 + 18 + 6 + 6,
			Dropdown.UIElements.MenuCanvas.Size.Y.Scale,
			Dropdown.UIElements.MenuCanvas.Size.Y.Offset
		)
		UpdateSizes()
		Callback()

		if #Missing == 0 then
			return
		end

		-- 4) Crear los nuevos poco a poco, sin bloquear al que llamó Refresh
		task.spawn(function()
			for _, Info in ipairs(Missing) do
				if MyGeneration ~= Generation or Config.Window.Destroyed then
					return -- llegó otro Refresh
				end

				if Info.Divider then
					local Entry = CreateDivider()
					if Entry then
						Entry.Frame.LayoutOrder = Info.Index
						Cache[Info.Key] = Entry
					end
				else
					local Entry = CreateItem(Info)
					Cache[Info.Key] = Entry
					Dropdown.Tabs[Info.Index] = Entry
					ApplyState(Entry, Info.Data, Info.Index)
				end

				UpdateSizes()
				task.wait(0.01)
			end

			if Dropdown.Opened then
				UpdatePosition()
			end
		end)
	end

	DropdownModule:Refresh(Dropdown.Values)

	function DropdownModule:Select(Items)
		if Items then
			Dropdown.Value = Items
		else
			if Dropdown.Multi then
				Dropdown.Value = {}
			else
				Dropdown.Value = nil
			end
		end
		DropdownModule:Refresh(Dropdown.Values)
	end

	UpdateSizes()

	function DropdownModule:Open()
		if not Dropdown.Locked then
			Dropdown.UIElements.Menu.Visible = true
			Dropdown.UIElements.MenuCanvas.Visible = true
			Dropdown.UIElements.MenuCanvas.Active = true
			Dropdown.UIElements.Menu.Size = UDim2.new(1, 0, 0, 0)
			Tween(Dropdown.UIElements.Menu, 0.1, {
				Size = UDim2.new(1, 0, 1, 0),
				ImageTransparency = 0,
			}, Enum.EasingStyle.Quart, Enum.EasingDirection.Out):Play()

			task.spawn(function()
				task.wait(0.1)
				if Dropdown.Locked then
					return
				end
				Dropdown.Opened = true
			end)

			UpdateSizes()
			UpdatePosition()
		end
	end

	function DropdownModule:Close()
		Dropdown.Opened = false

		Tween(Dropdown.UIElements.Menu, 0.25, {
			Size = UDim2.new(1, 0, 0, 0),
			ImageTransparency = 1,
		}, Enum.EasingStyle.Quart, Enum.EasingDirection.Out):Play()

		task.spawn(function()
			task.wait(0.1)
			Dropdown.UIElements.Menu.Visible = false
		end)

		task.spawn(function()
			task.wait(0.25)
			Dropdown.UIElements.MenuCanvas.Visible = false
			Dropdown.UIElements.MenuCanvas.Active = false
		end)
	end

	Creator.AddSignal(
		(
			Dropdown.UIElements.Dropdown and Dropdown.UIElements.Dropdown.MouseButton1Click
			or Dropdown.DropdownFrame.UIElements.Main.MouseButton1Click
		),
		function()
			DropdownModule:Open()
		end
	)

	Creator.AddSignal(UserInputService.InputBegan, function(Input)
		if
			Input.UserInputType == Enum.UserInputType.MouseButton1
			or Input.UserInputType == Enum.UserInputType.Touch
		then
			local menuCanvas = Dropdown.UIElements.MenuCanvas
			local AbsPos, AbsSize = menuCanvas.AbsolutePosition, menuCanvas.AbsoluteSize

			local DropdownButton = Dropdown.UIElements.Dropdown or Dropdown.DropdownFrame.UIElements.Main
			local ButtonAbsPos = DropdownButton.AbsolutePosition
			local ButtonAbsSize = DropdownButton.AbsoluteSize

			local isClickOnDropdown = Mouse.X >= ButtonAbsPos.X
				and Mouse.X <= ButtonAbsPos.X + ButtonAbsSize.X
				and Mouse.Y >= ButtonAbsPos.Y
				and Mouse.Y <= ButtonAbsPos.Y + ButtonAbsSize.Y

			local isClickOnMenu = Mouse.X >= AbsPos.X
				and Mouse.X <= AbsPos.X + AbsSize.X
				and Mouse.Y >= AbsPos.Y
				and Mouse.Y <= AbsPos.Y + AbsSize.Y

			if Config.Window.CanDropdown and Dropdown.Opened and not isClickOnDropdown and not isClickOnMenu then
				DropdownModule:Close()
			end
		end
	end)

	Creator.AddSignal(
		Dropdown.UIElements.Dropdown and Dropdown.UIElements.Dropdown:GetPropertyChangedSignal("AbsolutePosition")
			or Dropdown.DropdownFrame.UIElements.Main:GetPropertyChangedSignal("AbsolutePosition"),
		UpdatePosition
	)

	return DropdownModule
end
--//A
return DropdownMenu
