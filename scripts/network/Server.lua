-- ============================================================================
-- network/Server.lua - 服务端：接收高度提交，维护排行榜
-- ============================================================================

local Settings = require("config.Settings")
local Shared   = require("network.Shared")

local Server = {}

local EVENTS = Settings.EVENTS

-- 连接管理
local serverConnections_ = {}   -- connKey -> Connection
local connectionUserIds_ = {}   -- connKey -> userId

-- 房间管理
local rooms_ = {}               -- roomCode -> RoomData
local connectionRooms_ = {}     -- connKey -> roomCode

-- 游戏会话管理（房间开始游戏后保留玩家分组）
local gameSessions_ = {}        -- sessionId -> { players = { connKey -> { userId, charId, nickname, pos, yaw, heightCm } } }
local connectionSessions_ = {}  -- connKey -> sessionId
local nextSessionId_ = 1

-- 同步定时
local SYNC_INTERVAL = 0.05      -- 50ms 同步间隔（20 tick/s）
local syncTimer_ = 0

-- ============================================================================
-- 启动
-- ============================================================================
function Server.Start()
    Shared.RegisterEvents()

    SubscribeToEvent("ClientConnected", HandleClientConnected)
    SubscribeToEvent("ClientDisconnected", HandleClientDisconnected)
    SubscribeToEvent(EVENTS.CLIENT_READY, HandleClientReady)
    SubscribeToEvent(EVENTS.SUBMIT_HEIGHT, HandleSubmitHeight)
    SubscribeToEvent(EVENTS.REQUEST_LEADERBOARD, HandleRequestLeaderboard)

    -- 房间系统
    SubscribeToEvent(EVENTS.CREATE_ROOM, HandleCreateRoom)
    SubscribeToEvent(EVENTS.JOIN_ROOM, HandleJoinRoom)
    SubscribeToEvent(EVENTS.LEAVE_ROOM, HandleLeaveRoom)
    SubscribeToEvent(EVENTS.CHANGE_CHAR, HandleChangeChar)
    SubscribeToEvent(EVENTS.CHANGE_ROOM_MODE, HandleChangeRoomMode)
    SubscribeToEvent(EVENTS.START_ROOM_GAME, HandleStartRoomGame)

    -- 存档系统
    SubscribeToEvent(EVENTS.SAVE_PROGRESS, HandleSaveProgress)
    SubscribeToEvent(EVENTS.LOAD_PROGRESS, HandleLoadProgress)

    -- 统计数据
    SubscribeToEvent(EVENTS.LOAD_STATS, HandleLoadStats)
    SubscribeToEvent(EVENTS.SUBMIT_PLAY_TIME, HandleSubmitPlayTime)

    -- 多人同步
    SubscribeToEvent(EVENTS.PLAYER_STATE, HandlePlayerState)
    SubscribeToEvent(EVENTS.LEAVE_GAME, HandleLeaveGame)
    SubscribeToEvent("Update", HandleServerUpdate)

    log:Write(LOG_INFO, "[Server] Started - persistent world mode")
end

-- ============================================================================
-- 连接管理
-- ============================================================================
function HandleClientConnected(eventType, eventData)
    local connection = eventData["Connection"]:GetPtr("Connection")
    local connKey = tostring(connection)
    serverConnections_[connKey] = connection
    log:Write(LOG_INFO, "[Server] Client connected: " .. connKey)
end

function HandleClientDisconnected(eventType, eventData)
    local connection = eventData["Connection"]:GetPtr("Connection")
    local connKey = tostring(connection)
    -- 清理房间
    RemovePlayerFromRoom(connKey)
    -- 清理游戏会话
    RemovePlayerFromSession(connKey)
    serverConnections_[connKey] = nil
    connectionUserIds_[connKey] = nil
    log:Write(LOG_INFO, "[Server] Client disconnected: " .. connKey)
end

-- ============================================================================
-- 客户端就绪：获取 userId
-- ============================================================================
function HandleClientReady(eventType, eventData)
    local connection = eventData["Connection"]:GetPtr("Connection")
    local connKey = tostring(connection)
    local userId = connection.identity["user_id"]:GetInt64()
    connectionUserIds_[connKey] = userId
    log:Write(LOG_INFO, "[Server] Client ready: userId=" .. tostring(userId))
end

