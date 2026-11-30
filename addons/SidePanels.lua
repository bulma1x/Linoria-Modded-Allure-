--[[
    SidePanels.lua  --  аддон для LinoriaLib

    Добавляет 2 окна по бокам основного меню:
      * ЛЕВОЕ  - ESP Preview: твой персонаж в ViewportFrame + ESP-элементы поверх него
                 (Box, Name, Health, Distance, Tool, Tracer, Skeleton, Chams)
      * ПРАВОЕ - Character: 3D-модель, которую можно крутить мышью (ЛКМ - вращение, колесо - зум),
                 + аксессуары (скрыть / удалить / добавить по ID / сброс)
                 + анимации ходьбы и т.п. (паки или свои ID)

    Использование (после создания вкладок, до SaveManager:BuildConfigSection):
        local SidePanels = loadstring(readfile('SidePanels.lua'))()
        SidePanels:Setup(Library, Window)
        SaveManager:SetIgnoreIndexes(SidePanels.IgnoreIndexes)

    Настройки ESP лежат в Toggles / Options с префиксом SP_ESP_ (их можно читать из своего кода,
    а SaveManager сохраняет их в конфиг автоматически).
]]

local Players = game:GetService('Players')
local RunService = game:GetService('RunService')
local UserInputService = game:GetService('UserInputService')

local LocalPlayer = Players.LocalPlayer
local Mouse = LocalPlayer:GetMouse()

local SidePanels = {}
SidePanels.IgnoreIndexes = { 'SP_AccList', 'SP_AccId' }

----------------------------------------------------------------------
-- Данные
----------------------------------------------------------------------

local AnimKeys = { 'Idle', 'Walk', 'Run', 'Jump', 'Fall', 'Climb' }

local function Pack(idle, walk, run, jump, fall, climb)
    return { Idle = idle, Walk = walk, Run = run, Jump = jump, Fall = fall, Climb = climb }
end

-- ВАЖНО: ID паков R15 вписаны по памяти, какие-то Roblox мог убрать/заменить.
-- Если анимация не грузится - используй "Custom IDs".
local AnimPackOrder = {
    'Default R15', 'Ninja', 'Zombie', 'Levitation', 'Robot', 'Mage', 'Cartoony',
    'Superhero', 'Vampire', 'Stylish', 'Elder', 'Astronaut', 'Knight', 'Bubbly', 'Toy', 'Werewolf',
}

local AnimPacks = {
    ['Default R15'] = Pack(507766388, 507777826, 507767714, 507765000, 507767968, 507765644),
    ['Ninja']       = Pack(656117400, 656121766, 656118852, 656117878, 656115606, 656114359),
    ['Zombie']      = Pack(616158929, 616168032, 616163682, 616161997, 616157476, 616156119),
    ['Levitation']  = Pack(616006778, 616013216, 616010382, 616008936, 616005863, 616003713),
    ['Robot']       = Pack(616088211, 616095330, 616091570, 616090535, 616087089, 616086039),
    ['Mage']        = Pack(707742142, 707897309, 707861613, 707853694, 707829716, 707826056),
    ['Cartoony']    = Pack(742637544, 742640026, 742638842, 742637942, 742637151, 742636889),
    ['Superhero']   = Pack(616111295, 616122287, 616117076, 616115533, 616108001, 616104706),
    ['Vampire']     = Pack(1083445855, 1083473930, 1083462077, 1083455352, 1083443587, 1083439238),
    ['Stylish']     = Pack(616136790, 616146177, 616140816, 616139451, 616134815, 616133594),
    ['Elder']       = Pack(845397899, 845403856, 845386501, 845398858, 845396048, 845392038),
    ['Astronaut']   = Pack(891621366, 891667138, 891636393, 891627522, 891617961, 891609353),
    ['Knight']      = Pack(657595757, 657552124, 657564596, 658409194, 657600338, 658360781),
    ['Bubbly']      = Pack(910004836, 910034870, 910025107, 910016857, 910001910, 909997997),
    ['Toy']         = Pack(782841498, 782843345, 782842708, 782847020, 782846423, 782843869),
    ['Werewolf']    = Pack(1083195517, 1083178339, 1083216690, 1083218792, 1083189019, 1083182000),
}

-- где в стандартном скрипте Animate лежат Animation-объекты
local AnimSlots = {
    Idle  = { 'idle',  { 'Animation1', 'Animation2' } },
    Walk  = { 'walk',  { 'WalkAnim' } },
    Run   = { 'run',   { 'RunAnim' } },
    Jump  = { 'jump',  { 'JumpAnim' } },
    Fall  = { 'fall',  { 'FallAnim' } },
    Climb = { 'climb', { 'ClimbAnim' } },
}

local SkeletonR15 = {
    { 'Head', 'UpperTorso' }, { 'UpperTorso', 'LowerTorso' },
    { 'UpperTorso', 'LeftUpperArm' }, { 'LeftUpperArm', 'LeftLowerArm' }, { 'LeftLowerArm', 'LeftHand' },
    { 'UpperTorso', 'RightUpperArm' }, { 'RightUpperArm', 'RightLowerArm' }, { 'RightLowerArm', 'RightHand' },
    { 'LowerTorso', 'LeftUpperLeg' }, { 'LeftUpperLeg', 'LeftLowerLeg' }, { 'LeftLowerLeg', 'LeftFoot' },
    { 'LowerTorso', 'RightUpperLeg' }, { 'RightUpperLeg', 'RightLowerLeg' }, { 'RightLowerLeg', 'RightFoot' },
}

