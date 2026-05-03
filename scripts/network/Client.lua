-- ============================================================================
-- network/Client.lua - 客户端：开始菜单 → 房间 → 游戏主循环 + 网络排行榜
-- ============================================================================

require "LuaScripts/Utilities/Sample"
require "urhox-libs.Camera.ThirdPersonCamera"
require "urhox-libs.UI.GameHUD"

local Settings       = require("config.Settings")
local SceneMod       = require("game.Scene")
local Character      = require("game.Character")
local HUD            = require("ui.HUD")
local StartMenu      = require("ui.StartMenu")
local RoomPage       = require("ui.RoomPage")
local VersionOverlay = require("ui.VersionOverlay")
local Shared         = require("network.Shared")

local Client = {}

local EVENTS = Settings.EVENTS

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

-- 客户端状态机: "menu" / "room" / "game"
local clientState_ = "menu"

-- 房间相关
local isRoomHost_ = false
local currentRoomCode_ = ""
local myUserId_ = nil   -- 本地玩家 userId（从服务端 roomState 获取）

-- GameHUD 触控组件
local joystick_
local jumpButton_

-- 远程玩家管理
local remotePlayers_ = {}       -- userId(string) -> { node, modelNode, animCtrl, charId, targetPos, targetYaw, animKey }
local SEND_INTERVAL = 0.05      -- 50ms 发送间隔（与服务端同步频率匹配）
local sendTimer_ = 0
local AUTOSAVE_INTERVAL = 30    -- 每 30 秒自动保存一次
local autoSaveTimer_ = 0
local INTERP_SPEED = 12.0       -- 插值速度（越大越快追上目标位置）

-- 飞行模式
local flyMode_ = false
local FLY_SPEED = 15.0

-- 弹床弹跳状态
local bouncing_ = false
local bounceVelY_ = 0

-- 高度提交
local maxHeightCm_ = 0         -- 已提交的最高高度（厘米）
local submitTimer_ = 999        -- 首帧立即触发提交
local SUBMIT_INTERVAL = 2.0    -- 每 2 秒检查一次是否需要提交

-- 存档系统（从服务端加载的存档缓存）
local serverSaves_ = {}        -- { classic = saveData, endless = saveData }
local savesLoaded_ = false     -- 是否已收到服务端存档数据

-- 统计数据（从服务端加载的持久化数据）
local cloudStats_ = nil        -- { bestClassicCm, bestEndlessCm, totalPlayTime }
local lastSubmittedPlayTime_ = 0  -- 上次提交到服务端的总时长（避免重复提交）

-- ============================================================================
-- 入口：显示开始菜单
-- ============================================================================
function Client.Start()
    SampleStart()
    Shared.RegisterEvents()
    network:RegisterRemoteEvent("MyRankData")

    -- 鼠标可见，用于菜单交互
    input.mouseMode = MM_ABSOLUTE

    -- 默认经典模式
    Settings.GameMode = "classic"

    -- 显示开始菜单
    Client.ShowMenu()

    -- 注册网络事件（提前注册，避免遗漏）
    SubscribeToEvent(EVENTS.LEADERBOARD_DATA, HandleLeaderboardData)
    SubscribeToEvent("MyRankData", HandleMyRankData)

    -- 房间系统事件
    SubscribeToEvent(EVENTS.ROOM_CREATED, HandleRoomCreated)
    SubscribeToEvent(EVENTS.JOIN_ROOM_RESULT, HandleJoinRoomResult)
    SubscribeToEvent(EVENTS.ROOM_STATE_UPDATE, HandleRoomStateUpdate)
    SubscribeToEvent(EVENTS.ROOM_GAME_STARTING, HandleRoomGameStarting)

    -- 存档系统事件
    SubscribeToEvent(EVENTS.SAVE_PROGRESS_ACK, HandleSaveProgressAck)
    SubscribeToEvent(EVENTS.LOAD_PROGRESS_DATA, HandleLoadProgressData)

    -- 统计数据事件
    SubscribeToEvent(EVENTS.STATS_DATA, HandleStatsData)

    -- 多人同步事件
    SubscribeToEvent(EVENTS.SYNC_PLAYERS, HandleSyncPlayers)
    SubscribeToEvent(EVENTS.PLAYER_LEFT_GAME, HandlePlayerLeftGame)

    -- 通知服务器客户端就绪
    local serverConn = network:GetServerConnection()
    if serverConn then
        serverConn:SendRemoteEvent(EVENTS.CLIENT_READY, true)
        -- 请求加载存档
        serverConn:SendRemoteEvent(EVENTS.LOAD_PROGRESS, true)
        -- 请求加载统计数据
        serverConn:SendRemoteEvent(EVENTS.LOAD_STATS, true)

        -- 尝试从连接获取 userId
        local ok, uid = pcall(function()
            return serverConn.identity["user_id"]:GetInt64()
        end)
        if ok and uid and uid ~= 0 then
            myUserId_ = tostring(uid)
        end
    end

    -- 初始化版本号 + 用户ID 持久覆盖层
    VersionOverlay.Init()
    if myUserId_ then
        VersionOverlay.SetUserId(myUserId_)
    end

    log:Write(LOG_INFO, "[Client] Start menu shown")
