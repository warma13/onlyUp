-- ============================================================================
-- ui/HUD.lua - 游戏 HUD（高度显示 + 排行榜 + 设置）
-- ============================================================================

local UI = require("urhox-libs/UI")

local HUD = {}

-- UI 引用
local heightLabel_
local leaderboardModal_
local settingsModal_
local lbListPanel_          -- 排行榜列表容器
local lbMyRankPanel_        -- 排行榜自己的排名条
local lbLoadMoreBtn_        -- 加载更多按钮
local musicSlider_
local sfxSlider_
local sessionTimeLabel_     -- 设置弹窗中的当局时间标签
local playerListPanel_      -- 右上角玩家列表容器
local rosterContainer_      -- 右上角玩家列表外层容器（用于整体隐藏）
local playerRows_ = {}      -- 预创建的玩家行 { panel, rankLabel, nameLabel, heightLabel }
local MAX_ROSTER_ROWS = 8   -- 最大显示行数

-- 排行榜状态
local lbEntries_ = {}       -- 累积的排行榜条目
local lbMyRank_ = { rank = 0, score = 0, nickname = "我" }
local lbNextStart_ = 1      -- 下一页起始（1-based）
local lbLoading_ = false
local LB_PAGE_SIZE = 20
local LB_MAX = 100
local lbCurrentMode_ = "classic"  -- 当前查看的排行榜模式

-- Tab 按钮引用
local tabClassicBtn_
local tabEndlessBtn_

-- 客户端本地高度（厘米），始终可用，不依赖服务器
local localHeightCm_ = 0

-- 按模式记住的最高高度（厘米），跨局保持
local bestHeightCm_ = {
    classic = 0,
    endless = 0,
}

-- 确认返回弹窗引用
local confirmModal_

-- 前向声明（定义在后面，onClick 回调中引用）
local OpenConfirmReturn

-- 弹窗状态
local modalOpen_ = false

-- 当局游戏时间（秒）
local sessionTime_ = 0

-- 累计总游玩时长（秒），跨局累加
local totalPlayTime_ = 0

-- 当前游戏模式
local gameMode_ = "classic"

-- 回调（由 Client.lua 设置）
local requestLeaderboardFn_ = nil
local returnToMenuFn_ = nil

function HUD.SetRequestLeaderboardFn(fn)
    requestLeaderboardFn_ = fn
end

function HUD.SetReturnToMenuFn(fn)
    returnToMenuFn_ = fn
end

--- 设置游戏模式
function HUD.SetMode(mode)
    gameMode_ = mode or "classic"
end

--- 是否有弹窗打开（用于屏蔽游戏输入）
function HUD.IsModalOpen()
    return modalOpen_
end

-- ============================================================================
-- 排行榜弹窗内容构建
-- ============================================================================
local function FormatHeight(cm)
    return string.format("%.2f m", cm / 100)
end

--- 格式化时间（秒 → HH:MM:SS 或 MM:SS）
local function FormatTime(totalSec)
    totalSec = math.floor(totalSec)
    local h = math.floor(totalSec / 3600)
    local m = math.floor((totalSec % 3600) / 60)
    local s = totalSec % 60
    if h > 0 then
        return string.format("%d:%02d:%02d", h, m, s)
    else
        return string.format("%02d:%02d", m, s)
    end
end

local function BuildLbRow(rank, nickname, scoreCm, isMe)
    local bgColor = isMe and { 255, 215, 0, 40 } or { 255, 255, 255, 0 }
    local rankColors = {
        [1] = { 255, 215, 0, 255 },   -- 金
        [2] = { 192, 192, 192, 255 }, -- 银
        [3] = { 205, 127, 50, 255 },  -- 铜
    }
    local rankColor = rankColors[rank] or { 200, 200, 200, 255 }

    return UI.Panel {
        flexDirection = "row",
        alignItems = "center",
        paddingLeft = 12, paddingRight = 12,
        paddingTop = 8, paddingBottom = 8,
        backgroundColor = bgColor,
        borderBottom = 1,
        borderColor = { 255, 255, 255, 20 },
        children = {
            UI.Label {
                text = "#" .. rank,
                fontSize = 14,
                fontWeight = "bold",
                fontColor = rankColor,
                width = 45,
            },
            UI.Label {
                text = nickname ~= "" and nickname or "???",
                fontSize = 14,
                fontColor = { 240, 240, 240, 255 },
                flexGrow = 1,
                flexShrink = 1,
            },
            UI.Label {
                text = FormatHeight(scoreCm),
                fontSize = 14,
                fontWeight = "bold",
                fontColor = { 100, 220, 255, 255 },
                width = 80,
                textAlign = "right",
            },
        },
    }
