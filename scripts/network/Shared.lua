-- ============================================================================
-- network/Shared.lua - 客户端/服务端共享：注册远程事件
-- ============================================================================

local Settings = require("config.Settings")

local Shared = {}

function Shared.RegisterEvents()
    for _, eventName in pairs(Settings.EVENTS) do
        network:RegisterRemoteEvent(eventName)
    end
    log:Write(LOG_INFO, "[Shared] Remote events registered")
end

return Shared