local SkeletonR6 = {
    { 'Head', 'Torso' }, { 'Torso', 'Left Arm' }, { 'Torso', 'Right Arm' },
    { 'Torso', 'Left Leg' }, { 'Torso', 'Right Leg' },
}

----------------------------------------------------------------------
-- Утилиты
----------------------------------------------------------------------

local function StripScripts(root)
    for _, d in ipairs(root:GetDescendants()) do
        if d:IsA('BaseScript') or d:IsA('Sound') or d:IsA('ForceField')
            or d:IsA('Highlight') or d:IsA('BillboardGui') then
            pcall(function() d:Destroy() end)
        end
    end
end

local function CloneCharacter()
    local char = LocalPlayer.Character
    if not char then return nil end

    local old = char.Archivable
    char.Archivable = true
    local ok, clone = pcall(function() return char:Clone() end)
    char.Archivable = old

    if not ok or not clone then return nil end

    StripScripts(clone)

    local hum = clone:FindFirstChildOfClass('Humanoid')
    if hum then
        hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
        hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
    end

    local hrp = clone:FindFirstChild('HumanoidRootPart')
    if hrp then hrp.Anchored = true end

    return clone
end

-- проекция мировой точки в пиксели ViewportFrame
local function Project(cam, size, worldPos)
    local rel = cam.CFrame:PointToObjectSpace(worldPos)
    local depth = -rel.Z
    if depth < 0.05 then return nil end

    local h = 2 * math.tan(math.rad(cam.FieldOfView) / 2) * depth
    local w = h * (size.X / size.Y)

    return Vector2.new((rel.X / w + 0.5) * size.X, (0.5 - rel.Y / h) * size.Y)
end

local function SetLine(line, a, b, thickness)
    local d = b - a
    line.Size = UDim2.fromOffset(d.Magnitude, thickness or 1)
    line.Position = UDim2.fromOffset((a.X + b.X) / 2, (a.Y + b.Y) / 2)
    line.Rotation = math.deg(math.atan2(d.Y, d.X))
end

local function ParseId(str)
    return tostring(str or ''):match('%d+')
end

----------------------------------------------------------------------
-- View: ViewportFrame + камера + клон персонажа
----------------------------------------------------------------------

local View = {}
View.__index = View

function View.new(Library, parent, pos, size)
    local self = setmetatable({}, View)

    self.Holder = Library:Create('Frame', {
        BackgroundColor3 = Library.BackgroundColor;
        BorderColor3 = Library.OutlineColor;
        Position = pos;
        Size = size;
        ClipsDescendants = true;
        ZIndex = 2;
        Parent = parent;
    })

    Library:AddToRegistry(self.Holder, {
        BackgroundColor3 = 'BackgroundColor';
        BorderColor3 = 'OutlineColor';
    })

    local vp = Instance.new('ViewportFrame')
    vp.BackgroundTransparency = 1
    vp.BorderSizePixel = 0
    vp.Size = UDim2.new(1, 0, 1, 0)
    vp.ZIndex = 3
    vp.Ambient = Color3.fromRGB(160, 160, 160)
    vp.LightColor = Color3.fromRGB(255, 255, 255)
    vp.LightDirection = Vector3.new(0.3, -0.6, 1)
    vp.Parent = self.Holder

    local cam = Instance.new('Camera')
    cam.FieldOfView = 40
    cam.Parent = vp
    vp.CurrentCamera = cam

    local wm = Instance.new('WorldModel')
    wm.Parent = vp

    self.VP, self.Cam, self.WM = vp, cam, wm
    self.Center = Vector3.new(0, 3, 0)
    self.Dist = 12
    self.NeedFit = true
    self.ChamStore = {}

    return self
end

function View:SetClone(clone)
    if self.Track then
        pcall(function() self.Track:Stop(0) end)
        self.Track = nil
    end
    self.Animator = nil

    if self.Clone then
        pcall(function() self.Clone:Destroy() end)
    end

    self.Clone = clone
    self.ChamStore = {}
    self.ChamsOn, self.ChamsColor = nil, nil

    if clone then
        clone.Parent = self.WM
        clone:PivotTo(CFrame.new(0, 0, 0))
        self.NeedFit = true
    end
end

function View:Fit()
    local clone = self.Clone
    local size = self.VP.AbsoluteSize
    if not clone or size.X < 10 or size.Y < 10 then return end

    local cf, bsize = clone:GetBoundingBox()
    local tanH = math.tan(math.rad(self.Cam.FieldOfView) / 2)
    local aspect = size.X / size.Y

    local d = math.max((bsize.Y / 2) / tanH, (bsize.X / 2) / (tanH * aspect)) * 1.25 + bsize.Z / 2

    self.Center = cf.Position
    self.Dist = d
    self.NeedFit = false
    self:PlaceCamera(0, 0, 1)