end

local function RefreshLeaderboardUI()
    if not lbListPanel_ then return end
    lbListPanel_:ClearChildren()

    for _, entry in ipairs(lbEntries_) do
        lbListPanel_:AddChild(BuildLbRow(entry.rank, entry.nickname, entry.score, false))
    end

    -- 加载更多按钮
    local canLoadMore = #lbEntries_ < LB_MAX and lbNextStart_ <= LB_MAX
    if lbLoadMoreBtn_ then
        -- 更新按钮状态
    end
end

local function RefreshMyRank()
    if not lbMyRankPanel_ then return end
    lbMyRankPanel_:ClearChildren()

    -- 显示的高度：优先服务器分数，fallback 到本地高度
    local displayCm = lbMyRank_.score > 0 and lbMyRank_.score or localHeightCm_
    local nickname = lbMyRank_.nickname or "我"

    -- 排名文字
    local rankText = lbMyRank_.rank > 0 and ("#" .. lbMyRank_.rank) or "未上榜"
    local rankColor = lbMyRank_.rank > 0 and { 255, 215, 0, 255 } or { 150, 150, 150, 200 }

    lbMyRankPanel_:AddChild(UI.Panel {
        flexDirection = "row",
        alignItems = "center",
        paddingLeft = 12, paddingRight = 12,
        paddingTop = 10, paddingBottom = 10,
        backgroundColor = { 255, 215, 0, 40 },
        children = {
            UI.Label {
                text = rankText,
                fontSize = 14,
                fontWeight = "bold",
                fontColor = rankColor,
                width = 55,
            },
            UI.Label {
                text = nickname,
                fontSize = 14,
                fontColor = { 255, 255, 200, 255 },
                flexGrow = 1,
                flexShrink = 1,
            },
            UI.Label {
                text = FormatHeight(displayCm),
                fontSize = 14,
                fontWeight = "bold",
                fontColor = { 100, 220, 255, 255 },
                width = 80,
                textAlign = "right",
            },
        },
    })
end

-- ============================================================================
-- 创建排行榜弹窗
-- ============================================================================
--- 更新 Tab 按钮样式（高亮当前选中的 Tab）
local function UpdateTabStyles()
    if not tabClassicBtn_ or not tabEndlessBtn_ then return end
    local activeColor = { 255, 215, 0, 200 }
    local inactiveColor = { 120, 120, 140, 200 }
    local activeBg = { 255, 215, 0, 30 }
    local inactiveBg = { 0, 0, 0, 0 }

    if lbCurrentMode_ == "classic" then
        tabClassicBtn_:SetStyle({ textColor = activeColor, backgroundColor = activeBg, borderBottom = 2, borderColor = activeColor })
        tabEndlessBtn_:SetStyle({ textColor = inactiveColor, backgroundColor = inactiveBg, borderBottom = 0 })
    else
        tabClassicBtn_:SetStyle({ textColor = inactiveColor, backgroundColor = inactiveBg, borderBottom = 0 })
        tabEndlessBtn_:SetStyle({ textColor = activeColor, backgroundColor = activeBg, borderBottom = 2, borderColor = activeColor })
    end
end

--- 切换排行榜 Tab
local function SwitchLeaderboardTab(mode)
    if mode == lbCurrentMode_ and #lbEntries_ > 0 then return end
    lbCurrentMode_ = mode
    lbEntries_ = {}
    lbNextStart_ = 1
    lbLoading_ = true
    lbMyRank_ = { rank = 0, score = 0, nickname = "我" }

    UpdateTabStyles()
    if lbListPanel_ then lbListPanel_:ClearChildren() end
    if lbLoadMoreBtn_ then lbLoadMoreBtn_:SetText("加载中...") end
    RefreshMyRank()

    if requestLeaderboardFn_ then
        requestLeaderboardFn_(1, LB_PAGE_SIZE, lbCurrentMode_)
    end