end

-- ============================================================================
-- 显示主菜单（复用逻辑）
-- ============================================================================
function Client.ShowMenu()
    clientState_ = "menu"

    -- 构建存档摘要信息（从服务端缓存中提取）
    local saves = {}
    for _, mode in ipairs({"classic", "endless"}) do
        local saveData = serverSaves_[mode]
        if saveData then
            local charCfg = Settings.Characters[saveData.characterIdx] or Settings.Characters[1]
            saves[mode] = {
                mode = saveData.mode or mode,
                height = saveData.player and saveData.player.y or 0,
                characterName = charCfg.name,
                characterEmoji = charCfg.emoji,
                timestamp = saveData.timestamp,
            }
        end
    end

    StartMenu.Create({
        onStartGame = function(mode)
            -- 新游戏：清除该模式的服务端存档
            Client.ClearServerSave(mode)
            StartMenu.Destroy()
            Client.StartGame(mode)
        end,
        onContinueGame = function(mode)
            StartMenu.Destroy()
            Client.ContinueGame(mode)
        end,
        saves = saves,
        onCreateRoom = function()
            local serverConn = network:GetServerConnection()
            if serverConn then
                local data = VariantMap()
                data["CharId"] = Variant(Settings.GetSelectedCharacter().id)
                serverConn:SendRemoteEvent(EVENTS.CREATE_ROOM, true, data)
                log:Write(LOG_INFO, "[Client] Requesting room creation...")
            end
        end,
        onJoinRoom = function(code)
            local serverConn = network:GetServerConnection()
            if serverConn then
                local data = VariantMap()
                data["RoomCode"] = Variant(code)
                data["CharId"] = Variant(Settings.GetSelectedCharacter().id)
                serverConn:SendRemoteEvent(EVENTS.JOIN_ROOM, true, data)
                log:Write(LOG_INFO, "[Client] Requesting to join room: " .. code)
            end
        end,
        stats = Client.GetMergedStats(),
    })
end

--- 获取合并后的统计数据（云端持久化 + 本次内存中的增量）
function Client.GetMergedStats()
    local memStats = HUD.GetStats()
    if cloudStats_ then
        return {
            totalPlayTime = cloudStats_.totalPlayTime + memStats.totalPlayTime,
            bestClassicCm = math.max(cloudStats_.bestClassicCm, memStats.bestClassicCm),
            bestEndlessCm = math.max(cloudStats_.bestEndlessCm, memStats.bestEndlessCm),
        }
    end
    return memStats
end

-- ============================================================================
-- 进入游戏（点击开始后调用）
-- ============================================================================
function Client.StartGame(mode)
    clientState_ = "game"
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

    -- GameHUD：摇杆 + 跳跃按钮 + 触摸视角
    GameHUD.Initialize()
    local hud = GameHUD.Create({ enableJump = true })
    joystick_   = hud.joystick
    jumpButton_ = hud.jumpButton
    GameHUD.EnableTouchLook({
        camera = tpCamera_:GetNode(),
        regionPreset = "right_half",
        onLook = function(deltaYaw, deltaPitch)
            if pd_ then
                local ch = pd_.character
                ch.controls.yaw   = ch.controls.yaw   + deltaYaw
                ch.controls.pitch = ch.controls.pitch  + deltaPitch
                ch.controls.pitch = Clamp(ch.controls.pitch,
                    Settings.Input.PitchMin, Settings.Input.PitchMax)
            end
        end,
    })

    -- HUD
    HUD.Create()
    HUD.SetBaseHeight(0)
    HUD.SetMode(Settings.GameMode)
    HUD.SetRequestLeaderboardFn(Client.RequestLeaderboard)
    HUD.SetReturnToMenuFn(Client.ReturnToMenu)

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

    -- 订阅游戏循环事件
    SubscribeToEvent("Update", HandleUpdate)
    SubscribeToEvent("PostUpdate", HandlePostUpdate)

    log:Write(LOG_INFO, "[Client] Game started")
end

function Client.Stop()
    VersionOverlay.Shutdown()
    if clientState_ == "game" then
        DestroyAllRemotePlayers()
        GameHUD.Shutdown()
        joystick_   = nil
        jumpButton_ = nil
        HUD.Shutdown()
    elseif clientState_ == "room" then
        RoomPage.Destroy()
    else
        StartMenu.Destroy()
    end
end

