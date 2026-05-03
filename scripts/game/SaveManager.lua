-- ============================================================================
-- game/SaveManager.lua - 游戏进度存档管理（纯内存）
-- ============================================================================
-- WASM 环境下 File API 无法持久化（刷新即丢失），
-- 联网模式存档通过 serverCloud 在 Client.lua/Server.lua 中处理。
-- 本模块仅为 Standalone 模式提供内存级存档（菜单往返有效）。
-- ============================================================================

local Settings = require("config.Settings")

local SaveManager = {}

-- 内存中的存档缓存（按模式分别保存）
local memorySlots_ = {
    classic = nil,
    endless = nil,
}

-- ============================================================================
-- 保存当前游戏状态
-- ============================================================================

--- 收集当前游戏状态并保存到内存
---@param mode string "classic" | "endless"
---@param playerPos Vector3
---@param yaw number
---@param pitch number
---@param characterIdx number
---@param sceneState table|nil  由 Scene.lua 提供的可序列化状态
---@param bestHeights table  { classic = cm, endless = cm }
function SaveManager.Save(mode, playerPos, yaw, pitch, characterIdx, sceneState, bestHeights)
    local saveData = {
        version = 1,
        mode = mode,
        characterIdx = characterIdx,
        player = {
            x = playerPos.x,
            y = playerPos.y,
            z = playerPos.z,
            yaw = yaw,
            pitch = pitch,
        },
        scene = sceneState,
        bestHeights = bestHeights,
        timestamp = os.time(),
    }

    memorySlots_[mode] = saveData

    log:Write(LOG_INFO, string.format(
        "[SaveManager] Saved %s: pos=(%.1f, %.1f, %.1f) yaw=%.1f",
        mode, playerPos.x, playerPos.y, playerPos.z, yaw
    ))
end

-- ============================================================================
-- 查询存档
-- ============================================================================

--- 检查指定模式是否有存档
---@param mode string
---@return boolean
function SaveManager.HasSave(mode)
    return memorySlots_[mode] ~= nil
end

--- 获取存档数据（不删除）
---@param mode string
---@return table|nil
function SaveManager.GetSave(mode)
    return memorySlots_[mode]
end

--- 获取存档摘要（用于 UI 显示）
---@param mode string
---@return table|nil  { mode, height, characterName, characterEmoji, timestamp }
function SaveManager.GetSaveSummary(mode)
    local save = memorySlots_[mode]
    if not save then return nil end

    local charCfg = Settings.Characters[save.characterIdx] or Settings.Characters[1]
    local height = save.player.y or 0

    return {
        mode = save.mode,
        height = height,
        characterName = charCfg.name,
        characterEmoji = charCfg.emoji,
        timestamp = save.timestamp,
    }
end

--- 消费存档（加载后删除）
---@param mode string
---@return table|nil
function SaveManager.ConsumeSave(mode)
    local save = memorySlots_[mode]
    memorySlots_[mode] = nil
    return save
end

--- 删除指定模式的存档
---@param mode string
function SaveManager.ClearSave(mode)
    memorySlots_[mode] = nil
    log:Write(LOG_INFO, "[SaveManager] Cleared save for " .. mode)
end

--- 删除所有存档
function SaveManager.ClearAll()
    memorySlots_ = { classic = nil, endless = nil }
end

return SaveManager