end

local function CreateLeaderboardModal()
    leaderboardModal_ = UI.Modal {
        title = "🏆 排行榜",
        size = "md",
        closeOnOverlay = true,
        closeOnEscape = true,
        showCloseButton = true,
        onOpen = function()
            modalOpen_ = true
            input.mouseMode = MM_ABSOLUTE
        end,
        onClose = function()
            modalOpen_ = false
            input.mouseMode = MM_RELATIVE
        end,
    }

    -- Tab 切换栏
    tabClassicBtn_ = UI.Button {
        text = "经典",
        fontSize = 14,
        fontWeight = "bold",
        paddingLeft = 16, paddingRight = 16,
        paddingTop = 8, paddingBottom = 8,
        backgroundColor = { 0, 0, 0, 0 },
        hoverBackgroundColor = { 255, 255, 255, 15 },
        borderRadius = 0,
        onClick = function() SwitchLeaderboardTab("classic") end,
    }
    tabEndlessBtn_ = UI.Button {
        text = "无尽",
        fontSize = 14,
        fontWeight = "bold",
        paddingLeft = 16, paddingRight = 16,
        paddingTop = 8, paddingBottom = 8,
        backgroundColor = { 0, 0, 0, 0 },
        hoverBackgroundColor = { 255, 255, 255, 15 },
        borderRadius = 0,
        onClick = function() SwitchLeaderboardTab("endless") end,
    }

    leaderboardModal_:AddContent(UI.Panel {
        flexDirection = "row",
        width = "100%",
        justifyContent = "center",
        gap = 4,
        marginBottom = 8,
        borderBottom = 1,
        borderColor = { 255, 255, 255, 30 },
        children = {
            tabClassicBtn_,
            tabEndlessBtn_,
        },
    })

    -- 列表区域
    lbListPanel_ = UI.Panel {
        width = "100%",
    }

    -- 加载更多
    lbLoadMoreBtn_ = UI.Button {
        text = "加载更多",
        variant = "secondary",
        width = "100%",
        marginTop = 8,
        onClick = function()
            if lbLoading_ then return end
            if lbNextStart_ > LB_MAX then return end
            lbLoading_ = true
            lbLoadMoreBtn_:SetText("加载中...")
            if requestLeaderboardFn_ then
                requestLeaderboardFn_(lbNextStart_, LB_PAGE_SIZE, lbCurrentMode_)
            end
        end,
    }

    -- 底部固定：自己的排名
    lbMyRankPanel_ = UI.Panel {
        width = "100%",
        backgroundColor = { 40, 40, 60, 255 },
        borderTop = 2,
        borderColor = { 255, 215, 0, 100 },
    }
    RefreshMyRank()

    -- 滚动列表区域（排行榜主体）
    leaderboardModal_:AddContent(UI.ScrollView {
        width = "100%",
        flexGrow = 1,
        flexBasis = 0,
        maxHeight = 400,
        children = {
            UI.Panel {
                width = "100%",
                children = {
                    lbListPanel_,
                    lbLoadMoreBtn_,
                },
            },
        },
    })

    -- 底部固定自己的排名（不跟随滚动）
    leaderboardModal_:AddContent(lbMyRankPanel_)

    -- 初始 Tab 高亮
    UpdateTabStyles()
end

