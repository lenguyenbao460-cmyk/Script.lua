-- Tự động hoàn toàn: tự cầm vũ khí + bay trên đầu quái + tự đánh trong tầm 16 studs (không cần bấm)
getgenv().AutoFarm16 = {
    Enabled = true,
    HoverHeight = 15,   -- Độ cao bay trên đầu quái (sửa số này nếu muốn cao/thấp hơn)
    AttackRange = 16,   -- Quái vào trong khoảng 16 studs là tự đánh
    FlySpeed = 130,     -- Tốc độ bay tới quái
    HitDelay = 0.06,    -- Tốc độ đánh tự động (~16 nhịp/giây)
    LockCamera = true   -- Khóa camera nhìn xuống quái
}

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local VirtualUser = game:GetService("VirtualUser")

local lp = Players.LocalPlayer
local camera = Workspace.CurrentCamera

-- Chống AFK tự động khi treo máy không bấm màn hình
lp.Idled:Connect(function()
    VirtualUser:CaptureController()
    VirtualUser:ClickButton2(Vector2.new())
end)

-- Tự động rút vũ khí cận chiến hoặc kiếm ra tay
local function autoEquipWeapon()
    local char = lp.Character
    if not char then return nil end
    local hum = char:FindFirstChildOfClass("Humanoid")
    local current = char:FindFirstChildOfClass("Tool")
    if current and (current.ToolTip == "Melee" or current.ToolTip == "Sword") then
        return current
    end
    for _, tool in ipairs(lp.Backpack:GetChildren()) do
        if tool:IsA("Tool") and (tool.ToolTip == "Melee" or tool.ToolTip == "Sword") then
            if hum then hum:EquipTool(tool) end
            return tool
        end
    end
    return current
end

-- Tìm quái gần nhất và gom danh sách quái nằm trong tầm 16 studs
local function scanEnemies(range)
    local inRange = {}
    local nearestMob, nearestDist = nil, math.huge
    local char = lp.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local enemies = Workspace:FindFirstChild("Enemies")
    if not (hrp and enemies) then return nil, inRange end

    for _, mob in ipairs(enemies:GetChildren()) do
        local mHrp = mob:FindFirstChild("HumanoidRootPart")
        local mHum = mob:FindFirstChildOfClass("Humanoid")
        if mHrp and mHum and mHum.Health > 0 then
            local dist = (mHrp.Position - hrp.Position).Magnitude
            if dist < nearestDist then
                nearestDist = dist
                nearestMob = mob
            end
            if dist <= range then
                table.insert(inRange, {mob, mHrp})
            end
        end
    end
    return nearestMob, inRange
end

local function setNoClip(char, state)
    if not char then return end
    for _, part in ipairs(char:GetDescendants()) do
        if part:IsA("BasePart") then
            part.CanCollide = not state
        end
    end
end

-- Tự động kích hoạt đòn đánh không cần người chơi chạm màn hình
local function autoAttack(targets)
    local tool = autoEquipWeapon()
    if tool then
        tool:Activate()
    end

    -- Gửi gói đánh trực tiếp qua hệ thống Net của Blox Fruits
    local modules = ReplicatedStorage:FindFirstChild("Modules")
    local net = modules and modules:FindFirstChild("Net")
    if net and #targets > 0 then
        local regAtk = net:FindFirstChild("RE/RegisterAttack")
        local regHit = net:FindFirstChild("RE/RegisterHit")
        if regAtk and regHit then
            regAtk:FireServer(0)
            local hitList = {}
            for _, item in ipairs(targets) do
                table.insert(hitList, {item[1], item[2]})
            end
            regHit:FireServer(targets[1][2], hitList)
        end
    end

    -- Giả lập chạm màn hình ở góc trống để kích hoạt đòn đánh thường trên mobile
    VirtualUser:CaptureController()
    VirtualUser:Button1Down(Vector2.new(900, 450))
    task.defer(function()
        VirtualUser:Button1Up(Vector2.new(900, 450))
    end)
end

-- Vòng lặp tự động chạy ngay khi Execute
task.spawn(function()
    local lastHit = 0
    while getgenv().AutoFarm16.Enabled do
        local dt = RunService.Heartbeat:Wait()
        pcall(function()
            local cfg = getgenv().AutoFarm16
            local char = lp.Character
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if not (hrp and hum and hum.Health > 0) then return end

            -- Luôn giữ vũ khí trên tay
            autoEquipWeapon()

            local nearestMob, targets = scanEnemies(cfg.AttackRange)

            -- Tự động đánh liên tục khi có quái trong tầm 16 studs
            if #targets > 0 and (tick() - lastHit) >= cfg.HitDelay then
                lastHit = tick()
                autoAttack(targets)
            end

            -- Tự bay lên cao trên đầu quái và giữ lơ lửng
            local targetHrp = nearestMob and nearestMob:FindFirstChild("HumanoidRootPart")
            if targetHrp then
                setNoClip(char, true)
                local hoverPos = targetHrp.Position + Vector3.new(0, cfg.HoverHeight, 0)
                local delta = hoverPos - hrp.Position
                local dist = delta.Magnitude

                hrp.AssemblyLinearVelocity = Vector3.zero
                hrp.AssemblyAngularVelocity = Vector3.zero

                if dist > 0.5 then
                    local step = math.min(dist, cfg.FlySpeed * dt)
                    local nextPos = hrp.Position + delta.Unit * step
                    hrp.CFrame = CFrame.lookAt(nextPos, targetHrp.Position)
                else
                    hrp.CFrame = CFrame.lookAt(hoverPos, targetHrp.Position)
                end

                if cfg.LockCamera and camera then
                    camera.CameraType = Enum.CameraType.Scriptable
                    local camPos = hoverPos + Vector3.new(0, 5, 11)
                    camera.CFrame = CFrame.lookAt(camPos, targetHrp.Position)
                end
            end
        end)
    end

    if camera then
        camera.CameraType = Enum.CameraType.Custom
    end
end)
