-- ============================================================================
-- game/ThemedObjects.lua  —  Climber Animal 风格主题平台物品
-- 全部由 Box / Sphere / Cylinder 多边体拼接 + PBR 材质
-- ============================================================================

local ThemedObjects = {}

-- ============================================================================
-- 材质缓存
-- ============================================================================
local matCache = {}

--- 创建 PBR 无贴图材质（自动缓存）
local function pbr(r, g, b, rough, metal)
    local key = string.format("%.2f_%.2f_%.2f_%.1f_%.1f", r, g, b, rough or 0.7, metal or 0.0)
    if matCache[key] then return matCache[key] end
    local mat = Material:new()
    mat:SetTechnique(0, cache:GetResource("Technique", "Techniques/PBR/PBRNoTexture.xml"))
    mat:SetShaderParameter("MatDiffColor", Color(r, g, b))
    mat:SetShaderParameter("Roughness", Variant(rough or 0.7))
    mat:SetShaderParameter("Metallic", Variant(metal or 0.0))
    matCache[key] = mat
    return mat
end

-- 预定义色板
local C = {}
local function initColors()
    -- 木材
    C.wood       = pbr(0.55, 0.35, 0.20, 0.8)
    C.wood_light = pbr(0.72, 0.52, 0.32, 0.8)
    C.wood_dark  = pbr(0.32, 0.18, 0.08, 0.8)
    -- 布料
    C.fab_red    = pbr(0.75, 0.18, 0.12, 0.9)
    C.fab_blue   = pbr(0.15, 0.30, 0.70, 0.9)
    C.fab_beige  = pbr(0.82, 0.72, 0.55, 0.9)
    C.fab_green  = pbr(0.20, 0.58, 0.28, 0.9)
    C.fab_purple = pbr(0.50, 0.18, 0.60, 0.9)
    C.fab_yellow = pbr(0.90, 0.78, 0.20, 0.9)
    -- 皮革
    C.leather    = pbr(0.40, 0.22, 0.10, 0.55)
    -- 金属
    C.metal      = pbr(0.72, 0.72, 0.72, 0.3, 0.8)
    C.metal_dark = pbr(0.30, 0.30, 0.35, 0.4, 0.7)
    C.chrome     = pbr(0.85, 0.85, 0.88, 0.15, 0.9)
    -- 台球呢
    C.felt_green = pbr(0.08, 0.42, 0.15, 0.95)
    -- 厨房
    C.white      = pbr(0.92, 0.92, 0.92, 0.4)
    C.tile_white = pbr(0.88, 0.90, 0.92, 0.3)
    -- 通用
    C.black      = pbr(0.08, 0.08, 0.08, 0.5)
    C.gray       = pbr(0.50, 0.50, 0.50, 0.6)
    C.orange     = pbr(0.92, 0.48, 0.08, 0.8)
    C.red        = pbr(0.85, 0.10, 0.10, 0.7)
    C.blue       = pbr(0.10, 0.25, 0.85, 0.7)
    C.yellow     = pbr(0.92, 0.82, 0.15, 0.7)
    C.pink       = pbr(0.92, 0.42, 0.55, 0.8)
    C.cyan       = pbr(0.10, 0.72, 0.72, 0.7)
    C.stone      = pbr(0.52, 0.48, 0.44, 0.85)
    C.concrete   = pbr(0.62, 0.60, 0.58, 0.9)
    -- 浴室
    C.porcelain  = pbr(0.95, 0.95, 0.96, 0.2, 0.1)
    C.tile_blue  = pbr(0.55, 0.75, 0.88, 0.3)
    C.towel      = pbr(0.40, 0.70, 0.85, 0.95)
    -- 花园
    C.soil       = pbr(0.30, 0.20, 0.10, 0.95)
    C.leaf       = pbr(0.18, 0.55, 0.15, 0.9)
    C.flower_r   = pbr(0.90, 0.20, 0.25, 0.85)
    C.flower_y   = pbr(0.95, 0.85, 0.15, 0.85)
    C.terracotta = pbr(0.72, 0.38, 0.22, 0.8)
    -- 游乐场
    C.plastic_r  = pbr(0.85, 0.15, 0.10, 0.6)
    C.plastic_b  = pbr(0.10, 0.40, 0.85, 0.6)
    C.plastic_y  = pbr(0.95, 0.82, 0.10, 0.6)
    C.plastic_g  = pbr(0.15, 0.72, 0.25, 0.6)
    C.sand       = pbr(0.88, 0.80, 0.60, 0.95)
    -- 工地
    C.rust       = pbr(0.60, 0.30, 0.12, 0.85, 0.4)
    C.warn_y     = pbr(0.95, 0.80, 0.05, 0.7)
    C.cement     = pbr(0.68, 0.65, 0.60, 0.95)
    C.brick      = pbr(0.65, 0.28, 0.18, 0.9)
    -- 糖果
    C.candy_p    = pbr(0.90, 0.45, 0.70, 0.5)
    C.candy_m    = pbr(0.55, 0.85, 0.65, 0.5)
    C.cream      = pbr(0.98, 0.95, 0.85, 0.6)
    C.choco      = pbr(0.35, 0.18, 0.08, 0.7)
    C.cherry     = pbr(0.80, 0.10, 0.15, 0.4)
    C.wafer      = pbr(0.85, 0.70, 0.45, 0.8)
    -- 圣诞
    C.pine       = pbr(0.10, 0.35, 0.12, 0.85)
    C.xmas_red   = pbr(0.80, 0.10, 0.10, 0.7)
    C.xmas_gold  = pbr(0.85, 0.70, 0.15, 0.4, 0.5)
    C.snow       = pbr(0.95, 0.97, 1.00, 0.5)
    C.ginger     = pbr(0.72, 0.45, 0.20, 0.8)
    C.icing      = pbr(0.95, 0.95, 0.92, 0.5)
    -- 万圣节
    C.pumpkin    = pbr(0.90, 0.50, 0.08, 0.75)
    C.ghost      = pbr(0.92, 0.92, 0.95, 0.6)
    C.potion     = pbr(0.20, 0.80, 0.30, 0.4)
    C.tomb       = pbr(0.45, 0.42, 0.40, 0.9)
    C.bat_purple = pbr(0.40, 0.15, 0.50, 0.8)
    -- 春节
    C.lantern_r  = pbr(0.88, 0.12, 0.08, 0.7)
    C.gold_m     = pbr(0.85, 0.70, 0.15, 0.3, 0.7)
    C.jade       = pbr(0.30, 0.70, 0.35, 0.35, 0.1)
    -- 海洋
    C.ocean      = pbr(0.10, 0.35, 0.65, 0.5)
    C.coral_c    = pbr(0.90, 0.40, 0.35, 0.7)
    C.seaweed    = pbr(0.12, 0.45, 0.25, 0.85)
    C.driftwood  = pbr(0.55, 0.48, 0.38, 0.9)
    -- 中世纪
    C.castle     = pbr(0.50, 0.48, 0.45, 0.9)
    C.iron       = pbr(0.40, 0.40, 0.42, 0.5, 0.6)
    C.banner     = pbr(0.50, 0.12, 0.55, 0.85)
    -- 书房
    C.mahogany   = pbr(0.35, 0.15, 0.08, 0.7)
    C.parchment  = pbr(0.88, 0.82, 0.68, 0.9)
    C.ink_blue   = pbr(0.10, 0.12, 0.35, 0.6)
    C.brass      = pbr(0.72, 0.55, 0.20, 0.3, 0.6)
    C.green_lamp = pbr(0.15, 0.50, 0.25, 0.5)
    -- 音乐教室
    C.piano_b    = pbr(0.05, 0.05, 0.08, 0.25, 0.1)
    C.piano_w    = pbr(0.95, 0.93, 0.88, 0.3)
    C.drum_skin  = pbr(0.88, 0.82, 0.72, 0.8)
    C.copper     = pbr(0.80, 0.50, 0.20, 0.25, 0.7)
    -- 露营地
    C.tent_o     = pbr(0.85, 0.45, 0.12, 0.85)
    C.tent_g     = pbr(0.22, 0.45, 0.18, 0.85)
    C.flame      = pbr(0.95, 0.55, 0.08, 0.6)
    C.log        = pbr(0.38, 0.22, 0.10, 0.9)
    C.marshmallow= pbr(0.95, 0.92, 0.85, 0.7)
    -- 日式庭院
    C.bamboo     = pbr(0.55, 0.65, 0.30, 0.8)
    C.tatami     = pbr(0.72, 0.68, 0.42, 0.95)
    C.shoji      = pbr(0.92, 0.90, 0.82, 0.8)
    C.torii_red  = pbr(0.78, 0.12, 0.08, 0.7)
    C.zen_stone  = pbr(0.58, 0.55, 0.50, 0.9)
    -- 冰雪世界
    C.ice        = pbr(0.70, 0.85, 0.95, 0.15, 0.1)
    C.frost      = pbr(0.82, 0.90, 0.98, 0.4)
    C.dark_ice   = pbr(0.30, 0.50, 0.65, 0.2, 0.2)
    C.aurora_g   = pbr(0.20, 0.85, 0.50, 0.4)
    -- 马戏团
    C.stripe_r   = pbr(0.85, 0.15, 0.12, 0.7)
    C.stripe_w   = pbr(0.95, 0.92, 0.88, 0.7)
    C.circus_g   = pbr(0.85, 0.70, 0.12, 0.4, 0.5)
    C.circus_p   = pbr(0.55, 0.15, 0.60, 0.7)
    -- 蒸汽朋克
    C.steam_br   = pbr(0.50, 0.30, 0.15, 0.5, 0.3)
    C.steam_co   = pbr(0.70, 0.45, 0.18, 0.3, 0.7)
    C.steam_pipe = pbr(0.55, 0.55, 0.52, 0.4, 0.5)
    C.steam_gl   = pbr(0.60, 0.75, 0.70, 0.2, 0.1)
    C.gear_gold  = pbr(0.78, 0.62, 0.15, 0.3, 0.8)
    -- 天空之城
    C.cloud      = pbr(0.92, 0.94, 0.98, 0.6)
    C.sky_gold   = pbr(0.90, 0.78, 0.30, 0.3, 0.6)
    C.sky_stone  = pbr(0.65, 0.70, 0.78, 0.7)
    C.vine       = pbr(0.25, 0.60, 0.20, 0.85)
    C.crystal    = pbr(0.70, 0.80, 0.95, 0.1, 0.2)
    -- 魔法塔
    C.arcane     = pbr(0.30, 0.15, 0.55, 0.5)
    C.rune_glow  = pbr(0.40, 0.80, 0.95, 0.3)
    C.spell_p    = pbr(0.70, 0.25, 0.80, 0.4)
    C.dark_wood  = pbr(0.22, 0.12, 0.06, 0.8)
    C.magic_gem  = pbr(0.30, 0.90, 0.45, 0.15, 0.3)
end

-- ============================================================================
-- 基础形状（自带碰撞）
-- 所有模型 1×1×1，中心在原点。scale 即最终米
-- ============================================================================
local boxMdl, sphereMdl, cylMdl

local function ensureModels()
    if boxMdl then return end
    boxMdl    = cache:GetResource("Model", "Models/Box.mdl")
    sphereMdl = cache:GetResource("Model", "Models/Sphere.mdl")
    cylMdl    = cache:GetResource("Model", "Models/Cylinder.mdl")
end

--- 添加 Box：center=(px,py,pz), size=(sx,sy,sz)
local function B(p, px,py,pz, sx,sy,sz, mat)
    local n = p:CreateChild("B")
    n.position = Vector3(px, py, pz)
    n.scale    = Vector3(sx, sy, sz)
    local sm   = n:CreateComponent("StaticModel")
    sm:SetModel(boxMdl); sm:SetMaterial(mat); sm.castShadows = true
    local bd = n:CreateComponent("RigidBody"); bd.mass = 0
    n:CreateComponent("CollisionShape"):SetBox(Vector3.ONE)
    return n
end

--- 添加 Sphere：center=(px,py,pz), diameter=d
local function S(p, px,py,pz, d, mat)
    local n = p:CreateChild("S")
    n.position = Vector3(px, py, pz)
    n.scale    = Vector3(d, d, d)
    local sm   = n:CreateComponent("StaticModel")
    sm:SetModel(sphereMdl); sm:SetMaterial(mat); sm.castShadows = true
    local bd = n:CreateComponent("RigidBody"); bd.mass = 0
    n:CreateComponent("CollisionShape"):SetSphere(1.0)
    return n
end

--- 添加 Cylinder：center=(px,py,pz), diameter=d, height=h
local function Y(p, px,py,pz, d,h, mat)
    local n = p:CreateChild("Y")
    n.position = Vector3(px, py, pz)
    n.scale    = Vector3(d, h, d)
    local sm   = n:CreateComponent("StaticModel")
    sm:SetModel(cylMdl); sm:SetMaterial(mat); sm.castShadows = true
    local bd = n:CreateComponent("RigidBody"); bd.mass = 0
    n:CreateComponent("CollisionShape"):SetCylinder(1.0, 1.0)
    return n
end

-- ============================================================================
-- 主题 1：客厅 (Living Room)
-- ============================================================================

local function buildSofa(p)
    B(p, 0,0.20,0,         3.0,0.40,1.3, C.fab_red)     -- 底座
    B(p, 0,0.55,0.05,      2.6,0.30,1.0, C.fab_beige)   -- 坐垫
    B(p, 0,0.72,-0.55,     3.0,0.55,0.18, C.fab_red)    -- 靠背
    B(p, -1.42,0.38,0,     0.15,0.40,1.3, C.wood)       -- 左扶手
    B(p,  1.42,0.38,0,     0.15,0.40,1.3, C.wood)       -- 右扶手
end

local function buildCoffeeTable(p)
    B(p, 0,0.42,0,           2.2,0.08,1.1, C.wood_light)  -- 桌面
    Y(p, -0.85,0.20, 0.38,  0.08,0.38, C.wood_dark)       -- 腿
    Y(p,  0.85,0.20, 0.38,  0.08,0.38, C.wood_dark)
    Y(p, -0.85,0.20,-0.38,  0.08,0.38, C.wood_dark)
    Y(p,  0.85,0.20,-0.38,  0.08,0.38, C.wood_dark)
    B(p, 0,0.18,0,           1.8,0.04,0.8, C.wood)        -- 隔板
