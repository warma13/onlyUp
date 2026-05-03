-- ============================================================================
-- 集中配置 - 所有游戏参数在此定义
-- ============================================================================

local Settings = {}

-- 版本号
Settings.Version = "1.0.7"

-- 可选角色列表
Settings.Characters = {
    {
        id          = "cat",
        name        = "小猫",
        emoji       = "🐱",
        model       = "Meshes/cat.mdl",
        material    = "Materials/cat_00_tripo_material_07095c79-b20d-4336-be51-9e2b35eb9e23.xml",
        avatar      = "image/cat_avatar_20260501083417.png",
        modelHeight = 0.15,   -- 模型包围盒实际高度（米）
    },
    {
        id          = "dog",
        name        = "小狗",
        emoji       = "🐶",
        model       = "Meshes/dog.mdl",
        material    = "Materials/dog_00_tripo_material_d8d26ef8-272b-4abc-89fa-54861e1ad8a3.xml",
        avatar      = "image/dog_avatar_20260502134709.png",
        modelHeight = 0.35,   -- 模型包围盒实际高度（米）
    },
    {
        id          = "cow",
        name        = "小牛",
        emoji       = "🐮",
        model       = "Meshes/cow.mdl",
        material    = "Materials/cow_00_tripo_material_6ce3901c-7657-4f71-b26e-36622b4cb5bf.xml",
        avatar      = "image/cow_avatar_20260502044925.png",
        modelHeight = 0.25,   -- 模型包围盒实际高度（米）
    },
    {
        id          = "fox",
        name        = "藏狐",
        emoji       = "🦊",
        model       = "Meshes/fox.mdl",
        material    = "Materials/fox_00_tripo_material_0bbe5aa1-7fa9-4ec6-9244-07f6049281ca.xml",
        avatar      = "image/fox_avatar_20260502134751.png",
        modelHeight = 0.6,    -- 模型包围盒实际高度（米）
    },
}

-- 当前选中角色索引（默认猫）
Settings.SelectedCharacterIdx = 1

--- 获取当前选中的角色配置
function Settings.GetSelectedCharacter()
    return Settings.Characters[Settings.SelectedCharacterIdx] or Settings.Characters[1]
end

--- 通过 id 查找角色配置
function Settings.GetCharacterById(id)
    for _, ch in ipairs(Settings.Characters) do
        if ch.id == id then return ch end
    end
    return Settings.Characters[1]
end

-- 角色通用配置
Settings.Player = {
    StartPos = Vector3(0, 2, 0),
    Height = 1.4,
    Radius = 0.35,
    RunSpeed = 0.18,
    JumpSpeed = 8.0,
    AirControlFactor = 0.15,
    AirFriction = 1.5,
    AirSpeedRatio = 0.4,
    MaxHP = 100,
}

-- 相机配置
Settings.Camera = {
    normal = { distance = 5.0, offset = Vector3(0, 1.2, 0), fov = 45.0 },
    transitionSpeed = 8.0,
    farClip = 300.0,
}

-- 渲染优化配置
Settings.Render = {
    -- 地面装饰物的 drawDistance（长椅、路灯、草地等小物件）
    SmallObjectDrawDist  = 80,     -- 小物件（长椅腿、灯臂等）
    MediumObjectDrawDist = 150,    -- 中等物件（树木、路灯、长椅整体）
    LargeObjectDrawDist  = 250,    -- 大物件（地面、喷泉、广场）
    -- 远程玩家距离剔除
    RemotePlayerMaxDist  = 150,    -- 超过此距离隐藏远程玩家模型
}

-- 输入配置
Settings.Input = {
    MouseSensitivity = 0.06,
    PitchMin = -80.0,
    PitchMax = 80.0,
}

-- 动画配置 (uuid 引用)
Settings.Animations = {
    idle    = { uuid = "uuid://AVRXgf0FTGL9zl-Iui9vQLQ_", loop = true,  name = "待机" },
    run     = { uuid = "uuid://CLwWYfIHxVykOtlpDhB_-T2E", loop = true,  name = "奔跑" },

    fall    = { uuid = "uuid://GxWfIQuKceDrX6iquJD71dVT", loop = false, name = "下落" },
    die     = { uuid = "uuid://G7P64V1Im1lVAWD_RXDXgbR5", loop = false, name = "倒地" },
}

-- 地图生成配置（Only Up 风格螺旋攀爬）
Settings.MapGen = {
    PlatformCount   = 300,       -- 安全上限（chunk 模式不再依赖此值）
    ClassicMaxHeight = 5500,     -- 经典模式高度上限（米），到达后生成终点台
    MinHeightGap    = 1.2,       -- 平台最小垂直间距 (m)
    MaxHeightGap    = 2.0,       -- 平台最大垂直间距 (m)
    SpiralRadius    = 10.0,      -- 螺旋基础半径 (m)
    SpiralRadiusVar = 3.0,       -- 半径随机浮动 (m)
    AngleStep       = 40,        -- 每个平台旋转角度 (度)，~9 个平台转一圈
    AngleVar        = 15,        -- 角度随机浮动 (度)
    PlatformMinSize = 3.0,       -- 平台最小宽度 (m)
    PlatformMaxSize = 5.0,       -- 平台最大宽度 (m)
    PlatformHeight  = 0.4,       -- 平台厚度 (m)
    Seed            = 42,        -- 随机种子
}