-- ============================================================================
-- 创建设置弹窗
-- ============================================================================
local function CreateSettingsModal()
    settingsModal_ = UI.Modal {
        title = "⚙ 设置",
        size = "sm",
        closeOnOverlay = true,
        closeOnEscape = true,
        showCloseButton = true,
        onOpen = function()
            modalOpen_ = true
            input.mouseMode = MM_ABSOLUTE
        end,
        onClose = function()
            modalOpen_ = false
            input.mouseMode = MM_RELATIVE
        end,
    }

    local musicVal = math.floor(audio:GetMasterGain(SOUND_MUSIC) * 100)
    local sfxVal = math.floor(audio:GetMasterGain(SOUND_EFFECT) * 100)

    local musicLabel = UI.Label {
        text = "音乐: " .. musicVal .. "%",
        fontSize = 14,
        fontColor = { 220, 220, 220, 255 },
        marginBottom = 4,
    }

    musicSlider_ = UI.Slider {
        value = musicVal,
        min = 0, max = 100, step = 1,
        width = "100%",
        onChange = function(self, v)
            audio:SetMasterGain(SOUND_MUSIC, v / 100)
            musicLabel:SetText("音乐: " .. math.floor(v) .. "%")
        end,
    }

    local sfxLabel = UI.Label {
        text = "音效: " .. sfxVal .. "%",
        fontSize = 14,
        fontColor = { 220, 220, 220, 255 },
        marginBottom = 4,
    }

    sfxSlider_ = UI.Slider {
        value = sfxVal,
        min = 0, max = 100, step = 1,
        width = "100%",
        onChange = function(self, v)
            audio:SetMasterGain(SOUND_EFFECT, v / 100)
            sfxLabel:SetText("音效: " .. math.floor(v) .. "%")
        end,
    }

    settingsModal_:AddContent(UI.Panel {
        width = "100%",
        gap = 16,
        paddingTop = 8,
        children = {
            -- 音乐
            UI.Panel {
                width = "100%",
                children = { musicLabel, musicSlider_ },
            },
            -- 音效
            UI.Panel {
                width = "100%",
                children = { sfxLabel, sfxSlider_ },
            },
            -- 分割线
            UI.Panel {
                width = "100%",
                height = 1,
                backgroundColor = { 255, 255, 255, 30 },
                marginTop = 8,
            },
            -- 排行榜按钮
            UI.Button {
                text = "🏆 排行榜",
                fontSize = 15,
                width = "100%",
                height = 44,
                backgroundColor = { 255, 215, 0, 60 },
                hoverBackgroundColor = { 255, 215, 0, 100 },
                textColor = { 255, 255, 255, 240 },
                borderRadius = 8,
                marginTop = 4,
                onClick = function()
                    settingsModal_:Close()
                    HUD.OpenLeaderboard()
                end,
            },
            -- 返回主页面（打开确认弹窗）
            UI.Button {
                text = "返回主页面",
                fontSize = 15,
                width = "100%",
                height = 44,
                backgroundColor = { 200, 60, 60, 255 },
                hoverBackgroundColor = { 230, 80, 80, 255 },
                textColor = { 255, 255, 255, 255 },
                borderRadius = 8,
                marginTop = 4,
                onClick = function()
                    settingsModal_:Close()
                    OpenConfirmReturn()
                end,
            },
        },
    })
end

-- ============================================================================
-- 创建确认返回弹窗
-- ============================================================================
local function CreateConfirmModal()
    confirmModal_ = UI.Modal {
        title = "确认退出",
        size = "sm",
        closeOnOverlay = true,
        closeOnEscape = true,
        showCloseButton = true,
        onOpen = function()
            modalOpen_ = true
            input.mouseMode = MM_ABSOLUTE
        end,
        onClose = function()
            modalOpen_ = false
            input.mouseMode = MM_RELATIVE
        end,
    }
end