-- ============================================================================
-- 返回主页面
-- ============================================================================
function Client.ReturnToMenu()
    -- 通知服务端离开游戏会话 + 房间（防止旧session/房间残留）
    local serverConn = network:GetServerConnection()
    if serverConn then
        serverConn:SendRemoteEvent(EVENTS.LEAVE_GAME, true, VariantMap())
        -- 防御性：如果从房间大厅状态意外进入 ReturnToMenu，也清理房间
        if currentRoomCode_ ~= "" then
            serverConn:SendRemoteEvent(EVENTS.LEAVE_ROOM, true)
        end
    end

    -- 保存游戏进度到服务端
    Client.SaveProgress()

    -- 提交本局游玩时长增量到服务端
    Client.SubmitPlayTime()

    -- 取消游戏循环事件
    UnsubscribeFromEvent("Update")
    UnsubscribeFromEvent("PostUpdate")

    -- 停止 BGM
    if bgmSource_ then
        bgmSource_:Stop()
        bgmSource_ = nil
    end
    bgmSound_ = nil

    -- 销毁 GameHUD
    GameHUD.Shutdown()
    joystick_   = nil
    jumpButton_ = nil

    -- 销毁 HUD
    HUD.Shutdown()

    -- 销毁场景
    if scene_ then
        scene_:Remove()
        scene_ = nil
    end

    -- 重置场景模块状态（清理 chunk/弹床/旋转棍数据）
    SceneMod.ResetState()

    -- 清理远程玩家
    DestroyAllRemotePlayers()

    -- 重置游戏状态
    pd_ = nil
    tpCamera_ = nil
    flyMode_ = false
    bouncing_ = false
    bounceVelY_ = 0
    maxHeightCm_ = 0
    submitTimer_ = 999
    sendTimer_ = 0
    autoSaveTimer_ = 0

    Settings.GameMode = "classic"

    -- 重置房间状态
    isRoomHost_ = false
    currentRoomCode_ = ""

    -- 切回鼠标可见（必须用 SampleInitMouseMode 更新内部状态）
    SampleInitMouseMode(MM_ABSOLUTE)

    -- 显示开始菜单
    Client.ShowMenu()

    log:Write(LOG_INFO, "[Client] Returned to menu")
end

-- ============================================================================
-- 向服务器提交高度
-- ============================================================================
local function SubmitHeightToServer(heightCm)
    local serverConn = network:GetServerConnection()
    if serverConn then
        local data = VariantMap()
        data["HeightCm"] = Variant(heightCm)
        data["Mode"] = Variant(Settings.GameMode)
        serverConn:SendRemoteEvent(EVENTS.SUBMIT_HEIGHT, true, data)
    end
end

-- ============================================================================
-- 请求排行榜
-- ============================================================================
function Client.RequestLeaderboard(startIdx, count, mode)
    local serverConn = network:GetServerConnection()
    if not serverConn then return end

    local reqMode = mode or Settings.GameMode

    -- 打开排行榜时先提交一次当前最高高度，确保服务器有最新数据
    if startIdx == 1 and pd_ and reqMode == Settings.GameMode then
        local h = pd_.node.position.y - (HUD.baseY_ or 0)
        if h < 0 then h = 0 end
        local heightCm = math.floor(h * 100)
        if heightCm > maxHeightCm_ then
            maxHeightCm_ = heightCm
            SubmitHeightToServer(heightCm)
        end
    end

    local data = VariantMap()
    data["Start"] = Variant(startIdx)
    data["Count"] = Variant(count)
    data["Mode"] = Variant(reqMode)
    serverConn:SendRemoteEvent(EVENTS.REQUEST_LEADERBOARD, true, data)
end

-- ============================================================================
-- 接收排行榜数据
-- ============================================================================
function HandleLeaderboardData(eventType, eventData)
    if clientState_ ~= "game" then return end
    local jsonStr = eventData["Data"]:GetString()
    local ok, decoded = pcall(cjson.decode, jsonStr)
    if ok and decoded and decoded.list then
        HUD.OnLeaderboardData(decoded.list, decoded.start, decoded.count)
    end
end