end

function View:PlaceCamera(yaw, pitch, zoom)
    local rot = CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0)
    local pos = self.Center + rot:VectorToWorldSpace(Vector3.new(0, 0, -self.Dist * zoom))
    self.Cam.CFrame = CFrame.lookAt(pos, self.Center)
end

function View:Play(id, speed)
    if self.Track then
        pcall(function() self.Track:Stop(0) end)
        self.Track = nil
    end

    local clone = self.Clone
    if not clone or not id then return end

    local hum = clone:FindFirstChildOfClass('Humanoid')
    if not hum then return end

    local animator = hum:FindFirstChildOfClass('Animator')
    if not animator then
        animator = Instance.new('Animator')
        animator.Parent = hum
    end
    self.Animator = animator

    pcall(function()
        local anim = Instance.new('Animation')
        anim.AnimationId = 'rbxassetid://' .. id

        local track = animator:LoadAnimation(anim)
        track.Looped = true
        track:Play(0)
        track:AdjustSpeed(speed or 1)

        self.Track = track
    end)
end

function View:Step(dt)
    if self.Animator then
        pcall(function() self.Animator:StepAnimations(dt) end)
    end
end

function View:SetChams(on, color)
    if not self.Clone then return end
    if on == self.ChamsOn and color == self.ChamsColor then return end

    self.ChamsOn, self.ChamsColor = on, color
    local store = self.ChamStore

    for _, d in ipairs(self.Clone:GetDescendants()) do
        if d:IsA('BasePart') and d.Name ~= 'HumanoidRootPart' then
            if on then
                if not store[d] then
                    store[d] = { d.Color, d.Material }
                end
                d.Color = color
                d.Material = Enum.Material.ForceField
            elseif store[d] then
                d.Color = store[d][1]
                d.Material = store[d][2]
                store[d] = nil
            end
        end
    end
end

----------------------------------------------------------------------
-- Setup
----------------------------------------------------------------------