end

local function buildArmchair(p)
    B(p, 0,0.18,0,         1.6,0.36,1.4, C.fab_blue)      -- 底座
    B(p, 0,0.48,0.05,      1.3,0.24,1.1, C.fab_beige)     -- 坐垫
    B(p, 0,0.65,-0.58,     1.6,0.50,0.15, C.fab_blue)     -- 靠背
    B(p, -0.72,0.38,0,     0.15,0.36,1.4, C.fab_blue)     -- 扶手
    B(p,  0.72,0.38,0,     0.15,0.36,1.4, C.fab_blue)
end

local function buildTVCabinet(p)
    B(p, 0,0.30,0,         2.8,0.60,0.55, C.wood)         -- 柜体
    B(p, 0,0.62,0,         2.9,0.05,0.58, C.wood_dark)    -- 台面
    B(p, -0.7,0.30,0.28,   0.50,0.35,0.02, C.black)       -- 门 左
    B(p,  0.7,0.30,0.28,   0.50,0.35,0.02, C.black)       -- 门 右
    B(p, 0,0.30,0.28,      0.80,0.40,0.02, C.metal_dark)  -- 中柜门
end

local function buildBookshelf(p)
    B(p, 0,0.75,0,         2.0,1.50,0.45, C.wood)         -- 框架
    B(p, 0,0.25,0.05,      1.8,0.04,0.38, C.wood_dark)    -- 隔板1
    B(p, 0,0.72,0.05,      1.8,0.04,0.38, C.wood_dark)    -- 隔板2
    B(p, 0,1.18,0.05,      1.8,0.04,0.38, C.wood_dark)    -- 隔板3
    -- 书本
    B(p, -0.5,0.42,0,      0.35,0.28,0.25, C.fab_red)
    B(p,  0.1,0.42,0,      0.40,0.28,0.25, C.fab_blue)
    B(p,  0.6,0.45,0,      0.15,0.22,0.25, C.fab_green)
    B(p, -0.3,0.92,0,      0.50,0.32,0.25, C.fab_yellow)
end

-- ============================================================================
-- 主题 2：台球室 (Pool Room)
-- ============================================================================

local function buildPoolTable(p)
    B(p, 0,0.72,0,         3.5,0.12,2.0, C.felt_green)    -- 台面
    B(p, 0,0.55,0,         3.6,0.24,2.1, C.wood_dark)     -- 框体
    Y(p, -1.55,0.22,0.75,  0.12,0.44, C.wood)             -- 腿
    Y(p,  1.55,0.22,0.75,  0.12,0.44, C.wood)
    Y(p, -1.55,0.22,-0.75, 0.12,0.44, C.wood)
    Y(p,  1.55,0.22,-0.75, 0.12,0.44, C.wood)
    -- 球
    S(p, -0.5,0.84,0,      0.12, C.red)
    S(p, -0.2,0.84,0.1,    0.12, C.yellow)
    S(p,  0.1,0.84,-0.1,   0.12, C.blue)
    S(p,  0.5,0.84,0,      0.12, C.black)
    S(p,  0.8,0.84,0.15,   0.12, C.white)
end

local function buildBarStool(p)
    Y(p, 0,0.85,0,         1.5,0.12, C.leather)           -- 坐垫
    Y(p, 0,0.42,0,         0.08,0.78, C.chrome)           -- 主杆
    Y(p, 0,0.02,0,         0.7,0.04, C.chrome)            -- 底盘
    B(p, 0,0.55,-0.55,     0.04,0.35,0.04, C.chrome)      -- 脚踏横杆
end

local function buildCueRack(p)
    B(p, 0,0.65,0,         2.2,1.30,0.25, C.wood)         -- 背板
    B(p, 0,1.15,0.08,      2.0,0.06,0.12, C.wood_dark)    -- 上架
    B(p, 0,0.30,0.08,      2.0,0.06,0.12, C.wood_dark)    -- 下架
    -- 球杆
    Y(p, -0.6,0.72,0.10,   0.04,0.80, C.wood_light)
    Y(p, -0.2,0.72,0.10,   0.04,0.80, C.wood_light)
    Y(p,  0.2,0.72,0.10,   0.04,0.80, C.wood)
    Y(p,  0.6,0.72,0.10,   0.04,0.80, C.wood)
end

local function buildScoreBoard(p)
    B(p, 0,0.65,0,         2.5,1.30,0.15, C.wood_dark)    -- 框
    B(p, 0,0.65,0.08,      2.2,1.10,0.04, C.black)        -- 黑板面
    B(p, -0.8,0.80,0.10,   0.30,0.15,0.02, C.white)       -- 分数区
    B(p,  0.8,0.80,0.10,   0.30,0.15,0.02, C.white)
    Y(p, -1.0,0.20,0,      0.06,0.40, C.wood)             -- 支腿
    Y(p,  1.0,0.20,0,      0.06,0.40, C.wood)
end

-- ============================================================================
-- 主题 3：厨房 (Kitchen)
-- ============================================================================

local function buildFridge(p)
    B(p, 0,0.90,0,         1.4,1.80,0.8, C.white)         -- 冰箱主体
    B(p, 0,1.35,0.42,      1.2,0.04,0.02, C.metal)        -- 上门把手
    B(p, 0,0.50,0.42,      1.2,0.04,0.02, C.metal)        -- 下门把手
    B(p, 0,1.05,0.41,      1.35,0.02,0.01, C.gray)        -- 门缝线
end

local function buildDiningTable(p)
    B(p, 0,0.72,0,         2.8,0.08,1.6, C.wood_light)    -- 桌面
    B(p, -1.15,0.35,0.55,  0.08,0.68,0.08, C.wood)        -- 腿
    B(p,  1.15,0.35,0.55,  0.08,0.68,0.08, C.wood)
    B(p, -1.15,0.35,-0.55, 0.08,0.68,0.08, C.wood)
    B(p,  1.15,0.35,-0.55, 0.08,0.68,0.08, C.wood)
    -- 餐具
    Y(p, -0.4,0.78,0.3,    0.35,0.03, C.tile_white)       -- 盘子
    Y(p,  0.5,0.78,-0.2,   0.35,0.03, C.tile_white)
end

local function buildKitchenCounter(p)
    B(p, 0,0.42,0,         3.0,0.84,0.75, C.wood)         -- 柜体
    B(p, 0,0.86,0,         3.1,0.05,0.80, C.tile_white)   -- 台面
    -- 厨具
    Y(p, -0.8,0.98,0,      0.35,0.20, C.metal)            -- 锅
    Y(p, -0.8,0.92,0.25,   0.04,0.20, C.metal_dark)       -- 锅把手
    S(p,  0.6,0.95,0.1,    0.25, C.red)                   -- 番茄
    B(p,  0.1,0.92,0,      0.50,0.05,0.30, C.wood_light)  -- 砧板
end

local function buildPotSet(p)
    B(p, 0,0.20,0,         2.0,0.40,1.5, C.metal_dark)    -- 灶台
    Y(p, -0.5,0.50,0,      0.55,0.28, C.metal)            -- 大锅
    Y(p,  0.5,0.50,0,      0.38,0.22, C.metal)            -- 小锅
    S(p, -0.5,0.68,0,      0.50,  C.metal)                -- 锅盖
    Y(p, -0.5,0.42,0.40,   0.06,0.25, C.wood)             -- 锅把手
    Y(p,  0.5,0.42,0.30,   0.05,0.20, C.wood)
end

-- ============================================================================
-- 主题 4：运动场 (Sports)
-- ============================================================================

local function buildPodium(p)
    -- 三级领奖台
    B(p,  0,0.50,0,        1.2,1.00,1.2, C.yellow)        -- 1 名（最高）
    B(p, -1.3,0.35,0,      1.2,0.70,1.2, C.gray)          -- 2 名
    B(p,  1.3,0.25,0,      1.2,0.50,1.2, C.orange)        -- 3 名
    -- 数字
    B(p,  0,0.60,0.62,     0.25,0.30,0.02, C.white)
    B(p, -1.3,0.42,0.62,   0.25,0.25,0.02, C.white)
    B(p,  1.3,0.30,0.62,   0.25,0.20,0.02, C.white)
end

local function buildGymMat(p)
    B(p, 0,0.12,0,         3.5,0.24,2.2, C.fab_blue)      -- 垫子
    B(p, 0,0.01,0,         3.6,0.02,2.3, C.gray)          -- 底
end

local function buildHurdle(p)
    B(p, 0,0.72,0,         2.5,0.08,0.10, C.red)          -- 横杆
    -- 左支架
    B(p, -1.1,0.36,0,      0.06,0.72,0.06, C.metal)
    B(p, -1.1,0.02,-0.35,  0.06,0.04,0.70, C.metal)       -- 底座
    -- 右支架
    B(p,  1.1,0.36,0,      0.06,0.72,0.06, C.metal)
    B(p,  1.1,0.02,-0.35,  0.06,0.04,0.70, C.metal)
end

local function buildSkateboard(p)
    B(p, 0,0.15,0,         2.2,0.06,0.60, C.wood_light)   -- 板面
    B(p, 0,0.18,0,         2.0,0.02,0.55, C.fab_red)      -- 砂纸
    -- 轮子
    Y(p, -0.65,0.06,0.22,  0.12,0.06, C.black)
    Y(p, -0.65,0.06,-0.22, 0.12,0.06, C.black)
    Y(p,  0.65,0.06,0.22,  0.12,0.06, C.black)
    Y(p,  0.65,0.06,-0.22, 0.12,0.06, C.black)
    -- 轮架
    B(p, -0.65,0.08,0,     0.15,0.04,0.30, C.metal)
    B(p,  0.65,0.08,0,     0.15,0.04,0.30, C.metal)
end

local function buildBasketballHoop(p)
    -- 篮板底座
    B(p, 0,0.25,0,         2.0,0.50,2.0, C.concrete)      -- 基座
    Y(p, 0,0.80,0,         0.15,0.60, C.metal)             -- 立柱
    B(p, 0,1.15,0.30,      1.2,0.80,0.04, C.white)        -- 篮板
    -- 篮球
    S(p, 0.5,0.58,0.5,     0.50, C.orange)
end

-- ============================================================================
-- 主题 5：太空 (Space)
-- ============================================================================

local function buildRocket(p)
    Y(p, 0,0.65,0,         1.2,1.30, C.white)             -- 主体
    S(p, 0,1.40,0,         1.0,  C.red)                   -- 鼻锥
    -- 尾翼
    B(p, -0.65,0.15,0,     0.30,0.50,0.08, C.red)
    B(p,  0.65,0.15,0,     0.30,0.50,0.08, C.red)
    B(p, 0,0.15,-0.65,     0.08,0.50,0.30, C.red)
    -- 窗户
    S(p, 0,0.90,0.55,      0.25, C.cyan)
    -- 排气
    Y(p, 0,0.05,0,         0.80,0.10, C.orange)
end

local function buildPlanet(p)
    S(p, 0,1.20,0,         2.4, C.fab_blue)               -- 星球
    -- 星环
    Y(p, 0,1.20,0,         3.0,0.05, C.fab_yellow)
end

local function buildSatellite(p)
    B(p, 0,0.50,0,         1.0,0.8,0.8, C.metal)          -- 主体
    -- 太阳能板
    B(p, -1.60,0.50,0,     1.8,0.05,0.7, C.blue)
    B(p,  1.60,0.50,0,     1.8,0.05,0.7, C.blue)
    -- 连接臂
    B(p, -0.65,0.50,0,     0.30,0.06,0.06, C.metal_dark)
    B(p,  0.65,0.50,0,     0.30,0.06,0.06, C.metal_dark)
    -- 天线
    Y(p, 0,1.05,0,         0.04,0.30, C.chrome)
    S(p, 0,1.22,0,         0.15, C.chrome)
end

local function buildUFO(p)
    Y(p, 0,0.20,0,         3.0,0.15, C.metal)             -- 碟身
    S(p, 0,0.40,0,         1.2, C.cyan)                   -- 舱罩
    -- 灯
    S(p, -1.0,0.18,0.5,    0.15, C.yellow)
    S(p,  1.0,0.18,-0.5,   0.15, C.yellow)
    S(p, 0,0.18,1.0,       0.15, C.pink)
    S(p, 0,0.18,-1.0,      0.15, C.pink)
end

-- ============================================================================
-- 主题 6：浴室 (Bathroom)
-- ============================================================================

local function buildBathtub(p)
    B(p, 0,0.30,0,         2.5,0.60,1.2, C.porcelain)     -- 浴缸外壳
    B(p, 0,0.45,0,         2.1,0.35,0.85, C.tile_blue)    -- 内壁（水面暗示）
    Y(p, -1.05,0.65,0,     0.10,0.20, C.chrome)           -- 水龙头
    S(p, -1.05,0.78,0,     0.12, C.chrome)                -- 龙头顶
    -- 浴缸脚
    S(p, -1.0,0.05,0.5,    0.14, C.chrome)
    S(p,  1.0,0.05,0.5,    0.14, C.chrome)
    S(p, -1.0,0.05,-0.5,   0.14, C.chrome)
    S(p,  1.0,0.05,-0.5,   0.14, C.chrome)
end

local function buildToilet(p)
    B(p, 0,0.22,0,         0.7,0.44,0.6, C.porcelain)     -- 底座
    Y(p, 0,0.50,0,         0.65,0.12, C.porcelain)        -- 坐圈
    B(p, 0,0.62,-0.22,     0.6,0.50,0.08, C.porcelain)    -- 水箱
    B(p, 0,0.90,-0.22,     0.55,0.06,0.10, C.porcelain)   -- 水箱盖
    Y(p, 0.15,0.95,-0.22,  0.06,0.06, C.chrome)           -- 按钮
end

local function buildSink(p)
    B(p, 0,0.40,0,         1.4,0.80,0.55, C.porcelain)    -- 柜体
    B(p, 0,0.82,0,         1.5,0.06,0.60, C.tile_white)   -- 台面
    Y(p, 0,0.82,0.05,      0.60,0.15, C.porcelain)        -- 盆
    Y(p, 0,0.95,0,         0.06,0.18, C.chrome)           -- 龙头
    -- 镜子（背板）
    B(p, 0,1.30,-0.25,     1.0,0.70,0.04, C.chrome)