function HandleMyRankData(eventType, eventData)
    if clientState_ ~= "game" then return end
    local rank = eventData["MyRank"]:GetInt()
    local score = eventData["MyScore"]:GetInt()
    local nick = eventData["MyNick"]:GetString()
    HUD.OnMyRankData(rank, score, nick)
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

    -- 弹窗打开时跳过所有输入处理（移动、视角、跳跃）
    if HUD.IsModalOpen() then
        -- 仅保留障碍物更新和高度/时间/天空显示
        SceneMod.UpdateObstacles(dt)
        local curHeight = pd_.node.position.y
        HUD.SetHeight(curHeight)
        HUD.AddTime(dt)
        SceneMod.UpdateSky(curHeight)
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

    -- 鼠标控制视角（PC 端；移动端由 GameHUD TouchLook 在回调中处理）
    if ui.focusElement == nil then
        local mx = input.mouseMoveX
        local my = input.mouseMoveY
        if mx ~= 0 or my ~= 0 then
            ch.controls.yaw   = ch.controls.yaw   + mx * Settings.Input.MouseSensitivity
            ch.controls.pitch = ch.controls.pitch  + my * Settings.Input.MouseSensitivity
            ch.controls.pitch = Clamp(ch.controls.pitch, Settings.Input.PitchMin, Settings.Input.PitchMax)
        end
    end

    -- 读取摇杆输入（PC 端自动映射 WASD，移动端为虚拟摇杆）
    local joyX, joyZ = 0, 0
    if joystick_ then
        joyX, joyZ = joystick_:getMovement()
    end
    local joyActive = (math.abs(joyX) > 0.01 or math.abs(joyZ) > 0.01)
    local jumpPressed = (jumpButton_ and jumpButton_.isPressed) or false

    if bouncing_ then
        local GRAVITY = 9.81
        bounceVelY_ = bounceVelY_ - GRAVITY * dt

        local pos = pd_.node.position
        local hSpeed = 4.0
        if joyActive then
            local yawRot = Quaternion(ch.controls.yaw, Vector3.UP)
            local moveDir = yawRot * Vector3(joyX, 0, joyZ)
            pos.x = pos.x + moveDir.x * hSpeed * dt
            pos.z = pos.z + moveDir.z * hSpeed * dt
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
        if joyActive then
            local yawRot = Quaternion(ch.controls.yaw, Vector3.UP)
            moveDir = yawRot * Vector3(joyX, 0, joyZ)
        end
        if input:GetKeyDown(KEY_SPACE) then moveDir = moveDir + Vector3.UP end
        if input:GetKeyDown(KEY_SHIFT) then moveDir = moveDir + Vector3.DOWN end
        if moveDir:Length() > 0.001 then
            pd_.node.position = pd_.node.position + moveDir:Normalized() * FLY_SPEED * dt
        end
    else
        -- 使用摇杆值设置移动控制
        ch.controls:Set(CTRL_FORWARD, joyZ > 0.1)
        ch.controls:Set(CTRL_BACK,    joyZ < -0.1)
        ch.controls:Set(CTRL_LEFT,    joyX < -0.1)
        ch.controls:Set(CTRL_RIGHT,   joyX > 0.1)
        ch.controls:Set(CTRL_JUMP,    jumpPressed)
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

    -- 更新高度显示 & 当局时间 & 天空
    local curHeight = pd_.node.position.y
    HUD.SetHeight(curHeight)
    HUD.AddTime(dt)
    SceneMod.UpdateSky(curHeight)

    -- 定期提交最高高度到服务器
    submitTimer_ = submitTimer_ + dt
    if submitTimer_ >= SUBMIT_INTERVAL then
        submitTimer_ = 0
        local h = curHeight - (HUD.baseY_ or 0)
        if h < 0 then h = 0 end
        local heightCm = math.floor(h * 100)
        if heightCm > maxHeightCm_ then
            maxHeightCm_ = heightCm
            SubmitHeightToServer(heightCm)
        end
    end

    -- 发送本地玩家位置到服务器（含高度）
    sendTimer_ = sendTimer_ + dt
    if sendTimer_ >= SEND_INTERVAL then
        sendTimer_ = 0
        local serverConn = network:GetServerConnection()
        if serverConn and pd_ then
            local pos = pd_.node.position
            local h = pos.y - (HUD.baseY_ or 0)
            if h < 0 then h = 0 end
            local data = VariantMap()
            data["PosX"]     = Variant(pos.x)
            data["PosY"]     = Variant(pos.y)
            data["PosZ"]     = Variant(pos.z)
            data["Yaw"]      = Variant(pd_.character.controls.yaw)
            data["Anim"]     = Variant(pd_.currentAnim or "idle")
            data["HeightCm"] = Variant(math.floor(h * 100))
            serverConn:SendRemoteEvent(EVENTS.PLAYER_STATE, true, data)
        end
    end

    -- 更新远程玩家插值
    UpdateRemotePlayers(dt)

    -- 自动保存（每 30 秒）
    autoSaveTimer_ = autoSaveTimer_ + dt
    if autoSaveTimer_ >= AUTOSAVE_INTERVAL then
        autoSaveTimer_ = 0
        Client.SaveProgress()
        Client.SubmitPlayTime()
    end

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

-- ============================================================================
-- 房间系统事件处理
-- ============================================================================

--- 服务器确认房间已创建
function HandleRoomCreated(eventType, eventData)
    local roomCode = eventData["RoomCode"]:GetString()
    log:Write(LOG_INFO, "[Client] Room created: " .. roomCode)

    currentRoomCode_ = roomCode
    isRoomHost_ = true

    -- 销毁菜单 → 显示房间页面
    StartMenu.Destroy()
    Client.EnterRoomPage()

    -- 用返回的 RoomState 立即更新格位
    local stateJson = eventData["RoomState"]:GetString()
    local ok, roomState = pcall(cjson.decode, stateJson)
    if ok and roomState then
        -- 创建房间时自己是第一个玩家，提取 userId
        if roomState.players and #roomState.players > 0 then
            myUserId_ = tostring(roomState.players[1].userId)
            RoomPage.SetMyUserId(myUserId_)
            VersionOverlay.SetUserId(myUserId_)
        end
        RoomPage.UpdateState(roomState)
    end
end

