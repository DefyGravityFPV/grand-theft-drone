local Events = {}
Events.__index = Events

function Events.new()
    return setmetatable({ listeners = {} }, Events)
end

function Events:on(name, action)
    local list = self.listeners[name] or {}
    self.listeners[name] = list
    list[#list + 1] = action
end

function Events:emit(name, value)
    local list = self.listeners[name]
    if list then
        for i = 1, #list do list[i](value) end
    end
end

return Events