end

local function buildWashingMachine(p)
    B(p, 0,0.45,0,         1.1,0.90,0.8, C.white)         -- 机体
    Y(p, 0,0.45,0.42,      0.55,0.55, C.gray)             -- 门（圆形）
    Y(p, 0,0.45,0.44,      0.40,0.40, C.tile_blue)        -- 门内（玻璃）
    B(p, 0,0.92,0,         1.1,0.04,0.8, C.gray)          -- 顶面
end

local function buildTowelRack(p)
    Y(p, -0.5,0.55,0,      0.06,1.10, C.chrome)           -- 左柱
    Y(p,  0.5,0.55,0,      0.06,1.10, C.chrome)           -- 右柱
    B(p, 0,0.85,0,         1.0,0.04,0.04, C.chrome)       -- 上杆
    B(p, 0,0.55,0,         1.0,0.04,0.04, C.chrome)       -- 下杆
    -- 毛巾
    B(p, 0,0.72,0.06,      0.80,0.22,0.06, C.towel)
    B(p, 0,0.42,0.06,      0.80,0.22,0.06, C.fab_yellow)
end

-- ============================================================================
-- 主题 7：花园 (Garden)
-- ============================================================================

local function buildFlowerPot(p)
    Y(p, 0,0.30,0,         1.2,0.60, C.terracotta)        -- 花盆
    Y(p, 0,0.55,0,         0.90,0.10, C.soil)             -- 泥土
    -- 花朵
    S(p, -0.15,0.85,0.1,   0.22, C.flower_r)
    S(p,  0.20,0.90,-0.1,  0.20, C.flower_y)
    S(p,  0.0,0.80,0.25,   0.18, C.pink)
    -- 茎
    Y(p, -0.15,0.68,0.1,   0.03,0.20, C.leaf)
    Y(p,  0.20,0.70,-0.1,  0.03,0.24, C.leaf)
end

local function buildGardenBench(p)
    B(p, 0,0.42,0,         2.8,0.08,0.60, C.wood)         -- 座面
    B(p, 0,0.72,-0.25,     2.8,0.52,0.06, C.wood)         -- 靠背
    -- 铸铁腿
    B(p, -1.1,0.20,0,      0.08,0.40,0.55, C.metal_dark)
    B(p,  1.1,0.20,0,      0.08,0.40,0.55, C.metal_dark)
    -- 扶手
    B(p, -1.1,0.52,0.10,   0.08,0.12,0.50, C.metal_dark)
    B(p,  1.1,0.52,0.10,   0.08,0.12,0.50, C.metal_dark)
end

local function buildWheelbarrow(p)
    B(p, 0,0.35,0,         1.4,0.45,0.80, C.leaf)         -- 斗体
    B(p, 0,0.52,0,         1.2,0.10,0.65, C.soil)         -- 泥土填充
    Y(p, 0.80,0.15,0,      0.35,0.06, C.black)            -- 轮子
    -- 把手
    B(p, -0.85,0.35,0.30,  0.04,0.04,0.70, C.wood)
    B(p, -0.85,0.35,-0.30, 0.04,0.04,0.70, C.wood)
end

local function buildBirdBath(p)
    Y(p, 0,0.35,0,         0.25,0.70, C.stone)            -- 柱子
    Y(p, 0,0.72,0,         1.2,0.12, C.stone)             -- 盆
    Y(p, 0,0.70,0,         0.90,0.06, C.tile_blue)        -- 水面
    -- 小鸟
    S(p, 0.25,0.85,0.15,   0.12, C.orange)
    S(p, 0.28,0.92,0.15,   0.08, C.orange)                -- 头
end

local function buildFenceGate(p)
    -- 栅栏段
    B(p, -1.2,0.45,0,      0.10,0.90,0.10, C.wood)        -- 左柱
    B(p,  1.2,0.45,0,      0.10,0.90,0.10, C.wood)        -- 右柱
    B(p, 0,0.75,0,         2.3,0.08,0.06, C.wood_light)   -- 上横
    B(p, 0,0.25,0,         2.3,0.08,0.06, C.wood_light)   -- 下横
    -- 栅栏竖条
    B(p, -0.8,0.50,0,      0.06,0.60,0.06, C.wood_light)
    B(p, -0.4,0.50,0,      0.06,0.60,0.06, C.wood_light)
    B(p,  0.0,0.50,0,      0.06,0.60,0.06, C.wood_light)
    B(p,  0.4,0.50,0,      0.06,0.60,0.06, C.wood_light)
    B(p,  0.8,0.50,0,      0.06,0.60,0.06, C.wood_light)
end

-- ============================================================================
-- 主题 8：游乐场 (Playground)
-- ============================================================================

local function buildSlide(p)
    -- 平台
    B(p, -0.8,1.10,0,      1.2,0.10,1.2, C.plastic_b)
    -- 梯子
    B(p, -0.8,0.55,-0.55,  0.06,1.10,0.06, C.metal)       -- 左杆
    B(p, -0.8,0.55, 0.55,  0.06,1.10,0.06, C.metal)       -- 右杆
    B(p, -0.8,0.35,0,      0.06,0.06,1.0, C.metal)        -- 横梯1
    B(p, -0.8,0.65,0,      0.06,0.06,1.0, C.metal)        -- 横梯2
    B(p, -0.8,0.95,0,      0.06,0.06,1.0, C.metal)        -- 横梯3
    -- 滑梯面
    B(p, 0.60,0.55,0,      1.8,0.06,0.80, C.plastic_r)    -- 倾斜的滑道（简化为平板）
    -- 护栏
    B(p, 0.60,0.65,0.42,   1.8,0.12,0.04, C.plastic_y)
    B(p, 0.60,0.65,-0.42,  1.8,0.12,0.04, C.plastic_y)
end

local function buildSeesaw(p)
    -- 支点
    Y(p, 0,0.22,0,         0.40,0.44, C.plastic_b)
    -- 板
    B(p, 0,0.45,0,         3.5,0.08,0.55, C.plastic_y)
    -- 把手
    Y(p, -1.45,0.55,0,     0.08,0.14, C.plastic_r)
    Y(p,  1.45,0.55,0,     0.08,0.14, C.plastic_r)
end

local function buildSwingFrame(p)
    -- A 型框架
    B(p, -1.5,1.10,0,      0.08,2.20,0.08, C.metal)
    B(p,  1.5,1.10,0,      0.08,2.20,0.08, C.metal)
    B(p, 0,2.15,0,         3.2,0.10,0.10, C.metal)        -- 横梁
    -- 支撑腿
    B(p, -1.5,0.55,-0.50,  0.06,1.10,0.06, C.metal)
    B(p, -1.5,0.55, 0.50,  0.06,1.10,0.06, C.metal)
    B(p,  1.5,0.55,-0.50,  0.06,1.10,0.06, C.metal)
    B(p,  1.5,0.55, 0.50,  0.06,1.10,0.06, C.metal)
    -- 座椅
    B(p, -0.4,0.80,0,      0.50,0.06,0.30, C.plastic_r)
    B(p,  0.4,0.80,0,      0.50,0.06,0.30, C.plastic_b)
end

local function buildSandbox(p)
    -- 边框
    B(p, 0,0.18,-0.95,     2.2,0.36,0.10, C.wood)         -- 前
    B(p, 0,0.18, 0.95,     2.2,0.36,0.10, C.wood)         -- 后
    B(p, -1.05,0.18,0,     0.10,0.36,2.0, C.wood)         -- 左
    B(p,  1.05,0.18,0,     0.10,0.36,2.0, C.wood)         -- 右
    -- 沙子
    B(p, 0,0.12,0,         2.0,0.24,1.8, C.sand)
    -- 沙桶/铲子
    Y(p, 0.5,0.30,0.3,     0.20,0.18, C.plastic_r)        -- 桶
    B(p, -0.4,0.28,-0.3,   0.06,0.04,0.25, C.plastic_y)   -- 铲
end

-- ============================================================================
-- 主题 9：工地 (Construction Site)
-- ============================================================================

local function buildScaffolding(p)
    -- 四根立柱
    Y(p, -0.8,0.80,0.5,    0.06,1.60, C.rust)
    Y(p,  0.8,0.80,0.5,    0.06,1.60, C.rust)
    Y(p, -0.8,0.80,-0.5,   0.06,1.60, C.rust)
    Y(p,  0.8,0.80,-0.5,   0.06,1.60, C.rust)
    -- 平台板
    B(p, 0,0.80,0,         1.8,0.08,1.2, C.wood)
    B(p, 0,1.50,0,         1.8,0.08,1.2, C.wood)
    -- 交叉支撑
    B(p, 0,0.55,0.52,      1.6,0.04,0.04, C.rust)
    B(p, 0,1.15,0.52,      1.6,0.04,0.04, C.rust)
end

local function buildCementBags(p)
    -- 堆叠的水泥袋
    B(p, -0.4,0.15,0,      0.70,0.30,0.45, C.cement)
    B(p,  0.4,0.15,0,      0.70,0.30,0.45, C.cement)
    B(p, 0,0.45,0,         0.70,0.30,0.45, C.cement)
    B(p, -0.2,0.75,0,      0.70,0.30,0.45, C.cement)
    -- 标记条纹
    B(p, -0.4,0.18,0.24,   0.60,0.08,0.02, C.warn_y)
    B(p,  0.4,0.18,0.24,   0.60,0.08,0.02, C.warn_y)
end

local function buildTrafficCone(p)
    -- 底座
    B(p, 0,0.04,0,         0.60,0.08,0.60, C.black)
    -- 锥体 (用几层递减的圆柱模拟)
    Y(p, 0,0.15,0,         0.45,0.14, C.orange)
    Y(p, 0,0.30,0,         0.35,0.14, C.orange)
    Y(p, 0,0.42,0,         0.25,0.10, C.orange)
    -- 反光条
    Y(p, 0,0.22,0,         0.46,0.04, C.white)
    Y(p, 0,0.36,0,         0.36,0.04, C.white)
end

local function buildCraneBase(p)
    -- 基座
    B(p, 0,0.25,0,         2.0,0.50,2.0, C.concrete)
    -- 立柱（格子塔简化）
    B(p, -0.3,1.05,0.3,    0.10,1.10,0.10, C.warn_y)
    B(p,  0.3,1.05,0.3,    0.10,1.10,0.10, C.warn_y)
    B(p, -0.3,1.05,-0.3,   0.10,1.10,0.10, C.warn_y)
    B(p,  0.3,1.05,-0.3,   0.10,1.10,0.10, C.warn_y)
    -- 横向支撑
    B(p, 0,0.80,0,         0.80,0.06,0.80, C.warn_y)
    B(p, 0,1.30,0,         0.80,0.06,0.80, C.warn_y)
    -- 配重
    B(p, 0.6,0.55,0,       0.50,0.30,0.50, C.metal_dark)
end

local function buildBrickPile(p)
    -- 底层砖
    B(p, -0.5,0.08,0,      0.45,0.16,0.22, C.brick)
    B(p,  0.0,0.08,0,      0.45,0.16,0.22, C.brick)
    B(p,  0.5,0.08,0,      0.45,0.16,0.22, C.brick)
    B(p, -0.5,0.08,0.25,   0.45,0.16,0.22, C.brick)
    B(p,  0.0,0.08,0.25,   0.45,0.16,0.22, C.brick)
    B(p,  0.5,0.08,0.25,   0.45,0.16,0.22, C.brick)
    -- 第二层（错缝）
    B(p, -0.25,0.24,0.12,  0.45,0.16,0.22, C.brick)
    B(p,  0.25,0.24,0.12,  0.45,0.16,0.22, C.brick)
    B(p,  0.75,0.24,0.12,  0.45,0.16,0.22, C.brick)
    -- 第三层
    B(p, 0,0.40,0.12,      0.45,0.16,0.22, C.brick)
    B(p, 0.50,0.40,0.12,   0.45,0.16,0.22, C.brick)
end

-- ============================================================================
-- 主题 10：糖果乐园 (Candy Land)
-- ============================================================================

local function buildCake(p)
    -- 三层蛋糕
    Y(p, 0,0.18,0,         2.0,0.36, C.cream)             -- 底层
    Y(p, 0,0.48,0,         1.5,0.24, C.candy_p)           -- 中层
    Y(p, 0,0.70,0,         1.0,0.20, C.cream)             -- 顶层
    -- 装饰
    S(p, 0,0.85,0,         0.20, C.cherry)                -- 樱桃
    S(p, -0.4,0.38,0.6,    0.12, C.flower_r)              -- 草莓
    S(p,  0.5,0.38,-0.5,   0.12, C.flower_r)
end

local function buildLollipop(p)
    Y(p, 0,0.55,0,         0.08,1.10, C.white)            -- 棍
    S(p, 0,1.20,0,         0.80, C.candy_p)               -- 糖头
    -- 螺旋纹（简化为贴面球）
    S(p, 0.15,1.30,0.20,   0.20, C.candy_m)
    S(p, -0.20,1.15,-0.15, 0.18, C.plastic_y)
end

local function buildIceCream(p)
    -- 蛋筒（用递减圆柱模拟）
    Y(p, 0,0.20,0,         0.50,0.40, C.wafer)
    Y(p, 0,0.08,0,         0.30,0.16, C.wafer)
    -- 冰淇淋球
    S(p, -0.15,0.52,0,     0.50, C.candy_p)               -- 草莓
    S(p,  0.18,0.55,0.10,  0.45, C.cream)                 -- 香草
    S(p,  0.0,0.72,0.05,   0.40, C.choco)                 -- 巧克力
    -- 樱桃
    S(p, 0,0.95,0,         0.12, C.cherry)
end

local function buildGiftBox(p)
    B(p, 0,0.45,0,         1.4,0.90,1.4, C.candy_p)       -- 盒体
    B(p, 0,0.92,0,         1.5,0.06,1.5, C.candy_m)       -- 盖子
    -- 缎带
    B(p, 0,0.45,0,         0.12,0.92,1.42, C.plastic_y)   -- 纵向
    B(p, 0,0.45,0,         1.42,0.92,0.12, C.plastic_y)   -- 横向
    -- 蝴蝶结
    S(p, -0.15,1.00,0,     0.18, C.plastic_y)
    S(p,  0.15,1.00,0,     0.18, C.plastic_y)
