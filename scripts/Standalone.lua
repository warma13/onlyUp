-- ============================================================================
-- Standalone.lua - 单机模式：开始菜单 → 游戏主循环（经典/无尽）
-- ============================================================================

require "LuaScripts/Utilities/Sample"
require "urhox-libs.Camera.ThirdPersonCamera"

local Settings    = require("config.Settings")
local SceneMod    = require("game.Scene")
local Character   = require("game.Character")
local HUD         = require("ui.HUD")
local StartMenu   = require("ui.StartMenu")
local SaveManager = require("game.SaveManager")

local Standalone = {}

---@type Scene
local scene_
---@type PlayerData
local pd_
---@type ThirdPersonCamera
local tpCamera_
---@type SoundSource
local bgmSource_
---@type Sound
local bgmSound_

-- 飞行模式
local flyMode_ = false
local FLY_SPEED = 15.0

-- 弹床弹跳状态
local bouncing_ = false
local bounceVelY_ = 0

-- ============================================================================
-- 入口：显示开始菜单
-- ============================================================================
function Standalone.Start()
    SampleStart()

    -- 默认经典模式
    Settings.GameMode = "classic"

    -- 鼠标可见，用于菜单交互
    input.mouseMode = MM_ABSOLUTE

    -- 显示开始菜单
    Standalone.ShowMenu()

    log:Write(LOG_INFO, "[Standalone] Start menu shown")
end

-- ============================================================================
-- 显示主菜单
-- ============================================================================
function Standalone.ShowMenu()
    -- 收集存档摘要信息，传给菜单显示"继续游戏"按钮
    local saves = {}
    for _, mode in ipairs({"classic", "endless"}) do
        saves[mode] = SaveManager.GetSaveSummary(mode)
    end

    StartMenu.Create({
        onStartGame = function(mode)
            -- 开始新游戏时，清除该模式的旧存档
            SaveManager.ClearSave(mode)
            StartMenu.Destroy()
            Standalone.StartGame(mode)
        end,
        onContinueGame = function(mode)
            StartMenu.Destroy()
            Standalone.ContinueGame(mode)
        end,
        saves = saves,
        stats = HUD.GetStats(),
    })
end

-- ============================================================================
-- 进入游戏
-- ============================================================================
function Standalone.StartGame(mode)
    Settings.GameMode = mode or "classic"

    -- 切换鼠标模式
    SampleInitMouseMode(MM_RELATIVE)

    -- 创建场景（根据模式选择）
    if Settings.GameMode == "endless" then
        scene_ = SceneMod.CreateEndless()
    else
        scene_ = SceneMod.Create()
    end

    -- 创建角色
    pd_ = Character.Create(scene_)

    -- 创建第三人称相机
    tpCamera_ = ThirdPersonCamera.Create(scene_, {
        modes = {
            normal = Settings.Camera.normal,
        },
        transitionSpeed = Settings.Camera.transitionSpeed,
        farClip = Settings.Camera.farClip,
    })
    renderer:SetViewport(0, Viewport:new(scene_, tpCamera_:GetCamera()))

    -- HUD
    HUD.Create()
    HUD.SetBaseHeight(0)
    HUD.SetMode(Settings.GameMode)
    HUD.SetReturnToMenuFn(Standalone.ReturnToMenu)

    -- BGM 播放
    bgmSound_ = cache:GetResource("Sound", "audio/music_1777600267632.ogg")
    if bgmSound_ then
        bgmSound_:SetLooped(true)
        local bgmNode = scene_:CreateChild("BGM")
        bgmSource_ = bgmNode:CreateComponent("SoundSource")
        bgmSource_.soundType = SOUND_MUSIC
        bgmSource_.gain = 0.5
        bgmSource_:Play(bgmSound_)
    end

    -- 订阅事件
    SubscribeToEvent("Update", HandleUpdate)
    SubscribeToEvent("PostUpdate", HandlePostUpdate)

    log:Write(LOG_INFO, "[Standalone] Game started, mode=" .. Settings.GameMode)
