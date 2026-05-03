-- ============================================================================
-- ui/StartMenu.lua - 游戏开始菜单
-- ============================================================================

local UI = require("urhox-libs/UI")
local Settings = require("config.Settings")

local StartMenu = {}

local root_
local joinModal_
local charCards_ = {}  -- [idx] = { panel, border }

--- 创建开始菜单
---@param callbacks table { onStartGame: function, onCreateRoom: function, onJoinRoom: function(code) }
function StartMenu.Create(callbacks)
    callbacks = callbacks or {}

    UI.Init({
        fonts = {
            { family = "sans", weights = {
                normal = "Fonts/MiSans-Regular.ttf",
            } }
        },
        scale = UI.Scale.DESIGN_RESOLUTION(1280, 720),
    })

    -- 统计信息
    local stats = callbacks.stats or {}
    local totalSec = stats.totalPlayTime or 0
    local bestClassicM = (stats.bestClassicCm or 0) / 100
    local bestEndlessM = (stats.bestEndlessCm or 0) / 100

    local function fmtTime(sec)
        local s = math.floor(sec)
        if s < 60 then return s .. "秒" end
        local m = math.floor(s / 60)
        local rs = s % 60
        if m < 60 then return string.format("%d分%02d秒", m, rs) end
        local h = math.floor(m / 60)
        local rm = m % 60
        return string.format("%d时%02d分", h, rm)
    end

    local function fmtHeight(m)
        if m < 1 then return string.format("%.0fcm", m * 100) end
        return string.format("%.1fm", m)
    end

    local hasStats = (totalSec > 0 or bestClassicM > 0 or bestEndlessM > 0)

    root_ = UI.Panel {
        id = "start_menu_root",
        width = "100%",
        height = "100%",
        justifyContent = "center",
        alignItems = "center",
        backgroundImage = "image/main_menu_bg_20260502052208.png",
        backgroundFit = "cover",
        children = {
            -- 半透明遮罩层，让文字更清晰
            UI.Panel {
                position = "absolute",
                top = 0, left = 0, right = 0, bottom = 0,
                backgroundColor = { 0, 0, 0, 120 },
            },

            -- ======== 左上角统计信息 ========
            (function()
                if not hasStats then return UI.Panel { width = 0, height = 0 } end
                local items = {
                    UI.Label {
                        text = "游玩 " .. fmtTime(totalSec),
                        fontSize = 13,
                        fontColor = { 200, 220, 240, 220 },
                    },
                }
                if bestClassicM > 0 then
                    items[#items + 1] = UI.Label {
                        text = "经典最高 " .. fmtHeight(bestClassicM),
                        fontSize = 13,
                        fontColor = { 100, 220, 130, 220 },
                        marginTop = 3,
                    }
                end
                if bestEndlessM > 0 then
                    items[#items + 1] = UI.Label {
                        text = "无尽最高 " .. fmtHeight(bestEndlessM),
                        fontSize = 13,
                        fontColor = { 200, 140, 255, 220 },
                        marginTop = 3,
                    }
                end
                return UI.Panel {
                    position = "absolute",
                    top = 16, left = 16,
                    backgroundColor = { 0, 0, 0, 140 },
                    borderRadius = 10,
                    paddingTop = 8, paddingBottom = 8, paddingLeft = 12, paddingRight = 12,
                    children = items,
                }
            end)(),
            -- ======== 标题区域 ========
            UI.Panel {
                alignItems = "center",
                marginBottom = 16,
                children = {
                    UI.Label {
                        text = "攀爬动物",
                        fontSize = 42,
                        fontWeight = "bold",
                        fontColor = { 255, 215, 0, 255 },
                        textAlign = "center",
                        marginBottom = 8,
                    },
                    UI.Label {
                        text = "向上攀爬，挑战极限！",
                        fontSize = 16,
                        fontColor = { 180, 200, 220, 180 },
                        textAlign = "center",
                    },
                },
            },

            -- ======== 角色选择区域 ========
            UI.Panel {
                alignItems = "center",
                marginTop = 24,
                children = {
                    UI.Label {
                        text = "选择角色",
                        fontSize = 15,
                        fontColor = { 160, 170, 190, 200 },
                        textAlign = "center",
                        marginBottom = 10,
                    },
                    UI.Panel {
                        flexDirection = "row",
                        gap = 16,
                        justifyContent = "center",
                        children = (function()
                            local cards = {}
                            for idx, ch in ipairs(Settings.Characters) do
                                local isSelected = (idx == Settings.SelectedCharacterIdx)
                                local card = UI.Panel {
                                    width = 90,
                                    height = 110,
                                    alignItems = "center",
                                    justifyContent = "center",
                                    backgroundColor = isSelected and { 40, 60, 120, 255 } or { 30, 35, 55, 200 },
                                    borderWidth = isSelected and 3 or 1,
                                    borderColor = isSelected and { 100, 180, 255, 255 } or { 60, 70, 100, 80 },
                                    borderRadius = 14,
                                    cursor = "pointer",
                                    onClick = function()
                                        Settings.SelectedCharacterIdx = idx
                                        -- 更新所有卡片样式
                                        for i, c in pairs(charCards_) do
                                            local sel = (i == idx)
                                            c.panel:SetStyle({
                                                backgroundColor = sel and { 40, 60, 120, 255 } or { 30, 35, 55, 200 },
                                                borderWidth = sel and 3 or 1,
                                                borderColor = sel and { 100, 180, 255, 255 } or { 60, 70, 100, 80 },
                                            })
                                        end
                                    end,
                                    children = {
                                        UI.Panel {
                                            width = 60,
                                            height = 60,
                                            shape = "circle",
                                            backgroundImage = ch.avatar,
                                            backgroundFit = "cover",
                                        },
                                        UI.Label {
                                            text = ch.name,
                                            fontSize = 14,
                                            fontColor = { 220, 230, 240, 255 },
                                            textAlign = "center",
                                            marginTop = 6,
                                        },
                                    },
                                }
                                charCards_[idx] = { panel = card }
                                cards[#cards + 1] = card
                            end
                            return cards
                        end)(),
                    },
                },
            },

            -- ======== 按钮区域 ========
            (function()
                local buttonChildren = {}
                local saves = callbacks.saves or {}

                -- 继续游戏按钮（有存档时显示，横排两列）
                local continueButtons = {}
                for _, mode in ipairs({"classic", "endless"}) do
                    local info = saves[mode]
                    if info and callbacks.onContinueGame then
                        local modeName = mode == "endless" and "无尽" or "经典"
                        local heightStr
                        if info.height >= 1 then
                            heightStr = string.format("%.1fm", info.height)
                        else
                            heightStr = string.format("%.0fcm", info.height * 100)
                        end
                        continueButtons[#continueButtons + 1] = UI.Button {
                            text = "继续" .. modeName .. " " .. info.characterEmoji .. " " .. heightStr,
                            fontSize = 15,
                            fontWeight = "bold",
                            width = 160,
                            height = 50,
                            backgroundColor = { 255, 165, 0, 230 },
                            hoverBackgroundColor = { 255, 190, 50, 255 },
                            textColor = { 255, 255, 255, 255 },
                            borderRadius = 25,
                            onClick = function()
                                callbacks.onContinueGame(mode)
                            end,
                        }
                    end
                end
                if #continueButtons > 0 then
                    buttonChildren[#buttonChildren + 1] = UI.Panel {
                        flexDirection = "row",
                        gap = 16,
                        justifyContent = "center",
                        marginBottom = 8,
                        children = continueButtons,
                    }
                end

                -- 经典模式 & 无尽模式（新游戏）
                buttonChildren[#buttonChildren + 1] = UI.Panel {
                    flexDirection = "row",
                    gap = 16,
                    children = {
                        UI.Button {
                            text = (saves.classic) and "新经典" or "经典模式",
                            fontSize = 20,
                            fontWeight = "bold",
                            width = 160,
                            height = 56,
                            backgroundColor = { 50, 180, 80, 255 },
                            hoverBackgroundColor = { 60, 210, 95, 255 },
                            textColor = { 255, 255, 255, 255 },
                            borderRadius = 28,
                            onClick = function()
                                if callbacks.onStartGame then
                                    callbacks.onStartGame("classic")
                                end
                            end,
                        },
                        UI.Button {
                            text = (saves.endless) and "新无尽" or "无尽模式",
                            fontSize = 20,
                            fontWeight = "bold",
                            width = 160,
                            height = 56,
                            backgroundColor = { 180, 80, 220, 255 },
                            hoverBackgroundColor = { 200, 100, 240, 255 },
                            textColor = { 255, 255, 255, 255 },
                            borderRadius = 28,
                            onClick = function()
                                if callbacks.onStartGame then
                                    callbacks.onStartGame("endless")
                                end
                            end,
                        },
                    },
                }

                -- 开房间（仅多人模式显示）
                if callbacks.onCreateRoom then
                    buttonChildren[#buttonChildren + 1] = UI.Button {
                        text = "开房间",
                        fontSize = 20,
                        fontWeight = "bold",
                        width = 220,
                        height = 56,
                        backgroundColor = { 60, 120, 220, 255 },
                        hoverBackgroundColor = { 80, 145, 245, 255 },
                        textColor = { 255, 255, 255, 255 },
                        borderRadius = 28,
                        onClick = function()
                            callbacks.onCreateRoom()
                        end,
                    }
                end

                -- 加入房间（仅多人模式显示）
                if callbacks.onJoinRoom then
                    buttonChildren[#buttonChildren + 1] = UI.Button {
                        text = "加入房间",
                        fontSize = 20,
                        fontWeight = "bold",
                        width = 220,
                        height = 56,
                        backgroundColor = { 220, 140, 40, 255 },
                        hoverBackgroundColor = { 240, 165, 55, 255 },
                        textColor = { 255, 255, 255, 255 },
                        borderRadius = 28,
                        onClick = function()
                            if joinModal_ then
                                joinModal_:Open()
                            end
                        end,
                    }
                end

                return UI.Panel {
                    alignItems = "center",
                    gap = 16,
                    marginTop = 24,
                    children = buttonChildren,
                }
            end)(),

            -- ======== 底部版本号 ========
            UI.Panel {
                position = "absolute",
                bottom = 20, left = 0, right = 0,
                alignItems = "center",
                children = {
                    UI.Label {
                        text = "v0.3.0",
                        fontSize = 12,
                        fontColor = { 120, 130, 150, 150 },
                    },
                },
            },
        },
    }

    UI.SetRoot(root_)

    -- ======== 加入房间弹窗 ========
    local roomCodeValue_ = ""

    joinModal_ = UI.Modal {
        title = "加入房间",
        size = "sm",
        closeOnOverlay = true,
        closeOnEscape = true,
        showCloseButton = true,
    }

    joinModal_:AddContent(UI.Panel {
        width = "100%",
        gap = 16,
        alignItems = "center",
        children = {
            UI.Label {
                text = "请输入4位房间号",
                fontSize = 16,
                fontColor = { 200, 210, 220, 255 },
                textAlign = "center",
            },
            UI.TextField {
                placeholder = "房间号",
                maxLength = 4,
                fontSize = 28,
                width = 180,
                textAlign = "center",
                onChange = function(self, v)
                    roomCodeValue_ = v
                end,
                onSubmit = function(self, v)
                    if #v >= 4 then
                        joinModal_:Close()
                        if callbacks.onJoinRoom then
                            callbacks.onJoinRoom(v)
                        end
                    end
                end,
            },
        },
    })

    joinModal_:SetFooter(UI.Panel {
        flexDirection = "row",
        justifyContent = "flex-end",
        gap = 8,
        children = {
            UI.Button {
                text = "取消",
                onClick = function()
                    joinModal_:Close()
                end,
            },
            UI.Button {
                text = "加入",
                variant = "primary",
                onClick = function()
                    if #roomCodeValue_ >= 4 then
                        joinModal_:Close()
                        if callbacks.onJoinRoom then
                            callbacks.onJoinRoom(roomCodeValue_)
                        end
                    end
                end,
            },
        },
    })
end

--- 销毁开始菜单
function StartMenu.Destroy()
    joinModal_ = nil
    charCards_ = {}
    root_ = nil
    UI.Shutdown()
end

return StartMenu