end

local function buildCandyCane(p)
    -- 糖果拐杖（简化为直立柱 + 顶弯头）
    Y(p, 0,0.55,0,         0.20,1.10, C.white)            -- 主体
    -- 红条纹
    Y(p, 0,0.20,0,         0.22,0.10, C.plastic_r)
    Y(p, 0,0.45,0,         0.22,0.10, C.plastic_r)
    Y(p, 0,0.70,0,         0.22,0.10, C.plastic_r)
    Y(p, 0,0.95,0,         0.22,0.10, C.plastic_r)
    -- 弯头
    S(p, 0.12,1.12,0,      0.22, C.plastic_r)
    S(p, 0,1.12,0,         0.22, C.white)
end

-- ============================================================================
-- 主题 11：海洋 (Ocean)
-- ============================================================================

local function buildTreasureChest(p)
    B(p, 0,0.30,0,         1.4,0.60,0.90, C.wood_dark)    -- 箱体
    B(p, 0,0.62,-0.15,     1.4,0.08,0.65, C.wood_dark)    -- 翻盖
    B(p, 0,0.30,0.46,      1.3,0.08,0.02, C.gold_m)       -- 金属条
    B(p, 0,0.30,-0.46,     1.3,0.08,0.02, C.gold_m)
    B(p, 0,0.50,0.46,      0.12,0.15,0.04, C.gold_m)      -- 锁扣
    S(p, -0.3,0.62,0.15,   0.12, C.gold_m)                -- 金币溢出
    S(p,  0.1,0.65,0.20,   0.10, C.gold_m)
    S(p,  0.35,0.60,-0.10, 0.10, C.gold_m)
end

local function buildAnchor(p)
    Y(p, 0,0.55,0,         0.12,1.10, C.iron)             -- 锚杆
    B(p, 0,0.98,0,         0.80,0.08,0.08, C.iron)        -- 横杆
    B(p, -0.35,0.12,0,     0.08,0.30,0.12, C.iron)        -- 锚爪
    B(p,  0.35,0.12,0,     0.08,0.30,0.12, C.iron)
    B(p, -0.50,0.05,0,     0.22,0.08,0.12, C.iron)
    B(p,  0.50,0.05,0,     0.22,0.08,0.12, C.iron)
    Y(p, 0,1.12,0,         0.18,0.08, C.iron)             -- 锚环
end

local function buildLighthouse(p)
    Y(p, 0,0.25,0,         1.4,0.50, C.stone)             -- 底座
    Y(p, 0,0.85,0,         1.0,0.70, C.white)             -- 塔身
    Y(p, 0,0.65,0,         1.02,0.10, C.xmas_red)         -- 红条纹
    Y(p, 0,0.95,0,         1.02,0.10, C.xmas_red)
    Y(p, 0,1.28,0,         0.80,0.18, C.metal_dark)       -- 灯室
    S(p, 0,1.35,0,         0.35, C.yellow)                -- 灯光
    Y(p, 0,1.22,0,         0.90,0.04, C.metal)            -- 栏杆
end

local function buildCoral(p)
    B(p, 0,0.15,0,         1.5,0.30,1.2, C.driftwood)     -- 礁石基座
    Y(p, -0.3,0.50,0.2,    0.15,0.45, C.coral_c)          -- 珊瑚枝
    Y(p,  0.3,0.55,0,      0.12,0.50, C.coral_c)
    Y(p,  0.0,0.45,-0.25,  0.18,0.35, C.pink)
    S(p, -0.3,0.75,0.2,    0.22, C.coral_c)               -- 珊瑚顶
    S(p,  0.3,0.82,0,      0.18, C.coral_c)
    S(p,  0.0,0.65,-0.25,  0.25, C.pink)
    S(p,  0.5,0.32,0.4,    0.15, C.orange)                -- 海星
end

local function buildRowboat(p)
    B(p, 0,0.25,0,         2.8,0.50,1.0, C.driftwood)     -- 船体
    B(p, 1.2,0.30,0,       0.40,0.35,0.60, C.driftwood)   -- 船头
    B(p, -1.2,0.30,0,      0.10,0.45,0.85, C.driftwood)   -- 船尾
    B(p, 0,0.52,0,         0.60,0.06,0.70, C.wood)        -- 座椅
    B(p, 0.4,0.55,0.55,    0.04,0.04,0.80, C.wood_light)  -- 桨
end

-- ============================================================================
-- 主题 12：中世纪城堡 (Medieval)
-- ============================================================================

local function buildThrone(p)
    B(p, 0,0.12,0,         1.6,0.24,1.2, C.castle)        -- 底座
    B(p, 0,0.35,0.10,      1.2,0.22,0.90, C.banner)       -- 座椅
    B(p, 0,0.50,0.10,      1.0,0.08,0.75, C.fab_red)      -- 坐垫
    B(p, 0,0.90,-0.35,     1.2,0.95,0.12, C.banner)       -- 靠背
    S(p, 0,1.42,-0.35,     0.25, C.gold_m)                -- 金饰
    B(p, -0.55,0.50,0.10,  0.10,0.25,0.80, C.castle)      -- 扶手
    B(p,  0.55,0.50,0.10,  0.10,0.25,0.80, C.castle)
end

local function buildBarrel(p)
    Y(p, 0,0.42,0,         0.80,0.84, C.wood)             -- 桶身
    Y(p, 0,0.15,0,         0.82,0.06, C.iron)             -- 金属环
    Y(p, 0,0.70,0,         0.82,0.06, C.iron)
    Y(p, 0,0.85,0,         0.75,0.04, C.wood_dark)        -- 桶盖
    Y(p, 0.65,0.28,0,      0.50,0.56, C.wood)             -- 旁边小桶
    Y(p, 0.65,0.10,0,      0.52,0.06, C.iron)
end

local function buildAnvil(p)
    B(p, 0,0.15,0,         0.80,0.30,0.50, C.iron)        -- 底座
    B(p, 0,0.38,0,         1.0,0.18,0.45, C.iron)         -- 主体
    B(p, 0.55,0.40,0,      0.25,0.12,0.25, C.iron)        -- 角
    Y(p, 0,0.08,-0.6,      0.60,0.50, C.wood)             -- 木墩
    B(p, 0,0.35,-0.6,      0.65,0.04,0.65, C.wood_dark)   -- 木墩面
    B(p, 0.3,0.50,0.15,    0.18,0.12,0.12, C.iron)        -- 锤子
    Y(p, 0.3,0.60,0.15,    0.04,0.15, C.wood_light)       -- 锤柄
end

local function buildShieldRack(p)
    B(p, -0.8,0.55,0,      0.10,1.10,0.10, C.wood)        -- 木架
    B(p,  0.8,0.55,0,      0.10,1.10,0.10, C.wood)
    B(p, 0,0.85,0,         1.7,0.08,0.10, C.wood)         -- 横杆
    B(p, 0,0.35,0,         1.7,0.08,0.10, C.wood)
    Y(p, -0.3,0.60,0.08,   0.50,0.50, C.banner)           -- 盾牌
    Y(p,  0.3,0.60,0.08,   0.50,0.50, C.fab_red)
    S(p, -0.3,0.60,0.15,   0.12, C.gold_m)                -- 盾牌徽章
    S(p,  0.3,0.60,0.15,   0.12, C.gold_m)
end

local function buildTorchStand(p)
    Y(p, 0,0.05,0,         0.50,0.10, C.iron)             -- 底座
    Y(p, 0,0.55,0,         0.08,1.00, C.iron)             -- 主杆
    Y(p, 0,1.05,0,         0.30,0.15, C.iron)             -- 火盆
    S(p, 0,1.20,0,         0.25, C.orange)                -- 火焰
    S(p, 0.05,1.28,0,      0.15, C.yellow)
    B(p, -0.2,0.25,0,      0.04,0.50,0.04, C.iron)        -- 交叉支撑
    B(p,  0.2,0.25,0,      0.04,0.50,0.04, C.iron)
end

-- ============================================================================
-- 主题 13：万圣节 (Halloween)
-- ============================================================================

local function buildPumpkinLantern(p)
    S(p, 0,0.50,0,         1.0, C.pumpkin)                -- 南瓜体
    Y(p, 0,1.05,0,         0.08,0.15, C.leaf)             -- 梗
    B(p, -0.18,0.60,0.42,  0.12,0.10,0.04, C.black)       -- 眼睛
    B(p,  0.18,0.60,0.42,  0.12,0.10,0.04, C.black)
    B(p, 0,0.40,0.42,      0.25,0.08,0.04, C.black)       -- 嘴
    S(p, 0,0.48,0.20,      0.15, C.yellow)                -- 内光
end

local function buildTombstone(p)
    B(p, 0,0.08,0,         1.2,0.16,0.5, C.tomb)          -- 基座
    B(p, 0,0.55,0,         0.9,0.80,0.15, C.tomb)         -- 主碑
    S(p, 0,0.95,0,         0.90, C.tomb)                  -- 圆顶
    B(p, 0,0.60,0.08,      0.40,0.15,0.02, C.ghost)       -- RIP
    B(p, 0.5,0.35,0.20,    0.06,0.40,0.06, C.wood_dark)   -- 小十字
    B(p, 0.5,0.45,0.20,    0.20,0.06,0.06, C.wood_dark)
end

local function buildCauldron(p)
    S(p, 0,0.35,0,         1.0, C.iron)                   -- 锅底
    Y(p, 0,0.50,0,         1.0,0.30, C.iron)              -- 锅口
    Y(p, 0,0.60,0,         0.80,0.05, C.potion)           -- 药水面
    Y(p, -0.30,0.08,0.25,  0.08,0.16, C.iron)             -- 锅腿
    Y(p,  0.30,0.08,0.25,  0.08,0.16, C.iron)
    Y(p,  0.0,0.08,-0.30,  0.08,0.16, C.iron)
    S(p, 0.15,0.68,0.10,   0.08, C.potion)                -- 气泡
    S(p, -0.10,0.72,-0.05, 0.06, C.potion)
end

local function buildCoffin(p)
    B(p, 0,0.25,0,         2.2,0.50,0.80, C.wood_dark)    -- 棺材主体
    B(p, 0,0.52,0,         2.3,0.06,0.85, C.wood_dark)    -- 棺盖
    B(p, 0,0.56,0,         0.08,0.50,0.02, C.metal)       -- 十字纵
    B(p, 0,0.56,0,         0.30,0.08,0.02, C.metal)       -- 十字横
    B(p, -0.92,0.25,0.42,  0.15,0.06,0.04, C.metal)       -- 把手
    B(p,  0.92,0.25,0.42,  0.15,0.06,0.04, C.metal)
end

local function buildWitchHat(p)
    Y(p, 0,0.08,0,         1.8,0.16, C.bat_purple)        -- 帽檐
    Y(p, 0,0.40,0,         0.80,0.50, C.bat_purple)       -- 帽筒
    Y(p, 0,0.72,0,         0.40,0.25, C.bat_purple)       -- 帽尖
    S(p, 0,0.88,0,         0.30, C.bat_purple)
    Y(p, 0,0.22,0,         0.82,0.06, C.xmas_gold)        -- 帽带
    B(p, 0.55,0.30,0.30,   0.25,0.08,0.04, C.black)       -- 蝙蝠剪影
end

-- ============================================================================
-- 主题 14：春节 (Chinese New Year)
-- ============================================================================

local function buildLanternStand(p)
    Y(p, 0,0.75,0,         0.12,1.50, C.xmas_red)         -- 立柱
    B(p, 0,1.48,0,         0.06,0.06,0.80, C.gold_m)      -- 横臂
    S(p, 0,1.20,0.30,      0.50, C.lantern_r)             -- 灯笼左
    Y(p, 0,1.20,0.30,      0.35,0.45, C.lantern_r)
    Y(p, 0,1.48,0.30,      0.10,0.08, C.gold_m)           -- 顶环
    Y(p, 0,0.95,0.30,      0.10,0.08, C.gold_m)           -- 底环
    S(p, 0,1.20,-0.30,     0.50, C.lantern_r)             -- 灯笼右
    Y(p, 0,1.20,-0.30,     0.35,0.45, C.lantern_r)
end

local function buildDrum(p)
    Y(p, 0,0.45,0,         1.2,0.90, C.lantern_r)         -- 鼓身
    Y(p, 0,0.90,0,         1.15,0.04, C.cream)            -- 鼓面
    Y(p, 0,0.02,0,         1.15,0.04, C.cream)            -- 鼓底
    S(p, 0.55,0.88,0,      0.06, C.gold_m)                -- 鼓钉
    S(p, -0.55,0.88,0,     0.06, C.gold_m)
    S(p, 0,0.88,0.55,      0.06, C.gold_m)
    S(p, 0,0.88,-0.55,     0.06, C.gold_m)
    B(p, -0.5,0.15,0,      0.06,0.30,0.06, C.wood_dark)   -- 鼓架
    B(p,  0.5,0.15,0,      0.06,0.30,0.06, C.wood_dark)
end

local function buildLionHead(p)
    S(p, 0,0.55,0,         1.0, C.lantern_r)              -- 头部
    B(p, 0,0.35,0.45,      0.50,0.18,0.20, C.gold_m)      -- 嘴巴
    S(p, -0.22,0.70,0.35,  0.18, C.white)                 -- 眼白
    S(p,  0.22,0.70,0.35,  0.18, C.white)
    S(p, -0.22,0.70,0.40,  0.10, C.black)                 -- 眼珠
    S(p,  0.22,0.70,0.40,  0.10, C.black)
    S(p, -0.45,0.55,0.15,  0.22, C.gold_m)                -- 鬃毛
    S(p,  0.45,0.55,0.15,  0.22, C.gold_m)
    S(p, 0,0.85,0,         0.20, C.gold_m)
    Y(p, -0.25,0.90,0,     0.06,0.18, C.jade)             -- 角
    Y(p,  0.25,0.90,0,     0.06,0.18, C.jade)
end