end

-- ============================================================================
-- 保存当前游戏进度
-- ============================================================================
function Standalone.SaveProgress()
    if not pd_ then return end

    local mode = Settings.GameMode
    local pos = pd_.node.position
    local yaw = pd_.character.controls.yaw
    local pitch = pd_.character.controls.pitch

    -- 收集场景状态（无尽模式需要完整的螺旋状态）
    local sceneState = nil
    if mode == "endless" then
        sceneState = SceneMod.GetSerializableState()
    end

    -- 收集最高高度
    local bestHeights = {
        classic = HUD.GetBestHeight("classic"),
        endless = HUD.GetBestHeight("endless"),
    }

    SaveManager.Save(mode, pos, yaw, pitch, Settings.SelectedCharacterIdx, sceneState, bestHeights)
end

-- ============================================================================
-- 从存档继续游戏
-- ============================================================================
function Standalone.ContinueGame(mode)
    local save = SaveManager.ConsumeSave(mode)
    if not save then
        -- 没有存档，走正常开始
        Standalone.StartGame(mode)
        return
    end

    Settings.GameMode = save.mode or mode
    Settings.SelectedCharacterIdx = save.characterIdx or 1

    -- 切换鼠标模式
    SampleInitMouseMode(MM_RELATIVE)

    -- 提前获取存档的玩家位置
    local sp = save.player

    -- 根据模式和存档创建场景
    if Settings.GameMode == "endless" and save.scene then
        scene_ = SceneMod.CreateEndlessFromState(save.scene, sp.y)
    elseif Settings.GameMode == "classic" then
        -- 经典模式使用固定种子 + chunk 动态生成，恢复到玩家高度
        scene_ = SceneMod.CreateClassicFromState(sp.y)
    else
        scene_ = SceneMod.CreateEndless()
    end

    -- 创建角色
    pd_ = Character.Create(scene_)
    pd_.node.position = Vector3(sp.x, sp.y, sp.z)
    pd_.character.controls.yaw = sp.yaw or 0
    pd_.character.controls.pitch = sp.pitch or 0

    -- 恢复 KCC 位置
    local kcc = pd_.node:GetComponent("KinematicCharacterController")
    if kcc then
        kcc:Warp(pd_.node.position)
    end

    -- 创建第三人称相机
    tpCamera_ = ThirdPersonCamera.Create(scene_, {
        modes = {
            normal = Settings.Camera.normal,
        },
        transitionSpeed = Settings.Camera.transitionSpeed,
        farClip = Settings.Camera.farClip,
    })
    renderer:SetViewport(0, Viewport:new(scene_, tpCamera_:GetCamera()))

    -- HUD
    HUD.Create()
    HUD.SetBaseHeight(0)
    HUD.SetMode(Settings.GameMode)
    HUD.SetReturnToMenuFn(Standalone.ReturnToMenu)

    -- 恢复最高高度记录
    if save.bestHeights then
        HUD.RestoreBestHeights(save.bestHeights)
    end

    -- BGM 播放
    bgmSound_ = cache:GetResource("Sound", "audio/music_1777600267632.ogg")
    if bgmSound_ then
        bgmSound_:SetLooped(true)
        local bgmNode = scene_:CreateChild("BGM")
        bgmSource_ = bgmNode:CreateComponent("SoundSource")
        bgmSource_.soundType = SOUND_MUSIC
        bgmSource_.gain = 0.5
        bgmSource_:Play(bgmSound_)
    end

    -- 订阅事件
    SubscribeToEvent("Update", HandleUpdate)
    SubscribeToEvent("PostUpdate", HandlePostUpdate)

    log:Write(LOG_INFO, string.format(
        "[Standalone] Game CONTINUED, mode=%s, pos=(%.1f, %.1f, %.1f)",
        Settings.GameMode, sp.x, sp.y, sp.z
    ))
