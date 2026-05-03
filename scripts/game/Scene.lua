-- ============================================================================
-- game/Scene.lua - 场景创建 + Climber Animal 风格主题区域攀爬地图
-- v8: 经典模式(300平台) + 无尽模式(chunk动态生成/回收/难度递增)
-- ============================================================================

local Settings = require("config.Settings")
local ThemedObjects = require("game.ThemedObjects")

local SceneModule = {}

-- 弹床列表（在生成平台时动态添加）
-- 每项: {x, y, z, r=检测半径, vel=弹射速度, removed=bool}
local trampolines_ = {}

function SceneModule.GetTrampolines()
    return trampolines_
end

-- 旋转棍子障碍物列表
-- 每项: {node=旋转根节点, x, y, z, armLen=棍子半长, speed=角速度(deg/s), removed=bool}
local spinBars_ = {}

function SceneModule.GetSpinBars()
    return spinBars_
end

-- ============================================================================
-- 无尽模式状态
-- ============================================================================
-- chunk 跟踪表: chunks_[chunkIdx] = { nodes={}, minY, maxY, trampIdxStart, trampIdxEnd, spinIdxStart, spinIdxEnd }
local chunks_ = {}
local nextChunkIdx_ = 1     -- 下一个要生成的 chunk 编号
local highestChunkY_ = 0    -- 当前最高 chunk 的最高 Y
local classicMode_ = false  -- 是否为经典模式（有高度上限+终点台）
local classicFinished_ = false -- 经典模式是否已生成终点台

-- 螺旋状态（跨 chunk 持久化）
local spiral_ = {
    prevX = 0, prevZ = 0, prevR = 5.0,
    standY = 0, mainAngle = 0,
    lastObjIdx = -1,
    nextTrampAt = 0, nextSpinAt = 0,
    postTrampBoost = 0,
    globalPlatIdx = 0,       -- 全局平台编号（跨 chunk）
    placed = {},             -- 防重叠表（仅保留最近的平台）
}

-- 初始种子（用于存档恢复时从零重新生成）
local initialSeed_ = 0

-- ============================================================================
-- 伪随机数生成器（可控种子）
-- ============================================================================
local rng_state = 0
local function rng_seed(s) rng_state = s end
local function rng()
    rng_state = rng_state ~ (rng_state << 13)
    rng_state = rng_state ~ (rng_state >> 17)
    rng_state = rng_state ~ (rng_state << 5)
    rng_state = rng_state & 0x7FFFFFFF
    return rng_state / 0x7FFFFFFF
end
local function rng_range(a, b) return a + rng() * (b - a) end
local function rng_int(a, b) return math.floor(rng_range(a, b + 0.999)) end

-- ============================================================================
-- 获取可序列化的场景状态（用于存档）
-- ============================================================================
function SceneModule.GetSerializableState()
    return {
        initialSeed = initialSeed_,
    }
end

-- ============================================================================
-- 状态重置（修复返回菜单后残留 bug）
-- ============================================================================
function SceneModule.ResetState()
    trampolines_ = {}
    spinBars_ = {}
    chunks_ = {}
    nextChunkIdx_ = 1
    highestChunkY_ = 0
    classicMode_ = false
    classicFinished_ = false
    initialSeed_ = 0

    -- 天空系统重置
    skyZone_ = nil
    skyLight_ = nil
    skyboxNode_ = nil
    skyboxComp_ = nil
    skyMaterials_ = {}
    currentSkyTex_ = ""
    prevStageIdx_ = -1

    spiral_ = {
        prevX = 0, prevZ = 0, prevR = 5.0,
        standY = 0, mainAngle = 0,
        lastObjIdx = -1,
        nextTrampAt = 0, nextSpinAt = 0,
        postTrampBoost = 0,
        globalPlatIdx = 0,
        placed = {},
    }
end

-- ============================================================================
-- 地面装饰辅助
-- ============================================================================
local groundMats_ = {}
local boxMdl_, sphMdl_, cylMdl_

local function gMat(key, r, g, b, rough, metal)
    if not groundMats_[key] then
        local m = Material:new()
        m:SetTechnique(0, cache:GetResource("Technique", "Techniques/PBR/PBRNoTexture.xml"))
        m:SetShaderParameter("MatDiffColor", Color(r, g, b))
        m:SetShaderParameter("Roughness", Variant(rough or 0.7))
        m:SetShaderParameter("Metallic", Variant(metal or 0.0))
        groundMats_[key] = m
    end
    return groundMats_[key]
end

local function gMatUnlit(key, r, g, b)
    if not groundMats_[key] then
        local m = Material:new()
        m:SetTechnique(0, cache:GetResource("Technique", "Techniques/NoTextureUnlit.xml"))
        m:SetShaderParameter("MatDiffColor", Color(r, g, b))
        groundMats_[key] = m
    end
    return groundMats_[key]
end

local function ensureGMdl()
    if not boxMdl_ then
        boxMdl_ = cache:GetResource("Model", "Models/Box.mdl")
        sphMdl_ = cache:GetResource("Model", "Models/Sphere.mdl")
        cylMdl_ = cache:GetResource("Model", "Models/Cylinder.mdl")
    end
end

local function gB(p, nm, pos, sc, mat, dd)
    ensureGMdl()
    local n = p:CreateChild(nm); n.position = pos; n.scale = sc
    local sm = n:CreateComponent("StaticModel"); sm:SetModel(boxMdl_); sm:SetMaterial(mat)
    if dd then sm.drawDistance = dd end
    local b = n:CreateComponent("RigidBody"); b.mass = 0
    n:CreateComponent("CollisionShape"):SetBox(Vector3.ONE)
    return n
end

local function gS(p, nm, pos, sc, mat, dd)
    ensureGMdl()
    local n = p:CreateChild(nm); n.position = pos; n.scale = sc
    local sm = n:CreateComponent("StaticModel"); sm:SetModel(sphMdl_); sm:SetMaterial(mat)
    if dd then sm.drawDistance = dd end
    local b = n:CreateComponent("RigidBody"); b.mass = 0
    n:CreateComponent("CollisionShape"):SetSphere(1.0)
    return n