local function buildFuScreen(p)
    B(p, 0,0.55,0,         1.8,1.10,0.12, C.lantern_r)    -- 屏风框
    B(p, 0,0.55,0.07,      1.4,0.85,0.02, C.gold_m)       -- 福字面板
    B(p, -0.7,0.08,0,      0.25,0.16,0.40, C.wood_dark)   -- 底座
    B(p,  0.7,0.08,0,      0.25,0.16,0.40, C.wood_dark)
    B(p, 0,1.12,0,         1.9,0.06,0.15, C.gold_m)       -- 顶饰
end

local function buildFirecrackerPile(p)
    Y(p, -0.25,0.35,0.15,  0.15,0.70, C.lantern_r)        -- 鞭炮柱
    Y(p,  0.25,0.35,-0.10, 0.15,0.70, C.lantern_r)
    Y(p,  0.0,0.40,0.0,    0.15,0.80, C.lantern_r)
    Y(p, -0.15,0.30,-0.25, 0.15,0.60, C.lantern_r)
    Y(p,  0.15,0.35,0.25,  0.15,0.70, C.lantern_r)
    Y(p, 0,0.82,0,         0.02,0.10, C.gold_m)           -- 引线
    B(p, 0,0.04,0,         0.80,0.08,0.80, C.gold_m)      -- 底座
end

-- ============================================================================
-- 主题 15：圣诞节 (Christmas)
-- ============================================================================

local function buildChristmasTree(p)
    Y(p, 0,0.25,0,         0.30,0.50, C.wood_dark)        -- 树干
    Y(p, 0,0.60,0,         2.0,0.30, C.pine)              -- 底层树冠
    Y(p, 0,0.90,0,         1.5,0.30, C.pine)              -- 中层树冠
    Y(p, 0,1.18,0,         1.0,0.28, C.pine)              -- 顶层树冠
    S(p, 0,1.38,0,         0.25, C.xmas_gold)             -- 星星
    S(p, 0.5,0.65,0.5,     0.12, C.xmas_red)              -- 装饰球
    S(p, -0.4,0.70,-0.4,   0.12, C.xmas_gold)
    S(p, 0.3,0.95,-0.3,    0.10, C.plastic_b)
    S(p, -0.2,1.00,0.3,    0.10, C.xmas_red)
end

local function buildFireplace(p)
    B(p, 0,0.55,0,         2.4,1.10,0.8, C.brick)         -- 壁炉主体
    B(p, 0,0.40,0.25,      1.2,0.65,0.35, C.black)        -- 炉膛
    B(p, 0,1.12,0,         2.6,0.08,0.85, C.stone)        -- 壁炉台
    S(p, -0.15,0.35,0.25,  0.25, C.orange)                -- 火焰
    S(p,  0.15,0.40,0.25,  0.20, C.yellow)
    B(p, -0.6,0.95,0.42,   0.15,0.25,0.04, C.xmas_red)    -- 袜子
    B(p,  0.6,0.95,0.42,   0.15,0.25,0.04, C.fab_green)
end

local function buildSnowman(p)
    S(p, 0,0.45,0,         0.90, C.snow)                  -- 底球
    S(p, 0,0.95,0,         0.65, C.snow)                  -- 中球
    S(p, 0,1.32,0,         0.45, C.snow)                  -- 头
    Y(p, 0,1.58,0,         0.35,0.25, C.black)            -- 帽筒
    Y(p, 0,1.48,0,         0.50,0.04, C.black)            -- 帽檐
    Y(p, 0,1.32,0.25,      0.06,0.15, C.orange)           -- 鼻子
    S(p, 0,0.90,0.30,      0.06, C.black)                 -- 扣子
    S(p, 0,0.78,0.32,      0.06, C.black)
end

local function buildGiftPile(p)
    B(p, -0.4,0.25,0.2,    0.90,0.50,0.80, C.xmas_red)    -- 大礼物
    B(p,  0.5,0.20,-0.1,   0.70,0.40,0.70, C.fab_green)
    B(p, 0,0.55,0,         0.65,0.35,0.60, C.xmas_gold)   -- 中层
    B(p, -0.15,0.80,0.05,  0.45,0.25,0.40, C.fab_blue)    -- 小礼物
    B(p, -0.4,0.25,0.2,    0.08,0.52,0.82, C.xmas_gold)   -- 丝带
    B(p,  0.5,0.20,-0.1,   0.72,0.42,0.08, C.xmas_red)
end

local function buildGingerbreadHouse(p)
    B(p, 0,0.40,0,         1.6,0.80,1.4, C.ginger)        -- 房体
    B(p, 0,0.90,0,         1.8,0.15,1.5, C.choco)         -- 屋顶
    B(p, 0,0.85,0.72,      1.5,0.06,0.04, C.icing)        -- 糖霜
    B(p, 0,0.85,-0.72,     1.5,0.06,0.04, C.icing)
    B(p, 0,0.30,0.72,      0.35,0.45,0.04, C.xmas_red)    -- 门
    B(p, -0.45,0.50,0.72,  0.22,0.22,0.04, C.candy_p)     -- 窗
    B(p,  0.45,0.50,0.72,  0.22,0.22,0.04, C.candy_m)
    S(p, -0.6,0.82,0.5,    0.10, C.cherry)                -- 糖果装饰
    S(p,  0.6,0.82,-0.5,   0.10, C.candy_p)
end

-- ============================================================================
-- 主题 16：书房 (Study Room)
-- ============================================================================

local function buildWritingDesk(p)
    B(p, 0,0.72,0,         2.6,0.08,1.2, C.mahogany)      -- 桌面
    B(p, -1.1,0.35,0,      0.08,0.68,1.0, C.mahogany)     -- 左侧板
    B(p,  1.1,0.35,0,      0.08,0.68,1.0, C.mahogany)     -- 右侧板
    B(p, 0,0.25,-0.50,     2.0,0.04,0.08, C.mahogany)     -- 横撑
    -- 书本
    B(p, -0.6,0.82,0.2,    0.40,0.22,0.30, C.fab_red)
    B(p, -0.2,0.84,0.3,    0.10,0.18,0.25, C.ink_blue)
    -- 墨水瓶
    Y(p, 0.5,0.82,0.2,     0.10,0.12, C.ink_blue)
    -- 台灯
    Y(p, 0.8,0.82,0,       0.06,0.25, C.brass)
    S(p, 0.8,1.00,0.05,    0.22, C.green_lamp)
end

local function buildGlobeStand(p)
    Y(p, 0,0.30,0,         0.10,0.60, C.brass)            -- 立柱
    Y(p, 0,0.05,0,         0.45,0.10, C.brass)            -- 底座
    S(p, 0,0.72,0,         0.70, C.ocean)                 -- 地球仪
    B(p, 0,0.72,0,         0.02,0.75,0.02, C.brass)       -- 轴
    Y(p, 0,0.72,0,         0.80,0.03, C.brass)            -- 赤道环
end

local function buildOldBookcase(p)
    B(p, 0,0.80,0,         2.2,1.60,0.50, C.mahogany)     -- 框架
    B(p, 0,0.20,0.02,      2.0,0.04,0.42, C.mahogany)     -- 隔板1
    B(p, 0,0.55,0.02,      2.0,0.04,0.42, C.mahogany)     -- 隔板2
    B(p, 0,0.90,0.02,      2.0,0.04,0.42, C.mahogany)     -- 隔板3
    B(p, 0,1.25,0.02,      2.0,0.04,0.42, C.mahogany)     -- 隔板4
    B(p, -0.6,0.38,0.05,   0.50,0.28,0.30, C.ink_blue)
    B(p,  0.2,0.38,0.05,   0.30,0.28,0.28, C.fab_red)
    B(p,  0.7,0.38,0.05,   0.40,0.28,0.25, C.fab_green)
    B(p, -0.3,0.72,0.05,   0.55,0.28,0.30, C.parchment)
    B(p,  0.5,0.72,0.05,   0.35,0.28,0.28, C.wood_dark)
end

local function buildChessTable(p)
    Y(p, 0,0.30,0,         0.15,0.60, C.mahogany)         -- 桌腿
    Y(p, 0,0.05,0,         0.55,0.10, C.mahogany)         -- 底座
    Y(p, 0,0.62,0,         0.90,0.06, C.mahogany)         -- 桌面
    -- 棋盘
    B(p, 0,0.66,0,         0.60,0.02,0.60, C.parchment)
    B(p, -0.08,0.66,-0.08, 0.12,0.03,0.12, C.black)       -- 黑格
    B(p,  0.08,0.66,0.08,  0.12,0.03,0.12, C.black)
    -- 棋子
    Y(p, -0.15,0.72,0.15,  0.06,0.08, C.white)
    Y(p,  0.10,0.72,-0.10, 0.06,0.10, C.black)
    S(p, -0.15,0.78,0.15,  0.06, C.white)
end

local function buildReadingChair(p)
    B(p, 0,0.22,0,         1.4,0.44,1.2, C.leather)       -- 底座
    B(p, 0,0.52,0.05,      1.1,0.18,0.95, C.parchment)    -- 坐垫
    B(p, 0,0.72,-0.50,     1.4,0.60,0.14, C.leather)      -- 靠背
    B(p, -0.62,0.42,0,     0.14,0.30,1.0, C.leather)      -- 扶手
    B(p,  0.62,0.42,0,     0.14,0.30,1.0, C.leather)
    S(p, 0,1.05,-0.50,     0.18, C.brass)                 -- 靠背装饰
end

-- ============================================================================
-- 主题 17：音乐教室 (Music Room)
-- ============================================================================

local function buildPiano(p)
    B(p, 0,0.55,0,         2.8,0.10,1.2, C.piano_b)       -- 琴盖
    B(p, 0,0.30,0,         2.8,0.60,1.2, C.piano_b)       -- 琴身
    -- 键盘
    B(p, 0,0.52,0.55,      2.4,0.04,0.18, C.piano_w)      -- 白键
    B(p, -0.3,0.54,0.50,   0.08,0.04,0.10, C.black)       -- 黑键
    B(p,  0.1,0.54,0.50,   0.08,0.04,0.10, C.black)
    B(p,  0.5,0.54,0.50,   0.08,0.04,0.10, C.black)
    B(p, -0.8,0.54,0.50,   0.08,0.04,0.10, C.black)
    -- 谱架
    B(p, 0,0.72,-0.15,     1.0,0.45,0.04, C.piano_b)
    B(p, 0,0.82,-0.15,     0.60,0.08,0.03, C.parchment)   -- 乐谱
end

local function buildDrumKit(p)
    -- 底鼓
    Y(p, 0,0.35,0,         0.90,0.50, C.fab_red)
    Y(p, 0,0.35,0.26,      0.85,0.04, C.drum_skin)        -- 鼓皮
    -- 小鼓
    Y(p, -0.55,0.65,0.25,  0.45,0.20, C.metal)
    Y(p, -0.55,0.76,0.25,  0.42,0.03, C.drum_skin)
    -- 镲
    Y(p,  0.60,0.85,0.15,  0.45,0.02, C.copper)
    Y(p,  0.60,0.45,0.15,  0.04,0.80, C.chrome)           -- 镲架
    -- 地鼓
    Y(p,  0.10,0.20,-0.40, 0.50,0.35, C.fab_red)
end

local function buildGuitarStand(p)
    B(p, 0,0.30,0,         0.50,0.06,0.40, C.metal)       -- 底座
    B(p, 0,0.35,0.15,      0.04,0.12,0.04, C.metal)       -- 支撑
    B(p, 0,0.45,0.15,      0.12,0.06,0.06, C.metal)       -- 托架
    -- 吉他琴身
    S(p, 0,0.60,0,         0.55, C.wood_light)            -- 主体
    S(p, 0,0.85,0,         0.40, C.wood_light)            -- 上部
    B(p, 0,1.15,0,         0.08,0.35,0.06, C.wood_dark)   -- 琴颈
    S(p, 0,1.35,0,         0.12, C.wood_dark)             -- 琴头
    Y(p, 0,0.60,0.05,      0.12,0.04, C.black)            -- 音孔
end

local function buildMusicStand(p)
    Y(p, 0,0.55,0,         0.05,1.10, C.metal_dark)       -- 杆
    Y(p, 0,0.04,0,         0.35,0.08, C.metal_dark)       -- 底座
    B(p, 0,1.05,0.05,      0.60,0.45,0.03, C.metal_dark)  -- 谱架
    B(p, 0,1.00,0.06,      0.50,0.06,0.04, C.parchment)   -- 乐谱
    B(p, 0,0.85,0.06,      0.55,0.03,0.04, C.metal_dark)  -- 底边
end

local function buildXylophone(p)
    B(p, 0,0.35,0,         2.2,0.06,0.80, C.wood_light)   -- 框架
    B(p, -1.0,0.18,0.30,   0.06,0.34,0.06, C.metal)       -- 腿
    B(p,  1.0,0.18,0.30,   0.06,0.34,0.06, C.metal)
    B(p, -1.0,0.18,-0.30,  0.06,0.34,0.06, C.metal)
    B(p,  1.0,0.18,-0.30,  0.06,0.34,0.06, C.metal)
    -- 琴键
    B(p, -0.7,0.40,0,      0.18,0.04,0.65, C.plastic_r)
    B(p, -0.4,0.40,0,      0.18,0.04,0.60, C.orange)
    B(p, -0.1,0.40,0,      0.18,0.04,0.55, C.plastic_y)
    B(p,  0.2,0.40,0,      0.18,0.04,0.50, C.plastic_g)
    B(p,  0.5,0.40,0,      0.18,0.04,0.45, C.plastic_b)
    B(p,  0.8,0.40,0,      0.18,0.04,0.40, C.circus_p)
end

-- ============================================================================
-- 主题 18：露营地 (Campsite)
-- ============================================================================

local function buildCampfire(p)
    -- 石头围圈
    S(p, -0.35,0.10,0.25,  0.22, C.stone)
    S(p,  0.35,0.10,0.25,  0.22, C.stone)
    S(p, -0.35,0.10,-0.25, 0.22, C.stone)
    S(p,  0.35,0.10,-0.25, 0.22, C.stone)
    S(p,  0.0,0.10,0.40,   0.20, C.stone)
    S(p,  0.0,0.10,-0.40,  0.20, C.stone)
    -- 柴火
    Y(p, -0.10,0.12,0,     0.08,0.30, C.log)
    Y(p,  0.10,0.12,0.05,  0.08,0.28, C.log)
    -- 火焰
    S(p, 0,0.35,0,         0.25, C.flame)
    S(p, 0.05,0.48,0,      0.15, C.yellow)