--- 打开确认返回弹窗（动态构建内容，显示最新高度）
OpenConfirmReturn = function()
    if not confirmModal_ then return end

    -- 每次打开时重建内容，显示最新数据
    confirmModal_:ClearContent()

    local modeName = gameMode_ == "endless" and "无尽" or "经典"
    local curCm = localHeightCm_
    local bestCm = bestHeightCm_[gameMode_] or 0

    -- 另一个模式的最高纪录
    local otherMode = gameMode_ == "endless" and "classic" or "endless"
    local otherName = gameMode_ == "endless" and "经典" or "无尽"
    local otherBest = bestHeightCm_[otherMode] or 0

    confirmModal_:AddContent(UI.Panel {
        width = "100%",
        gap = 12,
        paddingTop = 4,
        children = {
            -- 当前模式信息
            UI.Label {
                text = "当前模式: " .. modeName,
                fontSize = 15,
                fontColor = { 220, 220, 220, 255 },
            },
            UI.Label {
                text = "本局高度: " .. FormatHeight(curCm),
                fontSize = 15,
                fontWeight = "bold",
                fontColor = { 100, 220, 255, 255 },
            },
            -- 分割线
            UI.Panel {
                width = "100%",
                height = 1,
                backgroundColor = { 255, 255, 255, 30 },
            },
            -- 两种模式最高纪录
            UI.Panel {
                width = "100%",
                gap = 6,
                children = {
                    UI.Panel {
                        flexDirection = "row",
                        justifyContent = "space-between",
                        width = "100%",
                        children = {
                            UI.Label {
                                text = "经典最高",
                                fontSize = 13,
                                fontColor = { 180, 180, 180, 255 },
                            },
                            UI.Label {
                                text = FormatHeight(bestHeightCm_.classic),
                                fontSize = 13,
                                fontWeight = "bold",
                                fontColor = { 255, 215, 0, 255 },
                            },
                        },
                    },
                    UI.Panel {
                        flexDirection = "row",
                        justifyContent = "space-between",
                        width = "100%",
                        children = {
                            UI.Label {
                                text = "无尽最高",
                                fontSize = 13,
                                fontColor = { 180, 180, 180, 255 },
                            },
                            UI.Label {
                                text = FormatHeight(bestHeightCm_.endless),
                                fontSize = 13,
                                fontWeight = "bold",
                                fontColor = { 255, 215, 0, 255 },
                            },
                        },
                    },
                },
            },
            -- 分割线
            UI.Panel {
                width = "100%",
                height = 1,
                backgroundColor = { 255, 255, 255, 30 },
            },
            -- 提示
            UI.Label {
                text = "确定要退出返回主界面吗？",
                fontSize = 14,
                fontColor = { 255, 200, 200, 220 },
                textAlign = "center",
                width = "100%",
            },
            -- 按钮行
            UI.Panel {
                flexDirection = "row",
                width = "100%",
                gap = 12,
                marginTop = 4,
                children = {
                    UI.Button {
                        text = "继续游戏",
                        fontSize = 14,
                        flexGrow = 1,
                        height = 40,
                        backgroundColor = { 80, 80, 100, 255 },
                        hoverBackgroundColor = { 100, 100, 130, 255 },
                        textColor = { 255, 255, 255, 255 },
                        borderRadius = 8,
                        onClick = function()
                            confirmModal_:Close()
                        end,
                    },
                    UI.Button {
                        text = "确认退出",
                        fontSize = 14,
                        flexGrow = 1,
                        height = 40,
                        backgroundColor = { 200, 60, 60, 255 },
                        hoverBackgroundColor = { 230, 80, 80, 255 },
                        textColor = { 255, 255, 255, 255 },
                        borderRadius = 8,
                        onClick = function()
                            confirmModal_:Close()
                            if returnToMenuFn_ then
                                returnToMenuFn_()
                            end
                        end,
                    },
                },
            },
        },
    })

    confirmModal_:Open()
end

