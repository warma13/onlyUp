-- ============================================================================
-- game/Character.lua - 角色创建与动画管理
-- ============================================================================

local Settings = require("config.Settings")

local Character = {}

-- 音效资源
local sfxFootstep
local sfxJump
local footstepTimer = 0
local FOOTSTEP_INTERVAL = 0.3  -- 脚步声间隔（秒）

--- 角色数据结构
---@class PlayerData
---@field node Node          根节点
---@field modelNode Node     模型子节点
---@field animCtrl AnimationController
---@field character CharacterComponent
---@field currentAnim string 当前动画 key
---@field actionLock number  非循环动画剩余锁定时间
---@field hp number

--- 创建角色
---@param scene Scene
---@return PlayerData
function Character.Create(scene)
    local objectNode = scene:CreateChild("Player")
    objectNode.position = Settings.Player.StartPos

    -- 模型子节点（GLB 导入已自动转换坐标系，无需额外旋转）
    -- AnimatedModel 和 AnimationController 必须在同一节点！
    local modelNode = objectNode:CreateChild("Model")
    -- 使用当前选中的角色模型和材质
    local charCfg = Settings.GetSelectedCharacter()

    -- 根据模型实际高度和碰撞胶囊高度计算缩放
    local modelH = charCfg.modelHeight or 0.15
    modelNode:SetScale(Settings.Player.Height / modelH)
    local animModel = modelNode:CreateComponent("AnimatedModel")
    animModel:SetModel(cache:GetResource("Model", charCfg.model))
    animModel:SetMaterial(0, cache:GetResource("Material", charCfg.material))
    animModel.castShadows = true

    -- 动画控制器（必须与 AnimatedModel 同节点）
    local animCtrl = modelNode:CreateComponent("AnimationController")

    -- 刚体
    local body = objectNode:CreateComponent("RigidBody")
    body.mass = 1
    body:SetLinearFactor(Vector3.ZERO)
    body:SetAngularFactor(Vector3.ZERO)
    body.collisionEventMode = COLLISION_ALWAYS
    -- 碰撞分层：玩家在 layer 2，只与环境 layer 1 碰撞，玩家之间不碰撞
    body.collisionLayer = 2
    body.collisionMask = 1

    -- 碰撞胶囊
    local shape = objectNode:CreateComponent("CollisionShape")
    shape:SetCapsule(
        Settings.Player.Radius * 2,
        Settings.Player.Height,
        Vector3(0, Settings.Player.Height * 0.5, 0)
    )

    -- 运动学角色控制器
    local kcc = objectNode:CreateComponent("KinematicCharacterController")
    kcc:SetJumpSpeed(Settings.Player.JumpSpeed)

    -- 角色组件
    local character = objectNode:CreateComponent("CharacterComponent")
    character:SetAirControlFactor(Settings.Player.AirControlFactor)
    character:SetAirFriction(Settings.Player.AirFriction or 0)
    character:SetAirSpeedRatio(Settings.Player.AirSpeedRatio or 1.0)

    ---@type PlayerData
    local playerData = {
        node = objectNode,
        modelNode = modelNode,
        animCtrl = animCtrl,
        character = character,
        currentAnim = "",
        actionLock = 0,
        hp = Settings.Player.MaxHP,

    }

    -- 加载音效
    sfxFootstep = cache:GetResource("Sound", "audio/sfx/footstep.ogg")
    sfxJump = cache:GetResource("Sound", "audio/sfx/jump.ogg")

    -- 播放默认动画
    Character.ForcePlayAnim(playerData, "idle")

    log:Write(LOG_INFO, "[Character] Created with model: " .. charCfg.model .. " (" .. charCfg.name .. ")")
    return playerData
end

--- 强制播放动画（无去重，用于初始化和动作触发）
---@param pd PlayerData
---@param key string
---@param fadeTime number|nil
function Character.ForcePlayAnim(pd, key, fadeTime)
    local anim = Settings.Animations[key]
    if not anim then
        log:Write(LOG_WARNING, "[Character] Unknown anim key: " .. key)
        return
    end
    pd.animCtrl:PlayExclusive(anim.uuid, 0, anim.loop, fadeTime or 0.2)
    pd.currentAnim = key
    log:Write(LOG_INFO, "[Character] PlayAnim -> " .. key .. " (" .. anim.name .. ")")
end

--- 播放动画（带去重，相同动画不重复播放）
---@param pd PlayerData
---@param key string
---@param fadeTime number|nil
function Character.PlayAnim(pd, key, fadeTime)
    if pd.currentAnim == key then return end
    Character.ForcePlayAnim(pd, key, fadeTime)
end

--- 播放非循环动作动画（攻击/技能/闪避等），设置锁定时间
---@param pd PlayerData
---@param key string
---@param lockTime number  锁定时间（秒），期间不会被移动动画覆盖
---@param fadeTime number|nil
function Character.PlayAction(pd, key, lockTime, fadeTime)
    Character.ForcePlayAnim(pd, key, fadeTime or 0.15)
    pd.actionLock = lockTime
end

--- 根据角色运动状态更新动画（每帧调用）
---@param pd PlayerData
---@param dt number
function Character.UpdateAnimation(pd, dt)
    -- 非循环动作锁定期间不切换
    if pd.actionLock > 0 then
        pd.actionLock = pd.actionLock - dt
        if pd.actionLock > 0 then
            return  -- 仍在动作锁定中
        end
        -- 锁定结束，清零并继续下面的移动动画判断
        pd.actionLock = 0
    end

    -- 空中播放下落动画
    local onGround = pd.character:IsOnGround()
    if not onGround then
        -- 刚离地且是跳跃 → 播放跳跃音效
        if pd.wasOnGround and sfxJump then
            local src = pd.node:GetComponent("SoundSource")
            if not src then
                src = pd.node:CreateComponent("SoundSource")
                src.gain = 0.6
            end
            src:Play(sfxJump)
        end
        pd.wasOnGround = false
        Character.PlayAnim(pd, "fall")
        footstepTimer = 0
        return
    end

    pd.wasOnGround = true

    -- 地面：根据移动速度切换 idle / run
    local speed = pd.character:GetMoveSpeed()
    if speed > 0.01 then
        Character.PlayAnim(pd, "run")
        -- 脚步声
        footstepTimer = footstepTimer - dt
        if footstepTimer <= 0 and sfxFootstep then
            local src = pd.node:GetComponent("SoundSource")
            if not src then
                src = pd.node:CreateComponent("SoundSource")
            end
            src.gain = 0.9
            src:Play(sfxFootstep)
            footstepTimer = FOOTSTEP_INTERVAL
        end
    else
        Character.PlayAnim(pd, "idle")
        footstepTimer = 0
    end
end

return Character
