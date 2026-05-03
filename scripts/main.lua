-- ============================================================================
-- main.lua - CS 路由入口（服务端 / 客户端 / 单机）
-- ============================================================================

local Module = nil

function Start()
    if IsServerMode() then
        Module = require("network.Server")
    elseif IsNetworkMode() then
        Module = require("network.Client")
    else
        -- 单机模式回退
        Module = require("Standalone")
    end
    Module.Start()
end

function Stop()
    if Module and Module.Stop then
        Module.Stop()
    end
end