-- ============================================================================
-- 初始化 HUD
-- ============================================================================
function HUD.Create()
    UI.Init({
        fonts = {
            { family = "sans", weights = {
                normal = "Fonts/MiSans-Regular.ttf",
            } }
        },
        scale = UI.Scale.DESIGN_RESOLUTION(1280, 720),
    })

    heightLabel_ = UI.Label {
        id = "height_value",
        text = "0.00 m",
        fontSize = 32,
        fontWeight = "bold",
        fontColor = { 255, 255, 255, 240 },
        textAlign = "center",
    }

    -- 当局时间标签（显示在设置按钮旁边）
    sessionTimeLabel_ = UI.Label {
        text = "00:00",
        fontSize = 14,
        fontWeight = "bold",
        fontColor = { 180, 220, 255, 220 },
    }

    -- 右上角玩家列表（预创建固定行数，避免 ClearChildren 闪烁）
    playerListPanel_ = UI.Panel {
        id = "player_list_inner",
        width = "100%",
        gap = 2,
    }
    playerRows_ = {}
    for i = 1, MAX_ROSTER_ROWS do
        local rankLbl = UI.Label {
            text = "",
            fontSize = 11,
            fontWeight = "bold",
            fontColor = { 200, 200, 200, 200 },
            width = 20,
        }
        local nameLbl = UI.Label {
            text = "",
            fontSize = 11,
            fontColor = { 220, 220, 220, 220 },
            flexGrow = 1,
            flexShrink = 1,
        }
        local heightLbl = UI.Label {
            text = "",
            fontSize = 11,
            fontWeight = "bold",
            fontColor = { 150, 210, 240, 200 },
            flexShrink = 0,
            textAlign = "right",
        }
        local rowPanel = UI.Panel {
            flexDirection = "row",
            width = "100%",
            alignItems = "center",
            paddingTop = 3, paddingBottom = 3,
            backgroundColor = { 0, 0, 0, 0 },
            borderRadius = 4,
            children = { rankLbl, nameLbl, heightLbl },
        }
        rowPanel:SetVisible(false)  -- 初始隐藏
        playerListPanel_:AddChild(rowPanel)
        playerRows_[i] = {
            panel = rowPanel,
            rankLabel = rankLbl,
            nameLabel = nameLbl,
            heightLabel = heightLbl,
            visible = false,
        }
    end

    -- 右上角玩家列表外层容器（初始隐藏，多人时显示）
    rosterContainer_ = UI.Panel {
        id = "top_right",
        position = "absolute",
        top = 16, right = 12,
        width = 220,
        backgroundColor = { 0, 0, 0, 100 },
        borderRadius = 8,
        paddingTop = 6, paddingBottom = 6,
        paddingLeft = 8, paddingRight = 8,
        pointerEvents = "box-none",
        children = {
            -- 标题行
            UI.Panel {
                flexDirection = "row",
                width = "100%",
                paddingBottom = 4,
                borderBottom = 1,
                borderColor = { 255, 255, 255, 30 },
                marginBottom = 4,
                children = {
                    UI.Label {
                        text = "#",
                        fontSize = 11,
                        fontWeight = "bold",
                        fontColor = { 200, 200, 200, 180 },
                        width = 20,
                    },
                    UI.Label {
                        text = "玩家",
                        fontSize = 11,
                        fontWeight = "bold",
                        fontColor = { 200, 200, 200, 180 },
                        flexGrow = 1,
                        flexShrink = 1,
                    },
                    UI.Label {
                        text = "高度",
                        fontSize = 11,
                        fontWeight = "bold",
                        fontColor = { 200, 200, 200, 180 },
                        flexShrink = 0,
                        textAlign = "right",
                    },
                },
            },
            -- 玩家行列表
            playerListPanel_,
        },
    }

    local root = UI.Panel {
        id = "hud_root",
        width = "100%",
        height = "100%",
        pointerEvents = "box-none",
        children = {
            -- ======== 顶部居中：高度数字 ========
            UI.Panel {
                id = "top_center",
                position = "absolute",
                top = 20, left = 0, right = 0,
                alignItems = "center",
                pointerEvents = "box-none",
                children = {
                    heightLabel_,
                },
            },

            -- ======== 左上角：设置按钮 + 当局时间 ========
            UI.Panel {
                id = "top_left",
                position = "absolute",
                top = 20, left = 16,
                flexDirection = "row",
                alignItems = "center",
                gap = 8,
                children = {
                    UI.Button {
                        text = "⚙",
                        fontSize = 22,
                        width = 40, height = 40,
                        backgroundColor = { 0, 0, 0, 80 },
                        hoverBackgroundColor = { 0, 0, 0, 140 },
                        textColor = { 255, 255, 255, 200 },
                        borderRadius = 20,
                        onClick = function()
                            HUD.OpenSettings()
                        end,
                    },
                    sessionTimeLabel_,
                },
            },

            -- ======== 右上角：玩家列表 ========
            rosterContainer_,

            -- ======== 底部操作提示 ========
            UI.Panel {
                id = "hints_area",
                position = "absolute",
                bottom = 16, left = 0, right = 0,
                justifyContent = "center",
                alignItems = "center",
                pointerEvents = "box-none",
                children = {
                    UI.Label {
                        text = "WASD:移动 | Space:跳跃",
                        fontSize = 12,
                        fontColor = { 255, 255, 200, 180 },
                        textAlign = "center",
                    },
                },
            },
        },
    }

    UI.SetRoot(root)

    -- 初始隐藏右上角玩家列表（单人时不显示）
    if rosterContainer_ then
        rosterContainer_:SetVisible(false)
    end

    -- 创建弹窗（挂载到 UI 系统，初始不可见）
    CreateLeaderboardModal()
    CreateSettingsModal()
    CreateConfirmModal()
