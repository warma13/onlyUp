-- ============================================================================
-- ui/RoomPage.lua - 房间大厅页面（纯 UI，动物头像显示）
-- ============================================================================

local UI = require("urhox-libs/UI")
local Settings = require("config.Settings")

local RoomPage = {}

local root_
local roomCodeLabel_
local slotPanels_ = {}   -- [1..8] = { panel, nameLabel, avatar, hostBadge }
local startBtn_
local modeSwitchBtn_      -- 模式切换按钮
local isHost_ = false     -- 当前是否房主
local currentGameMode_ = "classic"  -- 当前房间游戏模式
local callbacks_          -- 保存回调，供点击切换角色使用
local myUserId_           -- 本地玩家 userId，用于判断哪个格子是自己的
local currentRoomState_   -- 缓存当前房间状态

-- ============================================================================
-- 创建房间页面
-- callbacks: { onLeaveRoom: function, onStartGame: function }
-- ============================================================================
function RoomPage.Create(callbacks)
    callbacks = callbacks or {}
    callbacks_ = callbacks

    UI.Init({
        fonts = {
            { family = "sans", weights = {
                normal = "Fonts/MiSans-Regular.ttf",
            } }
        },
        scale = UI.Scale.DESIGN_RESOLUTION(1280, 720),
    })

    -- 构建 8 个格位卡片 (2 行 x 4 列)
    local rows = {}
    for row = 0, 1 do
        local rowChildren = {}
        for col = 1, 4 do
            local slotIdx = row * 4 + col

            local defaultAvatar = Settings.Characters[1].avatar

            -- 动物头像（初始隐藏）
            local avatar = UI.Panel {
                width = 70,
                height = 70,
                shape = "circle",
                backgroundImage = defaultAvatar,
                backgroundFit = "cover",
                visible = false,
            }

            -- 房主徽章（初始隐藏）
            local hostBadge = UI.Label {
                text = "👑",
                fontSize = 14,
                textAlign = "center",
                visible = false,
                position = "absolute",
                top = 2,
                right = 2,
            }

            local nameLabel = UI.Label {
                text = "空位",
                fontSize = 13,
                fontColor = { 100, 110, 130, 160 },
                textAlign = "center",
                marginTop = 4,
            }

            local card = UI.Panel {
                width = 110,
                height = 130,
                alignItems = "center",
                justifyContent = "center",
                backgroundColor = { 30, 35, 55, 200 },
                borderWidth = 1,
                borderColor = { 60, 70, 100, 80 },
                borderRadius = 12,
                children = { hostBadge, avatar, nameLabel },
                -- 点击自己的格子切换角色
                onClick = (function()
                    local idx = slotIdx
                    return function()
                        RoomPage.HandleSlotClick(idx)
                    end
                end)(),
            }

            slotPanels_[slotIdx] = {
                panel = card,
                nameLabel = nameLabel,
                avatar = avatar,
                hostBadge = hostBadge,
            }
            rowChildren[#rowChildren + 1] = card
        end
        rows[#rows + 1] = UI.Panel {
            flexDirection = "row",
            gap = 12,
            justifyContent = "center",
            children = rowChildren,
        }
    end

    -- 房间码标签
    roomCodeLabel_ = UI.Label {
        text = "----",
        fontSize = 52,
        fontWeight = "bold",
        fontColor = { 255, 215, 0, 255 },
        textAlign = "center",
    }

    -- 模式切换按钮（仅房主可点击，但始终显示当前模式）
    modeSwitchBtn_ = UI.Button {
        text = "经典模式",
        fontSize = 16,
        fontWeight = "bold",
        width = 150,
        height = 44,
        backgroundColor = { 60, 90, 180, 255 },
        hoverBackgroundColor = { 80, 110, 210, 255 },
        textColor = { 255, 255, 255, 255 },
        borderRadius = 22,
        onClick = function()
            if isHost_ and callbacks.onChangeMode then
                callbacks.onChangeMode()
            end
        end,
    }

    -- 开始游戏按钮（仅房主可见）
    startBtn_ = UI.Button {
        text = "开始游戏",
        fontSize = 18,
        fontWeight = "bold",
        width = 150,
        height = 48,
        backgroundColor = { 50, 180, 80, 255 },
        hoverBackgroundColor = { 60, 210, 95, 255 },
        textColor = { 255, 255, 255, 255 },
        borderRadius = 24,
        onClick = function()
            if callbacks.onStartGame then callbacks.onStartGame() end
        end,
    }

    root_ = UI.Panel {
        id = "room_page_root",
        width = "100%",
        height = "100%",
        justifyContent = "center",
        alignItems = "center",
        backgroundColor = { 15, 20, 35, 255 },
        children = {
            -- 标题
            UI.Panel {
                paddingHorizontal = 24,
                paddingVertical = 8,
                backgroundColor = { 25, 30, 50, 220 },
                borderRadius = 12,
                marginBottom = 8,
                children = {
                    UI.Label {
                        text = "游戏房间",
                        fontSize = 28,
                        fontWeight = "bold",
                        fontColor = { 220, 230, 245, 255 },
                        textAlign = "center",
                    },
                },
            },

            -- 房间码区域
            UI.Panel {
                alignItems = "center",
                paddingHorizontal = 32,
                paddingVertical = 6,
                backgroundColor = { 25, 30, 50, 200 },
                borderRadius = 10,
                marginBottom = 20,
                children = {
                    UI.Label {
                        text = "房间号",
                        fontSize = 14,
                        fontColor = { 140, 150, 170, 180 },
                        textAlign = "center",
                        marginBottom = 2,
                    },
                    roomCodeLabel_,
                    UI.Label {
                        text = "将房间号分享给好友即可加入",
                        fontSize = 13,
                        fontColor = { 120, 130, 150, 140 },
                        textAlign = "center",
                    },
                },
            },

            -- 格位网格
            UI.Panel {
                alignItems = "center",
                gap = 12,
                children = rows,
            },

            -- 底部按钮区
            UI.Panel {
                flexDirection = "row",
                justifyContent = "center",
                alignItems = "center",
                gap = 16,
                marginTop = 24,
                children = {
                    UI.Button {
                        text = "退出房间",
                        fontSize = 16,
                        width = 130,
                        height = 44,
                        backgroundColor = { 180, 50, 50, 255 },
                        hoverBackgroundColor = { 210, 70, 70, 255 },
                        textColor = { 255, 255, 255, 255 },
                        borderRadius = 22,
                        onClick = function()
                            if callbacks.onLeaveRoom then callbacks.onLeaveRoom() end
                        end,
                    },
                    modeSwitchBtn_,
                    startBtn_,
                },
            },
        },
    }

    UI.SetRoot(root_)
    startBtn_:Hide()
end

-- ============================================================================
-- 设置房间码
-- ============================================================================
function RoomPage.SetRoomCode(code)
    if roomCodeLabel_ then
        roomCodeLabel_:SetText(tostring(code))
    end
end

-- ============================================================================
-- 设置是否为房主
-- ============================================================================
function RoomPage.SetIsHost(isHost)
    isHost_ = isHost
    if startBtn_ then
        if isHost then startBtn_:Show() else startBtn_:Hide() end
    end
    -- 房主可点击模式切换按钮，非房主只能看
    if modeSwitchBtn_ then
        if isHost then
            modeSwitchBtn_:SetStyle({
                backgroundColor = { 60, 90, 180, 255 },
                hoverBackgroundColor = { 80, 110, 210, 255 },
            })
        else
            modeSwitchBtn_:SetStyle({
                backgroundColor = { 50, 60, 80, 200 },
                hoverBackgroundColor = { 50, 60, 80, 200 },
            })
        end
    end
end

-- ============================================================================
-- 设置本地玩家 userId（用于判断哪个格子是自己的）
-- ============================================================================
function RoomPage.SetMyUserId(userId)
    myUserId_ = userId
end

-- ============================================================================
-- 点击格子处理 — 仅自己的格子可切换角色
-- ============================================================================
function RoomPage.HandleSlotClick(slotIdx)
    if not currentRoomState_ or not myUserId_ then return end

    -- 查找自己在哪个 slot
    local mySlot = nil
    local myCharId = nil
    if currentRoomState_.players then
        for _, p in ipairs(currentRoomState_.players) do
            if tostring(p.userId) == tostring(myUserId_) then
                mySlot = p.slot
                myCharId = p.charId or "cat"
                break
            end
        end
    end

    -- 只有点击自己的格子才生效
    if slotIdx ~= mySlot then return end

    -- 找到当前角色在 Characters 表中的索引，切换到下一个
    local curIdx = 1
    for i, ch in ipairs(Settings.Characters) do
        if ch.id == myCharId then
            curIdx = i
            break
        end
    end
    local nextIdx = (curIdx % #Settings.Characters) + 1
    local nextChar = Settings.Characters[nextIdx]

    -- 调用回调通知服务器
    if callbacks_ and callbacks_.onChangeChar then
        callbacks_.onChangeChar(nextChar.id)
    end
end

-- ============================================================================
-- 更新房间状态
-- roomState = { roomCode, hostUserId, maxPlayers,
--               players = [{slot, userId, nickname, charId}] }
-- ============================================================================
function RoomPage.UpdateState(roomState)
    if not roomState then return end
    currentRoomState_ = roomState

    -- 更新游戏模式按钮
    if roomState.gameMode then
        currentGameMode_ = roomState.gameMode
    end
    if modeSwitchBtn_ then
        local modeText = currentGameMode_ == "endless" and "无尽模式" or "经典模式"
        modeSwitchBtn_:SetText(modeText)
        -- 不同模式用不同颜色区分
        if isHost_ then
            if currentGameMode_ == "endless" then
                modeSwitchBtn_:SetStyle({
                    backgroundColor = { 180, 90, 40, 255 },
                    hoverBackgroundColor = { 210, 110, 50, 255 },
                })
            else
                modeSwitchBtn_:SetStyle({
                    backgroundColor = { 60, 90, 180, 255 },
                    hoverBackgroundColor = { 80, 110, 210, 255 },
                })
            end
        else
            modeSwitchBtn_:SetStyle({
                backgroundColor = currentGameMode_ == "endless" and { 100, 60, 30, 200 } or { 50, 60, 80, 200 },
                hoverBackgroundColor = currentGameMode_ == "endless" and { 100, 60, 30, 200 } or { 50, 60, 80, 200 },
            })
        end
    end

    local hostUserId = roomState.hostUserId

    local slotMap = {}
    if roomState.players then
        for _, p in ipairs(roomState.players) do
            slotMap[p.slot] = p
        end
    end

    for i = 1, 8 do
        local s = slotPanels_[i]
        if s then
            local player = slotMap[i]
            if player then
                -- 根据 charId 获取对应头像
                local charCfg = Settings.GetCharacterById(player.charId or "cat")
                s.avatar:SetStyle({ backgroundImage = charCfg.avatar })
                s.avatar:Show()
                s.nameLabel:SetText(player.nickname or "???")
                s.nameLabel:SetStyle({ fontColor = { 240, 240, 240, 255 } })

                -- 房主徽章
                local isPlayerHost = (hostUserId and tostring(player.userId) == tostring(hostUserId))
                if isPlayerHost then
                    s.hostBadge:Show()
                else
                    s.hostBadge:Hide()
                end

                -- 自己的格子用高亮边框提示可点击
                local isMe = (myUserId_ and tostring(player.userId) == tostring(myUserId_))
                s.panel:SetStyle({
                    backgroundColor = isMe and { 25, 35, 60, 180 } or { 20, 25, 45, 100 },
                    borderColor = isMe and { 255, 215, 0, 200 } or { 100, 180, 255, 150 },
                    borderWidth = isMe and 2 or 2,
                })
            else
                -- 空位：隐藏头像和房主徽章
                s.avatar:Hide()
                s.hostBadge:Hide()
                s.nameLabel:SetText("空位")
                s.nameLabel:SetStyle({ fontColor = { 100, 110, 130, 160 } })
                s.panel:SetStyle({
                    backgroundColor = { 30, 35, 55, 200 },
                    borderColor = { 60, 70, 100, 80 },
                    borderWidth = 1,
                })
            end
        end
    end
end

-- ============================================================================
-- 销毁
-- ============================================================================
function RoomPage.Destroy()
    slotPanels_ = {}
    roomCodeLabel_ = nil
    startBtn_ = nil
    modeSwitchBtn_ = nil
    isHost_ = false
    currentGameMode_ = "classic"
    root_ = nil
    callbacks_ = nil
    myUserId_ = nil
    currentRoomState_ = nil
    UI.Shutdown()
end

return RoomPage
