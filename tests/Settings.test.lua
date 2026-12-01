local support = assert(loadfile("tests/TestSupport.lua"))
setfenv(support, getfenv(1))
local T = support()

local ns = {}
T.LoadAddon("Core.lua", ns)
ns.db = {includeBank = true, maxRows = 24, modifier = "alt"}
ns.offset = 9
local refreshes = 0
ns.Refresh = function()
    refreshes = refreshes + 1
end

local settings = {callbacks = {}, created = {}, categories = {}}
local function NewSetting(key, variable, valueType, default)
    local setting = {key = key, variable = variable, valueType = valueType, default = default}
    function setting:SetValueChangedCallback(callback)
        self.callback = callback
    end
    settings.callbacks[variable] = setting
    return setting
end

Settings = {
    RegisterVerticalLayoutCategory = function(name)
        local category = {name = name}
        settings.category = category
        return category
    end,
    RegisterAddOnSetting = function(category, key, variable, data, valueType, label, default)
        T.Equal(category, settings.category, "setting belongs to registered category")
        T.Equal(data, ns.db, "setting binds to saved data")
        return NewSetting(key, variable, valueType, default)
    end,
    CreateCheckbox = function(category, setting, description)
        settings.created.checkbox = {category = category, setting = setting, description = description}
    end,
    CreateSliderOptions = function(minimum, maximum, step)
        return {minimum = minimum, maximum = maximum, step = step}
    end,
    CreateSlider = function(category, setting, options, description)
        settings.created.slider = {category = category, setting = setting, options = options, description = description}
    end,
    CreateControlTextContainer = function()
        local container = {data = {}}
        function container:Add(value, label)
            self.data[value] = label
        end
        function container:GetData()
            return self.data
        end
        return container
    end,
    CreateDropdown = function(category, setting, getOptions, description)
        settings.created.dropdown = {
            category = category,
            setting = setting,
            options = getOptions(),
            description = description
        }
    end,
    RegisterAddOnCategory = function(category)
        settings.categories[#settings.categories + 1] = category
    end
}

T.LoadAddon("Settings.lua", ns)
ns.RegisterSettings()
T.Equal(settings.category.name, "Grocery List", "settings category is named")
T.Equal(settings.created.checkbox.setting.variable, "includeBank", "bank checkbox binds the correct field")
T.Equal(settings.created.slider.options.minimum, 8, "row slider minimum is set")
T.Equal(settings.created.slider.options.maximum, 40, "row slider maximum is set")
T.Equal(settings.created.slider.options.step, 1, "row slider uses integer increments")
T.Equal(settings.created.dropdown.options.alt, "Alt", "modifier options include Alt")
T.Equal(settings.created.dropdown.options.ctrl, "Ctrl", "modifier options include Ctrl")
T.Equal(settings.created.dropdown.options.shift, "Shift", "modifier options include Shift")
T.Equal(#settings.categories, 1, "settings category is registered")

settings.callbacks.includeBank.callback()
T.Equal(refreshes, 1, "bank setting change refreshes the display")
ns.offset = 8
settings.callbacks.maxRows.callback()
T.Equal(ns.offset, 0, "row limit change resets scroll offset")
T.Equal(refreshes, 2, "row limit change refreshes the display")
settings.callbacks.modifier.callback()
T.Equal(refreshes, 3, "modifier change refreshes the display")

Settings = nil
T.LoadAddon("Settings.lua", ns)
T.Equal(ns.RegisterSettings(), nil, "settings registration is optional on unsupported clients")

T.Finish("Settings")