end

-- ============================================================================
-- 公共接口
-- ============================================================================

function HUD.SetBaseHeight(y)
    HUD.baseY_ = y
end

function HUD.SetHeight(y)
    if heightLabel_ then
        local h = y - (HUD.baseY_ or 0)
        if h < 0 then h = 0 end
        heightLabel_:SetText(string.format("%.2f m", h))
        -- 同步本地高度（厘米），用于排行榜中显示自己的成绩
        local cm = math.floor(h * 100)
        if cm > localHeightCm_ then
            localHeightCm_ = cm
        end
        -- 更新当前模式的最高高度
        local mode = gameMode_ or "classic"
        if cm > (bestHeightCm_[mode] or 0) then
            bestHeightCm_[mode] = cm
        end
    end
end

--- 累加当局游戏时间（每帧调用，传入 dt），并更新 HUD 标签
function HUD.AddTime(dt)
    sessionTime_ = sessionTime_ + dt
    totalPlayTime_ = totalPlayTime_ + dt
    -- 每帧更新时间标签（FormatTime 内部 floor，显示自然不会每帧变化）
    if sessionTimeLabel_ then
        local txt = FormatTime(sessionTime_)
        if sessionTimeLabel_.prevText ~= txt then
            sessionTimeLabel_:SetText(txt)
            sessionTimeLabel_.prevText = txt
        end
    end
end

--- 获取当局游戏时间（秒）
function HUD.GetSessionTime()
    return sessionTime_
end

--- 恢复当局游戏时间（从存档）
function HUD.RestoreTime(sec)
    sessionTime_ = sec or 0
end

--- 获取指定模式的最高高度（厘米）
function HUD.GetBestHeight(mode)
    return bestHeightCm_[mode or gameMode_] or 0
end

--- 获取累计总游玩时长（秒）
function HUD.GetTotalPlayTime()
    return totalPlayTime_
end

--- 获取菜单统计信息（总时长 + 各模式最高高度）
function HUD.GetStats()
    return {
        totalPlayTime = totalPlayTime_,
        bestClassicCm = bestHeightCm_.classic or 0,
        bestEndlessCm = bestHeightCm_.endless or 0,
    }
end

--- 从存档恢复最高高度记录
---@param heights table { classic = cm, endless = cm }
function HUD.RestoreBestHeights(heights)
    if not heights then return end
    for mode, cm in pairs(heights) do
        if cm > (bestHeightCm_[mode] or 0) then
            bestHeightCm_[mode] = cm
        end
    end
end

--- 打开排行榜
function HUD.OpenLeaderboard()
    -- 默认选中当前游戏模式的 Tab
    lbCurrentMode_ = gameMode_
    lbEntries_ = {}
    lbNextStart_ = 1
    lbLoading_ = true
    lbMyRank_ = { rank = 0, score = 0, nickname = "我" }

    if lbListPanel_ then lbListPanel_:ClearChildren() end
    if lbLoadMoreBtn_ then lbLoadMoreBtn_:SetText("加载中...") end
    UpdateTabStyles()
    RefreshMyRank()

    leaderboardModal_:Open()

    -- 请求第一页
    if requestLeaderboardFn_ then
        requestLeaderboardFn_(1, LB_PAGE_SIZE, lbCurrentMode_)
    end
end

--- 打开设置
function HUD.OpenSettings()
    settingsModal_:Open()
end