--- 服务器返回加入房间结果
function HandleJoinRoomResult(eventType, eventData)
    local success = eventData["Success"]:GetBool()
    local errMsg = eventData["Error"]:GetString()

    if success then
        -- 从 RoomState JSON 中解析房间码
        local stateJson = eventData["RoomState"]:GetString()
        local ok, roomState = pcall(cjson.decode, stateJson)
        local roomCode = (ok and roomState and roomState.roomCode) or "????"
        log:Write(LOG_INFO, "[Client] Joined room: " .. roomCode)

        currentRoomCode_ = roomCode
        isRoomHost_ = false

        StartMenu.Destroy()
        Client.EnterRoomPage()

        -- 加入房间时自己是最后一个玩家，提取 userId
        if ok and roomState then
            if roomState.players and #roomState.players > 0 then
                myUserId_ = tostring(roomState.players[#roomState.players].userId)
                RoomPage.SetMyUserId(myUserId_)
                VersionOverlay.SetUserId(myUserId_)
            end
            RoomPage.UpdateState(roomState)
        end
    else
        log:Write(LOG_WARNING, "[Client] Join room failed: " .. errMsg)
        -- 在菜单上弹 Toast 提示
        local UI = require("urhox-libs/UI")
        UI.Toast.Show(errMsg, "error")
    end
end

--- 房间状态更新（玩家加入/离开/房主变更）
function HandleRoomStateUpdate(eventType, eventData)
    if clientState_ ~= "room" then return end

    local jsonStr = eventData["RoomState"]:GetString()
    local ok, roomState = pcall(cjson.decode, jsonStr)
    if not ok or not roomState then
        log:Write(LOG_WARNING, "[Client] Failed to decode room state")
        return
    end

    log:Write(LOG_INFO, "[Client] Room state update, players=" .. #(roomState.players or {}))

    -- 更新房间码
    RoomPage.SetRoomCode(roomState.roomCode or currentRoomCode_)

    -- 检查自己是否变成了房主
    if roomState.hostUserId and myUserId_ then
        isRoomHost_ = (tostring(roomState.hostUserId) == myUserId_)
    end
    RoomPage.SetIsHost(isRoomHost_)

    -- 更新格位显示
    RoomPage.UpdateState(roomState)
end

--- 服务器通知房间游戏即将开始
function HandleRoomGameStarting(eventType, eventData)
    -- 读取房间选择的游戏模式
    local gameMode = "classic"
    if eventData["GameMode"] then
        gameMode = eventData["GameMode"]:GetString()
    end
    log:Write(LOG_INFO, "[Client] Room game starting! mode=" .. gameMode)

    -- 销毁房间页面 → 进入游戏
    if clientState_ == "room" then
        RoomPage.Destroy()
    end
    isRoomHost_ = false
    currentRoomCode_ = ""

    Client.StartGame(gameMode)
end

-- ============================================================================
-- 进入房间页面
-- ============================================================================
function Client.EnterRoomPage()
    clientState_ = "room"

    RoomPage.Create({
        onLeaveRoom = function()
            Client.LeaveRoom()
        end,
        onStartGame = function()
            Client.RequestStartRoomGame()
        end,
        onChangeMode = function()
            -- 房主切换游戏模式
            local serverConn = network:GetServerConnection()
            if serverConn then
                serverConn:SendRemoteEvent(EVENTS.CHANGE_ROOM_MODE, true)
                log:Write(LOG_INFO, "[Client] Requesting room mode change")
            end
        end,
        onChangeChar = function(charId)
            -- 通知服务器切换角色
            local serverConn = network:GetServerConnection()
            if serverConn then
                local data = VariantMap()
                data["CharId"] = Variant(charId)
                serverConn:SendRemoteEvent(EVENTS.CHANGE_CHAR, true, data)
            end
            -- 本地同步选中
            for i, ch in ipairs(Settings.Characters) do
                if ch.id == charId then
                    Settings.SelectedCharacterIdx = i
                    break
                end
            end
        end,
    })

    RoomPage.SetRoomCode(currentRoomCode_)
    RoomPage.SetIsHost(isRoomHost_)

    -- 设置本地玩家 userId（已从 roomState 中提取）
    if myUserId_ then
        RoomPage.SetMyUserId(myUserId_)
    end
end

-- ============================================================================
-- 退出房间
-- ============================================================================
function Client.LeaveRoom()
    -- 通知服务器
    local serverConn = network:GetServerConnection()
    if serverConn then
        serverConn:SendRemoteEvent(EVENTS.LEAVE_ROOM, true)
    end

    -- 销毁房间页面
    RoomPage.Destroy()

    -- 重置房间状态
    isRoomHost_ = false
    currentRoomCode_ = ""

    -- 回到菜单
    Client.ShowMenu()

    log:Write(LOG_INFO, "[Client] Left room, back to menu")
end

-- ============================================================================
-- 请求开始房间游戏（仅房主）
-- ============================================================================
function Client.RequestStartRoomGame()
    if not isRoomHost_ then return end

    local serverConn = network:GetServerConnection()
    if serverConn then
        serverConn:SendRemoteEvent(EVENTS.START_ROOM_GAME, true)
        log:Write(LOG_INFO, "[Client] Requesting room game start")
    end
end

-- ============================================================================
-- 存档系统
-- ============================================================================

--- 保存当前游戏进度到服务端
function Client.SaveProgress()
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

    local saveData = {
        version = 1,
        mode = mode,
        characterIdx = Settings.SelectedCharacterIdx,
        player = {
            x = pos.x,
            y = pos.y,
            z = pos.z,
            yaw = yaw,
            pitch = pitch,
        },
        scene = sceneState,
        bestHeights = bestHeights,
        sessionTime = HUD.GetSessionTime(),
        timestamp = os.time(),
    }

    -- 更新本地缓存
    serverSaves_[mode] = saveData

    -- 发送到服务端持久化
    local serverConn = network:GetServerConnection()
    if serverConn then
        local data = VariantMap()
        data["SaveData"] = Variant(cjson.encode(saveData))
        data["Mode"] = Variant(mode)
        serverConn:SendRemoteEvent(EVENTS.SAVE_PROGRESS, true, data)
        log:Write(LOG_INFO, string.format(
            "[Client] Saving progress [%s] pos=(%.1f, %.1f, %.1f)",
            mode, pos.x, pos.y, pos.z))
    end
end

--- 提交游玩时长增量到服务端
function Client.SubmitPlayTime()
    local currentTotal = math.floor(HUD.GetTotalPlayTime())
    local delta = currentTotal - lastSubmittedPlayTime_
    if delta <= 0 then return end

    lastSubmittedPlayTime_ = currentTotal

    local serverConn = network:GetServerConnection()
    if serverConn then
        local data = VariantMap()
        data["DeltaSec"] = Variant(delta)
        serverConn:SendRemoteEvent(EVENTS.SUBMIT_PLAY_TIME, true, data)
        log:Write(LOG_INFO, string.format("[Client] Submitted play time delta: %ds", delta))
    end

    -- 同步更新本地云端缓存
    if cloudStats_ then
        cloudStats_.totalPlayTime = cloudStats_.totalPlayTime + delta
    end
end

--- 从存档继续游戏
function Client.ContinueGame(mode)
    local save = serverSaves_[mode]
    if not save then
        -- 没有存档，走正常开始
        Client.StartGame(mode)
        return
    end

    clientState_ = "game"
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
        scene_ = SceneMod.CreateClassicFromState(sp.y)
    else
        scene_ = SceneMod.CreateEndless()
    end

    -- 创建角色
    pd_ = Character.Create(scene_)

    -- 恢复玩家位置和视角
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

    -- GameHUD：摇杆 + 跳跃按钮 + 触摸视角
    GameHUD.Initialize()
    local hud = GameHUD.Create({ enableJump = true })
    joystick_   = hud.joystick
    jumpButton_ = hud.jumpButton
    GameHUD.EnableTouchLook({
        camera = tpCamera_:GetNode(),
        regionPreset = "right_half",
        onLook = function(deltaYaw, deltaPitch)
            if pd_ then
                local ch = pd_.character
                ch.controls.yaw   = ch.controls.yaw   + deltaYaw
                ch.controls.pitch = ch.controls.pitch  + deltaPitch
                ch.controls.pitch = Clamp(ch.controls.pitch,
                    Settings.Input.PitchMin, Settings.Input.PitchMax)
            end
        end,
    })

    -- HUD
    HUD.Create()
    HUD.SetBaseHeight(0)
    HUD.SetMode(Settings.GameMode)
    HUD.SetRequestLeaderboardFn(Client.RequestLeaderboard)
    HUD.SetReturnToMenuFn(Client.ReturnToMenu)

    -- 恢复最高高度记录
    if save.bestHeights then
        HUD.RestoreBestHeights(save.bestHeights)
    end

    -- 恢复当局时间
    if save.sessionTime then
        HUD.RestoreTime(save.sessionTime)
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

    -- 订阅游戏循环事件
    SubscribeToEvent("Update", HandleUpdate)
    SubscribeToEvent("PostUpdate", HandlePostUpdate)

    -- 清除已消费的存档（服务端也清除）
    serverSaves_[mode] = nil
    Client.ClearServerSave(mode)

    log:Write(LOG_INFO, string.format(
        "[Client] Game CONTINUED [%s] pos=(%.1f, %.1f, %.1f)",
        Settings.GameMode, sp.x, sp.y, sp.z))
end

--- 清除服务端指定模式的存档
function Client.ClearServerSave(mode)
    serverSaves_[mode] = nil
    local serverConn = network:GetServerConnection()
    if serverConn then
        -- 发送空存档覆盖
        local data = VariantMap()
        data["SaveData"] = Variant("")
        data["Mode"] = Variant(mode)
        serverConn:SendRemoteEvent(EVENTS.SAVE_PROGRESS, true, data)
        log:Write(LOG_INFO, "[Client] Clearing server save for " .. mode)
    end
end

-- ============================================================================
-- 存档事件处理
-- ============================================================================

--- 服务端确认存档保存
function HandleSaveProgressAck(eventType, eventData)
    local success = eventData["Success"]:GetBool()
    local mode = eventData["Mode"]:GetString()
    if success then
        log:Write(LOG_INFO, "[Client] Save progress ACK [" .. mode .. "] success")
    else
        log:Write(LOG_WARNING, "[Client] Save progress ACK [" .. mode .. "] failed")
    end
end

--- 服务端返回存档数据
function HandleLoadProgressData(eventType, eventData)
    local jsonStr = eventData["SavesJSON"]:GetString()
    local ok, decoded = pcall(cjson.decode, jsonStr)
    if ok and decoded then
        -- decoded 结构: { classic = "json_string", endless = "json_string" }
        for _, mode in ipairs({"classic", "endless"}) do
            local saveStr = decoded[mode]
            if saveStr and type(saveStr) == "string" and #saveStr > 0 then
                local sok, saveData = pcall(cjson.decode, saveStr)
                if sok and saveData and saveData.player then
                    serverSaves_[mode] = saveData
                    log:Write(LOG_INFO, string.format(
                        "[Client] Loaded save [%s] pos=(%.1f, %.1f, %.1f)",
                        mode, saveData.player.x, saveData.player.y, saveData.player.z))
                end
            elseif saveStr and type(saveStr) == "table" and saveStr.player then
                -- serverCloud:Set 存的是 table，Get 回来可能直接是 table
                serverSaves_[mode] = saveStr
                log:Write(LOG_INFO, string.format(
                    "[Client] Loaded save [%s] (table) pos=(%.1f, %.1f, %.1f)",
                    mode, saveStr.player.x, saveStr.player.y, saveStr.player.z))
            end
        end
    end
    savesLoaded_ = true

    -- 如果当前在菜单状态，刷新菜单以显示"继续游戏"按钮
    if clientState_ == "menu" then
        local hasAnySave = serverSaves_.classic or serverSaves_.endless
        if hasAnySave then
            StartMenu.Destroy()
            Client.ShowMenu()
            log:Write(LOG_INFO, "[Client] Menu refreshed with saves")
        end
    end
end

-- ============================================================================
-- 统计数据事件处理
-- ============================================================================

--- 服务端返回统计数据
function HandleStatsData(eventType, eventData)
    local bestClassicCm = eventData["BestClassicCm"]:GetInt()
    local bestEndlessCm = eventData["BestEndlessCm"]:GetInt()
    local totalPlayTime = eventData["TotalPlayTime"]:GetInt()

    cloudStats_ = {
        bestClassicCm = bestClassicCm,
        bestEndlessCm = bestEndlessCm,
        totalPlayTime = totalPlayTime,
    }
    lastSubmittedPlayTime_ = 0  -- 重置内存增量计数

    log:Write(LOG_INFO, string.format(
        "[Client] Stats loaded: classic=%dcm endless=%dcm time=%ds",
        bestClassicCm, bestEndlessCm, totalPlayTime))

    -- 如果当前在菜单状态，刷新菜单以显示统计数据
    if clientState_ == "menu" then
        local hasStats = (bestClassicCm > 0 or bestEndlessCm > 0 or totalPlayTime > 0)
        if hasStats then
            StartMenu.Destroy()
            Client.ShowMenu()
            log:Write(LOG_INFO, "[Client] Menu refreshed with stats")
        end
    end
end

-- ============================================================================
-- 远程玩家管理（多人同步）
-- ============================================================================

--- 在角色节点上创建/更新头顶名字标签（Text3D）
---@param parentNode Node 角色根节点（Player / RemotePlayer_xxx）
---@param name string 玩家名字
---@return Node labelNode
local function SetNameLabel(parentNode, name)
    local labelNode = parentNode:GetChild("NameLabel", false)
    if not labelNode then
        labelNode = parentNode:CreateChild("NameLabel")
        labelNode.position = Vector3(0, Settings.Player.Height + 0.3, 0)
        local text3d = labelNode:CreateComponent("Text3D")
        text3d:SetFont(cache:GetResource("Font", "Fonts/MiSans-Regular.ttf"), 24)
        text3d:SetColor(Color(1, 1, 1, 1))
        text3d:SetAlignment(HA_CENTER, VA_BOTTOM)
        text3d:SetFaceCameraMode(FC_ROTATE_XYZ)
        text3d:SetTextEffect(TE_STROKE)
        text3d:SetEffectStrokeThickness(1)
        text3d:SetEffectColor(Color(0, 0, 0, 0.7))
        text3d.fixedScreenSize = false
    end
    local text3d = labelNode:GetComponent("Text3D")
    if text3d then
        text3d:SetText(name or "???")
    end
    return labelNode
end

--- 创建远程玩家模型（仅视觉，无物理/KCC）
---@param userId string
---@param charId string
---@return table remotePlayer
local function CreateRemotePlayer(userId, charId)
    if not scene_ then return nil end

    local charCfg = Settings.GetCharacterById(charId)

    local node = scene_:CreateChild("RemotePlayer_" .. userId)
    node.position = Vector3(0, 2, 0)

    -- 模型子节点
    local modelNode = node:CreateChild("Model")
    local modelH = charCfg.modelHeight or 0.15
    modelNode:SetScale(Settings.Player.Height / modelH)

    local animModel = modelNode:CreateComponent("AnimatedModel")
    animModel:SetModel(cache:GetResource("Model", charCfg.model))
    animModel:SetMaterial(0, cache:GetResource("Material", charCfg.material))
    animModel.castShadows = true
    animModel.drawDistance = Settings.Render.RemotePlayerMaxDist

    local animCtrl = modelNode:CreateComponent("AnimationController")

    -- 播放默认动画
    local idleAnim = Settings.Animations["idle"]
    if idleAnim then
        animCtrl:PlayExclusive(idleAnim.uuid, 0, true, 0.2)
    end

    local rp = {
        node      = node,
        modelNode = modelNode,
        animCtrl  = animCtrl,
        charId    = charId,
        targetPos = Vector3(0, 2, 0),
        targetYaw = 0,
        animKey   = "idle",
        currentAnim = "idle",
        firstSync = true,   -- 首次同步时直接跳到目标位置
    }

    remotePlayers_[userId] = rp
    log:Write(LOG_INFO, "[Client] Created remote player: userId=" .. userId .. " char=" .. charId)
    return rp
end

--- 销毁单个远程玩家
---@param userId string
local function DestroyRemotePlayer(userId)
    local rp = remotePlayers_[userId]
    if rp then
        if rp.node then
            rp.node:Remove()
        end
        remotePlayers_[userId] = nil
        log:Write(LOG_INFO, "[Client] Destroyed remote player: userId=" .. userId)
    end
end

--- 销毁所有远程玩家
function DestroyAllRemotePlayers()
    for userId, rp in pairs(remotePlayers_) do
        if rp.node then
            rp.node:Remove()
        end
    end
    remotePlayers_ = {}
end

--- 每帧插值更新远程玩家位置和动画（含距离剔除）
---@param dt number
function UpdateRemotePlayers(dt)
    -- 获取本地玩家位置用于距离剔除
    local localPos = pd_ and pd_.node and pd_.node.position or nil
    local maxDist2 = Settings.Render.RemotePlayerMaxDist * Settings.Render.RemotePlayerMaxDist

    for userId, rp in pairs(remotePlayers_) do
        if rp.node then
            -- 位置插值（距离过大时直接跳转，避免残影）
            local curPos = rp.node.position
            local tgt = rp.targetPos
            local dx = tgt.x - curPos.x
            local dy = tgt.y - curPos.y
            local dz = tgt.z - curPos.z
            local dist2 = dx * dx + dy * dy + dz * dz
            local newPos
            if dist2 > 25.0 then  -- 距离 > 5m 直接跳转
                newPos = tgt
            else
                local t = math.min(1, INTERP_SPEED * dt)
                newPos = Vector3(
                    curPos.x + dx * t,
                    curPos.y + dy * t,
                    curPos.z + dz * t
                )
            end
            rp.node.position = newPos

            -- 距离剔除：超过阈值隐藏模型节点
            if localPos then
                local cdx = newPos.x - localPos.x
                local cdy = newPos.y - localPos.y
                local cdz = newPos.z - localPos.z
                local cdist2 = cdx * cdx + cdy * cdy + cdz * cdz
                local shouldShow = cdist2 <= maxDist2
                if rp.modelNode then
                    rp.modelNode:SetEnabled(shouldShow)
                end
            end

            -- 朝向插值
            local curYaw = rp.node.rotation:YawAngle()
            local diffYaw = rp.targetYaw - curYaw
            -- 规范化到 -180 ~ 180
            while diffYaw > 180 do diffYaw = diffYaw - 360 end
            while diffYaw < -180 do diffYaw = diffYaw + 360 end
            local newYaw = curYaw + diffYaw * math.min(1, INTERP_SPEED * dt)
            rp.node.rotation = Quaternion(newYaw, Vector3.UP)

            -- 动画切换
            if rp.animKey ~= rp.currentAnim then
                local anim = Settings.Animations[rp.animKey]
                if anim then
                    rp.animCtrl:PlayExclusive(anim.uuid, 0, anim.loop, 0.2)
                    rp.currentAnim = rp.animKey
                end
            end
        end
    end
end

--- 接收服务端广播的其他玩家状态
function HandleSyncPlayers(eventType, eventData)
    if clientState_ ~= "game" then return end
    if not scene_ then return end

    local jsonStr = eventData["Data"]:GetString()
    local ok, others = pcall(cjson.decode, jsonStr)
    if not ok or not others then return end

    -- 标记当前所有远程玩家，用于检测已离开的
    local seen = {}

    for _, p in ipairs(others) do
        local uid = tostring(p.userId)
        seen[uid] = true

        local rp = remotePlayers_[uid]
        if not rp then
            -- 新玩家：创建模型
            rp = CreateRemotePlayer(uid, p.charId or "cat")
        elseif rp.charId ~= (p.charId or "cat") then
            -- 角色变更：销毁重建
            DestroyRemotePlayer(uid)
            rp = CreateRemotePlayer(uid, p.charId or "cat")
        end

        if rp then
            local pos = Vector3(p.x or 0, p.y or 2, p.z or 0)
            rp.targetPos = pos
            rp.targetYaw = p.yaw or 0
            rp.animKey   = p.animKey or "idle"

            -- 首次同步：直接跳到目标位置，避免从出生点插值产生残影
            if rp.firstSync then
                rp.node.position = pos
                rp.node.rotation = Quaternion(rp.targetYaw, Vector3.UP)
                rp.firstSync = false
            end

            -- 更新远程玩家头顶名字
            if rp.node and p.nickname then
                SetNameLabel(rp.node, p.nickname)
            end
        end
    end

    -- 移除不再出现在同步数据中的远程玩家（说明已离开）
    for uid, _ in pairs(remotePlayers_) do
        if not seen[uid] then
            DestroyRemotePlayer(uid)
        end
    end

    -- 解析玩家列表（Roster）用于右上角显示
    if eventData["Roster"] then
        local rosterJson = eventData["Roster"]:GetString()
        local rok, roster = pcall(cjson.decode, rosterJson)
        if rok and roster then
            HUD.UpdatePlayerRoster(roster, myUserId_)
        end
    end
end

--- 某玩家离开游戏
function HandlePlayerLeftGame(eventType, eventData)
    local userId = eventData["UserId"]:GetString()
    DestroyRemotePlayer(userId)
end

return Client