-- ============================================================================
-- 提交高度：更新最高记录（厘米整数存储）
-- ============================================================================
function HandleSubmitHeight(eventType, eventData)
    local connection = eventData["Connection"]:GetPtr("Connection")
    local connKey = tostring(connection)
    local userId = connectionUserIds_[connKey]
    if not userId then return end

    local heightCm = eventData["HeightCm"]:GetInt()
    local mode = eventData["Mode"] and eventData["Mode"]:GetString() or "classic"
    local cloudKey = Settings.GetCloudKey(mode)

    -- 先读取当前记录，只在更高时更新
    serverCloud:BatchGet(userId)
        :Key(cloudKey)
        :Fetch({
            ok = function(scores, iscores)
                local currentMax = 0
                if iscores and iscores[cloudKey] then
                    currentMax = iscores[cloudKey]
                end
                if heightCm > currentMax then
                    serverCloud:SetInt(userId, cloudKey, heightCm, {
                        ok = function()
                            log:Write(LOG_INFO, string.format(
                                "[Server] New record [%s]: userId=%s height=%dcm (was %dcm)",
                                mode, tostring(userId), heightCm, currentMax))
                            -- 确认回复
                            local ack = VariantMap()
                            ack["HeightCm"] = Variant(heightCm)
                            ack["IsNew"] = Variant(true)
                            connection:SendRemoteEvent(EVENTS.HEIGHT_ACK, true, ack)
                        end,
                        error = function(code, reason)
                            log:Write(LOG_ERROR, "[Server] SetInt error: " .. tostring(reason))
                        end,
                    })
                end
            end,
            error = function(code, reason)
                log:Write(LOG_ERROR, "[Server] BatchGet error: " .. tostring(reason))
            end,
        })
end