--- 接收排行榜数据（由 Client.lua 调用）
function HUD.OnLeaderboardData(list, startIdx, count)
    lbLoading_ = false

    for _, entry in ipairs(list) do
        lbEntries_[#lbEntries_ + 1] = entry
    end

    lbNextStart_ = (startIdx or 1) + #list

    -- 刷新列表
    RefreshLeaderboardUI()

    -- 更新加载更多按钮
    if lbLoadMoreBtn_ then
        if #list < LB_PAGE_SIZE or lbNextStart_ > LB_MAX then
            lbLoadMoreBtn_:SetText("没有更多了")
        else
            lbLoadMoreBtn_:SetText("加载更多")
        end
    end
end

--- 接收自己的排名数据（由 Client.lua 调用）
function HUD.OnMyRankData(rank, score, nickname)
    lbMyRank_ = { rank = rank, score = score, nickname = nickname or "我" }
    RefreshMyRank()
end

--- 更新右上角玩家列表（由 Client.lua 在收到 SyncPlayers 时调用）
--- 就地更新预创建行的文本和颜色，避免 ClearChildren 导致的闪烁
---@param roster table[] { userId, nickname, heightCm, order }
---@param myUserId string|nil 本地玩家 userId
function HUD.UpdatePlayerRoster(roster, myUserId)
    if not playerListPanel_ or #playerRows_ == 0 then return end

    -- 只有自己一人时隐藏整个面板
    if #roster <= 1 then
        if rosterContainer_ and rosterContainer_:IsVisible() then
            rosterContainer_:SetVisible(false)
        end
        return
    end
    if rosterContainer_ and not rosterContainer_:IsVisible() then
        rosterContainer_:SetVisible(true)
    end

    -- 按房间加入顺序排序（order 字段）
    table.sort(roster, function(a, b)
        return (a.order or 0) < (b.order or 0)
    end)

    local count = math.min(#roster, MAX_ROSTER_ROWS)

    -- 更新有数据的行（就地修改文本，仅在变化时更新样式）
    for i = 1, count do
        local p = roster[i]
        local row = playerRows_[i]
        local isMe = myUserId and (tostring(p.userId) == tostring(myUserId))

        local nickname = (p.nickname and #p.nickname > 0) and p.nickname or "???"
        if #nickname > 12 then
            nickname = nickname:sub(1, 12) .. ".."
        end

        local orderStr = tostring(p.order or i)
        local heightStr = FormatHeight(p.heightCm or 0)

        -- 仅在文本变化时更新（减少重绘）
        if row.rankLabel.prevText ~= orderStr then
            row.rankLabel:SetText(orderStr)
            row.rankLabel.prevText = orderStr
        end
        if row.nameLabel.prevText ~= nickname then
            row.nameLabel:SetText(nickname)
            row.nameLabel.prevText = nickname
        end
        if row.heightLabel.prevText ~= heightStr then
            row.heightLabel:SetText(heightStr)
            row.heightLabel.prevText = heightStr
        end

        -- 仅在 isMe 状态变化时更新颜色
        if row.prevIsMe ~= isMe then
            row.prevIsMe = isMe
            local rankColor = isMe and { 255, 215, 0, 255 } or { 200, 200, 200, 200 }
            local nameColor = isMe and { 255, 255, 200, 255 } or { 220, 220, 220, 220 }
            local heightColor = isMe and { 100, 220, 255, 255 } or { 150, 210, 240, 200 }
            local bgColor = isMe and { 255, 215, 0, 25 } or { 0, 0, 0, 0 }
            row.rankLabel:SetStyle({ textColor = rankColor })
            row.nameLabel:SetStyle({ textColor = nameColor })
            row.heightLabel:SetStyle({ textColor = heightColor })
            row.panel:SetStyle({ backgroundColor = bgColor })
        end

        -- 显示行（仅在隐藏时切换）
        if not row.visible then
            row.panel:SetVisible(true)
            row.visible = true
        end
    end

    -- 隐藏多余的行
    for i = count + 1, MAX_ROSTER_ROWS do
        if playerRows_[i].visible then
            playerRows_[i].panel:SetVisible(false)
            playerRows_[i].visible = false
        end
    end
end

--- 关闭时清理
function HUD.Shutdown()
    heightLabel_ = nil
    playerListPanel_ = nil
    rosterContainer_ = nil
    playerRows_ = {}
    leaderboardModal_ = nil
    settingsModal_ = nil
    confirmModal_ = nil
    lbListPanel_ = nil
    lbMyRankPanel_ = nil
    lbLoadMoreBtn_ = nil
    tabClassicBtn_ = nil
    tabEndlessBtn_ = nil
    lbEntries_ = {}
    lbCurrentMode_ = "classic"
    localHeightCm_ = 0
    sessionTime_ = 0
    sessionTimeLabel_ = nil
    modalOpen_ = false
    gameMode_ = "classic"
    -- 注意：bestHeightCm_ 不重置，跨局保持最高纪录
    UI.Shutdown()
end

return HUD