end

local function buildTent(p)
    -- 三角帐篷（用 Box 近似）
    B(p, 0,0.55,0,         2.2,1.10,1.6, C.tent_o)        -- 帐篷主体
    B(p, 0,0.52,0.82,      1.8,0.90,0.04, C.tent_g)       -- 门帘
    Y(p, 0,1.15,0,         0.04,0.15, C.wood)             -- 顶杆露出
    B(p, 0,0.05,0,         2.4,0.10,1.8, C.soil)          -- 地面
end

local function buildLogBench(p)
    Y(p, -0.70,0.18,0,     0.35,0.36, C.log)              -- 左树桩
    Y(p,  0.70,0.18,0,     0.35,0.36, C.log)              -- 右树桩
    B(p, 0,0.38,0,         1.8,0.12,0.35, C.log)          -- 横木
    Y(p, 0,0.50,0.55,      0.06,0.40, C.wood)             -- 烤叉
    S(p, 0,0.72,0.55,      0.10, C.marshmallow)           -- 棉花糖
end

local function buildCooler(p)
    B(p, 0,0.28,0,         1.2,0.56,0.70, C.plastic_b)    -- 箱体
    B(p, 0,0.58,0,         1.25,0.06,0.75, C.white)       -- 盖子
    B(p, -0.45,0.60,0,     0.15,0.06,0.04, C.metal)       -- 把手
    B(p,  0.45,0.60,0,     0.15,0.06,0.04, C.metal)
    B(p, 0,0.14,0.36,      1.0,0.04,0.02, C.white)        -- 标签
end

local function buildLanternPost(p)
    Y(p, 0,0.55,0,         0.08,1.10, C.wood_dark)        -- 木柱
    B(p, 0,1.10,0,         0.35,0.35,0.35, C.brass)       -- 灯笼
    S(p, 0,1.10,0,         0.20, C.yellow)                -- 灯光
    B(p, 0,1.30,0,         0.08,0.06,0.08, C.brass)       -- 灯顶
    B(p, -0.20,0.05,0.20,  0.04,0.10,0.04, C.wood_dark)   -- 底座
    B(p,  0.20,0.05,-0.20, 0.04,0.10,0.04, C.wood_dark)
end

-- ============================================================================
-- 主题 19：日式庭院 (Japanese Garden)
-- ============================================================================

local function buildTorii(p)
    Y(p, -0.80,0.65,0,     0.15,1.30, C.torii_red)        -- 左柱
    Y(p,  0.80,0.65,0,     0.15,1.30, C.torii_red)        -- 右柱
    B(p, 0,1.28,0,         2.0,0.12,0.18, C.torii_red)    -- 上横梁（笠木）
    B(p, 0,1.10,0,         1.8,0.08,0.12, C.torii_red)    -- 下横梁（�的）
    B(p, -0.80,0.02,0,     0.25,0.04,0.25, C.zen_stone)   -- 柱基
    B(p,  0.80,0.02,0,     0.25,0.04,0.25, C.zen_stone)
end

local function buildStoneLantern(p)
    B(p, 0,0.08,0,         0.50,0.16,0.50, C.zen_stone)   -- 基座
    Y(p, 0,0.30,0,         0.18,0.30, C.zen_stone)        -- 竿
    B(p, 0,0.52,0,         0.55,0.15,0.55, C.zen_stone)   -- 火袋
    B(p, 0,0.52,0.28,      0.20,0.10,0.02, C.black)       -- 窗口
    B(p, 0,0.65,0,         0.65,0.08,0.65, C.zen_stone)   -- 笠
    S(p, 0,0.75,0,         0.15, C.zen_stone)             -- 宝珠
end

local function buildBambooFence(p)
    Y(p, -1.0,0.45,0,      0.08,0.90, C.bamboo)           -- 竹柱
    Y(p,  1.0,0.45,0,      0.08,0.90, C.bamboo)
    Y(p,  0.0,0.45,0,      0.08,0.90, C.bamboo)
    B(p, 0,0.75,0,         2.1,0.06,0.06, C.bamboo)       -- 上横
    B(p, 0,0.35,0,         2.1,0.06,0.06, C.bamboo)       -- 下横
    -- 填充竹条
    Y(p, -0.5,0.45,0,      0.05,0.80, C.bamboo)
    Y(p,  0.5,0.45,0,      0.05,0.80, C.bamboo)
    Y(p, -0.25,0.45,0,     0.05,0.80, C.bamboo)
    Y(p,  0.25,0.45,0,     0.05,0.80, C.bamboo)
    Y(p,  0.75,0.45,0,     0.05,0.80, C.bamboo)
end

local function buildZenRocks(p)
    -- 枯山水石组
    B(p, 0,0.05,0,         2.5,0.10,1.8, C.sand)          -- 沙面
    S(p, -0.5,0.25,0.2,    0.40, C.zen_stone)             -- 主石
    S(p, 0.4,0.18,-0.3,    0.28, C.zen_stone)             -- 副石
    S(p, 0.7,0.12,0.4,     0.18, C.zen_stone)             -- 小石
end

local function buildWoodenBridge(p)
    B(p, 0,0.45,0,         2.8,0.08,1.0, C.wood_light)    -- 桥面
    B(p, -1.2,0.35,0,      0.10,0.30,0.90, C.wood)        -- 左桥墩
    B(p,  1.2,0.35,0,      0.10,0.30,0.90, C.wood)        -- 右桥墩
    B(p, 0,0.55,0.48,      2.6,0.14,0.04, C.torii_red)    -- 栏杆
    B(p, 0,0.55,-0.48,     2.6,0.14,0.04, C.torii_red)
end

-- ============================================================================
-- 主题 20：冰雪世界 (Ice World)
-- ============================================================================

local function buildIceberg(p)
    B(p, 0,0.30,0,         2.0,0.60,1.8, C.ice)           -- 主冰块
    B(p, 0.5,0.55,0.3,     0.80,0.30,0.60, C.ice)         -- 上层
    B(p, -0.4,0.50,-0.2,   0.60,0.25,0.50, C.frost)       -- 霜面
    S(p, 0.8,0.25,0.7,     0.35, C.dark_ice)              -- 碎冰
end

local function buildIceThrone(p)
    B(p, 0,0.15,0,         1.6,0.30,1.2, C.ice)           -- 底座
    B(p, 0,0.40,0.10,      1.2,0.20,0.85, C.frost)        -- 座面
    B(p, 0,0.85,-0.40,     1.4,0.80,0.12, C.ice)          -- 靠背
    B(p, -0.60,0.45,0,     0.12,0.30,0.90, C.ice)         -- 扶手
    B(p,  0.60,0.45,0,     0.12,0.30,0.90, C.ice)
    S(p, 0,1.28,-0.40,     0.22, C.aurora_g)              -- 极光宝石
end

local function buildFrozenTree(p)
    Y(p, 0,0.40,0,         0.30,0.80, C.frost)            -- 树干
    S(p, 0,0.90,0,         0.90, C.ice)                   -- 冰冠
    S(p, 0,1.25,0,         0.60, C.frost)                 -- 顶部
    -- 冰棱
    Y(p, -0.3,0.75,0.25,   0.04,0.25, C.ice)
    Y(p,  0.3,0.80,-0.20,  0.04,0.20, C.ice)
    Y(p,  0.0,0.85,0.30,   0.04,0.22, C.ice)
end

local function buildIgloo(p)
    S(p, 0,0.10,0,         2.0, C.snow)                   -- 主体（半球）
    B(p, 0,0.35,0.85,      0.60,0.55,0.40, C.snow)        -- 入口通道
    B(p, 0,0.20,1.0,       0.50,0.35,0.10, C.dark_ice)    -- 门洞
    Y(p, 0,0.05,0,         2.2,0.10, C.frost)             -- 雪地
end

local function buildIcePillar(p)
    Y(p, 0,0.60,0,         0.50,1.20, C.ice)              -- 冰柱
    Y(p, 0,0.05,0,         0.80,0.10, C.frost)            -- 底座
    S(p, 0,1.25,0,         0.40, C.frost)                 -- 顶部冰晶
    S(p, 0,1.45,0,         0.20, C.aurora_g)              -- 发光顶
    -- 碎冰装饰
    S(p, -0.30,0.20,0.25,  0.15, C.ice)
    S(p,  0.25,0.15,-0.30, 0.12, C.frost)
end

-- ============================================================================
-- 主题 21：马戏团 (Circus)
-- ============================================================================

local function buildCircusPodium(p)
    Y(p, 0,0.25,0,         2.0,0.50, C.stripe_r)          -- 底座
    Y(p, 0,0.52,0,         1.6,0.06, C.circus_g)          -- 金边
    -- 条纹装饰
    Y(p, 0,0.15,0,         2.02,0.08, C.stripe_w)
    Y(p, 0,0.35,0,         2.02,0.08, C.stripe_w)
    B(p, 0,0.55,0,         1.5,0.04,1.5, C.stripe_w)      -- 顶面
end

local function buildCannonProp(p)
    Y(p, 0,0.35,0,         0.60,0.70, C.metal_dark)       -- 炮筒
    node = B(p, 0,0.35,0,  0.65,0.10,0.65, C.circus_g)    -- 装饰环
    B(p, -0.5,0.18,0,      0.12,0.36,0.12, C.stripe_r)    -- 左轮架
    B(p,  0.5,0.18,0,      0.12,0.36,0.12, C.stripe_r)
    Y(p, -0.5,0.18,0,      0.30,0.06, C.metal_dark)       -- 轮
    Y(p,  0.5,0.18,0,      0.30,0.06, C.metal_dark)
    S(p, 0,0.75,0,         0.15, C.yellow)                -- 炮口火星
end

local function buildJugglingBarrel(p)
    Y(p, 0,0.35,0,         0.80,0.70, C.stripe_r)         -- 桶身
    Y(p, 0,0.08,0,         0.82,0.06, C.circus_g)         -- 金环下
    Y(p, 0,0.62,0,         0.82,0.06, C.circus_g)         -- 金环上
    -- 彩球
    S(p, -0.15,0.80,0.10,  0.18, C.plastic_r)
    S(p,  0.15,0.85,-0.05, 0.18, C.plastic_b)
    S(p,  0.0,0.90,0.15,   0.18, C.plastic_y)
end

local function buildTrapezePlatform(p)
    B(p, 0,1.20,0,         2.0,0.10,0.80, C.stripe_r)     -- 高台
    Y(p, -0.8,0.60,0,      0.10,1.20, C.metal)            -- 左柱
    Y(p,  0.8,0.60,0,      0.10,1.20, C.metal)            -- 右柱
    B(p, 0,1.28,0,         2.2,0.06,0.06, C.metal)        -- 横杆
    -- 梯子
    B(p, -0.8,0.40,-0.30,  0.06,0.06,0.50, C.metal)
    B(p, -0.8,0.70,-0.30,  0.06,0.06,0.50, C.metal)
    B(p, -0.8,1.00,-0.30,  0.06,0.06,0.50, C.metal)
end

local function buildStarBalloon(p)
    -- 气球簇
    S(p, -0.2,1.10,0.10,   0.45, C.stripe_r)
    S(p,  0.2,1.15,-0.05,  0.40, C.plastic_y)
    S(p,  0.0,1.25,0.15,   0.35, C.plastic_b)
    -- 线
    Y(p, -0.2,0.55,0.10,   0.02,0.70, C.gray)
    Y(p,  0.2,0.55,-0.05,  0.02,0.70, C.gray)
    Y(p,  0.0,0.65,0.15,   0.02,0.55, C.gray)
    -- 配重
    B(p, 0,0.10,0,         0.40,0.20,0.40, C.circus_g)
end

-- ============================================================================
-- 主题 22：蒸汽朋克 (Steampunk)
-- ============================================================================

local function buildGearTower(p)
    Y(p, 0,0.45,0,         0.50,0.90, C.steam_br)         -- 主塔
    Y(p, 0,0.05,0,         0.80,0.10, C.steam_co)         -- 底座
    -- 齿轮
    Y(p, -0.30,0.55,0.30,  0.50,0.06, C.gear_gold)
    Y(p,  0.25,0.75,-0.25, 0.40,0.06, C.gear_gold)
    Y(p,  0.35,0.35,0.20,  0.30,0.06, C.steam_co)
    -- 管道
    Y(p, 0,0.95,0,         0.15,0.10, C.steam_pipe)
    S(p, 0,1.05,0,         0.12, C.steam_co)
end

local function buildSteamPipe(p)
    -- 大管道
    Y(p, 0,0.30,0,         0.50,0.60, C.steam_pipe)
    B(p, 0,0.30,0,         0.55,0.08,0.55, C.steam_co)    -- 环箍
    -- 支架
    B(p, -0.6,0.30,0,      0.08,0.60,0.55, C.steam_br)
    B(p,  0.6,0.30,0,      0.08,0.60,0.55, C.steam_br)
    -- 阀门
    Y(p, 0,0.65,0,         0.20,0.08, C.steam_co)
    Y(p, 0,0.75,0,         0.04,0.15, C.steam_co)
    B(p, 0,0.85,0,         0.15,0.04,0.04, C.gear_gold)   -- 手柄
    -- 蒸汽
    S(p, 0.3,0.70,0.3,     0.15, C.white)
end

local function buildClockwork(p)
    Y(p, 0,0.50,0,         1.2,1.00, C.steam_br)          -- 圆形底座
    Y(p, 0,1.02,0,         1.0,0.06, C.steam_co)          -- 表面
    Y(p, 0,1.05,0,         1.05,0.04, C.gear_gold)        -- 金边
    -- 指针
    B(p, 0,1.08,0.05,      0.04,0.35,0.02, C.gear_gold)   -- 长针
    B(p, 0.08,1.08,-0.02,  0.25,0.04,0.02, C.gear_gold)   -- 短针
    S(p, 0,1.08,0,         0.08, C.gear_gold)             -- 中心轴
    -- 底座齿轮
    Y(p, -0.45,0.20,0.40,  0.35,0.05, C.gear_gold)
    Y(p,  0.45,0.15,-0.35, 0.28,0.05, C.steam_co)