end

local function gY(p, nm, pos, sc, mat, dd)
    ensureGMdl()
    local n = p:CreateChild(nm); n.position = pos; n.scale = sc
    local sm = n:CreateComponent("StaticModel"); sm:SetModel(cylMdl_); sm:SetMaterial(mat)
    if dd then sm.drawDistance = dd end
    local b = n:CreateComponent("RigidBody"); b.mass = 0
    n:CreateComponent("CollisionShape"):SetCylinder(1.0, 1.0)
    return n
end

-- ============================================================================
-- 难度系数计算
-- ============================================================================
local function getDifficulty(height)
    local ecfg = Settings.Endless
    if height <= ecfg.DifficultyRampStart then return 0.0 end
    if height >= ecfg.DifficultyRampEnd then return 1.0 end
    return (height - ecfg.DifficultyRampStart) / (ecfg.DifficultyRampEnd - ecfg.DifficultyRampStart)
end

local function lerp(a, b, t) return a + (b - a) * t end

-- ============================================================================
-- 场景创建 — 经典模式
-- ============================================================================

---@return Scene
function SceneModule.Create()
    SceneModule.ResetState()

    local scene = Scene:new()
    scene:CreateComponent("Octree")
    scene:CreateComponent("PhysicsWorld")
    scene:CreateComponent("DebugRenderer")

    -- 初始化主题物品的材质和模型
    ThemedObjects.Init()

    SceneModule.CreateZone(scene)
    SceneModule.CreateLight(scene)
    SceneModule.CreateSkybox(scene)
    SceneModule.CreateGround(scene)
    SceneModule.CreateAirWalls(scene)
    SceneModule.CreateGroundScene(scene)

    -- 经典模式：使用 chunk 动态生成（固定种子 + 高度上限）
    classicMode_ = true
    classicFinished_ = false
    local cfg = Settings.MapGen
    initialSeed_ = cfg.Seed
    rng_seed(initialSeed_)
    spiral_.mainAngle = rng_range(0, 360)
    spiral_.nextTrampAt = rng_int(15, 25)
    spiral_.nextSpinAt = rng_int(8, 15)

    -- 生成前 3 个 chunk
    for _ = 1, 3 do
        SceneModule.GenerateChunk(scene)
    end

    log:Write(LOG_INFO, string.format(
        "[Scene] Classic mode initialized (chunk-based), seed=%d, maxHeight=%dm",
        initialSeed_, cfg.ClassicMaxHeight
    ))
    return scene
end

-- ============================================================================
-- 场景创建 — 无尽模式
-- ============================================================================

---@return Scene
function SceneModule.CreateEndless()
    SceneModule.ResetState()

    local scene = Scene:new()
    scene:CreateComponent("Octree")
    scene:CreateComponent("PhysicsWorld")
    scene:CreateComponent("DebugRenderer")

    ThemedObjects.Init()

    SceneModule.CreateZone(scene)
    SceneModule.CreateLight(scene)
    SceneModule.CreateSkybox(scene)
    SceneModule.CreateGround(scene)
    SceneModule.CreateAirWalls(scene)
    SceneModule.CreateGroundScene(scene)

    -- 无尽模式无高度上限
    classicMode_ = false
    classicFinished_ = false

    -- 初始化螺旋状态
    initialSeed_ = os.time()
    rng_seed(initialSeed_)  -- 无尽模式用随机种子
    spiral_.mainAngle = rng_range(0, 360)
    spiral_.nextTrampAt = rng_int(15, 25)
    spiral_.nextSpinAt = rng_int(8, 15)

    -- 生成前 3 个 chunk
    for _ = 1, 3 do
        SceneModule.GenerateChunk(scene)
    end

    log:Write(LOG_INFO, "[Scene] Endless mode initialized, 3 chunks generated")
    return scene
end

-- ============================================================================
-- 场景创建 — 从存档恢复无尽模式
-- ============================================================================

---@param savedState table  SaveManager 存储的 scene 状态
---@param playerY number    玩家存档时的 Y 坐标（用于确定需要生成到多高）
---@return Scene
function SceneModule.CreateEndlessFromState(savedState, playerY)
    SceneModule.ResetState()

    local scene = Scene:new()
    scene:CreateComponent("Octree")
    scene:CreateComponent("PhysicsWorld")
    scene:CreateComponent("DebugRenderer")

    ThemedObjects.Init()

    SceneModule.CreateZone(scene)
    SceneModule.CreateLight(scene)
    SceneModule.CreateSkybox(scene)
    SceneModule.CreateGround(scene)
    SceneModule.CreateAirWalls(scene)
    SceneModule.CreateGroundScene(scene)

    -- 使用保存的初始种子从零重新生成（确定性 RNG 保证结果一致）
    initialSeed_ = savedState.initialSeed
    rng_seed(initialSeed_)
    spiral_.mainAngle = rng_range(0, 360)
    spiral_.nextTrampAt = rng_int(15, 25)
    spiral_.nextSpinAt = rng_int(8, 15)

    -- 生成足够的 chunk 直到覆盖玩家位置上方
    local ecfg = Settings.Endless
    local targetY = playerY + ecfg.GenerateAhead
    local maxChunks = 500  -- 安全上限，防止死循环
    local chunkCount = 0
    while highestChunkY_ < targetY and chunkCount < maxChunks do
        SceneModule.GenerateChunk(scene)
        chunkCount = chunkCount + 1
    end

    log:Write(LOG_INFO, string.format(
        "[Scene] Endless mode RESTORED from save (seed=%d), %d chunks generated, playerY=%.1f",
        initialSeed_, chunkCount, playerY
    ))
    return scene
end

-- ============================================================================
-- 场景创建 — 从存档恢复经典模式
-- ============================================================================

