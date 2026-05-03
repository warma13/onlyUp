-- ============================================================================
-- ui/VersionOverlay.lua - 持久显示版本号（左下角）和用户ID（右上角）
-- ============================================================================

local Settings = require("config.Settings")

local VersionOverlay = {}

local vg_
local font_
local userId_ = ""

--- 初始化覆盖层（只调用一次，跨所有界面持久显示）
function VersionOverlay.Init()
    if vg_ then return end

    vg_ = nvgCreate(1)
    if not vg_ then
        log:Write(LOG_WARNING, "[VersionOverlay] Failed to create NanoVG context")
        return
    end

    -- 渲染顺序设置到最高，确保在所有 UI 之上
    nvgSetRenderOrder(vg_, 999999)

    -- 创建字体（只调用一次）
    font_ = nvgCreateFont(vg_, "overlay-sans", "Fonts/MiSans-Regular.ttf")

    -- 订阅渲染事件（绑定到 vg_ 对象，确保独立渲染）
    SubscribeToEvent(vg_, "NanoVGRender", "HandleVersionOverlayRender")

    log:Write(LOG_INFO, "[VersionOverlay] Initialized, version=" .. Settings.Version)
end

--- 设置用户ID（房间/连接就绪后调用）
---@param userId string|number
function VersionOverlay.SetUserId(userId)
    userId_ = tostring(userId or "")
end

--- 关闭覆盖层
function VersionOverlay.Shutdown()
    if vg_ then
        UnsubscribeFromEvent(vg_, "NanoVGRender")
        vg_ = nil
    end
    font_ = nil
    userId_ = ""
end

-- ============================================================================
-- 渲染（NanoVGRender 事件，每帧调用）
-- ============================================================================
function HandleVersionOverlayRender(eventType, eventData)
    if not vg_ then return end

    local w = graphics:GetWidth()
    local h = graphics:GetHeight()

    nvgBeginFrame(vg_, w, h, 1.0)

    nvgFontFace(vg_, "overlay-sans")
    local fontSize = math.max(12, math.floor(h * 0.018))
    nvgFontSize(vg_, fontSize)

    local pad = math.floor(h * 0.015)

    -- 左下角：版本号（半透明白色 + 阴影）
    local versionText = "v" .. Settings.Version

    -- 阴影
    nvgTextAlign(vg_, NVG_ALIGN_LEFT + NVG_ALIGN_BOTTOM)
    nvgFillColor(vg_, nvgRGBA(0, 0, 0, 100))
    nvgText(vg_, pad + 1, h - pad + 1, versionText)
    -- 正文
    nvgFillColor(vg_, nvgRGBA(255, 255, 255, 160))
    nvgText(vg_, pad, h - pad, versionText)

    -- 右上角：用户ID（半透明白色 + 阴影）
    if userId_ and #userId_ > 0 then
        local idText = "ID: " .. userId_

        -- 阴影
        nvgTextAlign(vg_, NVG_ALIGN_RIGHT + NVG_ALIGN_TOP)
        nvgFillColor(vg_, nvgRGBA(0, 0, 0, 100))
        nvgText(vg_, w - pad + 1, pad + 1, idText)
        -- 正文
        nvgFillColor(vg_, nvgRGBA(255, 255, 255, 160))
        nvgText(vg_, w - pad, pad, idText)
    end

    nvgEndFrame(vg_)
end

return VersionOverlay