function SidePanels:Setup(Library, Window, Config)
    Config = Config or {}

    assert(Library and Window and Window.Holder, 'SidePanels: нужны Library и Window')
    assert(next(Window.Tabs), 'SidePanels: вызывай Setup после создания хотя бы одной вкладки')

    local Width = Config.Width or 270
    local Gap = Config.Gap or 6
    local PreviewHeight = Config.PreviewHeight or 280

    ------------------------------------------------------------------
    -- Каркас окон
    ------------------------------------------------------------------

    local function MakePanel(title, side)
        local Outer = Library:Create('Frame', {
            BackgroundColor3 = Color3.new(0, 0, 0);
            BorderSizePixel = 0;
            Size = UDim2.new(0, Width, 1, 0);
            Position = side == 'Left' and UDim2.new(0, -(Width + Gap), 0, 0) or UDim2.new(1, Gap, 0, 0);
            ZIndex = 1;
            Parent = Window.Holder;
        })

        local Inner = Library:Create('Frame', {
            BackgroundColor3 = Library.MainColor;
            BorderColor3 = Library.AccentColor;
            BorderMode = Enum.BorderMode.Inset;
            Position = UDim2.new(0, 1, 0, 1);
            Size = UDim2.new(1, -2, 1, -2);
            ZIndex = 1;
            Parent = Outer;
        })

        Library:AddToRegistry(Inner, {
            BackgroundColor3 = 'MainColor';
            BorderColor3 = 'AccentColor';
        })

        Library:CreateLabel({
            Position = UDim2.new(0, 7, 0, 0);
            Size = UDim2.new(1, -14, 0, 25);
            Text = title;
            TextXAlignment = Enum.TextXAlignment.Left;
            ZIndex = 1;
            Parent = Inner;
        })

        local Body = Library:Create('Frame', {
            BackgroundColor3 = Library.BackgroundColor;
            BorderColor3 = Library.OutlineColor;
            Position = UDim2.new(0, 8, 0, 25);
            Size = UDim2.new(1, -16, 1, -33);
            ZIndex = 1;
            Parent = Inner;
        })

        Library:AddToRegistry(Body, {
            BackgroundColor3 = 'BackgroundColor';
            BorderColor3 = 'OutlineColor';
        })

        -- перетаскивание всего меню за заголовок панели
        local Handle = Library:Create('Frame', {
            BackgroundTransparency = 1;
            Active = true;
            Size = UDim2.new(1, 0, 0, 25);
            ZIndex = 2;
            Parent = Inner;
        })

        local Target = Window.Holder
        Handle.InputBegan:Connect(function(Input)
            if Input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end

            local ObjPos = Vector2.new(Mouse.X - Target.AbsolutePosition.X, Mouse.Y - Target.AbsolutePosition.Y)

            while UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) do
                Target.Position = UDim2.new(
                    0, Mouse.X - ObjPos.X + (Target.Size.X.Offset * Target.AnchorPoint.X),
                    0, Mouse.Y - ObjPos.Y + (Target.Size.Y.Offset * Target.AnchorPoint.Y)
                )
                RunService.RenderStepped:Wait()
            end
        end)

        return Outer, Body
    end

    local function MakeScroll(parent, pos, size)
        local Scroll = Library:Create('ScrollingFrame', {
            BackgroundTransparency = 1;
            BorderSizePixel = 0;
            Position = pos;
            Size = size;
            CanvasSize = UDim2.new(0, 0, 0, 0);
            ScrollBarThickness = 0;
            BottomImage = '';
            TopImage = '';
            ZIndex = 2;
            Parent = parent;
        })

        local Layout = Library:Create('UIListLayout', {
            Padding = UDim.new(0, 6);
            FillDirection = Enum.FillDirection.Vertical;
            SortOrder = Enum.SortOrder.LayoutOrder;
            HorizontalAlignment = Enum.HorizontalAlignment.Center;
            Parent = Scroll;
        })

        Layout:GetPropertyChangedSignal('AbsoluteContentSize'):Connect(function()
            Scroll.CanvasSize = UDim2.fromOffset(0, Layout.AbsoluteContentSize.Y + 4)
        end)

        return Scroll
    end

    -- Groupbox из библиотеки живёт только внутри вкладки, поэтому создаём скрытую вкладку
    -- и переносим готовый groupbox в нашу панель.
    local HiddenTabCounter = 0
    local function AdoptGroupbox(name, parent)
        HiddenTabCounter = HiddenTabCounter + 1
        local tabName = '__SP_' .. HiddenTabCounter

        local Tab = Window:AddTab(tabName)
        local Group = Tab:AddLeftGroupbox(name)

        for _, d in ipairs(Window.Holder:GetDescendants()) do
            if d:IsA('TextLabel') and d.Text == tabName then
                d.Parent.Visible = false
                break
            end
        end

        Group.Container.Parent.Parent.Parent = parent
        return Group
    end

    ------------------------------------------------------------------
    -- Окна и вьюшки
    ------------------------------------------------------------------

    local _, LeftBody = MakePanel('ESP Preview', 'Left')
    local _, RightBody = MakePanel('Character', 'Right')

    local ESPView = View.new(Library, LeftBody,
        UDim2.new(0, 6, 0, 6), UDim2.new(1, -12, 0, PreviewHeight))
    local ViewerView = View.new(Library, RightBody,
        UDim2.new(0, 6, 0, 6), UDim2.new(1, -12, 0, PreviewHeight))

    local LeftScroll = MakeScroll(LeftBody,
        UDim2.new(0, 6, 0, PreviewHeight + 12), UDim2.new(1, -12, 1, -(PreviewHeight + 18)))
    local RightScroll = MakeScroll(RightBody,
        UDim2.new(0, 6, 0, PreviewHeight + 12), UDim2.new(1, -12, 1, -(PreviewHeight + 18)))

    ------------------------------------------------------------------
    -- ESP: элементы поверх вьюпорта
    ------------------------------------------------------------------

    local Overlay = Library:Create('Frame', {
        BackgroundTransparency = 1;
        Size = UDim2.new(1, 0, 1, 0);
        ClipsDescendants = true;
        ZIndex = 4;
        Parent = ESPView.Holder;
    })

    local function AddStroke(frame, thickness, color)
        local s = Instance.new('UIStroke')
        s.Thickness = thickness
        s.Color = color
        s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        s.Parent = frame
        return s
    end

    local function MakeBox(z)
        return Library:Create('Frame', {
            BackgroundTransparency = 1;
            BorderSizePixel = 0;
            Visible = false;
            ZIndex = z;
            Parent = Overlay;
        })
    end

    local function MakeLine(z)
        return Library:Create('Frame', {
            AnchorPoint = Vector2.new(0.5, 0.5);
            BorderSizePixel = 0;
            BackgroundColor3 = Color3.new(1, 1, 1);
            Visible = false;
            ZIndex = z;
            Parent = Overlay;
        })
    end

    local function MakeText()
        local t = Instance.new('TextLabel')
        t.BackgroundTransparency = 1
        t.AnchorPoint = Vector2.new(0.5, 0.5)
        t.Size = UDim2.fromOffset(140, 14)
        t.Font = Library.Font
        t.TextSize = 13
        t.TextColor3 = Color3.new(1, 1, 1)
        t.TextStrokeTransparency = 0
        t.Visible = false
        t.ZIndex = 6
        t.Parent = Overlay
        return t
    end

    local E = {}
    E.BoxOutline = MakeBox(4)
    AddStroke(E.BoxOutline, 3, Color3.new(0, 0, 0))
    E.Box = MakeBox(5)
    E.BoxStroke = AddStroke(E.Box, 1, Color3.new(1, 1, 1))

    E.HpBack = Library:Create('Frame', {
        BackgroundColor3 = Color3.new(0, 0, 0);
        BorderSizePixel = 0;
        Visible = false;
        ZIndex = 5;
        Parent = Overlay;
    })
    E.HpFill = Library:Create('Frame', {
        BackgroundColor3 = Color3.fromRGB(0, 255, 0);
        BorderSizePixel = 0;
        ZIndex = 6;
        Parent = E.HpBack;
    })

    E.Name, E.Dist, E.Tool = MakeText(), MakeText(), MakeText()
    E.Tracer = MakeLine(4)

    E.Skeleton = {}
    for i = 1, #SkeletonR15 do
        E.Skeleton[i] = MakeLine(5)
    end

    local function HideESP()
        E.BoxOutline.Visible, E.Box.Visible = false, false
        E.HpBack.Visible = false
        E.Name.Visible, E.Dist.Visible, E.Tool.Visible = false, false, false
        E.Tracer.Visible = false
        for _, l in ipairs(E.Skeleton) do l.Visible = false end
    end

    local function On(idx)
        local t = Toggles[idx]
        return t and t.Value
    end

    local function Col(idx, default)
        local o = Options[idx]
        return o and o.Value or default
    end

    local function UpdateESP()
        local clone, size = ESPView.Clone, ESPView.VP.AbsoluteSize
        if not clone or size.X < 10 or size.Y < 10 then
            HideESP()
            return
        end

        ESPView:SetChams(On('SP_ESP_Chams') and true or false, Col('SP_ESP_ChamsColor', Color3.fromRGB(170, 0, 255)))

        local cam = ESPView.Cam
        local cf, bsize = clone:GetBoundingBox()
        local hx, hy, hz = bsize.X / 2, bsize.Y / 2, bsize.Z / 2

        local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
        local valid = true

        for x = -1, 1, 2 do
            for y = -1, 1, 2 do
                for z = -1, 1, 2 do
                    local p = Project(cam, size, cf:PointToWorldSpace(Vector3.new(hx * x, hy * y, hz * z)))
                    if p then
                        minX, maxX = math.min(minX, p.X), math.max(maxX, p.X)
                        minY, maxY = math.min(minY, p.Y), math.max(maxY, p.Y)
                    else
                        valid = false
                    end
                end
            end
        end

        if not valid then
            HideESP()
            return
        end

        local x0, y0 = math.floor(minX), math.floor(minY)
        local w, h = math.floor(maxX - minX), math.floor(maxY - minY)
        local midX = x0 + w / 2

        -- Box
        local showBox = On('SP_ESP_Box')
        E.BoxOutline.Visible, E.Box.Visible = showBox, showBox
        if showBox then
            for _, f in ipairs({ E.BoxOutline, E.Box }) do
                f.Position = UDim2.fromOffset(x0, y0)
                f.Size = UDim2.fromOffset(w, h)
            end
            E.BoxStroke.Color = Col('SP_ESP_BoxColor', Color3.new(1, 1, 1))
        end

        -- Health
        local realHum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass('Humanoid')
        local frac = 1
        if realHum and realHum.MaxHealth > 0 then
            frac = math.clamp(realHum.Health / realHum.MaxHealth, 0, 1)
        end

        E.HpBack.Visible = On('SP_ESP_Health') and true or false
        if E.HpBack.Visible then
            E.HpBack.Position = UDim2.fromOffset(x0 - 7, y0 - 1)
            E.HpBack.Size = UDim2.fromOffset(5, h + 2)
            E.HpFill.Position = UDim2.fromOffset(1, 1 + h * (1 - frac))
            E.HpFill.Size = UDim2.fromOffset(3, h * frac)
            E.HpFill.BackgroundColor3 = Color3.fromHSV(frac * 0.33, 1, 1)
        end

        -- Name
        E.Name.Visible = On('SP_ESP_Name') and true or false
        if E.Name.Visible then
            E.Name.Position = UDim2.fromOffset(midX, y0 - 9)
            E.Name.Text = LocalPlayer.DisplayName
            E.Name.TextColor3 = Col('SP_ESP_NameColor', Color3.new(1, 1, 1))
        end

        -- Distance
        local below = y0 + h + 9
        E.Dist.Visible = On('SP_ESP_Distance') and true or false
        if E.Dist.Visible then
            E.Dist.Position = UDim2.fromOffset(midX, below)
            E.Dist.Text = string.format('[%dm]', Col('SP_ESP_PreviewDist', 25))
            E.Dist.TextColor3 = Col('SP_ESP_DistanceColor', Color3.new(1, 1, 1))
            below = below + 13
        end

        -- Tool
        local tool = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass('Tool')
        E.Tool.Visible = (On('SP_ESP_Tool') and tool) and true or false
        if E.Tool.Visible then
            E.Tool.Position = UDim2.fromOffset(midX, below)
            E.Tool.Text = tool.Name
            E.Tool.TextColor3 = Col('SP_ESP_ToolColor', Color3.new(1, 1, 1))
        end

        -- Tracer
        E.Tracer.Visible = On('SP_ESP_Tracer') and true or false
        if E.Tracer.Visible then
            E.Tracer.BackgroundColor3 = Col('SP_ESP_TracerColor', Color3.new(1, 1, 1))
            SetLine(E.Tracer, Vector2.new(size.X / 2, size.Y), Vector2.new(midX, y0 + h), 1)
        end

        -- Skeleton
        local showSkel = On('SP_ESP_Skeleton')
        local pairsList = clone:FindFirstChild('UpperTorso') and SkeletonR15 or SkeletonR6
        local skelColor = Col('SP_ESP_SkeletonColor', Color3.new(1, 1, 1))

        for i, line in ipairs(E.Skeleton) do
            local joint = pairsList[i]
            local drawn = false

            if showSkel and joint then
                local a, b = clone:FindFirstChild(joint[1]), clone:FindFirstChild(joint[2])
                if a and b then
                    local pa, pb = Project(cam, size, a.Position), Project(cam, size, b.Position)
                    if pa and pb then
                        line.BackgroundColor3 = skelColor
                        SetLine(line, pa, pb, 1)
                        drawn = true
                    end
                end
            end

            line.Visible = drawn
        end
    end

    ------------------------------------------------------------------
    -- Левая панель: настройки ESP
    ------------------------------------------------------------------

    local EspGroup = AdoptGroupbox('ESP settings', LeftScroll)

    local function EspToggle(idx, text, default, color)
        local t = EspGroup:AddToggle('SP_ESP_' .. idx, { Text = text, Default = default })
        if color then
            t:AddColorPicker('SP_ESP_' .. idx .. 'Color', { Default = color, Title = text .. ' color' })
        end
    end

    EspToggle('Box', 'Box', true, Color3.fromRGB(255, 255, 255))
    EspToggle('Name', 'Name', true, Color3.fromRGB(255, 255, 255))
    EspToggle('Health', 'Health bar', true)
    EspToggle('Distance', 'Distance', true, Color3.fromRGB(200, 200, 200))
    EspToggle('Tool', 'Tool', false, Color3.fromRGB(255, 220, 120))
    EspToggle('Tracer', 'Tracer', false, Color3.fromRGB(255, 255, 255))
    EspToggle('Skeleton', 'Skeleton', false, Color3.fromRGB(255, 255, 255))
    EspToggle('Chams', 'Chams', false, Color3.fromRGB(170, 0, 255))

    EspGroup:AddSlider('SP_ESP_PreviewDist', {
        Text = 'Preview distance', Default = 25, Min = 1, Max = 500, Rounding = 0, Suffix = 'm',
    })

    EspGroup:AddButton('Rebuild preview', function()
        SidePanels.Rebuild()
    end)

    ------------------------------------------------------------------
    -- Правая панель: управление персонажем
    ------------------------------------------------------------------

    local ViewGroup = AdoptGroupbox('Viewer', RightScroll)
    local AccGroup = AdoptGroupbox('Accessories', RightScroll)
    local AnimGroup = AdoptGroupbox('Animations', RightScroll)

    ViewGroup:AddToggle('SP_AutoRotate', { Text = 'Auto rotate', Default = false })
    ViewGroup:AddSlider('SP_RotateSpeed', { Text = 'Rotate speed', Default = 1, Min = 0.1, Max = 4, Rounding = 1 })
    ViewGroup:AddToggle('SP_ApplyReal', { Text = 'Apply changes to my character', Default = true, Tooltip = 'Выключи, чтобы менять только превью' })
    ViewGroup:AddLabel('LMB drag - rotate, wheel - zoom', true)
    ViewGroup:AddButton('Reset camera', function()
        SidePanels.ResetCamera()
    end):AddButton('Rebuild', function()
        SidePanels.Rebuild()
    end)

    -- Accessories
    AccGroup:AddDropdown('SP_AccList', { Text = 'Worn accessories', Values = {}, AllowNull = true })
    AccGroup:AddButton('Hide / show', function() SidePanels.ToggleAccessory() end)
        :AddButton('Remove', function() SidePanels.RemoveAccessory() end)
    AccGroup:AddButton('Remove all', function() SidePanels.RemoveAllAccessories() end)
        :AddButton('Reset', function() SidePanels.ResetAccessories() end)
    AccGroup:AddDivider()
    AccGroup:AddInput('SP_AccId', { Text = 'Asset ID', Placeholder = 'Accessory asset id' })
    AccGroup:AddButton('Add accessory', function() SidePanels.AddAccessory(Options.SP_AccId.Value) end)

    -- Animations
    AnimGroup:AddDropdown('SP_AnimPack', { Text = 'Animation pack', Values = AnimPackOrder, Default = 1 })
    AnimGroup:AddToggle('SP_CustomAnim', { Text = 'Custom IDs', Default = false })

    local CustomBox = AnimGroup:AddDependencyBox()
    for _, key in ipairs(AnimKeys) do
        CustomBox:AddInput('SP_Anim_' .. key, { Text = key .. ' ID', Placeholder = 'animation id', Finished = true })
    end
    CustomBox:SetupDependencies({ { Toggles.SP_CustomAnim, true } })

    AnimGroup:AddDivider()
    AnimGroup:AddDropdown('SP_PreviewState', { Text = 'Preview state', Values = AnimKeys, Default = 2 })
    AnimGroup:AddSlider('SP_PreviewSpeed', { Text = 'Preview speed', Default = 1, Min = 0.1, Max = 3, Rounding = 1 })
    AnimGroup:AddButton('Play', function() SidePanels.PlayPreview() end)
        :AddButton('Stop', function() ViewerView:Play(nil) end)
    AnimGroup:AddButton('Apply to my character', function() SidePanels.ApplyAnimations() end)
    AnimGroup:AddToggle('SP_AutoApply', { Text = 'Re-apply on respawn', Default = false })

    ------------------------------------------------------------------
    -- Вращение / зум правого вьювера
    ------------------------------------------------------------------

    local Yaw, Pitch, Zoom = 0, 0, 1
    local Dragging, Hovering = false, false

    local Catcher = Library:Create('TextButton', {
        BackgroundTransparency = 1;
        Text = '';
        AutoButtonColor = false;
        Size = UDim2.new(1, 0, 1, 0);
        ZIndex = 6;
        Parent = ViewerView.Holder;
    })

    Catcher.InputBegan:Connect(function(Input)
        if Input.UserInputType == Enum.UserInputType.MouseButton1
            or Input.UserInputType == Enum.UserInputType.Touch then
            Dragging = true
        end
    end)
    Catcher.MouseEnter:Connect(function() Hovering = true end)
    Catcher.MouseLeave:Connect(function() Hovering = false end)

    Library:GiveSignal(UserInputService.InputEnded:Connect(function(Input)
        if Input.UserInputType == Enum.UserInputType.MouseButton1
            or Input.UserInputType == Enum.UserInputType.Touch then
            Dragging = false
        end
    end))

    Library:GiveSignal(UserInputService.InputChanged:Connect(function(Input)
        if Dragging and (Input.UserInputType == Enum.UserInputType.MouseMovement
            or Input.UserInputType == Enum.UserInputType.Touch) then
            Yaw = Yaw - Input.Delta.X * 0.012
            Pitch = math.clamp(Pitch + Input.Delta.Y * 0.006, -0.5, 0.8)
        elseif Hovering and Input.UserInputType == Enum.UserInputType.MouseWheel then
            Zoom = math.clamp(Zoom - Input.Position.Z * 0.1, 0.35, 2.5)
        end
    end))

    function SidePanels.ResetCamera()
        Yaw, Pitch, Zoom = 0, 0, 1
    end

    ------------------------------------------------------------------
    -- Аксессуары
    ------------------------------------------------------------------

    local Original = {}      -- снимок аксессуаров настоящего персонажа
    local OrigTrans = {}     -- [BasePart] = исходная прозрачность (для hide/show)

    local function Targets()
        local list = {}
        if ESPView.Clone then list[#list + 1] = ESPView.Clone end
        if ViewerView.Clone then list[#list + 1] = ViewerView.Clone end

        local real = LocalPlayer.Character
        if real and On('SP_ApplyReal') then list[#list + 1] = real end

        return list
    end

    local function GetHumanoid(model)
        return model:FindFirstChildOfClass('Humanoid')
    end

    local function RefreshAccList()
        local names, seen = {}, {}
        local src = LocalPlayer.Character or ViewerView.Clone

        if src then
            for _, c in ipairs(src:GetChildren()) do
                if c:IsA('Accessory') and not seen[c.Name] then
                    seen[c.Name] = true
                    names[#names + 1] = c.Name
                end
            end
        end

        Options.SP_AccList:SetValues(names)
        Options.SP_AccList:SetValue(nil)
    end

    local function Snapshot()
        Original = {}
        local src = LocalPlayer.Character
        if not src then return end

        for _, c in ipairs(src:GetChildren()) do
            if c:IsA('Accessory') then
                local ok, copy = pcall(function()
                    c.Archivable = true
                    return c:Clone()
                end)
                if ok and copy then
                    StripScripts(copy)
                    Original[#Original + 1] = copy
                end
            end
        end
    end

    local function SelectedAccessory()
        local name = Options.SP_AccList.Value
        if not name or name == '' then
            Library:Notify('Select an accessory first', 3)
            return nil
        end
        return name
    end

    local function MarkChamsDirty()
        ESPView.ChamsOn = nil
    end

    function SidePanels.ToggleAccessory()
        local name = SelectedAccessory()
        if not name then return end

        for _, model in ipairs(Targets()) do
            for _, acc in ipairs(model:GetChildren()) do
                if acc:IsA('Accessory') and acc.Name == name then
                    for _, part in ipairs(acc:GetDescendants()) do
                        if part:IsA('BasePart') then
                            if OrigTrans[part] ~= nil then
                                part.Transparency = OrigTrans[part]
                                OrigTrans[part] = nil
                            else
                                OrigTrans[part] = part.Transparency
                                part.Transparency = 1
                            end
                        end
                    end
                end
            end
        end
    end

    function SidePanels.RemoveAccessory()
        local name = SelectedAccessory()
        if not name then return end

        for _, model in ipairs(Targets()) do
            for _, acc in ipairs(model:GetChildren()) do
                if acc:IsA('Accessory') and acc.Name == name then
                    acc:Destroy()
                end
            end
        end

        RefreshAccList()
    end

    function SidePanels.RemoveAllAccessories()
        for _, model in ipairs(Targets()) do
            local hum = GetHumanoid(model)
            if hum then pcall(function() hum:RemoveAccessories() end) end
        end
        RefreshAccList()
    end

    function SidePanels.ResetAccessories()
        OrigTrans = {}

        for _, model in ipairs(Targets()) do
            local hum = GetHumanoid(model)
            if hum then
                pcall(function() hum:RemoveAccessories() end)
                for _, acc in ipairs(Original) do
                    pcall(function() hum:AddAccessory(acc:Clone()) end)
                end
            end
        end

        MarkChamsDirty()
        RefreshAccList()
    end

    function SidePanels.AddAccessory(rawId)
        local id = ParseId(rawId)
        if not id then
            Library:Notify('Enter a numeric asset ID', 3)
            return
        end

        local ok, objs = pcall(function()
            return game:GetObjects('rbxassetid://' .. id)
        end)

        if not ok or type(objs) ~= 'table' or #objs == 0 then
            Library:Notify('Could not load asset ' .. id, 4)
            return
        end

        local acc
        for _, o in ipairs(objs) do
            if o:IsA('Accessory') then acc = o break end
            acc = o:FindFirstChildWhichIsA('Accessory', true)
            if acc then break end
        end

        if not acc then
            Library:Notify('Asset ' .. id .. ' is not an accessory', 4)
            return
        end

        StripScripts(acc)

        for _, model in ipairs(Targets()) do
            local hum = GetHumanoid(model)
            if hum then
                pcall(function() hum:AddAccessory(acc:Clone()) end)
            end
        end

        MarkChamsDirty()
        RefreshAccList()
        Library:Notify('Added ' .. acc.Name, 3)
    end

    ------------------------------------------------------------------
    -- Анимации
    ------------------------------------------------------------------

    local function CurrentIds()
        if On('SP_CustomAnim') then
            local ids = {}
            for _, key in ipairs(AnimKeys) do
                ids[key] = ParseId(Options['SP_Anim_' .. key].Value)
            end
            return ids
        end
        return AnimPacks[Options.SP_AnimPack.Value] or AnimPacks['Default R15']
    end

    function SidePanels.PlayPreview()
        local ids = CurrentIds()
        local id = ids[Options.SP_PreviewState.Value]

        if not id then
            ViewerView:Play(nil)
            Library:Notify('No animation ID for ' .. tostring(Options.SP_PreviewState.Value), 3)
            return
        end

        ViewerView:Play(tostring(id), Options.SP_PreviewSpeed.Value)
    end

    function SidePanels.ApplyAnimations()
        local char = LocalPlayer.Character
        local animate = char and char:FindFirstChild('Animate')
        local hum = char and char:FindFirstChildOfClass('Humanoid')

        if not animate or not hum then
            Library:Notify('Animate script not found on your character', 4)
            return
        end

        if hum.RigType ~= Enum.HumanoidRigType.R15 then
            Library:Notify('Animation packs work on R15 only', 4)
            return
        end

        local ids = CurrentIds()

        animate.Disabled = true

        local animator = hum:FindFirstChildOfClass('Animator')
        if animator then
            for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
                track:Stop(0)
            end
        end

        for key, slot in pairs(AnimSlots) do
            local id = ids[key]
            local folder = animate:FindFirstChild(slot[1])

            if id and folder then
                for _, animName in ipairs(slot[2]) do
                    local anim = folder:FindFirstChild(animName)
                    if anim then
                        anim.AnimationId = 'rbxassetid://' .. tostring(id)
                    end
                end
            end
        end

        task.wait()
        animate.Disabled = false

        Library:Notify('Animations applied', 3)
    end

    ------------------------------------------------------------------
    -- Пересборка превью
    ------------------------------------------------------------------

    function SidePanels.Rebuild()
        ESPView:SetClone(CloneCharacter())
        ViewerView:SetClone(CloneCharacter())

        ESPView:Play(tostring(AnimPacks['Default R15'].Idle), 1)
        SidePanels.PlayPreview()
        RefreshAccList()
    end

    ------------------------------------------------------------------
    -- Колбэки
    ------------------------------------------------------------------

    Options.SP_AnimPack:OnChanged(SidePanels.PlayPreview)
    Options.SP_PreviewState:OnChanged(SidePanels.PlayPreview)
    Options.SP_PreviewSpeed:OnChanged(SidePanels.PlayPreview)
    Toggles.SP_CustomAnim:OnChanged(SidePanels.PlayPreview)
    for _, key in ipairs(AnimKeys) do
        Options['SP_Anim_' .. key]:OnChanged(SidePanels.PlayPreview)
    end

    Library:GiveSignal(LocalPlayer.CharacterAdded:Connect(function(char)
        task.spawn(function()
            char:WaitForChild('Humanoid', 10)
            task.wait(1.5)

            Snapshot()
            SidePanels.Rebuild()

            if On('SP_AutoApply') then
                char:WaitForChild('Animate', 10)
                task.wait(0.5)
                SidePanels.ApplyAnimations()
            end
        end)
    end))

    Library:GiveSignal(RunService.RenderStepped:Connect(function(dt)
        if not Window.Holder.Visible then return end

        -- левая: ESP
        if ESPView.NeedFit then ESPView:Fit() end
        ESPView:Step(dt)
        UpdateESP()

        -- правая: вьювер
        if ViewerView.NeedFit then ViewerView:Fit() end
        if On('SP_AutoRotate') and not Dragging then
            Yaw = Yaw + dt * Options.SP_RotateSpeed.Value
        end
        ViewerView:PlaceCamera(Yaw, Pitch, Zoom)
        ViewerView:Step(dt)
    end))

    Snapshot()
    SidePanels.Rebuild()

    return SidePanels
end

return SidePanels