end

-- ============================================================================
-- 返回主菜单
-- ============================================================================
function Standalone.ReturnToMenu()
    -- 保存游戏进度
    Standalone.SaveProgress()

    -- 取消游戏循环事件
    UnsubscribeFromEvent("Update")
    UnsubscribeFromEvent("PostUpdate")

    -- 停止 BGM
    if bgmSource_ then
        bgmSource_:Stop()
        bgmSource_ = nil
    end
    bgmSound_ = nil

    -- 销毁 HUD
    HUD.Shutdown()

    -- 销毁场景
    if scene_ then
        scene_:Remove()
        scene_ = nil
    end

    -- 重置场景模块状态
    SceneMod.ResetState()

    -- 重置游戏状态
    pd_ = nil
    tpCamera_ = nil
    flyMode_ = false
    bouncing_ = false
    bounceVelY_ = 0
    Settings.GameMode = "classic"

    -- 切回鼠标可见
    SampleInitMouseMode(MM_ABSOLUTE)

    -- 显示开始菜单
    Standalone.ShowMenu()

    log:Write(LOG_INFO, "[Standalone] Returned to menu")
end

function Standalone.Stop()
    HUD.Shutdown()
end

-- ============================================================================
-- 输入处理
-- ============================================================================

---@param eventType string
---@param eventData UpdateEventData
function HandleUpdate(eventType, eventData)
    if pd_ == nil then return end

    local dt = eventData["TimeStep"]:GetFloat()
    local ch = pd_.character

    -- ESC 打开设置弹窗（仅在没有弹窗时触发）
    if input:GetKeyPress(KEY_ESCAPE) and not HUD.IsModalOpen() then
        HUD.OpenSettings()
        return
    end

    -- 弹窗打开时跳过所有输入处理
    if HUD.IsModalOpen() then
        SceneMod.UpdateObstacles(dt)
        HUD.SetHeight(pd_.node.position.y)
        if bgmSource_ and bgmSound_ and not bgmSource_:IsPlaying() then
            bgmSource_:Play(bgmSound_)
        end
        return
    end

    -- F8 切换飞行模式
    if input:GetKeyPress(KEY_F8) then
        flyMode_ = not flyMode_
        local kcc = pd_.node:GetComponent("KinematicCharacterController")
        if flyMode_ then
            if kcc then kcc.enabled = false end
            ch.enabled = false
            log:Write(LOG_INFO, "[FlyMode] ON")
        else
            ch.enabled = true
            if kcc then
                kcc.enabled = true
                kcc:Warp(pd_.node.position)
            end
            log:Write(LOG_INFO, "[FlyMode] OFF")
        end
    end

    -- 鼠标控制视角
    if ui.focusElement == nil then
        ch.controls.yaw = ch.controls.yaw + input.mouseMoveX * Settings.Input.MouseSensitivity
        ch.controls.pitch = ch.controls.pitch + input.mouseMoveY * Settings.Input.MouseSensitivity
        ch.controls.pitch = Clamp(ch.controls.pitch, Settings.Input.PitchMin, Settings.Input.PitchMax)
    end

    if bouncing_ then
        local GRAVITY = 9.81
        bounceVelY_ = bounceVelY_ - GRAVITY * dt

        local moveDir = Vector3.ZERO
        local yawRot = Quaternion(ch.controls.yaw, Vector3.UP)
        if input:GetKeyDown(KEY_W) then moveDir = moveDir + yawRot * Vector3.FORWARD end
        if input:GetKeyDown(KEY_S) then moveDir = moveDir + yawRot * Vector3.BACK end
        if input:GetKeyDown(KEY_A) then moveDir = moveDir + yawRot * Vector3.LEFT end
        if input:GetKeyDown(KEY_D) then moveDir = moveDir + yawRot * Vector3.RIGHT end

        local pos = pd_.node.position
        local hSpeed = 4.0
        if moveDir:Length() > 0.001 then
            local hDir = moveDir:Normalized()
            pos.x = pos.x + hDir.x * hSpeed * dt
            pos.z = pos.z + hDir.z * hSpeed * dt
        end
        pos.y = pos.y + bounceVelY_ * dt
        pd_.node.position = pos

        if bounceVelY_ <= 0 then
            bouncing_ = false
            bounceVelY_ = 0
            ch.enabled = true
            local kcc = pd_.node:GetComponent("KinematicCharacterController")
            if kcc then
                kcc.enabled = true
                kcc:Warp(pd_.node.position)
            end
        end

    elseif flyMode_ then
        local moveDir = Vector3.ZERO
        local yawRot = Quaternion(ch.controls.yaw, Vector3.UP)
        if input:GetKeyDown(KEY_W) then moveDir = moveDir + yawRot * Vector3.FORWARD end
        if input:GetKeyDown(KEY_S) then moveDir = moveDir + yawRot * Vector3.BACK end
        if input:GetKeyDown(KEY_A) then moveDir = moveDir + yawRot * Vector3.LEFT end
        if input:GetKeyDown(KEY_D) then moveDir = moveDir + yawRot * Vector3.RIGHT end
        if input:GetKeyDown(KEY_SPACE) then moveDir = moveDir + Vector3.UP end
        if input:GetKeyDown(KEY_SHIFT) then moveDir = moveDir + Vector3.DOWN end
        if moveDir:Length() > 0.001 then
            pd_.node.position = pd_.node.position + moveDir:Normalized() * FLY_SPEED * dt
        end
    else
        ch.controls:Set(CTRL_FORWARD, input:GetKeyDown(KEY_W))
        ch.controls:Set(CTRL_BACK,    input:GetKeyDown(KEY_S))
        ch.controls:Set(CTRL_LEFT,    input:GetKeyDown(KEY_A))
        ch.controls:Set(CTRL_RIGHT,   input:GetKeyDown(KEY_D))
        ch.controls:Set(CTRL_JUMP,    input:GetKeyDown(KEY_SPACE))
        ch:SetWalkSpeed(Settings.Player.RunSpeed)

        -- 弹床检测
        local kcc = pd_.node:GetComponent("KinematicCharacterController")
        if kcc and kcc:OnGround() then
            local pos = pd_.node.position
            for _, tp in ipairs(SceneMod.GetTrampolines()) do
                if not tp.removed then
                    local dx = pos.x - tp.x
                    local dz = pos.z - tp.z
                    local dyAbs = math.abs(pos.y - tp.y)
                    if dx*dx + dz*dz < tp.r * tp.r and dyAbs < 1.5 then
                        bouncing_ = true
                        bounceVelY_ = tp.vel
                        kcc.enabled = false
                        ch.enabled = false
                        break
                    end
                end
            end
        end
    end

    -- 更新障碍物旋转
    SceneMod.UpdateObstacles(dt)

    -- 动态生成/回收 chunk（经典模式和无尽模式均使用 chunk 架构）
    SceneMod.UpdateEndless(scene_, pd_.node.position.y)

    -- 更新高度显示
    HUD.SetHeight(pd_.node.position.y)

    -- BGM 循环保护
    if bgmSource_ and bgmSound_ and not bgmSource_:IsPlaying() then
        bgmSource_:Play(bgmSound_)
    end
end

-- ============================================================================
-- 后处理 - 动画 + 相机
-- ============================================================================

---@param eventType string
---@param eventData UpdateEventData
function HandlePostUpdate(eventType, eventData)
    if pd_ == nil then return end

    local dt = eventData["TimeStep"]:GetFloat()

    Character.UpdateAnimation(pd_, dt)
    tpCamera_:Update(dt, pd_.node, pd_.character.controls.yaw, pd_.character.controls.pitch)
end

return Standalone