-- ============================================================================
-- 请求排行榜：返回指定页的数据
-- ============================================================================
function HandleRequestLeaderboard(eventType, eventData)
    local connection = eventData["Connection"]:GetPtr("Connection")
    local connKey = tostring(connection)
    local userId = connectionUserIds_[connKey]
    if not userId then return end

    local startIdx = eventData["Start"]:GetInt()  -- 1-based
    local count = eventData["Count"]:GetInt()
    local mode = eventData["Mode"] and eventData["Mode"]:GetString() or "classic"
    local cloudKey = Settings.GetCloudKey(mode)

    -- 限制最大 100 条
    if startIdx + count - 1 > 100 then
        count = math.max(0, 100 - startIdx + 1)
    end
    if count <= 0 then return end

    serverCloud:GetRankList(cloudKey, startIdx, count, {
        ok = function(rankList)
            local results = {}
            local userIds = {}
            for i, item in ipairs(rankList) do
                local score = 0
                if item.iscore and item.iscore[cloudKey] then
                    score = item.iscore[cloudKey]
                end
                results[#results + 1] = {
                    rank = startIdx + i - 1,
                    userId = item.userId,
                    score = score,
                    nickname = "",
                }
                userIds[#userIds + 1] = item.userId
            end

            -- 查询昵称
            if #userIds > 0 then
                GetUserNickname({
                    userIds = userIds,
                    onSuccess = function(nicknames)
                        local map = {}
                        for _, info in ipairs(nicknames) do
                            map[info.userId] = info.nickname or ""
                        end
                        for _, entry in ipairs(results) do
                            entry.nickname = map[entry.userId] or "???"
                        end
                        SendLeaderboard(connection, userId, results, startIdx, count, mode)
                    end,
                    onError = function()
                        SendLeaderboard(connection, userId, results, startIdx, count, mode)
                    end,
                })
            else
                SendLeaderboard(connection, userId, results, startIdx, count, mode)
            end
        end,
        error = function(code, reason)
            log:Write(LOG_ERROR, "[Server] GetRankList error: " .. tostring(reason))
        end,
    })

    -- 同时查询请求者自己的排名
    serverCloud:GetRank(userId, cloudKey, {
        ok = function(rankInfo)
            local myRank = rankInfo.rank or 0
            local myScore = 0
            if rankInfo.iscore and rankInfo.iscore[cloudKey] then
                myScore = rankInfo.iscore[cloudKey]
            end
            -- 查询自己的昵称
            GetUserNickname({
                userIds = { userId },
                onSuccess = function(nicknames)
                    local myNick = "我"
                    if #nicknames > 0 then
                        myNick = nicknames[1].nickname or "我"
                    end
                    local myData = VariantMap()
                    myData["MyRank"] = Variant(myRank)
                    myData["MyScore"] = Variant(myScore)
                    myData["MyNick"] = Variant(myNick)
                    myData["Mode"] = Variant(mode)
                    connection:SendRemoteEvent("MyRankData", true, myData)
                end,
                onError = function()
                    local myData = VariantMap()
                    myData["MyRank"] = Variant(myRank)
                    myData["MyScore"] = Variant(myScore)
                    myData["MyNick"] = Variant("我")
                    myData["Mode"] = Variant(mode)
                    connection:SendRemoteEvent("MyRankData", true, myData)
                end,
            })
        end,
        error = function() end,
    })
end

--- 发送排行榜数据给客户端
function SendLeaderboard(connection, userId, results, startIdx, count, mode)
    local data = VariantMap()
    data["Data"] = Variant(cjson.encode({
        list = results,
        start = startIdx,
        count = count,
        mode = mode or "classic",
    }))
    connection:SendRemoteEvent(EVENTS.LEADERBOARD_DATA, true, data)
    log:Write(LOG_INFO, string.format("[Server] Sent leaderboard [%s] start=%d count=%d items=%d",
        mode or "classic", startIdx, count, #results))
end

-- ============================================================================
-- 房间系统
-- ============================================================================

--- 生成 4 位房间码（碰撞重试）
local function GenerateRoomCode()
    local code
    repeat
        code = string.format("%04d", math.random(1000, 9999))
    until not rooms_[code]
    return code
end

--- 找到最小可用格位 (1-8)
local function FindFirstEmptySlot(room)
    local used = {}
    for _, p in ipairs(room.players) do used[p.slot] = true end
    for i = 1, room.maxPlayers do
        if not used[i] then return i end
    end
    return nil
end

--- 序列化房间状态为 JSON
local function BuildRoomStateJSON(room)
    local playerList = {}
    for _, p in ipairs(room.players) do
        playerList[#playerList + 1] = {
            slot = p.slot,
            userId = p.userId,
            nickname = p.nickname,
            charId = p.charId or "cat",
        }
    end
    return cjson.encode({
        roomCode   = room.code,
        hostUserId = room.hostUserId,
        players    = playerList,
        maxPlayers = room.maxPlayers,
        gameMode   = room.gameMode or "classic",
    })
end

--- 向房间内所有玩家广播事件
local function BroadcastToRoom(roomCode, eventName, data)
    local room = rooms_[roomCode]
    if not room then return end
    for _, player in ipairs(room.players) do
        local conn = serverConnections_[player.connKey]
        if conn then
            conn:SendRemoteEvent(eventName, true, data)
        end
    end
end

--- 移除玩家（离开/断线），处理房主转移和空房清理
function RemovePlayerFromRoom(connKey)
    local roomCode = connectionRooms_[connKey]
    if not roomCode then return end

    local room = rooms_[roomCode]
    connectionRooms_[connKey] = nil
    if not room then return end

    for i, p in ipairs(room.players) do
        if p.connKey == connKey then
            table.remove(room.players, i)
            break
        end
    end

    -- 空房删除
    if #room.players == 0 then
        rooms_[roomCode] = nil
        log:Write(LOG_INFO, "[Server] Room " .. roomCode .. " deleted (empty)")
        return
    end

    -- 房主离开 → 转移给第一个玩家
    if room.hostConnKey == connKey then
        local newHost = room.players[1]
        room.hostConnKey = newHost.connKey
        room.hostUserId = newHost.userId
        log:Write(LOG_INFO, "[Server] Room " .. roomCode .. " host transferred to userId=" .. tostring(newHost.userId))
    end

    -- 广播更新
    local data = VariantMap()
    data["RoomState"] = Variant(BuildRoomStateJSON(room))
    BroadcastToRoom(roomCode, EVENTS.ROOM_STATE_UPDATE, data)
end

--- 创建房间
function HandleCreateRoom(eventType, eventData)
    local connection = eventData["Connection"]:GetPtr("Connection")
    local connKey = tostring(connection)
    local userId = connectionUserIds_[connKey]
    if not userId then return end

    -- 已在房间中则拒绝
    if connectionRooms_[connKey] then
        log:Write(LOG_WARNING, "[Server] CreateRoom rejected: already in room")
        return
    end

    local code = GenerateRoomCode()
    local charId = "cat"
    if eventData["CharId"] then
        charId = eventData["CharId"]:GetString()
    end

    GetUserNickname({
        userIds = { userId },
        onSuccess = function(nicknames)
            local nick = (nicknames[1] and nicknames[1].nickname) or "???"
            local room = {
                code        = code,
                hostConnKey = connKey,
                hostUserId  = userId,
                maxPlayers  = 8,
                gameMode    = "classic",
                players     = {
                    { slot = 1, connKey = connKey, userId = userId, nickname = nick, charId = charId },
                },
            }
            rooms_[code] = room
            connectionRooms_[connKey] = code

            local data = VariantMap()
            data["RoomCode"]  = Variant(code)
            data["RoomState"] = Variant(BuildRoomStateJSON(room))
            connection:SendRemoteEvent(EVENTS.ROOM_CREATED, true, data)
            log:Write(LOG_INFO, "[Server] Room " .. code .. " created by userId=" .. tostring(userId))
        end,
        onError = function()
            local room = {
                code        = code,
                hostConnKey = connKey,
                hostUserId  = userId,
                maxPlayers  = 8,
                gameMode    = "classic",
                players     = {
                    { slot = 1, connKey = connKey, userId = userId, nickname = "???", charId = charId },
                },
            }
            rooms_[code] = room
            connectionRooms_[connKey] = code

            local data = VariantMap()
            data["RoomCode"]  = Variant(code)
            data["RoomState"] = Variant(BuildRoomStateJSON(room))
            connection:SendRemoteEvent(EVENTS.ROOM_CREATED, true, data)
        end,
    })
end

--- 加入房间
function HandleJoinRoom(eventType, eventData)
    local connection = eventData["Connection"]:GetPtr("Connection")
    local connKey = tostring(connection)
    local userId = connectionUserIds_[connKey]
    if not userId then return end

    local roomCode = eventData["RoomCode"]:GetString()
    local charId = "cat"
    if eventData["CharId"] then
        charId = eventData["CharId"]:GetString()
    end

    local function sendError(msg)
        local data = VariantMap()
        data["Success"]   = Variant(false)
        data["Error"]     = Variant(msg)
        data["RoomState"] = Variant("")
        connection:SendRemoteEvent(EVENTS.JOIN_ROOM_RESULT, true, data)
    end

    if connectionRooms_[connKey] then
        sendError("你已在一个房间中")
        return
    end

    local room = rooms_[roomCode]
    if not room then
        sendError("房间不存在")
        return
    end

    if #room.players >= room.maxPlayers then
        sendError("房间已满")
        return
    end

    local slot = FindFirstEmptySlot(room)
    if not slot then
        sendError("房间已满")
        return
    end

    GetUserNickname({
        userIds = { userId },
        onSuccess = function(nicknames)
            local nick = (nicknames[1] and nicknames[1].nickname) or "???"
            room.players[#room.players + 1] = {
                slot = slot, connKey = connKey, userId = userId, nickname = nick, charId = charId,
            }
            connectionRooms_[connKey] = roomCode

            local joinData = VariantMap()
            joinData["Success"]   = Variant(true)
            joinData["Error"]     = Variant("")
            joinData["RoomState"] = Variant(BuildRoomStateJSON(room))
            connection:SendRemoteEvent(EVENTS.JOIN_ROOM_RESULT, true, joinData)

            local broadcastData = VariantMap()
            broadcastData["RoomState"] = Variant(BuildRoomStateJSON(room))
            BroadcastToRoom(roomCode, EVENTS.ROOM_STATE_UPDATE, broadcastData)

            log:Write(LOG_INFO, "[Server] userId=" .. tostring(userId) .. " joined room " .. roomCode .. " slot=" .. slot)
        end,
        onError = function()
            room.players[#room.players + 1] = {
                slot = slot, connKey = connKey, userId = userId, nickname = "???", charId = charId,
            }
            connectionRooms_[connKey] = roomCode

            local joinData = VariantMap()
            joinData["Success"]   = Variant(true)
            joinData["Error"]     = Variant("")
            joinData["RoomState"] = Variant(BuildRoomStateJSON(room))
            connection:SendRemoteEvent(EVENTS.JOIN_ROOM_RESULT, true, joinData)

            local broadcastData = VariantMap()
            broadcastData["RoomState"] = Variant(BuildRoomStateJSON(room))
            BroadcastToRoom(roomCode, EVENTS.ROOM_STATE_UPDATE, broadcastData)
        end,
    })
end

--- 离开房间
function HandleLeaveRoom(eventType, eventData)
    local connection = eventData["Connection"]:GetPtr("Connection")
    local connKey = tostring(connection)
    RemovePlayerFromRoom(connKey)
    log:Write(LOG_INFO, "[Server] Client " .. connKey .. " left room")
end

--- 切换角色
function HandleChangeChar(eventType, eventData)
    local connection = eventData["Connection"]:GetPtr("Connection")
    local connKey = tostring(connection)
    local roomCode = connectionRooms_[connKey]
    if not roomCode then return end

    local room = rooms_[roomCode]
    if not room then return end

    local charId = eventData["CharId"]:GetString()

    -- 更新玩家角色
    for _, p in ipairs(room.players) do
        if p.connKey == connKey then
            p.charId = charId
            break
        end
    end

    -- 广播更新
    local data = VariantMap()
    data["RoomState"] = Variant(BuildRoomStateJSON(room))
    BroadcastToRoom(roomCode, EVENTS.ROOM_STATE_UPDATE, data)
    log:Write(LOG_INFO, "[Server] Client " .. connKey .. " changed char to " .. charId)
end

--- 房主切换游戏模式（经典/无尽）
function HandleChangeRoomMode(eventType, eventData)
    local connection = eventData["Connection"]:GetPtr("Connection")
    local connKey = tostring(connection)
    local roomCode = connectionRooms_[connKey]
    if not roomCode then return end

    local room = rooms_[roomCode]
    if not room then return end

    -- 只有房主可以切换
    if room.hostConnKey ~= connKey then
        log:Write(LOG_WARNING, "[Server] Non-host tried to change mode in room " .. roomCode)
        return
    end

    -- 切换模式
    if room.gameMode == "classic" then
        room.gameMode = "endless"
    else
        room.gameMode = "classic"
    end

    -- 广播更新
    local data = VariantMap()
    data["RoomState"] = Variant(BuildRoomStateJSON(room))
    BroadcastToRoom(roomCode, EVENTS.ROOM_STATE_UPDATE, data)
    log:Write(LOG_INFO, "[Server] Room " .. roomCode .. " mode changed to " .. room.gameMode)
end

--- 房主开始游戏
function HandleStartRoomGame(eventType, eventData)
    local connection = eventData["Connection"]:GetPtr("Connection")
    local connKey = tostring(connection)
    local roomCode = connectionRooms_[connKey]
    if not roomCode then return end

    local room = rooms_[roomCode]
    if not room then return end

    -- 只有房主可以开始
    if room.hostConnKey ~= connKey then
        log:Write(LOG_WARNING, "[Server] Non-host tried to start game in room " .. roomCode)
        return
    end

    -- 先清理每个玩家的旧游戏会话（修复：关房间再开新房间时旧session残留导致位置残影）
    for _, p in ipairs(room.players) do
        RemovePlayerFromSession(p.connKey)
    end

    -- 创建游戏会话（保留玩家分组信息，用于位置同步）
    local sessionId = nextSessionId_
    nextSessionId_ = nextSessionId_ + 1
    local sessionPlayers = {}
    local orderIdx = 0
    for _, p in ipairs(room.players) do
        -- 跳过已断线的玩家（连接不存在则不加入 session）
        if serverConnections_[p.connKey] then
            orderIdx = orderIdx + 1
            sessionPlayers[p.connKey] = {
                userId = p.userId,
                charId = p.charId or "cat",
                nickname = p.nickname or "???",
                pos = { x = 0, y = 2, z = 0 },
                yaw = 0,
                animKey = "idle",
                heightCm = 0,
                order = orderIdx,
            }
            connectionSessions_[p.connKey] = sessionId
        end
    end
    gameSessions_[sessionId] = { players = sessionPlayers }
    log:Write(LOG_INFO, "[Server] Game session " .. sessionId .. " created with " .. #room.players .. " players")

    -- 广播游戏开始（包含游戏模式和会话 ID）
    local startData = VariantMap()
    startData["GameMode"] = Variant(room.gameMode or "classic")
    startData["SessionId"] = Variant(sessionId)
    BroadcastToRoom(roomCode, EVENTS.ROOM_GAME_STARTING, startData)

    -- 清理房间数据
    for _, p in ipairs(room.players) do
        connectionRooms_[p.connKey] = nil
    end
    rooms_[roomCode] = nil

    log:Write(LOG_INFO, "[Server] Room " .. roomCode .. " game started, room dissolved")
end

-- ============================================================================
-- 存档系统
-- ============================================================================

--- 客户端请求保存游戏进度
function HandleSaveProgress(eventType, eventData)
    local connection = eventData["Connection"]:GetPtr("Connection")
    local connKey = tostring(connection)
    local userId = connectionUserIds_[connKey]
    if not userId then return end

    local jsonStr = eventData["SaveData"]:GetString()
    local mode = eventData["Mode"]:GetString()
    local cloudKey = Settings.GetSaveCloudKey(mode)

    -- 空数据表示清除存档
    if not jsonStr or #jsonStr == 0 then
        serverCloud:Delete(userId, cloudKey, {
            ok = function()
                log:Write(LOG_INFO, string.format(
                    "[Server] Cleared save [%s] for userId=%s",
                    mode, tostring(userId)))
            end,
            error = function(code, reason)
                log:Write(LOG_WARNING, "[Server] Delete save error: " .. tostring(reason))
            end,
        })
        return
    end

    -- 存档数据作为 JSON 字符串写入 scores（任意类型）
    serverCloud:Set(userId, cloudKey, jsonStr, {
        ok = function()
            log:Write(LOG_INFO, string.format(
                "[Server] Save progress [%s] for userId=%s OK",
                mode, tostring(userId)))
            local ack = VariantMap()
            ack["Success"] = Variant(true)
            ack["Mode"] = Variant(mode)
            connection:SendRemoteEvent(EVENTS.SAVE_PROGRESS_ACK, true, ack)
        end,
        error = function(code, reason)
            log:Write(LOG_ERROR, string.format(
                "[Server] Save progress [%s] error: %s",
                mode, tostring(reason)))
            local ack = VariantMap()
            ack["Success"] = Variant(false)
            ack["Mode"] = Variant(mode)
            connection:SendRemoteEvent(EVENTS.SAVE_PROGRESS_ACK, true, ack)
        end,
    })
end

--- 客户端请求加载存档
function HandleLoadProgress(eventType, eventData)
    local connection = eventData["Connection"]:GetPtr("Connection")
    local connKey = tostring(connection)
    local userId = connectionUserIds_[connKey]
    if not userId then return end

    -- 同时读取两个模式的存档
    serverCloud:BatchGet(userId)
        :Key(Settings.CloudKeys.SAVE_CLASSIC)
        :Key(Settings.CloudKeys.SAVE_ENDLESS)
        :Fetch({
            ok = function(scores, iscores)
                local result = {}
                -- scores 中存的是原始值（字符串形式的 JSON）
                if scores then
                    if scores[Settings.CloudKeys.SAVE_CLASSIC] then
                        result.classic = scores[Settings.CloudKeys.SAVE_CLASSIC]
                    end
                    if scores[Settings.CloudKeys.SAVE_ENDLESS] then
                        result.endless = scores[Settings.CloudKeys.SAVE_ENDLESS]
                    end
                end
                local data = VariantMap()
                data["SavesJSON"] = Variant(cjson.encode(result))
                connection:SendRemoteEvent(EVENTS.LOAD_PROGRESS_DATA, true, data)
                log:Write(LOG_INFO, string.format(
                    "[Server] Sent saves to userId=%s classic=%s endless=%s",
                    tostring(userId),
                    result.classic and "yes" or "no",
                    result.endless and "yes" or "no"))
            end,
            error = function(code, reason)
                log:Write(LOG_ERROR, "[Server] Load progress error: " .. tostring(reason))
                -- 即使出错也返回空数据，避免客户端卡住
                local data = VariantMap()
                data["SavesJSON"] = Variant("{}")
                connection:SendRemoteEvent(EVENTS.LOAD_PROGRESS_DATA, true, data)
            end,
        })
end

-- ============================================================================
-- 统计数据（最高高度 + 总游玩时长）
-- ============================================================================

--- 客户端请求加载统计数据（最高高度 + 总游玩时长）
function HandleLoadStats(eventType, eventData)
    local connection = eventData["Connection"]:GetPtr("Connection")
    local connKey = tostring(connection)
    local userId = connectionUserIds_[connKey]
    if not userId then return end

    serverCloud:BatchGet(userId)
        :Key(Settings.CloudKeys.HEIGHT)
        :Key(Settings.CloudKeys.HEIGHT_ENDLESS)
        :Key(Settings.CloudKeys.TOTAL_PLAY_TIME)
        :Fetch({
            ok = function(scores, iscores)
                local bestClassicCm = 0
                local bestEndlessCm = 0
                local totalPlayTime = 0
                if iscores then
                    bestClassicCm = iscores[Settings.CloudKeys.HEIGHT] or 0
                    bestEndlessCm = iscores[Settings.CloudKeys.HEIGHT_ENDLESS] or 0
                    totalPlayTime = iscores[Settings.CloudKeys.TOTAL_PLAY_TIME] or 0
                end
                local data = VariantMap()
                data["BestClassicCm"] = Variant(bestClassicCm)
                data["BestEndlessCm"] = Variant(bestEndlessCm)
                data["TotalPlayTime"] = Variant(totalPlayTime)
                connection:SendRemoteEvent(EVENTS.STATS_DATA, true, data)
                log:Write(LOG_INFO, string.format(
                    "[Server] Sent stats to userId=%s classic=%dcm endless=%dcm time=%ds",
                    tostring(userId), bestClassicCm, bestEndlessCm, totalPlayTime))
            end,
            error = function(code, reason)
                log:Write(LOG_ERROR, "[Server] LoadStats error: " .. tostring(reason))
                -- 返回空数据避免客户端卡住
                local data = VariantMap()
                data["BestClassicCm"] = Variant(0)
                data["BestEndlessCm"] = Variant(0)
                data["TotalPlayTime"] = Variant(0)
                connection:SendRemoteEvent(EVENTS.STATS_DATA, true, data)
            end,
        })
end

--- 客户端提交游玩时长增量（秒）
function HandleSubmitPlayTime(eventType, eventData)
    local connection = eventData["Connection"]:GetPtr("Connection")
    local connKey = tostring(connection)
    local userId = connectionUserIds_[connKey]
    if not userId then return end

    local deltaSec = eventData["DeltaSec"]:GetInt()
    if deltaSec <= 0 then return end

    local cloudKey = Settings.CloudKeys.TOTAL_PLAY_TIME

    -- 先读取当前累计值，再加上增量
    serverCloud:BatchGet(userId)
        :Key(cloudKey)
        :Fetch({
            ok = function(scores, iscores)
                local current = 0
                if iscores and iscores[cloudKey] then
                    current = iscores[cloudKey]
                end
                local newTotal = current + deltaSec
                serverCloud:SetInt(userId, cloudKey, newTotal, {
                    ok = function()
                        log:Write(LOG_INFO, string.format(
                            "[Server] PlayTime updated: userId=%s +%ds = %ds",
                            tostring(userId), deltaSec, newTotal))
                    end,
                    error = function(code, reason)
                        log:Write(LOG_ERROR, "[Server] SetInt playTime error: " .. tostring(reason))
                    end,
                })
            end,
            error = function(code, reason)
                log:Write(LOG_ERROR, "[Server] BatchGet playTime error: " .. tostring(reason))
            end,
        })
end

-- ============================================================================
-- 游戏会话管理（多人位置同步）
-- ============================================================================

--- 从游戏会话中移除玩家，通知同会话其他玩家
function RemovePlayerFromSession(connKey)
    local sessionId = connectionSessions_[connKey]
    if not sessionId then return end

    local session = gameSessions_[sessionId]
    connectionSessions_[connKey] = nil
    if not session then return end

    -- 获取离开玩家的 userId
    local leftPlayer = session.players[connKey]
    local leftUserId = leftPlayer and leftPlayer.userId or 0

    -- 从会话中移除
    session.players[connKey] = nil

    -- 通知同会话其他玩家
    if leftUserId ~= 0 then
        local data = VariantMap()
        data["UserId"] = Variant(tostring(leftUserId))
        for otherConnKey, _ in pairs(session.players) do
            local conn = serverConnections_[otherConnKey]
            if conn then
                conn:SendRemoteEvent(EVENTS.PLAYER_LEFT_GAME, true, data)
            end
        end
    end

    -- 空会话删除
    local count = 0
    for _ in pairs(session.players) do count = count + 1 end
    if count == 0 then
        gameSessions_[sessionId] = nil
        log:Write(LOG_INFO, "[Server] Game session " .. sessionId .. " deleted (empty)")
    else
        log:Write(LOG_INFO, "[Server] Player left session " .. sessionId .. ", remaining=" .. count)
    end
end

--- 客户端主动离开游戏会话（返回菜单时调用）
function HandleLeaveGame(eventType, eventData)
    local connection = eventData["Connection"]:GetPtr("Connection")
    local connKey = tostring(connection)
    log:Write(LOG_INFO, "[Server] Client " .. connKey .. " leaving game session")
    RemovePlayerFromSession(connKey)
end

--- 接收客户端位置状态
function HandlePlayerState(eventType, eventData)
    local connection = eventData["Connection"]:GetPtr("Connection")
    local connKey = tostring(connection)

    local sessionId = connectionSessions_[connKey]
    if not sessionId then return end
    local session = gameSessions_[sessionId]
    if not session then return end
    local playerState = session.players[connKey]
    if not playerState then return end

    -- 更新状态
    playerState.pos.x = eventData["PosX"]:GetFloat()
    playerState.pos.y = eventData["PosY"]:GetFloat()
    playerState.pos.z = eventData["PosZ"]:GetFloat()
    playerState.yaw   = eventData["Yaw"]:GetFloat()
    playerState.animKey = eventData["Anim"]:GetString()
    if eventData["HeightCm"] then
        playerState.heightCm = eventData["HeightCm"]:GetInt()
    end
end

--- 服务端 Update：定期广播同步数据
function HandleServerUpdate(eventType, eventData)
    local dt = eventData["TimeStep"]:GetFloat()
    syncTimer_ = syncTimer_ + dt
    if syncTimer_ < SYNC_INTERVAL then return end
    syncTimer_ = 0

    -- 遍历每个游戏会话
    for sessionId, session in pairs(gameSessions_) do
        -- 先序列化全部玩家状态
        local allPlayers = {}
        for connKey, state in pairs(session.players) do
            allPlayers[#allPlayers + 1] = {
                connKey  = connKey,
                userId   = state.userId,
                charId   = state.charId,
                nickname = state.nickname or "???",
                heightCm = state.heightCm or 0,
                order    = state.order or 0,
                x        = state.pos.x,
                y        = state.pos.y,
                z        = state.pos.z,
                yaw      = state.yaw,
                animKey  = state.animKey or "idle",
            }
        end

        -- 构建全部玩家摘要（含自己，用于右上角列表）
        local roster = {}
        for _, p in ipairs(allPlayers) do
            roster[#roster + 1] = {
                userId   = p.userId,
                nickname = p.nickname,
                heightCm = p.heightCm,
                order    = p.order,
            }
        end
        local rosterJson = cjson.encode(roster)

        -- 给每个玩家发送 Roster + 其他玩家位置数据
        for _, selfInfo in ipairs(allPlayers) do
            local conn = serverConnections_[selfInfo.connKey]
            if conn then
                -- 其他玩家位置（2 人以上才有意义）
                local others = {}
                if #allPlayers >= 2 then
                    for _, p in ipairs(allPlayers) do
                        if p.connKey ~= selfInfo.connKey then
                            others[#others + 1] = {
                                userId   = p.userId,
                                charId   = p.charId,
                                order    = p.order,
                                nickname = p.nickname,
                                x        = p.x,
                                y        = p.y,
                                z        = p.z,
                                yaw      = p.yaw,
                                animKey  = p.animKey,
                            }
                        end
                    end
                end

                local data = VariantMap()
                data["Data"]   = Variant(cjson.encode(others))
                data["Roster"] = Variant(rosterJson)
                data["SelfOrder"] = Variant(selfInfo.order or 0)
                data["SelfNickname"] = Variant(selfInfo.nickname or "???")
                conn:SendRemoteEvent(EVENTS.SYNC_PLAYERS, true, data)
            end
        end

        ::continue::
    end
end

return Server