---@param playerY number 玩家存档时的 Y 坐标
---@return Scene
function SceneModule.CreateClassicFromState(playerY)
    SceneModule.ResetState()

    local scene = Scene:new()
    scene:CreateComponent("Octree")
    scene:CreateComponent("PhysicsWorld")
    scene:CreateComponent("DebugRenderer")

    ThemedObjects.Init()

    SceneModule.CreateZone(scene)
    SceneModule.CreateLight(scene)
    SceneModule.CreateSkybox(scene)
    SceneModule.CreateGround(scene)
    SceneModule.CreateAirWalls(scene)
    SceneModule.CreateGroundScene(scene)

    -- 经典模式：固定种子，有高度上限
    classicMode_ = true
    classicFinished_ = false
    local cfg = Settings.MapGen
    initialSeed_ = cfg.Seed
    rng_seed(initialSeed_)
    spiral_.mainAngle = rng_range(0, 360)
    spiral_.nextTrampAt = rng_int(15, 25)
    spiral_.nextSpinAt = rng_int(8, 15)

    -- 生成足够的 chunk 直到覆盖玩家位置上方
    local ecfg = Settings.Endless
    local targetY = playerY + ecfg.GenerateAhead
    local maxChunks = 500
    local chunkCount = 0
    while highestChunkY_ < targetY and chunkCount < maxChunks and not classicFinished_ do
        SceneModule.GenerateChunk(scene)
        chunkCount = chunkCount + 1
    end

    log:Write(LOG_INFO, string.format(
        "[Scene] Classic mode RESTORED from save (seed=%d), %d chunks generated, playerY=%.1f",
        initialSeed_, chunkCount, playerY
    ))
    return scene
end

