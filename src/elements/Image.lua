local Creator = require("../modules/Creator")
local New = Creator.New

local Element = {}

local function ParseAspectRatio(aspectRatio)
    if type(aspectRatio) == "string" then
        local width, height = aspectRatio:match("(%d+):(%d+)")
        if width and height then
            return tonumber(width) / tonumber(height)
        end
    elseif type(aspectRatio) == "number" then
        return aspectRatio
    end
    return nil
end

function Element:New(Config)
    local ImageModule = {
        __type = "Image",
        Image = Config.Image or "",
        AspectRatio = Config.AspectRatio or "16:9",
        Radius = Config.Radius or Config.Window.ElementConfig.UICorner,
    }
    local MainImage = Creator.Image(
        ImageModule.Image,
        ImageModule.Image,
        ImageModule.Radius,
        Config.Window.Folder,
        "Image",
        false
    )
    if MainImage then
        MainImage.Parent = Config.Parent
        MainImage.Size = UDim2.new(1,0,0,0)
        MainImage.BackgroundTransparency = 1

        ImageModule.ElementFrame = MainImage

        -- La altura se calcula a partir del ancho, así funciona en contenedores automáticos
        local aspectRatio = ParseAspectRatio(ImageModule.AspectRatio) or 16 / 9

        local function UpdateHeight()
            local width = MainImage.AbsoluteSize.X / (Config.UIScale or 1)
            local height = math.floor(width / aspectRatio)
            if width > 0 and MainImage.Size.Y.Offset ~= height then
                MainImage.Size = UDim2.new(MainImage.Size.X.Scale, MainImage.Size.X.Offset, 0, height)
            end
        end

        Creator.AddSignal(MainImage:GetPropertyChangedSignal("AbsoluteSize"), UpdateHeight)
        UpdateHeight()

        function ImageModule:Destroy()
            MainImage:Destroy()
        end
    end

    return ImageModule.__type, ImageModule
end

return Element