-- 网络事件
Settings.EVENTS = {
    CLIENT_READY        = "ClientReady",       -- client -> server: 客户端准备好
    SUBMIT_HEIGHT       = "SubmitHeight",       -- client -> server: 提交最高高度
    HEIGHT_ACK          = "HeightAck",          -- server -> client: 高度确认
    REQUEST_LEADERBOARD = "RequestLeaderboard", -- client -> server: 请求排行榜
    LEADERBOARD_DATA    = "LeaderboardData",    -- server -> client: 排行榜数据

    -- 房间系统
    CREATE_ROOM         = "CreateRoom",        -- client -> server: 创建房间
    ROOM_CREATED        = "RoomCreated",       -- server -> client: 房间已创建（含房间码）
    JOIN_ROOM           = "JoinRoom",          -- client -> server: 加入房间
    JOIN_ROOM_RESULT    = "JoinRoomResult",    -- server -> client: 加入结果
    ROOM_STATE_UPDATE   = "RoomStateUpdate",   -- server -> client: 房间状态广播
    LEAVE_ROOM          = "LeaveRoom",         -- client -> server: 离开房间
    CHANGE_CHAR         = "ChangeChar",        -- client -> server: 切换角色
    CHANGE_ROOM_MODE    = "ChangeRoomMode",    -- client -> server: 房主切换游戏模式
    START_ROOM_GAME     = "StartRoomGame",     -- client -> server: 房主开始游戏
    ROOM_GAME_STARTING  = "RoomGameStarting",  -- server -> client: 游戏即将开始

    -- 存档系统
    SAVE_PROGRESS       = "SaveProgress",      -- client -> server: 保存游戏进度
    SAVE_PROGRESS_ACK   = "SaveProgressAck",   -- server -> client: 保存确认
    LOAD_PROGRESS       = "LoadProgress",      -- client -> server: 请求加载存档
    LOAD_PROGRESS_DATA  = "LoadProgressData",  -- server -> client: 返回存档数据

    -- 多人同步
    PLAYER_STATE        = "PlayerState",       -- client -> server: 本地玩家位置/朝向
    SYNC_PLAYERS        = "SyncPlayers",       -- server -> client: 所有其他玩家状态
    PLAYER_LEFT_GAME    = "PlayerLeftGame",    -- server -> client: 某玩家离开游戏
    LEAVE_GAME          = "LeaveGame",         -- client -> server: 主动离开游戏会话

    -- 统计数据
    LOAD_STATS          = "LoadStats",         -- client -> server: 请求加载统计数据
    STATS_DATA          = "StatsData",         -- server -> client: 返回统计数据
    SUBMIT_PLAY_TIME    = "SubmitPlayTime",    -- client -> server: 提交游玩时长增量
}

-- 当前游戏模式（运行时由菜单设置）: "classic" | "endless"
Settings.GameMode = "classic"

-- 无尽模式配置
Settings.Endless = {
    ChunkSize           = 20,       -- 每个 chunk 的平台数
    GenerateAhead       = 60,       -- 玩家上方保持多少米的平台
    CleanupBehind       = 200,      -- 玩家下方多少米以下回收（需大于 farClip，防止下落时看到平台消失）

    -- 难度曲线
    DifficultyRampStart = 50,       -- 难度开始提升的高度 (m)
    DifficultyRampEnd   = 500,      -- 难度达到最大的高度 (m)

    -- 简单阶段间距
    MinGapEasy          = 1.0,
    MaxGapEasy          = 1.8,
    -- 困难阶段间距
    MinGapHard          = 1.2,
    MaxGapHard          = 2.6,

    -- 障碍物参数（困难阶段）
    SpinSpeedMaxHard    = 200,      -- 困难时最大转速 (deg/s)
    SpinIntervalMinHard = 6,        -- 困难时障碍物最小间隔
    SpinIntervalMaxHard = 10,       -- 困难时障碍物最大间隔
    TrampIntervalMinHard = 12,      -- 困难时弹床最小间隔
    TrampIntervalMaxHard = 20,      -- 困难时弹床最大间隔
}

-- 云变量键名
Settings.CloudKeys = {
    HEIGHT          = "max_height",          -- 经典模式最高高度（整数，单位厘米）
    HEIGHT_ENDLESS  = "max_height_endless",  -- 无尽模式最高高度（整数，单位厘米）
    SAVE_CLASSIC    = "save_classic",        -- 经典模式存档（JSON 字符串）
    SAVE_ENDLESS    = "save_endless",        -- 无尽模式存档（JSON 字符串）
    TOTAL_PLAY_TIME = "total_play_time",     -- 累计总游玩时长（整数，单位秒）
}

--- 根据游戏模式获取对应的 cloud key
function Settings.GetCloudKey(mode)
    if (mode or Settings.GameMode) == "endless" then
        return Settings.CloudKeys.HEIGHT_ENDLESS
    end
    return Settings.CloudKeys.HEIGHT
end

--- 根据游戏模式获取存档 cloud key
function Settings.GetSaveCloudKey(mode)
    if (mode or Settings.GameMode) == "endless" then
        return Settings.CloudKeys.SAVE_ENDLESS
    end
    return Settings.CloudKeys.SAVE_CLASSIC
end

return Settings