end

local function buildSteamEngine(p)
    B(p, 0,0.35,0,         2.2,0.70,1.2, C.steam_br)      -- 机体
    Y(p, -0.8,0.75,0,      0.40,0.15, C.steam_pipe)       -- 烟囱
    Y(p, -0.8,0.90,0,      0.45,0.06, C.steam_co)         -- 烟囱口
    S(p, -0.8,1.00,0,      0.15, C.white)                 -- 蒸汽
    -- 齿轮和活塞
    Y(p, 0.5,0.55,0.62,    0.50,0.06, C.gear_gold)        -- 侧齿轮
    B(p, 0.5,0.55,0.68,    0.06,0.20,0.06, C.steam_co)    -- 活塞杆
    -- 窗
    B(p, 0,0.50,0.62,      0.30,0.20,0.02, C.steam_gl)
end

local function buildAirshipMooring(p)
    Y(p, 0,0.65,0,         0.12,1.30, C.steam_pipe)       -- 系泊柱
    Y(p, 0,0.05,0,         0.55,0.10, C.steam_co)         -- 底座
    B(p, 0,1.32,0,         0.30,0.06,0.30, C.steam_co)    -- 顶台
    -- 缆绳
    Y(p, 0.15,1.50,0.15,   0.02,0.30, C.gray)
    -- 小飞艇
    S(p, 0.4,1.80,0.4,     0.50, C.steam_gl)              -- 气囊
    B(p, 0.4,1.62,0.4,     0.30,0.10,0.15, C.steam_br)    -- 吊舱
end

-- ============================================================================
-- 主题 23：天空之城 (Sky City)
-- ============================================================================

local function buildFloatingIsland(p)
    -- 漂浮岛
    S(p, 0,0.10,0,         2.5, C.sky_stone)              -- 岩石基底
    B(p, 0,0.50,0,         2.0,0.15,1.8, C.soil)          -- 泥土层
    B(p, 0,0.60,0,         1.8,0.06,1.6, C.leaf)          -- 草地
    -- 小树
    Y(p, 0.4,0.80,0.3,     0.10,0.30, C.wood_dark)
    S(p, 0.4,1.00,0.3,     0.35, C.leaf)
    -- 藤蔓垂下
    Y(p, -0.6,0.05,-0.5,   0.04,0.40, C.vine)
    Y(p,  0.7,0.00,0.4,    0.04,0.35, C.vine)
end

local function buildSkyPillar(p)
    Y(p, 0,0.65,0,         0.60,1.30, C.sky_stone)        -- 石柱
    Y(p, 0,0.05,0,         0.80,0.10, C.sky_stone)        -- 底座
    Y(p, 0,1.32,0,         0.75,0.06, C.sky_gold)         -- 金顶
    -- 刻纹
    Y(p, 0,0.40,0,         0.62,0.05, C.sky_gold)
    Y(p, 0,0.80,0,         0.62,0.05, C.sky_gold)
    S(p, 0,1.42,0,         0.18, C.crystal)               -- 水晶
end

local function buildCloudBridge(p)
    B(p, 0,0.30,0,         3.0,0.20,1.0, C.cloud)         -- 云桥面
    B(p, 0,0.25,0,         2.6,0.12,0.80, C.cloud)        -- 底部
    S(p, -1.2,0.35,0.3,    0.35, C.cloud)                 -- 云朵装饰
    S(p,  1.0,0.38,-0.25,  0.30, C.cloud)
    B(p, -1.4,0.50,0,      0.06,0.35,0.06, C.sky_gold)    -- 栏杆柱
    B(p,  1.4,0.50,0,      0.06,0.35,0.06, C.sky_gold)
    B(p, 0,0.65,0.50,      2.9,0.04,0.04, C.sky_gold)     -- 栏杆
end

local function buildSkyGarden(p)
    B(p, 0,0.20,0,         1.8,0.40,1.5, C.sky_stone)     -- 花坛
    B(p, 0,0.42,0,         1.6,0.06,1.3, C.soil)          -- 泥土
    S(p, -0.4,0.60,0.2,    0.25, C.flower_r)              -- 花
    S(p,  0.3,0.55,-0.3,   0.22, C.flower_y)
    S(p,  0.0,0.58,0.4,    0.20, C.pink)
    Y(p, -0.4,0.50,0.2,    0.03,0.12, C.vine)             -- 茎
    Y(p,  0.3,0.48,-0.3,   0.03,0.10, C.vine)
    -- 蝴蝶
    B(p, 0.5,0.80,0.3,     0.15,0.08,0.02, C.cyan)
end

local function buildWindmill(p)
    Y(p, 0,0.55,0,         0.80,1.10, C.sky_stone)        -- 塔身
    Y(p, 0,1.12,0,         0.60,0.06, C.sky_gold)         -- 顶环
    -- 风车叶
    B(p, 0,1.15,0.42,      0.10,0.70,0.04, C.cloud)
    B(p, 0,1.15,0.42,      0.70,0.10,0.04, C.cloud)
    S(p, 0,1.15,0.44,      0.12, C.sky_gold)              -- 中心轴
    -- 底部台阶
    B(p, 0,0.05,0.45,      0.50,0.10,0.20, C.sky_stone)
end

-- ============================================================================
-- 主题 24：魔法塔 (Wizard Tower)
-- ============================================================================

local function buildSpellbookAltar(p)
    B(p, 0,0.30,0,         1.4,0.60,1.0, C.dark_wood)     -- 祭坛
    B(p, 0,0.62,0,         1.5,0.06,1.1, C.arcane)        -- 台面
    -- 魔法书
    B(p, 0,0.72,0,         0.55,0.10,0.40, C.dark_wood)   -- 书
    B(p, 0,0.74,0.01,      0.50,0.06,0.36, C.parchment)   -- 内页
    -- 发光符文
    S(p, -0.5,0.72,0.3,    0.12, C.rune_glow)
    S(p,  0.4,0.72,-0.2,   0.10, C.spell_p)
end

local function buildCrystalBall(p)
    Y(p, 0,0.20,0,         0.60,0.40, C.arcane)           -- 底座
    B(p, 0,0.42,0,         0.55,0.06,0.55, C.dark_wood)   -- 托盘
    S(p, 0,0.62,0,         0.50, C.crystal)               -- 水晶球
    S(p, 0,0.62,0,         0.25, C.rune_glow)             -- 内光
    -- 符文环
    Y(p, 0,0.62,0,         0.60,0.04, C.spell_p)
end

local function buildPotionShelf(p)
    B(p, 0,0.65,0,         2.0,1.30,0.45, C.dark_wood)    -- 架体
    B(p, 0,0.25,0.02,      1.8,0.04,0.38, C.dark_wood)    -- 隔板1
    B(p, 0,0.65,0.02,      1.8,0.04,0.38, C.dark_wood)    -- 隔板2
    B(p, 0,1.05,0.02,      1.8,0.04,0.38, C.dark_wood)    -- 隔板3
    -- 药水瓶
    Y(p, -0.5,0.38,0,      0.10,0.18, C.potion)
    Y(p, -0.2,0.36,0,      0.08,0.14, C.spell_p)
    Y(p,  0.3,0.37,0,      0.10,0.16, C.rune_glow)
    Y(p,  0.6,0.35,0,      0.08,0.12, C.cyan)
    S(p, -0.5,0.50,0,      0.08, C.potion)                -- 瓶塞
    S(p,  0.3,0.48,0,      0.07, C.rune_glow)
end

local function buildRuneCircle(p)
    Y(p, 0,0.06,0,         2.2,0.12, C.arcane)            -- 圆台
    Y(p, 0,0.13,0,         2.0,0.02, C.spell_p)           -- 符文环
    Y(p, 0,0.14,0,         1.5,0.02, C.rune_glow)         -- 内环
    -- 柱子
    Y(p, -0.8,0.35,0,      0.10,0.45, C.arcane)
    Y(p,  0.8,0.35,0,      0.10,0.45, C.arcane)
    Y(p, 0,0.35,0.8,       0.10,0.45, C.arcane)
    S(p, -0.8,0.62,0,      0.15, C.magic_gem)             -- 宝石
    S(p,  0.8,0.62,0,      0.15, C.rune_glow)
    S(p, 0,0.62,0.8,       0.15, C.spell_p)
end

local function buildWizardChair(p)
    B(p, 0,0.20,0,         1.2,0.40,1.0, C.arcane)        -- 底座
    B(p, 0,0.48,0.05,      0.95,0.16,0.80, C.fab_purple)  -- 坐垫
    B(p, 0,0.90,-0.40,     1.2,0.80,0.12, C.arcane)       -- 高靠背
    S(p, 0,1.35,-0.40,     0.20, C.magic_gem)             -- 顶部宝石
    B(p, -0.52,0.45,0,     0.12,0.25,0.85, C.arcane)      -- 扶手
    B(p,  0.52,0.45,0,     0.12,0.25,0.85, C.arcane)
    S(p, -0.52,0.60,0.35,  0.10, C.rune_glow)             -- 扶手宝石
    S(p,  0.52,0.60,0.35,  0.10, C.rune_glow)
end

-- ============================================================================
-- 主题定义：每个物品 { name, topY, radius, build }
--   topY   = 可站立表面相对物品底部的 Y（m）
--   radius = 用于平台间距计算的碰撞半径（m）
-- ============================================================================