-- ============================================================================
-- 无尽模式: 生成一个 chunk（20 个平台）
-- ============================================================================
function SceneModule.GenerateChunk(scene)
    -- 经典模式已到达终点，不再生成
    if classicMode_ and classicFinished_ then return end

    local ecfg = Settings.Endless
    local chunkSize = ecfg.ChunkSize
    local chunkIdx = nextChunkIdx_
    nextChunkIdx_ = nextChunkIdx_ + 1

    local s = spiral_  -- 引用螺旋状态
    local chunkNodes = {}
    local chunkMinY = math.huge
    local chunkMaxY = -math.huge
    local trampIdxStart = #trampolines_ + 1
    local spinIdxStart = #spinBars_ + 1

    local vy = Settings.Player.JumpSpeed or 8.0
    local g  = 9.81
    local maxJumpH = vy * vy / (2 * g)

    local edgeGapMin   = 0.3
    local edgeGapMax   = 1.0
    local angleStepMin = 60
    local angleStepMax = 120
    local platformsPerTheme = 20

    local TRAMP_BOUNCE_MIN   = 5.0
    local TRAMP_BOUNCE_MAX   = 8.0
    local TRAMP_RADIUS       = 1.1
    local SPIN_ARM_MIN       = 1.5
    local SPIN_ARM_MAX       = 2.5

    for j = 1, chunkSize do
        s.globalPlatIdx = s.globalPlatIdx + 1
        local i = s.globalPlatIdx

        -- 难度系数
        local t = getDifficulty(s.standY)

        -- 按难度插值参数
        local minDy = lerp(ecfg.MinGapEasy, ecfg.MinGapHard, t)
        local maxDy = lerp(ecfg.MaxGapEasy, ecfg.MaxGapHard, t)
        maxDy = math.min(maxDy, maxJumpH * 0.80)
        local spinSpeedMax = lerp(150, ecfg.SpinSpeedMaxHard, t)
        local spinIntervalMin = math.floor(lerp(8, ecfg.SpinIntervalMinHard, t))
        local spinIntervalMax = math.floor(lerp(15, ecfg.SpinIntervalMaxHard, t))
        local trampIntervalMin = math.floor(lerp(15, ecfg.TrampIntervalMinHard, t))
        local trampIntervalMax = math.floor(lerp(25, ecfg.TrampIntervalMaxHard, t))

        -- 根据高度确定当前主题
        local theme = ThemedObjects.GetThemeForHeight(s.standY, i)
        local objects = theme.objects

        -- 是否在此位置放弹床
        local isTrampoline = (i == s.nextTrampAt)

        -- 随机选物品（避免连续重复）
        local objIdx = rng_int(1, #objects)
        if #objects > 1 and objIdx == s.lastObjIdx then
            objIdx = (objIdx % #objects) + 1
        end
        local obj = objects[objIdx]
        s.lastObjIdx = objIdx

        -- 1) 高度递增
        local dy
        if s.postTrampBoost > 0 then
            dy = s.postTrampBoost
            s.postTrampBoost = 0
        else
            dy = rng_range(minDy, maxDy)
        end
        s.standY = s.standY + dy

        -- 2) 水平距离
        local curR = isTrampoline and TRAMP_RADIUS or obj.radius
        local edgeGap = rng_range(edgeGapMin, edgeGapMax)
        local dist = s.prevR + curR + edgeGap

        -- 3) 大角度旋转
        s.mainAngle = s.mainAngle + rng_range(angleStepMin, angleStepMax)
        local angle = math.rad(s.mainAngle)

        -- 4) 新位置
        local newX = s.prevX + math.cos(angle) * dist
        local newZ = s.prevZ + math.sin(angle) * dist

        -- 5) 防重叠（只检查最近40个）
        local attempts = 0
        while attempts < 8 do
            local overlap = false
            local startCheck = math.max(1, #s.placed - 40)
            for pi = startCheck, #s.placed do
                local p = s.placed[pi]
                local dx = newX - p.x
                local dz = newZ - p.z
                local d2 = dx * dx + dz * dz
                local minSep = curR + p.r + 0.3
                if d2 < minSep * minSep then
                    overlap = true
                    break
                end
            end
            if not overlap then break end
            s.mainAngle = s.mainAngle + 20
            angle = math.rad(s.mainAngle)
            newX = s.prevX + math.cos(angle) * dist
            newZ = s.prevZ + math.sin(angle) * dist
            attempts = attempts + 1
        end

        -- 记录高度范围
        if s.standY < chunkMinY then chunkMinY = s.standY end
        if s.standY > chunkMaxY then chunkMaxY = s.standY end

        if isTrampoline then
            local bounceH = rng_range(TRAMP_BOUNCE_MIN, TRAMP_BOUNCE_MAX)
            SceneModule.CreateTrampoline(scene, newX, s.standY, newZ, bounceH)
            s.postTrampBoost = bounceH * rng_range(0.70, 0.85)
            s.nextTrampAt = i + rng_int(trampIntervalMin, trampIntervalMax)
            table.insert(s.placed, { x = newX, z = newZ, r = TRAMP_RADIUS })
            -- 记录弹床节点（最后一个子节点）
            local lastChild = scene:GetChild("Trampoline_" .. #trampolines_)
            if lastChild then table.insert(chunkNodes, lastChild) end
            s.prevX, s.prevZ = newX, newZ
            s.prevR = TRAMP_RADIUS
        else
            local node = scene:CreateChild(string.format("EP%d_%s_%s", i, theme.name, obj.name))
            node.position = Vector3(newX, s.standY - obj.topY, newZ)
            node:SetRotation(Quaternion(rng_range(0, 360), Vector3.UP))
            ThemedObjects.Build(node, obj)
            table.insert(chunkNodes, node)

            -- 旋转棍子障碍物
            if i == s.nextSpinAt and i > 5 then
                local armLen = rng_range(SPIN_ARM_MIN, SPIN_ARM_MAX)
                local speed  = rng_range(60, spinSpeedMax)
                if rng() > 0.5 then speed = -speed end
                SceneModule.CreateSpinBar(scene, newX, s.standY, newZ, armLen, speed)
                s.nextSpinAt = i + rng_int(spinIntervalMin, spinIntervalMax)
                -- 记录 spinBar 根节点
                local sbRoot = scene:GetChild("SpinBar_" .. #spinBars_)
                if sbRoot then table.insert(chunkNodes, sbRoot) end
            end

            table.insert(s.placed, { x = newX, z = newZ, r = curR })
            s.prevX, s.prevZ = newX, newZ
            s.prevR = curR
        end

        -- 经典模式高度上限检测：到达后生成终点台并停止
        if classicMode_ and s.standY >= Settings.MapGen.ClassicMaxHeight then
            s.standY = s.standY + 1.0
            s.mainAngle = s.mainAngle + 30
            local fa = math.rad(s.mainAngle)
            local finR = 5.0
            local fd = s.prevR + finR + 0.5
            local fx = s.prevX + math.cos(fa) * fd
            local fz = s.prevZ + math.sin(fa) * fd
            local finNode = SceneModule.CreateBoxPlatform(
                scene,
                Vector3(fx, s.standY - 0.25, fz),
                Vector3(10, 0.5, 10),
                Color(1.0, 0.85, 0.2)
            )
            table.insert(chunkNodes, finNode)
            if s.standY > chunkMaxY then chunkMaxY = s.standY end
            classicFinished_ = true
            log:Write(LOG_INFO, string.format(
                "[Scene] Classic mode FINISHED: peak=%.1fm, %d platforms generated",
                s.standY, s.globalPlatIdx
            ))
            break
        end

        -- 主题切换休息平台
        if i % platformsPerTheme == 0 then
            s.standY = s.standY + rng_range(minDy, minDy + 0.5)
            s.mainAngle = s.mainAngle + 45
            local ra = math.rad(s.mainAngle)
            local restR = 3.0
            local rd = s.prevR + restR + 0.5
            local rx = s.prevX + math.cos(ra) * rd
            local rz = s.prevZ + math.sin(ra) * rd

            local restNode = scene:CreateChild("RestPlat_" .. i)
            restNode.position = Vector3(rx, s.standY - 0.25, rz)
            restNode.scale = Vector3(6, 0.5, 6)
            local sm = restNode:CreateComponent("StaticModel")
            sm:SetModel(cache:GetResource("Model", "Models/Box.mdl"))
            local mat = Material:new()
            mat:SetTechnique(0, cache:GetResource("Technique", "Techniques/PBR/PBRNoTexture.xml"))
            mat:SetShaderParameter("MatDiffColor", theme.color or Color(0.5, 0.5, 0.5))
            mat:SetShaderParameter("Roughness", Variant(0.75))
            mat:SetShaderParameter("Metallic", Variant(0.0))
            sm:SetMaterial(mat)
            local body = restNode:CreateComponent("RigidBody")
            body.mass = 0
            restNode:CreateComponent("CollisionShape"):SetBox(Vector3.ONE)

            table.insert(chunkNodes, restNode)
            table.insert(s.placed, { x = rx, z = rz, r = restR })
            s.prevX, s.prevZ = rx, rz
            s.prevR = restR

            if s.standY > chunkMaxY then chunkMaxY = s.standY end
        end
    end

    -- 清理过旧的 placed 记录（保留最近 60 个）
    if #s.placed > 60 then
        local newPlaced = {}
        for pi = #s.placed - 59, #s.placed do
            newPlaced[#newPlaced + 1] = s.placed[pi]
        end
        s.placed = newPlaced
    end

    -- 记录 chunk 信息
    chunks_[chunkIdx] = {
        nodes = chunkNodes,
        minY = chunkMinY,
        maxY = chunkMaxY,
        trampIdxStart = trampIdxStart,
        trampIdxEnd = #trampolines_,
        spinIdxStart = spinIdxStart,
        spinIdxEnd = #spinBars_,
    }
    highestChunkY_ = chunkMaxY

    log:Write(LOG_INFO, string.format(
        "[Scene] Chunk %d generated: platforms %d-%d, Y=[%.1f, %.1f], difficulty=%.0f%%",
        chunkIdx, (chunkIdx - 1) * ecfg.ChunkSize + 1, chunkIdx * ecfg.ChunkSize,
        chunkMinY, chunkMaxY, getDifficulty(chunkMaxY) * 100
    ))
end

-- ============================================================================
-- 无尽模式: 回收一个 chunk
-- ============================================================================
function SceneModule.CleanupChunk(chunkIdx)
    local chunk = chunks_[chunkIdx]
    if not chunk then return end

    -- 删除场景节点
    for _, node in ipairs(chunk.nodes) do
        if node then node:Remove() end
    end

    -- 标记弹床为 removed
    for ti = chunk.trampIdxStart, chunk.trampIdxEnd do
        if trampolines_[ti] then
            trampolines_[ti].removed = true
        end
    end

    -- 标记 spinBar 为 removed
    for si = chunk.spinIdxStart, chunk.spinIdxEnd do
        if spinBars_[si] then
            spinBars_[si].removed = true
        end
    end

    chunks_[chunkIdx] = nil
    log:Write(LOG_INFO, string.format("[Scene] Chunk %d cleaned up", chunkIdx))
end

-- ============================================================================
-- 无尽模式: 每帧更新（生成/回收）
-- ============================================================================
function SceneModule.UpdateEndless(scene, playerY)
    local ecfg = Settings.Endless

    -- 向上生成：玩家距最高平台不足 GenerateAhead 时生成新 chunk
    -- 经典模式到达终点后不再生成
    if not (classicMode_ and classicFinished_) then
        if playerY + ecfg.GenerateAhead > highestChunkY_ then
            SceneModule.GenerateChunk(scene)
        end
    end

    -- Only Up 玩法：不回收下方 chunk，玩家掉落时需要落到更低的平台上
end

-- ============================================================================
-- 通用函数
-- ============================================================================

-- ============================================================================
-- 天空系统：高度联动天空盒 + 灯光 + 雾色
-- ============================================================================

-- 天空阶段配置（按高度升序）
local SKY_STAGES = {
    { -- 1. 清晨薄雾（0 ~ 200m）
        heightStart = 0,
        skyTexture  = "Textures/Skybox_Dawn.dds",
        ambientColor = Color(0.50, 0.42, 0.38),
        fogColor     = Color(0.80, 0.70, 0.60),
        lightColor   = Color(0.90, 0.70, 0.50),
        lightDir     = Vector3(0.8, -0.5, 0.6),
    },
    { -- 2. 晴朗白天（200 ~ 500m）
        heightStart = 200,
        skyTexture  = "Textures/Skybox_Day.dds",
        ambientColor = Color(0.45, 0.45, 0.50),
        fogColor     = Color(0.70, 0.80, 0.90),
        lightColor   = Color(0.85, 0.80, 0.75),
        lightDir     = Vector3(0.6, -1.0, 0.8),
    },
    { -- 3. 午后金光（500 ~ 900m）
        heightStart = 500,
        skyTexture  = "Textures/Skybox_Golden.dds",
        ambientColor = Color(0.52, 0.48, 0.38),
        fogColor     = Color(0.80, 0.75, 0.55),
        lightColor   = Color(0.95, 0.85, 0.55),
        lightDir     = Vector3(0.7, -0.7, 0.7),
    },
    { -- 4. 橙红黄昏（900 ~ 1400m）
        heightStart = 900,
        skyTexture  = "Textures/Skybox_Sunset.dds",
        ambientColor = Color(0.50, 0.35, 0.30),
        fogColor     = Color(0.85, 0.55, 0.35),
        lightColor   = Color(1.00, 0.60, 0.30),
        lightDir     = Vector3(0.9, -0.3, 0.5),
    },
    { -- 5. 紫色暮光（1400 ~ 2000m）
        heightStart = 1400,
        skyTexture  = "Textures/Skybox_Twilight.dds",
        ambientColor = Color(0.35, 0.25, 0.40),
        fogColor     = Color(0.50, 0.30, 0.50),
        lightColor   = Color(0.60, 0.35, 0.55),
        lightDir     = Vector3(0.5, -0.4, 0.6),
    },
    { -- 6. 星空夜幕（2000 ~ 2700m）
        heightStart = 2000,
        skyTexture  = "Textures/Skybox_Night.dds",
        ambientColor = Color(0.15, 0.15, 0.25),
        fogColor     = Color(0.08, 0.08, 0.18),
        lightColor   = Color(0.30, 0.30, 0.50),
        lightDir     = Vector3(0.4, -0.8, 0.6),
    },
    { -- 7. 极光幻境（2700 ~ 3500m）
        heightStart = 2700,
        skyTexture  = "Textures/Skybox_Aurora.dds",
        ambientColor = Color(0.12, 0.25, 0.22),
        fogColor     = Color(0.08, 0.22, 0.18),
        lightColor   = Color(0.20, 0.50, 0.40),
        lightDir     = Vector3(0.3, -0.6, 0.5),
    },
    { -- 8. 平流层蓝（3500 ~ 4300m）
        heightStart = 3500,
        skyTexture  = "Textures/Skybox_Strato.dds",
        ambientColor = Color(0.10, 0.15, 0.30),
        fogColor     = Color(0.06, 0.12, 0.30),
        lightColor   = Color(0.20, 0.35, 0.60),
        lightDir     = Vector3(0.4, -0.9, 0.4),
    },
    { -- 9. 太空边缘（4300 ~ 5000m）
        heightStart = 4300,
        skyTexture  = "Textures/Skybox_Spaceedge.dds",
        ambientColor = Color(0.06, 0.08, 0.18),
        fogColor     = Color(0.03, 0.05, 0.12),
        lightColor   = Color(0.15, 0.25, 0.50),
        lightDir     = Vector3(0.5, -1.0, 0.3),
    },
    { -- 10. 深空星河（5000m+）
        heightStart = 5000,
        skyTexture  = "Textures/Skybox_Deepspace.dds",
        ambientColor = Color(0.04, 0.04, 0.08),
        fogColor     = Color(0.02, 0.02, 0.05),
        lightColor   = Color(0.10, 0.10, 0.20),
        lightDir     = Vector3(0.3, -0.8, 0.5),
    },
}

-- 相邻阶段间的过渡距离（米）
local SKY_TRANSITION = 100

-- 天空系统运行时引用
local skyZone_
local skyLight_
local skyboxNode_
local skyboxComp_
local skyMaterials_ = {}  -- skyTexture -> Material
local currentSkyTex_ = ""
local prevStageIdx_ = -1

--- Color 线性插值
local function lerpColor(a, b, t)
    return Color(
        a.r + (b.r - a.r) * t,
        a.g + (b.g - a.g) * t,
        a.b + (b.b - a.b) * t
    )
end

--- Vector3 线性插值
local function lerpVec3(a, b, t)
    return Vector3(
        a.x + (b.x - a.x) * t,
        a.y + (b.y - a.y) * t,
        a.z + (b.z - a.z) * t
    )
end

--- 根据高度获取当前阶段索引和过渡比例
local function getSkyStageAndBlend(heightM)
    for i = #SKY_STAGES, 1, -1 do
        if heightM >= SKY_STAGES[i].heightStart then
            -- 在本阶段内，计算向下一阶段的过渡
            if i < #SKY_STAGES then
                local nextStart = SKY_STAGES[i + 1].heightStart
                local transStart = nextStart - SKY_TRANSITION
                if heightM >= transStart then
                    local t = (heightM - transStart) / SKY_TRANSITION
                    t = math.max(0, math.min(1, t))
                    return i, t
                end
            end
            return i, 0
        end
    end
    return 1, 0
end

--- 切换天空盒贴图
local function setSkyboxTexture(texPath)
    if texPath == currentSkyTex_ then return end
    currentSkyTex_ = texPath

    if not skyboxComp_ then return end

    -- 缓存材质，避免每次切换都创建新材质
    if not skyMaterials_[texPath] then
        local mat = Material:new()
        mat:SetTechnique(0, cache:GetResource("Technique", "Techniques/DiffSkybox.xml"))
        mat:SetTexture(0, cache:GetResource("TextureCube", texPath))
        mat:SetCullMode(CULL_NONE)
        skyMaterials_[texPath] = mat
    end

    skyboxComp_:SetMaterial(skyMaterials_[texPath])

    -- 同步更新 zone texture
    if skyZone_ then
        skyZone_.zoneTexture = cache:GetResource("TextureCube", texPath)
    end
end

function SceneModule.CreateZone(scene)
    local zoneNode = scene:CreateChild("Zone")
    local zone = zoneNode:CreateComponent("Zone")
    zone.boundingBox = BoundingBox(Vector3(-1000, -1000, -1000), Vector3(1000, 1000, 1000))

    -- 初始使用清晨设置
    local s1 = SKY_STAGES[1]
    zone.ambientColor = s1.ambientColor
    zone.fogColor = s1.fogColor
    zone.fogStart = 80.0
    zone.fogEnd = Settings.Camera.farClip
    -- 设置 zone texture 为我们的 cubemap，避免引擎加载默认的 BrightDay1
    zone.zoneTexture = cache:GetResource("TextureCube", s1.skyTexture)

    skyZone_ = zone
end

function SceneModule.CreateLight(scene)
    local s1 = SKY_STAGES[1]
    local lightNode = scene:CreateChild("DirectionalLight")
    lightNode.direction = s1.lightDir
    local light = lightNode:CreateComponent("Light")
    light.lightType = LIGHT_DIRECTIONAL
    light.color = s1.lightColor
    light.castShadows = true
    light.shadowBias = BiasParameters(0.00025, 0.5)
    light.shadowCascade = CascadeParameters(10.0, 40.0, 120.0, 0.0, 0.8)

    skyLight_ = light
end

--- 创建天空盒（在 CreateZone/CreateLight 之后调用）
function SceneModule.CreateSkybox(scene)
    skyboxNode_ = scene:CreateChild("Sky")
    skyboxComp_ = skyboxNode_:CreateComponent("Skybox")
    skyboxComp_:SetModel(cache:GetResource("Model", "Models/Box.mdl"))

    -- 初始贴图：清晨
    setSkyboxTexture(SKY_STAGES[1].skyTexture)
    prevStageIdx_ = 1

    log:Write(LOG_INFO, "[Scene] Skybox created with 4-stage height-based sky system")
end

--- 根据玩家高度更新天空（每帧调用）
function SceneModule.UpdateSky(heightM)
    if not skyZone_ or not skyLight_ then return end

    local stageIdx, blend = getSkyStageAndBlend(heightM)
    local cur = SKY_STAGES[stageIdx]

    if blend > 0 and stageIdx < #SKY_STAGES then
        -- 在两个阶段之间过渡
        local nxt = SKY_STAGES[stageIdx + 1]
        skyZone_.ambientColor = lerpColor(cur.ambientColor, nxt.ambientColor, blend)
        skyZone_.fogColor     = lerpColor(cur.fogColor, nxt.fogColor, blend)
        skyLight_.color       = lerpColor(cur.lightColor, nxt.lightColor, blend)
        skyLight_.node.direction = lerpVec3(cur.lightDir, nxt.lightDir, blend)

        -- 天空盒贴图：过渡过半时切换
        if blend >= 0.5 then
            setSkyboxTexture(nxt.skyTexture)
        else
            setSkyboxTexture(cur.skyTexture)
        end
    else
        -- 完全在当前阶段
        skyZone_.ambientColor = cur.ambientColor
        skyZone_.fogColor     = cur.fogColor
        skyLight_.color       = cur.lightColor
        skyLight_.node.direction = cur.lightDir
        setSkyboxTexture(cur.skyTexture)
    end
end

--- 创建带碰撞的方块平台（休息台/终点台）
function SceneModule.CreateBoxPlatform(scene, pos, size, color)
    local node = scene:CreateChild("Platform_Box")
    node.position = pos
    node.scale = size
    local sm = node:CreateComponent("StaticModel")
    sm:SetModel(cache:GetResource("Model", "Models/Box.mdl"))
    local mat = Material:new()
    mat:SetTechnique(0, cache:GetResource("Technique", "Techniques/PBR/PBRNoTexture.xml"))
    mat:SetShaderParameter("MatDiffColor", color or Color(0.5, 0.5, 0.5))
    mat:SetShaderParameter("Roughness", Variant(0.75))
    mat:SetShaderParameter("Metallic", Variant(0.0))
    sm:SetMaterial(mat)
    local body = node:CreateComponent("RigidBody")
    body.mass = 0
    local shape = node:CreateComponent("CollisionShape")
    shape:SetBox(Vector3.ONE)
    return node
end

function SceneModule.CreateGround(scene)
    -- 地面足够大，确保高处掉下来也能接住（平台螺旋散布可能偏移较远）
    SceneModule.CreateBoxPlatform(scene, Vector3(0, -0.5, 0), Vector3(200, 1, 200), Color(0.28, 0.40, 0.22))
end

-- ============================================================================
-- 空气墙（防止玩家掉出地面边缘）
-- ============================================================================
function SceneModule.CreateAirWalls(scene)
    local half = 100        -- 地面半宽（200/2）
    local wallH = 6000      -- 墙高覆盖整个攀爬高度
    local wallT = 1
    local len = 200 + wallT * 2
    local walls = {
        {Vector3( half + wallT/2, wallH/2, 0), Vector3(wallT, wallH, len)},
        {Vector3(-half - wallT/2, wallH/2, 0), Vector3(wallT, wallH, len)},
        {Vector3(0, wallH/2,  half + wallT/2), Vector3(len, wallH, wallT)},
        {Vector3(0, wallH/2, -half - wallT/2), Vector3(len, wallH, wallT)},
    }
    for i, w in ipairs(walls) do
        local n = scene:CreateChild("AirWall_" .. i)
        n.position = w[1]; n.scale = w[2]
        local body = n:CreateComponent("RigidBody"); body.mass = 0
        n:CreateComponent("CollisionShape"):SetBox(Vector3.ONE)
    end
end

-- ============================================================================
-- 地面场景装饰
-- ============================================================================
function SceneModule.CreateGroundScene(scene)
    local R = Settings.Render
    local DD_S = R.SmallObjectDrawDist     -- 80m: 小物件
    local DD_M = R.MediumObjectDrawDist    -- 150m: 中等物件
    local DD_L = R.LargeObjectDrawDist     -- 250m: 大物件

    local matStone   = gMat("g_stone",  0.55, 0.53, 0.50, 0.85)
    local matTrunk   = gMat("g_trunk",  0.45, 0.30, 0.15, 0.90)
    local matLeaf1   = gMat("g_leaf1",  0.22, 0.48, 0.18, 0.90)
    local matLeaf2   = gMat("g_leaf2",  0.18, 0.42, 0.15, 0.90)
    local matLeaf3   = gMat("g_leaf3",  0.28, 0.52, 0.22, 0.90)
    local matWood    = gMat("g_wood",   0.55, 0.38, 0.20, 0.85)
    local matWater   = gMat("g_water",  0.20, 0.45, 0.70, 0.15)
    local matLamp    = gMatUnlit("g_lamp", 1.0, 0.90, 0.55)
    local matIron    = gMat("g_iron",   0.35, 0.35, 0.38, 0.50, 0.65)
    local matGrass2  = gMat("g_grass2", 0.22, 0.35, 0.18, 0.90)
    local leafMats   = {matLeaf1, matLeaf2, matLeaf3}

    gB(scene, "Plaza", Vector3(0, 0.02, 0), Vector3(14, 0.06, 14), matStone, DD_L)

    local ft = scene:CreateChild("Fountain")
    ft.position = Vector3(0, 0, 0)
    gY(ft, "base",   Vector3(0, 0.18, 0),  Vector3(3.0, 0.35, 3.0),  matStone, DD_L)
    gY(ft, "water",  Vector3(0, 0.38, 0),  Vector3(2.4, 0.06, 2.4),  matWater, DD_M)
    gY(ft, "pillar", Vector3(0, 1.0, 0),   Vector3(0.35, 1.6, 0.35), matStone, DD_M)
    gS(ft, "top",    Vector3(0, 1.95, 0),  Vector3(0.6, 0.6, 0.6),   matStone, DD_S)

    local pathDirs = {{1,0}, {-1,0}, {0,1}, {0,-1}}
    for _, d in ipairs(pathDirs) do
        for j = 1, 5 do
            local dist = 7 + j * 3.5
            gB(scene, "Path", Vector3(d[1]*dist, 0.015, d[2]*dist),
               Vector3(2.5, 0.04, 2.5), matStone, DD_M)
        end
    end

    local trees = {
        {15, 12, 3.2, 3.5},  {-14, 15, 2.8, 3.0},  {20, -10, 3.5, 4.0}, {-18, -14, 2.5, 2.8},
        {25, 5, 3.0, 3.2},   {-22, 8, 3.8, 4.2},   {10, -25, 2.6, 2.5}, {-8, 28, 3.0, 3.5},
        {30, 20, 3.5, 3.8},  {-28, 22, 2.8, 3.0},  {32, -15, 3.2, 3.5}, {-30, -20, 3.0, 3.2},
        {18, 30, 2.5, 2.8},  {-15, -30, 3.5, 3.8}, {35, 0, 3.0, 3.5},   {-33, -5, 2.8, 3.0},
    }
    for i, t in ipairs(trees) do
        local tn = scene:CreateChild("Tree_" .. i)
        tn.position = Vector3(t[1], 0, t[2])
        tn:SetRotation(Quaternion(i * 47 % 360, Vector3.UP))
        gY(tn, "trunk", Vector3(0, t[3]/2, 0), Vector3(0.35, t[3], 0.35), matTrunk, DD_M)
        gS(tn, "crown", Vector3(0, t[3] + t[4]*0.35, 0),
           Vector3(t[4], t[4]*0.8, t[4]), leafMats[(i % 3) + 1], DD_M)
    end

    local benchPos = {{8, 0, -90}, {-8, 0, 90}, {0, 8, 180}, {0, -8, 0}}
    for i, bp in ipairs(benchPos) do
        local bc = scene:CreateChild("Bench_" .. i)
        bc.position = Vector3(bp[1], 0, bp[2])
        bc:SetRotation(Quaternion(bp[3], Vector3.UP))
        gB(bc, "seat", Vector3(0, 0.30, 0),     Vector3(1.8, 0.08, 0.6), matWood, DD_S)
        gB(bc, "back", Vector3(0, 0.55, -0.25), Vector3(1.8, 0.50, 0.06), matWood, DD_S)
        gY(bc, "legL", Vector3(-0.7, 0.15, 0),  Vector3(0.08, 0.30, 0.08), matIron, DD_S)
        gY(bc, "legR", Vector3( 0.7, 0.15, 0),  Vector3(0.08, 0.30, 0.08), matIron, DD_S)
    end

    local lampPos = {{10, 10}, {-10, 10}, {10, -10}, {-10, -10}, {0, 15}, {0, -15}}
    for i, lp in ipairs(lampPos) do
        local ln = scene:CreateChild("Lamp_" .. i)
        ln.position = Vector3(lp[1], 0, lp[2])
        gY(ln, "pole",  Vector3(0, 2.0, 0),    Vector3(0.10, 4.0, 0.10), matIron, DD_M)
        gS(ln, "light", Vector3(0, 4.2, 0),    Vector3(0.45, 0.45, 0.45), matLamp, DD_S)
        gB(ln, "arm",   Vector3(0.15, 3.9, 0), Vector3(0.30, 0.05, 0.05), matIron, DD_S)
    end

    local patches = {
        {12, 8, 5, 4},  {-10, 18, 6, 5}, {20, -15, 4, 6},
        {-25, -10, 7, 4}, {5, -22, 5, 5}, {-15, 25, 4, 4},
    }
    for i, p in ipairs(patches) do
        gB(scene, "GrassPatch_" .. i,
           Vector3(p[1], 0.005, p[2]), Vector3(p[3], 0.02, p[4]), matGrass2, DD_M)
    end

    log:Write(LOG_INFO, "[Scene] Ground scene: fountain, 16 trees, 4 benches, 6 lamps (drawDistance optimized)")
end

-- ============================================================================
-- 弹床创建
-- ============================================================================
function SceneModule.CreateTrampoline(scene, x, y, z, bounceHeight)
    ensureGMdl()
    local matBounce = gMat("g_bounce", 0.15, 0.65, 0.90, 0.30)
    local matFrame  = gMat("g_frame",  0.30, 0.30, 0.32, 0.60, 0.5)

    local tn = scene:CreateChild("Trampoline_" .. (#trampolines_ + 1))
    tn.position = Vector3(x, y, z)
    gY(tn, "frame",   Vector3(0, 0.20, 0), Vector3(2.2, 0.10, 2.2), matFrame)
    gY(tn, "surface", Vector3(0, 0.28, 0), Vector3(1.8, 0.04, 1.8), matBounce)
    local legOff = 0.75
    gY(tn, "leg1", Vector3( legOff, 0.08, legOff),  Vector3(0.10, 0.16, 0.10), matFrame)
    gY(tn, "leg2", Vector3(-legOff, 0.08, legOff),  Vector3(0.10, 0.16, 0.10), matFrame)
    gY(tn, "leg3", Vector3( legOff, 0.08, -legOff), Vector3(0.10, 0.16, 0.10), matFrame)
    gY(tn, "leg4", Vector3(-legOff, 0.08, -legOff), Vector3(0.10, 0.16, 0.10), matFrame)

    local vel = math.sqrt(2 * 9.81 * bounceHeight)
    table.insert(trampolines_, { x = x, y = y, z = z, r = 1.2, vel = vel, removed = false })
    log:Write(LOG_INFO, string.format("[Trampoline] at (%.1f,%.1f,%.1f) h=%.1fm vel=%.1f",
        x, y, z, bounceHeight, vel))
end

-- ============================================================================
-- 旋转棍子障碍物
-- ============================================================================
function SceneModule.CreateSpinBar(scene, x, y, z, armLen, speed)
    ensureGMdl()
    local matPole = gMat("g_spinpole", 0.40, 0.40, 0.42, 0.50, 0.6)
    local matArm  = gMat("g_spinarm",  0.85, 0.20, 0.15, 0.60, 0.3)

    local root = scene:CreateChild("SpinBar_" .. (#spinBars_ + 1))
    root.position = Vector3(x, y, z)

    local pole = root:CreateChild("pole")
    pole.position = Vector3(0, 0.6, 0)
    pole.scale = Vector3(0.25, 1.2, 0.25)
    local poleSm = pole:CreateComponent("StaticModel")
    poleSm:SetModel(cylMdl_)
    poleSm:SetMaterial(matPole)

    local arm = root:CreateChild("arm_pivot")
    arm.position = Vector3(0, 0.55, 0)

    local bar = arm:CreateChild("bar")
    bar.scale = Vector3(armLen * 2, 0.18, 0.18)
    local sm = bar:CreateComponent("StaticModel")
    sm:SetModel(boxMdl_)
    sm:SetMaterial(matArm)
    local barBody = bar:CreateComponent("RigidBody")
    barBody.mass = 0
    barBody.kinematic = true
    bar:CreateComponent("CollisionShape"):SetBox(Vector3.ONE)

    table.insert(spinBars_, {
        node = arm,
        x = x, y = y, z = z,
        armLen = armLen,
        speed = speed,
        removed = false,
    })
    log:Write(LOG_INFO, string.format("[SpinBar] at (%.1f,%.1f,%.1f) len=%.1f spd=%.0f deg/s",
        x, y, z, armLen, speed))
end

--- 每帧旋转所有棍子（跳过已回收的）
function SceneModule.UpdateObstacles(dt)
    for _, sb in ipairs(spinBars_) do
        if not sb.removed then
            sb.node:Yaw(sb.speed * dt)
        end
    end
end

return SceneModule
