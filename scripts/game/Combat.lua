-- ============================================================================
-- game/Combat.lua - 战斗系统（攻击/技能/闪避 + 冷却）
-- ============================================================================

local Settings = require("config.Settings")
local Character = require("game.Character")

local Combat = {}

--- 冷却计时器
---@type table<string, number>
local cooldowns = {
    attack = 0,
    skill  = 0,
    dodge  = 0,
}

--- 尝试触发动作（成功返回 true）
---@param pd PlayerData
---@param action string  "attack"|"skill"|"dodge"
---@return boolean
function Combat.TryAction(pd, action)
    if cooldowns[action] and cooldowns[action] > 0 then
        return false
    end

    local cdKey = action .. "Cooldown"
    -- 查找对应冷却时间，如 AttackCooldown
    local cdName = action:sub(1,1):upper() .. action:sub(2) .. "Cooldown"
    local cd = Settings.Combat[cdName]
    if not cd then
        log:Write(LOG_WARNING, "Combat: unknown action '" .. action .. "'")
        return false
    end

    -- 播放动作动画（带锁定时间，防止被移动动画覆盖）
    Character.PlayAction(pd, action, cd)
    cooldowns[action] = cd
    return true
end

--- 每帧更新冷却
---@param dt number
function Combat.Update(dt)
    for k, v in pairs(cooldowns) do
        if v > 0 then
            cooldowns[k] = v - dt
            if cooldowns[k] < 0 then cooldowns[k] = 0 end
        end
    end
end

--- 获取剩余冷却时间
---@param action string
---@return number
function Combat.GetCooldown(action)
    return cooldowns[action] or 0
end

return Combat