local Themes = {
    -- ====== 室内生活 ======
    -- 1. 客厅
    {
        name = "客厅",
        color = Color(0.3, 0.5, 0.35),
        objects = {
            { name = "沙发",     topY = 0.70, radius = 1.6, build = buildSofa },
            { name = "茶几",     topY = 0.46, radius = 1.2, build = buildCoffeeTable },
            { name = "单人椅",   topY = 0.60, radius = 0.9, build = buildArmchair },
            { name = "电视柜",   topY = 0.65, radius = 1.5, build = buildTVCabinet },
            { name = "书架",     topY = 1.50, radius = 1.1, build = buildBookshelf },
        },
    },
    -- 2. 厨房
    {
        name = "厨房",
        color = Color(0.5, 0.45, 0.35),
        objects = {
            { name = "冰箱",     topY = 1.80, radius = 0.8, build = buildFridge },
            { name = "餐桌",     topY = 0.76, radius = 1.5, build = buildDiningTable },
            { name = "厨房台面", topY = 0.89, radius = 1.6, build = buildKitchenCounter },
            { name = "灶台锅组", topY = 0.68, radius = 1.1, build = buildPotSet },
        },
    },
    -- 3. 浴室
    {
        name = "浴室",
        color = Color(0.45, 0.65, 0.75),
        objects = {
            { name = "浴缸",     topY = 0.60, radius = 1.4, build = buildBathtub },
            { name = "马桶",     topY = 0.50, radius = 0.5, build = buildToilet },
            { name = "洗手台",   topY = 0.85, radius = 0.8, build = buildSink },
            { name = "洗衣机",   topY = 0.94, radius = 0.7, build = buildWashingMachine },
            { name = "毛巾架",   topY = 1.10, radius = 0.6, build = buildTowelRack },
        },
    },
    -- ====== 室外探索 ======
    -- 4. 花园
    {
        name = "花园",
        color = Color(0.28, 0.55, 0.22),
        objects = {
            { name = "花盆",     topY = 0.60, radius = 0.7, build = buildFlowerPot },
            { name = "长椅",     topY = 0.46, radius = 1.5, build = buildGardenBench },
            { name = "独轮车",   topY = 0.52, radius = 0.9, build = buildWheelbarrow },
            { name = "鸟浴盆",   topY = 0.78, radius = 0.7, build = buildBirdBath },
            { name = "栅栏门",   topY = 0.90, radius = 1.3, build = buildFenceGate },
        },
    },
    -- 5. 游乐场
    {
        name = "游乐场",
        color = Color(0.65, 0.45, 0.20),
        objects = {
            { name = "滑梯",     topY = 1.15, radius = 1.5, build = buildSlide },
            { name = "跷跷板",   topY = 0.49, radius = 1.8, build = buildSeesaw },
            { name = "秋千架",   topY = 2.20, radius = 1.7, build = buildSwingFrame },
            { name = "沙坑",     topY = 0.36, radius = 1.2, build = buildSandbox },
        },
    },
    -- 6. 运动场
    {
        name = "运动场",
        color = Color(0.3, 0.4, 0.5),
        objects = {
            { name = "领奖台",   topY = 1.00, radius = 2.0, build = buildPodium },
            { name = "体操垫",   topY = 0.24, radius = 1.8, build = buildGymMat },
            { name = "跨栏",     topY = 0.76, radius = 1.3, build = buildHurdle },
            { name = "滑板",     topY = 0.20, radius = 1.2, build = buildSkateboard },
            { name = "篮球架",   topY = 0.50, radius = 1.1, build = buildBasketballHoop },
        },
    },
    -- ====== 室内娱乐 ======
    -- 7. 台球室
    {
        name = "台球室",
        color = Color(0.2, 0.35, 0.2),
        objects = {
            { name = "台球桌",   topY = 0.78, radius = 1.8, build = buildPoolTable },
            { name = "吧台椅",   topY = 0.91, radius = 0.8, build = buildBarStool },
            { name = "球杆架",   topY = 1.30, radius = 1.2, build = buildCueRack },
            { name = "记分牌",   topY = 1.30, radius = 1.3, build = buildScoreBoard },
        },
    },
    -- ====== 冒险世界 ======
    -- 8. 海洋
    {
        name = "海洋",
        color = Color(0.15, 0.40, 0.65),
        objects = {
            { name = "宝箱",     topY = 0.66, radius = 0.9, build = buildTreasureChest },
            { name = "船锚",     topY = 1.12, radius = 0.6, build = buildAnchor },
            { name = "灯塔",     topY = 1.37, radius = 0.8, build = buildLighthouse },
            { name = "珊瑚",     topY = 0.82, radius = 0.9, build = buildCoral },
            { name = "小船",     topY = 0.55, radius = 1.5, build = buildRowboat },
        },
    },
    -- 9. 中世纪城堡
    {
        name = "中世纪",
        color = Color(0.45, 0.38, 0.35),
        objects = {
            { name = "王座",     topY = 0.54, radius = 1.0, build = buildThrone },
            { name = "木桶",     topY = 0.87, radius = 0.6, build = buildBarrel },
            { name = "铁砧",     topY = 0.47, radius = 0.7, build = buildAnvil },
            { name = "盾牌架",   topY = 1.10, radius = 1.0, build = buildShieldRack },
            { name = "火把架",   topY = 1.28, radius = 0.4, build = buildTorchStand },
        },
    },
    -- 10. 工地
    {
        name = "工地",
        color = Color(0.60, 0.50, 0.20),
        objects = {
            { name = "脚手架",   topY = 1.54, radius = 1.1, build = buildScaffolding },
            { name = "水泥袋",   topY = 0.90, radius = 0.8, build = buildCementBags },
            { name = "交通锥",   topY = 0.47, radius = 0.4, build = buildTrafficCone },
            { name = "塔吊底座", topY = 0.50, radius = 1.2, build = buildCraneBase },
            { name = "砖头堆",   topY = 0.48, radius = 0.9, build = buildBrickPile },
        },
    },
    -- ====== 节日主题 ======
    -- 11. 万圣节
    {
        name = "万圣节",
        color = Color(0.35, 0.18, 0.40),
        objects = {
            { name = "南瓜灯",   topY = 1.00, radius = 0.6, build = buildPumpkinLantern },
            { name = "墓碑",     topY = 0.95, radius = 0.7, build = buildTombstone },
            { name = "大锅",     topY = 0.65, radius = 0.6, build = buildCauldron },
            { name = "棺材",     topY = 0.55, radius = 1.2, build = buildCoffin },
            { name = "女巫帽",   topY = 0.88, radius = 0.9, build = buildWitchHat },
        },
    },
    -- 12. 春节
    {
        name = "春节",
        color = Color(0.80, 0.15, 0.10),
        objects = {
            { name = "灯笼架",   topY = 1.50, radius = 0.6, build = buildLanternStand },
            { name = "大鼓",     topY = 0.92, radius = 0.7, build = buildDrum },
            { name = "舞狮头",   topY = 1.05, radius = 0.6, build = buildLionHead },
            { name = "福字屏风", topY = 1.12, radius = 1.0, build = buildFuScreen },
            { name = "鞭炮堆",   topY = 0.80, radius = 0.5, build = buildFirecrackerPile },
        },
    },
    -- 13. 圣诞节
    {
        name = "圣诞节",
        color = Color(0.15, 0.40, 0.18),
        objects = {
            { name = "圣诞树",   topY = 1.38, radius = 1.1, build = buildChristmasTree },
            { name = "壁炉",     topY = 1.16, radius = 1.3, build = buildFireplace },
            { name = "雪人",     topY = 0.95, radius = 0.6, build = buildSnowman },
            { name = "礼物堆",   topY = 0.93, radius = 0.8, build = buildGiftPile },
            { name = "姜饼屋",   topY = 0.98, radius = 1.0, build = buildGingerbreadHouse },
        },
    },
    -- ====== 奇幻终极 ======
    -- 14. 糖果乐园
    {
        name = "糖果乐园",
        color = Color(0.85, 0.55, 0.70),
        objects = {
            { name = "蛋糕",     topY = 0.80, radius = 1.1, build = buildCake },
            { name = "棒棒糖",   topY = 1.20, radius = 0.5, build = buildLollipop },
            { name = "冰淇淋",   topY = 0.95, radius = 0.5, build = buildIceCream },
            { name = "礼物盒",   topY = 0.95, radius = 0.9, build = buildGiftBox },
            { name = "拐杖糖",   topY = 1.12, radius = 0.3, build = buildCandyCane },
        },
    },
    -- 15. 太空
    {
        name = "太空",
        color = Color(0.2, 0.2, 0.4),
        objects = {
            { name = "火箭",     topY = 1.40, radius = 0.8, build = buildRocket },
            { name = "星球",     topY = 1.20, radius = 1.5, build = buildPlanet },
            { name = "卫星",     topY = 0.53, radius = 1.8, build = buildSatellite },
            { name = "飞碟",     topY = 0.28, radius = 1.6, build = buildUFO },
        },
    },
    -- ====== 新增主题 ======
    -- 16. 书房
    {
        name = "书房",
        color = Color(0.35, 0.25, 0.18),
        objects = {
            { name = "写字台",   topY = 0.76, radius = 1.4, build = buildWritingDesk },
            { name = "地球仪",   topY = 0.72, radius = 0.5, build = buildGlobeStand },
            { name = "古书柜",   topY = 1.60, radius = 1.2, build = buildOldBookcase },
            { name = "棋桌",     topY = 0.68, radius = 0.6, build = buildChessTable },
            { name = "阅读椅",   topY = 0.60, radius = 0.8, build = buildReadingChair },
        },
    },
    -- 17. 音乐教室
    {
        name = "音乐教室",
        color = Color(0.50, 0.35, 0.55),
        objects = {
            { name = "钢琴",     topY = 0.60, radius = 1.5, build = buildPiano },
            { name = "架子鼓",   topY = 0.76, radius = 0.8, build = buildDrumKit },
            { name = "吉他架",   topY = 1.35, radius = 0.5, build = buildGuitarStand },
            { name = "谱架",     topY = 1.10, radius = 0.4, build = buildMusicStand },
            { name = "木琴",     topY = 0.42, radius = 1.2, build = buildXylophone },
        },
    },
    -- 18. 露营地
    {
        name = "露营地",
        color = Color(0.45, 0.50, 0.25),
        objects = {
            { name = "篝火",     topY = 0.48, radius = 0.5, build = buildCampfire },
            { name = "帐篷",     topY = 1.10, radius = 1.3, build = buildTent },
            { name = "原木凳",   topY = 0.44, radius = 1.0, build = buildLogBench },
            { name = "冷藏箱",   topY = 0.61, radius = 0.7, build = buildCooler },
            { name = "露营灯柱", topY = 1.30, radius = 0.4, build = buildLanternPost },
        },
    },
    -- 19. 日式庭院
    {
        name = "日式庭院",
        color = Color(0.55, 0.50, 0.35),
        objects = {
            { name = "鸟居",     topY = 1.30, radius = 1.0, build = buildTorii },
            { name = "石灯笼",   topY = 0.75, radius = 0.5, build = buildStoneLantern },
            { name = "竹篱笆",   topY = 0.90, radius = 1.2, build = buildBambooFence },
            { name = "枯山水",   topY = 0.15, radius = 1.3, build = buildZenRocks },
            { name = "木桥",     topY = 0.49, radius = 1.5, build = buildWoodenBridge },
        },
    },
    -- 20. 冰雪世界
    {
        name = "冰雪世界",
        color = Color(0.65, 0.80, 0.92),
        objects = {
            { name = "冰山",     topY = 0.60, radius = 1.2, build = buildIceberg },
            { name = "冰王座",   topY = 0.50, radius = 0.9, build = buildIceThrone },
            { name = "冰封树",   topY = 1.25, radius = 0.6, build = buildFrozenTree },
            { name = "冰屋",     topY = 1.10, radius = 1.2, build = buildIgloo },
            { name = "冰柱",     topY = 1.25, radius = 0.5, build = buildIcePillar },
        },
    },
    -- 21. 马戏团
    {
        name = "马戏团",
        color = Color(0.80, 0.30, 0.25),
        objects = {
            { name = "表演台",   topY = 0.57, radius = 1.1, build = buildCircusPodium },
            { name = "人体大炮", topY = 0.70, radius = 0.8, build = buildCannonProp },
            { name = "杂耍桶",   topY = 0.70, radius = 0.5, build = buildJugglingBarrel },
            { name = "高空台",   topY = 1.25, radius = 1.1, build = buildTrapezePlatform },
            { name = "气球束",   topY = 1.25, radius = 0.5, build = buildStarBalloon },
        },
    },
    -- 22. 蒸汽朋克
    {
        name = "蒸汽朋克",
        color = Color(0.50, 0.35, 0.20),
        objects = {
            { name = "齿轮塔",   topY = 1.05, radius = 0.6, build = buildGearTower },
            { name = "蒸汽管道", topY = 0.60, radius = 0.7, build = buildSteamPipe },
            { name = "发条钟",   topY = 1.07, radius = 0.7, build = buildClockwork },
            { name = "蒸汽机",   topY = 0.70, radius = 1.2, build = buildSteamEngine },
            { name = "飞艇桩",   topY = 1.35, radius = 0.5, build = buildAirshipMooring },
        },
    },
    -- 23. 天空之城
    {
        name = "天空之城",
        color = Color(0.75, 0.80, 0.90),
        objects = {
            { name = "浮空岛",   topY = 0.63, radius = 1.4, build = buildFloatingIsland },
            { name = "天空石柱", topY = 1.35, radius = 0.5, build = buildSkyPillar },
            { name = "云桥",     topY = 0.40, radius = 1.6, build = buildCloudBridge },
            { name = "空中花园", topY = 0.45, radius = 1.0, build = buildSkyGarden },
            { name = "风车塔",   topY = 1.12, radius = 0.6, build = buildWindmill },
        },
    },
    -- 24. 魔法塔
    {
        name = "魔法塔",
        color = Color(0.25, 0.15, 0.45),
        objects = {
            { name = "魔法祭坛", topY = 0.72, radius = 0.9, build = buildSpellbookAltar },
            { name = "水晶球",   topY = 0.62, radius = 0.5, build = buildCrystalBall },
            { name = "药水架",   topY = 1.30, radius = 1.1, build = buildPotionShelf },
            { name = "符文阵",   topY = 0.14, radius = 1.2, build = buildRuneCircle },
            { name = "法师椅",   topY = 0.56, radius = 0.7, build = buildWizardChair },
        },
    },
}

-- ============================================================================
-- 公共 API
-- ============================================================================

--- 初始化材质和模型缓存（必须在 Start 后调用）
function ThemedObjects.Init()
    ensureModels()
    initColors()
end

--- 获取主题数量
function ThemedObjects.GetThemeCount()
    return #Themes
end

--- 根据主题索引获取主题表
---@param idx number  1-based
---@return table
function ThemedObjects.GetTheme(idx)
    return Themes[((idx - 1) % #Themes) + 1]
end

-- ============================================================================
-- 高度 → 主题映射（与天空阶段对应）
-- 将 15 个主题按氛围分配到 10 个高度区间
-- ============================================================================

-- 高度区间定义（与 Scene.lua 的 SKY_STAGES 一致）
-- 每个区间指定可用主题的索引列表（从 Themes 表中选取）
local HEIGHT_THEME_MAP = {
    -- 1. 清晨薄雾（0 ~ 200m）：温馨室内
    { heightStart = 0,    themeIndices = { 1, 16 } },         -- 客厅, 书房
    -- 2. 晴朗白天（200 ~ 500m）：家居日常
    { heightStart = 200,  themeIndices = { 2, 3 } },          -- 厨房, 浴室
    -- 3. 午后金光（500 ~ 900m）：室外花园
    { heightStart = 500,  themeIndices = { 4, 5, 17 } },      -- 花园, 游乐场, 音乐教室
    -- 4. 橙红黄昏（900 ~ 1400m）：运动挑战
    { heightStart = 900,  themeIndices = { 6, 7, 18 } },      -- 运动场, 台球室, 露营地
    -- 5. 紫色暮光（1400 ~ 2000m）：冒险海洋
    { heightStart = 1400, themeIndices = { 8, 19 } },         -- 海洋, 日式庭院
    -- 6. 星空夜幕（2000 ~ 2700m）：中世纪城堡
    { heightStart = 2000, themeIndices = { 9, 10 } },         -- 中世纪, 工地
    -- 7. 极光幻境（2700 ~ 3500m）：节日氛围
    { heightStart = 2700, themeIndices = { 11, 12, 23 } },    -- 万圣节, 春节, 天空之城
    -- 8. 平流层蓝（3500 ~ 4300m）：圣诞仙境
    { heightStart = 3500, themeIndices = { 13, 20 } },        -- 圣诞节, 冰雪世界
    -- 9. 太空边缘（4300 ~ 5000m）：糖果梦幻
    { heightStart = 4300, themeIndices = { 14, 21 } },        -- 糖果乐园, 马戏团
    -- 10. 深空星河（5000m+）：太空终极
    { heightStart = 5000, themeIndices = { 15, 22, 24 } },    -- 太空, 蒸汽朋克, 魔法塔
}

--- 根据高度获取对应区间的主题列表
---@param heightM number 当前高度（米）
---@return table 可用主题索引列表
local function getThemeIndicesForHeight(heightM)
    for i = #HEIGHT_THEME_MAP, 1, -1 do
        if heightM >= HEIGHT_THEME_MAP[i].heightStart then
            return HEIGHT_THEME_MAP[i].themeIndices
        end
    end
    return HEIGHT_THEME_MAP[1].themeIndices
end

--- 根据高度获取主题（在同一高度区间内的多个主题间按 platformIdx 轮换）
---@param heightM number 当前高度（米）
---@param platformIdx number 平台序号（用于在同区间多主题间轮换）
---@return table 主题表
function ThemedObjects.GetThemeForHeight(heightM, platformIdx)
    local indices = getThemeIndicesForHeight(heightM)
    -- 在同区间的多个主题间轮换（每 20 个平台切换一次）
    local subIdx = math.floor((platformIdx - 1) / 20) % #indices + 1
    return Themes[indices[subIdx]]
end

--- 根据高度获取主题颜色（用于休息平台）
---@param heightM number 当前高度（米）
---@param platformIdx number 平台序号
---@return Color
function ThemedObjects.GetThemeColorForHeight(heightM, platformIdx)
    local theme = ThemedObjects.GetThemeForHeight(heightM, platformIdx)
    return theme.color or Color(0.5, 0.5, 0.5)
end

--- 在指定节点上构建主题物品
---@param parent Node     父节点（已设好位置和旋转）
---@param objDef table    objects 数组中的一项
function ThemedObjects.Build(parent, objDef)
    objDef.build(parent)
end

return ThemedObjects
