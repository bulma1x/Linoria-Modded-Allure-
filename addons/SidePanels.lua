--[[
    SidePanels.lua  --  аддон для LinoriaLib

    Левая панель  - ESP Preview (viewport + оверлей)
    Правая панель - Character (вращение, аксессуары, анимации, части тела)

    Дополнительно:
      * World ESP на других игроках
      * Палочка сверху скрывает панель; SidePanels.Open() / кнопки открывают
      * Лёгкие Tween-анимации
      * SetLabel — обновляемый текст
      * Notify(title, body, time) — карточки в стиле Linoria
      * Avatar: Headless, Korblox, body shape, multi-part select

    Использование (после создания вкладок):
        local SidePanels = loadstring(readfile('SidePanels.lua'))()
        SidePanels:Setup(Library, Window)

        local EspTab = Window:AddTab('ESP')
        SidePanels:BuildESPTab(EspTab)

        local PanelGroup = Tabs['UI Settings']:AddLeftGroupbox('Side panels')
        SidePanels:BuildPanelControls(PanelGroup)

        SaveManager:SetIgnoreIndexes(SidePanels.IgnoreIndexes)
]]

local Players = game:GetService('Players')
local RunService = game:GetService('RunService')
local UserInputService = game:GetService('UserInputService')
local TweenService = game:GetService('TweenService')
local CoreGui = game:GetService('CoreGui')

local LocalPlayer = Players.LocalPlayer
local Mouse = LocalPlayer:GetMouse()
local Camera = workspace.CurrentCamera

local SidePanels = {}
SidePanels.IgnoreIndexes = {
    -- panel / preview
    'SP_Box', 'SP_Name', 'SP_Health', 'SP_Distance', 'SP_Tool', 'SP_Tracer', 'SP_Skeleton', 'SP_Chams',
    'SP_TeamCheck', 'SP_MaxDistance', 'SP_ESP_Enabled',
    'SP_AutoRotate', 'SP_RotateSpeed', 'SP_ApplyReal', 'SP_AutoApply',
    -- avatar
    'SP_Headless', 'SP_Korblox', 'SP_BodyShape', 'SP_BodyTargets',
    -- accessories / anim
    'SP_AccList', 'SP_AccId', 'SP_AnimPack', 'SP_AnimList',
}


local function Pack(idle, walk, run, jump, fall, climb)
    return {
        Idle = idle,
        Walk = walk,
        Run = run,
        Jump = jump,
        Fall = fall,
        Climb = climb,
    }
end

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

local AnimPackOrder = {}
for name in pairs(AnimPacks) do
    AnimPackOrder[#AnimPackOrder + 1] = name
end
table.sort(AnimPackOrder)

local AnimKeys = { 'Idle', 'Walk', 'Run', 'Jump', 'Fall', 'Climb' }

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

-- Avatar packages (local)
local HEADLESS = {
    Head = { MeshId = 6686307858, TextureID = 6686307858, Transparency = 1 },
}

local KORBLOX = {
    RightLowerLeg = { MeshId = 902942093, Transparency = 1 },
    RightUpperLeg = { MeshId = 902942096, TextureID = 902843398 },
    RightFoot     = { MeshId = 902942089, Transparency = 1 },
}

-- Body shape via HumanoidDescription scales
local BODY_SHAPES = {
    Default   = { BodyTypeScale = 0.3, ProportionScale = 1.0 },
    Normal    = { BodyTypeScale = 0.0, ProportionScale = 0.0 },
    Feminine  = { BodyTypeScale = 1.0, ProportionScale = 0.0 },
    Masculine = { BodyTypeScale = 0.0, ProportionScale = 0.5 },
    Superhero = { BodyTypeScale = 0.7, ProportionScale = 0.3 },
}

local BODY_TARGET_MAP = {
    Head  = { 'Head' },
    Torso = { 'UpperTorso', 'LowerTorso', 'Torso' },
    Arms  = { 'LeftUpperArm', 'LeftLowerArm', 'LeftHand', 'RightUpperArm', 'RightLowerArm', 'RightHand',
              'Left Arm', 'Right Arm' },
    Legs  = { 'LeftUpperLeg', 'LeftLowerLeg', 'LeftFoot', 'RightUpperLeg', 'RightLowerLeg', 'RightFoot',
              'Left Leg', 'Right Leg' },
}

----------------------------------------------------------------------
-- Утилиты
----------------------------------------------------------------------

local function On(idx)
    local t = Toggles[idx]
    return t and t.Value
end

local function Col(idx, default)
    local o = Options[idx]
    return o and o.Value or default
end

local function Num(idx, default)
    local o = Options[idx]
    if o and type(o.Value) == 'number' then return o.Value end
    return default
end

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

local function SoftTween(inst, props, time)
    time = time or 0.18
    local ti = TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    local tw = TweenService:Create(inst, ti, props)
    tw:Play()
    return tw
end

----------------------------------------------------------------------
-- Notify (Linoria-style cards: title + body + accent + progress)
----------------------------------------------------------------------

function SidePanels.Notify(title, body, time)
    local Library = SidePanels._Lib
    if Library and Library.Notify then
        if body then
            Library:Notify(tostring(title or 'Notice'), tostring(body), time or 4)
        else
            Library:Notify(tostring(title or 'Notice'), time or 4)
        end
        return
    end
end

----------------------------------------------------------------------
-- SetLabel
----------------------------------------------------------------------

function SidePanels.SetLabel(id, text)
    text = tostring(text)
    local Library = SidePanels._Lib
    if Library and Library.SetLabel and Library.Labels and Library.Labels[id] then
        Library:SetLabel(id, text)
    end

    local lbl = SidePanels._Labels[id]
    if not lbl then return end
    if lbl.SetText then
        lbl:SetText(text)
    elseif lbl.SetLabel then
        lbl:SetLabel(text)
    elseif lbl.TextLabel then
        lbl.TextLabel.Text = text
    end
end

function SidePanels.RegisterLabel(id, label)
    SidePanels._Labels[id] = label
    local Library = SidePanels._Lib
    if Library and Library.Labels then
        Library.Labels[id] = label
    end
    return label
end

----------------------------------------------------------------------
-- View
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

    SidePanels._Lib = Library
    SidePanels._Window = Window

    local Width = Config.Width or 270
    local Gap = Config.Gap or 6
    local PreviewHeight = Config.PreviewHeight or 280

    ------------------------------------------------------------------
    -- Каркас окон + палочка (collapse)
    ------------------------------------------------------------------

    local function MakePanel(title, side)
        local OpenPos = side == 'Left'
            and UDim2.new(0, -(Width + Gap), 0, 0)
            or UDim2.new(1, Gap, 0, 0)

        local HiddenPos = side == 'Left'
            and UDim2.new(0, -(Width + Gap + 40), 0, 0)
            or UDim2.new(1, Gap + 40, 0, 0)

        local Outer = Library:Create('Frame', {
            BackgroundColor3 = Color3.new(0, 0, 0);
            BorderSizePixel = 0;
            Size = UDim2.new(0, Width, 1, 0);
            Position = OpenPos;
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
            Size = UDim2.new(1, -40, 0, 25);
            Text = title;
            TextXAlignment = Enum.TextXAlignment.Left;
            ZIndex = 1;
            Parent = Inner;
        })

        -- палочка сверху: клик скрывает панель
        local Stick = Library:Create('TextButton', {
            BackgroundColor3 = Library.AccentColor;
            BorderSizePixel = 0;
            Text = '';
            AutoButtonColor = false;
            AnchorPoint = Vector2.new(0.5, 0);
            Position = UDim2.new(0.5, 0, 0, 4);
            Size = UDim2.new(0, 36, 0, 3);
            ZIndex = 5;
            Parent = Inner;
        })

        Library:AddToRegistry(Stick, { BackgroundColor3 = 'AccentColor' })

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

        local Handle = Library:Create('Frame', {
            BackgroundTransparency = 1;
            Active = true;
            Size = UDim2.new(1, -40, 0, 25);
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

        local panel = {
            Outer = Outer;
            Body = Body;
            Side = side;
            OpenPos = OpenPos;
            HiddenPos = HiddenPos;
            Open = true;
            Title = title;
        }

        Stick.MouseButton1Click:Connect(function()
            SidePanels.HidePanel(side)
            SidePanels.Notify('Panels', title .. ' hidden · Open in UI Settings', 3)
        end)

        SidePanels.Panels[side] = panel
        return Outer, Body, panel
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

    SidePanels._ESPView = ESPView
    SidePanels._ViewerView = ViewerView

    local LeftScroll = MakeScroll(LeftBody,
        UDim2.new(0, 6, 0, PreviewHeight + 12), UDim2.new(1, -12, 1, -(PreviewHeight + 18)))
    local RightScroll = MakeScroll(RightBody,
        UDim2.new(0, 6, 0, PreviewHeight + 12), UDim2.new(1, -12, 1, -(PreviewHeight + 18)))

    ------------------------------------------------------------------
    -- ESP overlay (preview)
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

    local function UpdatePreviewESP()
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

        local showBox = On('SP_ESP_Box')
        E.BoxOutline.Visible, E.Box.Visible = showBox, showBox
        if showBox then
            for _, f in ipairs({ E.BoxOutline, E.Box }) do
                f.Position = UDim2.fromOffset(x0, y0)
                f.Size = UDim2.fromOffset(w, h)
            end
            E.BoxStroke.Color = Col('SP_ESP_BoxColor', Color3.new(1, 1, 1))
        end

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

        E.Name.Visible = On('SP_ESP_Name') and true or false
        if E.Name.Visible then
            E.Name.Position = UDim2.fromOffset(midX, y0 - 9)
            E.Name.Text = LocalPlayer.DisplayName
            E.Name.TextColor3 = Col('SP_ESP_NameColor', Color3.new(1, 1, 1))
        end

        local below = y0 + h + 9
        E.Dist.Visible = On('SP_ESP_Distance') and true or false
        if E.Dist.Visible then
            E.Dist.Position = UDim2.fromOffset(midX, below)
            E.Dist.Text = string.format('[%dm]', Num('SP_ESP_MaxDist', 250))
            E.Dist.TextColor3 = Col('SP_ESP_DistanceColor', Color3.new(1, 1, 1))
            below = below + 13
        end

        local tool = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass('Tool')
        E.Tool.Visible = (On('SP_ESP_Tool') and tool) and true or false
        if E.Tool.Visible then
            E.Tool.Position = UDim2.fromOffset(midX, below)
            E.Tool.Text = tool.Name
            E.Tool.TextColor3 = Col('SP_ESP_ToolColor', Color3.new(1, 1, 1))
        end

        E.Tracer.Visible = On('SP_ESP_Tracer') and true or false
        if E.Tracer.Visible then
            E.Tracer.BackgroundColor3 = Col('SP_ESP_TracerColor', Color3.new(1, 1, 1))
            SetLine(E.Tracer, Vector2.new(size.X / 2, size.Y), Vector2.new(midX, y0 + h), 1)
        end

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
    -- Левая панель: краткие ESP settings (дублируют вкладку)
    ------------------------------------------------------------------

    local EspGroup = AdoptGroupbox('ESP settings', LeftScroll)

    local function EspToggle(idx, text, default, color)
        local t = EspGroup:AddToggle('SP_ESP_' .. idx, { Text = text, Default = default })
        if color then
            t:AddColorPicker('SP_ESP_' .. idx .. 'Color', { Default = color, Title = text .. ' color' })
        end
        return t
    end

    EspToggle('Enabled', 'Enabled', true)
    EspToggle('Box', 'Box', true, Color3.fromRGB(255, 255, 255))
    EspToggle('Name', 'Name', true, Color3.fromRGB(255, 255, 255))
    EspToggle('Health', 'Health bar', true)
    EspToggle('Distance', 'Distance', true, Color3.fromRGB(200, 200, 200))
    EspToggle('Tool', 'Tool', false, Color3.fromRGB(255, 220, 120))
    EspToggle('Tracer', 'Tracer', false, Color3.fromRGB(255, 255, 255))
    EspToggle('Skeleton', 'Skeleton', false, Color3.fromRGB(255, 255, 255))
    EspToggle('Chams', 'Chams', false, Color3.fromRGB(170, 0, 255))
    EspToggle('TeamCheck', 'Team check', false)

    EspGroup:AddSlider('SP_ESP_MaxDist', {
        Text = 'Max distance', Default = 250, Min = 10, Max = 2000, Rounding = 0, Suffix = 'm',
    })

    local StatusLbl = EspGroup:AddLabel('in range —', true)
    SidePanels.RegisterLabel('esp_status', StatusLbl)

    EspGroup:AddButton('Rebuild preview', function()
        SidePanels.Rebuild()
        SidePanels.Notify('Preview', 'Character rebuilt', 2)
    end)

    ------------------------------------------------------------------
    -- Правая панель
    ------------------------------------------------------------------

    local ViewGroup = AdoptGroupbox('Viewer', RightScroll)
    local BodyGroup = AdoptGroupbox('Avatar', RightScroll)
    local AccGroup = AdoptGroupbox('Accessories', RightScroll)
    local AnimGroup = AdoptGroupbox('Animations', RightScroll)

    ViewGroup:AddToggle('SP_AutoRotate', { Text = 'Auto rotate', Default = false })
    ViewGroup:AddSlider('SP_RotateSpeed', { Text = 'Rotate speed', Default = 1, Min = 0.1, Max = 4, Rounding = 1 })
    ViewGroup:AddToggle('SP_ApplyReal', { Text = 'Apply to my character', Default = true, Tooltip = 'Выключи, чтобы менять только превью' })
    ViewGroup:AddLabel('LMB drag - rotate, wheel - zoom', true)
    ViewGroup:AddButton('Reset camera', function()
        SidePanels.ResetCamera()
    end):AddButton('Rebuild', function()
        SidePanels.Rebuild()
    end)

    -- Avatar: Headless / Korblox / shape / multi-parts
    BodyGroup:AddToggle('SP_Headless', {
        Text = 'Headless',
        Default = false,
        Tooltip = 'Local headless (mesh 6686307858)',
    })
    BodyGroup:AddToggle('SP_Korblox', {
        Text = 'Korblox',
        Default = false,
        Tooltip = 'Local Korblox right leg',
    })
    BodyGroup:AddDropdown('SP_BodyShape', {
        Text = 'Body shape',
        Values = { 'Default', 'Normal', 'Feminine', 'Masculine', 'Superhero' },
        Default = 1,
        AllowNull = false,
    })
    BodyGroup:AddDropdown('SP_BodyTargets', {
        Text = 'Parts to change',
        Values = { 'Head', 'Torso', 'Arms', 'Legs' },
        Multi = true,
        Default = { Head = true, Torso = true, Arms = true, Legs = true },
    })
    BodyGroup:AddButton('Apply avatar', function()
        SidePanels.ApplyAvatar()
    end):AddButton('Reset avatar', function()
        SidePanels.ResetAvatar()
    end)

    local BodyStatus = BodyGroup:AddLabel('avatar: ready', true)
    SidePanels.RegisterLabel('body_status', BodyStatus)

    if Toggles.SP_Headless then
        Toggles.SP_Headless:OnChanged(function()
            SidePanels.ApplyAvatar()
        end)
    end
    if Toggles.SP_Korblox then
        Toggles.SP_Korblox:OnChanged(function()
            SidePanels.ApplyAvatar()
        end)
    end
    if Options.SP_BodyShape then
        Options.SP_BodyShape:OnChanged(function()
            SidePanels.ApplyAvatar()
        end)
    end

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
    -- Вращение / зум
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
    -- Panel open / hide
    ------------------------------------------------------------------

    function SidePanels.HidePanel(side)
        local p = SidePanels.Panels[side]
        if not p or not p.Open then return end
        p.Open = false
        SoftTween(p.Outer, { Position = p.HiddenPos }, 0.2)
        task.delay(0.2, function()
            if not p.Open then
                p.Outer.Visible = false
            end
        end)
    end

    function SidePanels.ShowPanel(side)
        local p = SidePanels.Panels[side]
        if not p then return end
        p.Outer.Visible = true
        p.Open = true
        SoftTween(p.Outer, { Position = p.OpenPos }, 0.2)
    end

    function SidePanels.Hide()
        SidePanels.HidePanel('Left')
        SidePanels.HidePanel('Right')
        SidePanels.Visible = false
    end

    function SidePanels.Open()
        SidePanels.ShowPanel('Left')
        SidePanels.ShowPanel('Right')
        SidePanels.Visible = true
    end

    function SidePanels.Toggle()
        if SidePanels.Visible then
            SidePanels.Hide()
        else
            SidePanels.Open()
        end
    end

    ------------------------------------------------------------------
    -- Targets (preview + optional real character)
    ------------------------------------------------------------------

    local Original = {}
    local OrigTrans = {}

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

        if Options.SP_AccList then
            Options.SP_AccList:SetValues(names)
            Options.SP_AccList:SetValue(nil)
        end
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
        local name = Options.SP_AccList and Options.SP_AccList.Value
        if not name or name == '' then
            SidePanels.Notify('Accessories', 'Select an accessory first', 3)
            return nil
        end
        return name
    end

    local function MarkChamsDirty()
        ESPView.ChamsOn = nil
    end

    ------------------------------------------------------------------
    -- Avatar API (Headless / Korblox / shape / multi-parts)
    ------------------------------------------------------------------

    SidePanels._OrigBody = SidePanels._OrigBody or {}

    local function SnapshotPartMeshes(model)
        if not model then return end
        local store = SidePanels._OrigBody[model]
        if not store then
            store = { meshes = {}, scales = {}, headless = false, korblox = false }
            SidePanels._OrigBody[model] = store
        end
        store.meshes = store.meshes or {}

        local function snapPart(part)
            if not part or not part:IsA('BasePart') then return end
            if store.meshes[part] then return end
            local data = {
                Transparency = part.Transparency,
                Color = part.Color,
            }
            if part:IsA('MeshPart') then
                pcall(function()
                    data.MeshId = part.MeshId
                    data.TextureID = part.TextureID
                end)
            end
            local sm = part:FindFirstChildOfClass('SpecialMesh')
            if sm then
                data.SpecialMesh = {
                    MeshId = sm.MeshId,
                    TextureId = sm.TextureId,
                    Scale = sm.Scale,
                }
            end
            for _, d in ipairs(part:GetChildren()) do
                if d:IsA('Decal') or d:IsA('Texture') then
                    data.Decals = data.Decals or {}
                    data.Decals[d] = d.Transparency
                end
            end
            store.meshes[part] = data
        end

        for _, name in ipairs({
            'Head', 'UpperTorso', 'LowerTorso', 'Torso',
            'LeftUpperArm', 'LeftLowerArm', 'LeftHand', 'RightUpperArm', 'RightLowerArm', 'RightHand',
            'LeftUpperLeg', 'LeftLowerLeg', 'LeftFoot', 'RightUpperLeg', 'RightLowerLeg', 'RightFoot',
            'Left Arm', 'Right Arm', 'Left Leg', 'Right Leg',
        }) do
            snapPart(model:FindFirstChild(name))
        end

        local hum = GetHumanoid(model)
        if hum then
            store.scales = store.scales or {}
            for _, n in ipairs({ 'BodyTypeScale', 'BodyProportionScale', 'BodyHeightScale', 'BodyWidthScale', 'BodyDepthScale', 'HeadScale' }) do
                local obj = hum:FindFirstChild(n)
                if obj and obj:IsA('NumberValue') and store.scales[n] == nil then
                    store.scales[n] = obj.Value
                end
            end
            -- description snapshot
            if store.desc == nil then
                pcall(function()
                    store.desc = hum:GetAppliedDescription()
                end)
            end
        end
    end

    local function SetMeshPart(part, info)
        if not part or not part:IsA('BasePart') or not info then return end
        if info.Transparency ~= nil then
            part.Transparency = info.Transparency
        end
        if part:IsA('MeshPart') then
            if info.MeshId then
                pcall(function() part.MeshId = 'rbxassetid://' .. tostring(info.MeshId) end)
            end
            if info.TextureID then
                pcall(function() part.TextureID = 'rbxassetid://' .. tostring(info.TextureID) end)
            end
        else
            local sm = part:FindFirstChildOfClass('SpecialMesh')
            if not sm then
                sm = Instance.new('SpecialMesh')
                sm.Parent = part
            end
            if info.MeshId then
                sm.MeshId = 'rbxassetid://' .. tostring(info.MeshId)
            end
            if info.TextureID then
                sm.TextureId = 'rbxassetid://' .. tostring(info.TextureID)
            end
        end
        for _, d in ipairs(part:GetChildren()) do
            if d:IsA('Decal') or d:IsA('Texture') then
                if info.Transparency ~= nil then
                    d.Transparency = info.Transparency
                end
            end
        end
    end

    local function RestorePart(part, data)
        if not part or not data then return end
        if data.Transparency ~= nil then part.Transparency = data.Transparency end
        if data.Color then part.Color = data.Color end
        if part:IsA('MeshPart') then
            if data.MeshId then pcall(function() part.MeshId = data.MeshId end) end
            if data.TextureID then pcall(function() part.TextureID = data.TextureID end) end
        end
        local sm = part:FindFirstChildOfClass('SpecialMesh')
        if sm and data.SpecialMesh then
            sm.MeshId = data.SpecialMesh.MeshId or sm.MeshId
            sm.TextureId = data.SpecialMesh.TextureId or sm.TextureId
            if data.SpecialMesh.Scale then sm.Scale = data.SpecialMesh.Scale end
        end
        if data.Decals then
            for d, t in pairs(data.Decals) do
                if d and d.Parent then d.Transparency = t end
            end
        end
    end

    local function SelectedTargets()
        local multi = Options.SP_BodyTargets and Options.SP_BodyTargets.Value
        local set = {}
        if type(multi) == 'table' then
            for k, v in pairs(multi) do
                if v then set[k] = true end
            end
        end
        if not next(set) then
            set = { Head = true, Torso = true, Arms = true, Legs = true }
        end
        return set
    end

    local function ApplyHeadlessToModel(model, enabled)
        SnapshotPartMeshes(model)
        local head = model:FindFirstChild('Head')
        if not head then return end
        if enabled then
            SetMeshPart(head, HEADLESS.Head)
            -- hide head-related accessories
            for _, acc in ipairs(model:GetChildren()) do
                if acc:IsA('Accessory') then
                    local at = acc.AccessoryType
                    if at == Enum.AccessoryType.Hat or at == Enum.AccessoryType.Hair
                        or at == Enum.AccessoryType.Face or at == Enum.AccessoryType.Head then
                        for _, p in ipairs(acc:GetDescendants()) do
                            if p:IsA('BasePart') then
                                if OrigTrans[p] == nil then OrigTrans[p] = p.Transparency end
                                p.Transparency = 1
                            elseif p:IsA('Decal') or p:IsA('Texture') then
                                p.Transparency = 1
                            end
                        end
                    end
                end
            end
        else
            local store = SidePanels._OrigBody[model]
            if store and store.meshes and store.meshes[head] then
                RestorePart(head, store.meshes[head])
            else
                head.Transparency = 0
                for _, d in ipairs(head:GetChildren()) do
                    if d:IsA('Decal') or d:IsA('Texture') then d.Transparency = 0 end
                end
            end
        end
    end

    local function ApplyKorbloxToModel(model, enabled)
        SnapshotPartMeshes(model)
        for partName, info in pairs(KORBLOX) do
            local part = model:FindFirstChild(partName)
            if not part then continue end
            if enabled then
                SetMeshPart(part, info)
            else
                local store = SidePanels._OrigBody[model]
                if store and store.meshes and store.meshes[part] then
                    RestorePart(part, store.meshes[part])
                else
                    part.Transparency = 0
                end
            end
        end
    end

    local function ApplyShapeToModel(model, shapeName, targets)
        SnapshotPartMeshes(model)
        local shape = BODY_SHAPES[shapeName] or BODY_SHAPES.Default
        local hum = GetHumanoid(model)
        if not hum then return end

        local function ensureScale(name, value)
            local obj = hum:FindFirstChild(name)
            if not obj then
                obj = Instance.new('NumberValue')
                obj.Name = name
                obj.Parent = hum
            end
            if obj:IsA('NumberValue') then
                obj.Value = value
            end
        end

        -- BodyType / Proportion always affect whole figure
        ensureScale('BodyTypeScale', shape.BodyTypeScale)
        ensureScale('BodyProportionScale', shape.ProportionScale)

        -- optional: zero out unselected limb groups by restoring their scale-ish via transparency no —
        -- multi-dropdown only gates which mesh groups get "touched" for custom packs.
        -- For shape we apply globally; targets used when re-applying korblox/headless subsets.
        if targets.Head == false then
            -- leave head scale alone if Head unchecked
        else
            ensureScale('HeadScale', hum:FindFirstChild('HeadScale') and hum.HeadScale.Value or 1)
        end
    end

    function SidePanels.ApplyAvatar()
        local headless = On('SP_Headless')
        local korblox = On('SP_Korblox')
        local shape = Options.SP_BodyShape and Options.SP_BodyShape.Value or 'Default'
        local targets = SelectedTargets()

        local applied = 0
        for _, model in ipairs(Targets()) do
            SnapshotPartMeshes(model)

            if targets.Head then
                ApplyHeadlessToModel(model, headless)
            end

            if targets.Legs then
                ApplyKorbloxToModel(model, korblox)
            end

            ApplyShapeToModel(model, shape, targets)
            applied += 1
        end

        -- auto-apply on respawn for local player
        SidePanels._AvatarState = {
            Headless = headless,
            Korblox = korblox,
            Shape = shape,
            Targets = targets,
        }

        if ESPView then ESPView.NeedFit = true end
        if ViewerView then ViewerView.NeedFit = true end
        MarkChamsDirty()

        local bits = {}
        if headless then bits[#bits + 1] = 'Headless' end
        if korblox then bits[#bits + 1] = 'Korblox' end
        bits[#bits + 1] = shape

        SidePanels.SetLabel('body_status', table.concat(bits, ' · '))
        SidePanels.Notify('Avatar', table.concat(bits, ' + ') .. ' applied', 2)
    end

    function SidePanels.ResetAvatar()
        for _, model in ipairs(Targets()) do
            local store = SidePanels._OrigBody[model]
            if store and store.meshes then
                for part, data in pairs(store.meshes) do
                    if part and part.Parent then
                        RestorePart(part, data)
                    end
                end
            end
            local hum = GetHumanoid(model)
            if hum and store and store.scales then
                for name, val in pairs(store.scales) do
                    local obj = hum:FindFirstChild(name)
                    if obj and obj:IsA('NumberValue') then
                        obj.Value = val
                    end
                end
            end
            -- restore accessory transparency
            for part, t in pairs(OrigTrans) do
                if part and part.Parent then
                    part.Transparency = t
                end
            end
            for k in pairs(OrigTrans) do OrigTrans[k] = nil end
        end

        SidePanels._AvatarState = nil

        if Options.SP_Headless then Toggles.SP_Headless:SetValue(false) end
        if Options.SP_Korblox then Toggles.SP_Korblox:SetValue(false) end

        if ESPView then ESPView.NeedFit = true end
        if ViewerView then ViewerView.NeedFit = true end
        MarkChamsDirty()

        SidePanels.SetLabel('body_status', 'avatar reset')
        SidePanels.Notify('Avatar', 'Reset to original', 2)
    end

    local function ReapplyAvatarOnChar(char)
        local st = SidePanels._AvatarState
        if not st then return end
        task.delay(1, function()
            if not char or not char.Parent then return end
            if st.Targets and st.Targets.Head then
                ApplyHeadlessToModel(char, st.Headless)
            end
            if st.Targets and st.Targets.Legs then
                ApplyKorbloxToModel(char, st.Korblox)
            end
            ApplyShapeToModel(char, st.Shape or 'Default', st.Targets or {})
        end)
    end

    ------------------------------------------------------------------
    -- Accessories
    ------------------------------------------------------------------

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
        SidePanels.Notify('Accessories', 'Removed ' .. name, 2)
    end

    function SidePanels.RemoveAllAccessories()
        for _, model in ipairs(Targets()) do
            local hum = GetHumanoid(model)
            if hum then pcall(function() hum:RemoveAccessories() end) end
        end
        RefreshAccList()
        SidePanels.Notify('Accessories', 'Removed all', 2)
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
        SidePanels.Notify('Accessories', 'Reset', 2)
    end

    function SidePanels.AddAccessory(rawId)
        local id = ParseId(rawId)
        if not id then
            SidePanels.Notify('Accessories', 'Enter a numeric asset ID', 3)
            return
        end

        local ok, objs = pcall(function()
            return game:GetObjects('rbxassetid://' .. id)
        end)

        if not ok or type(objs) ~= 'table' or #objs == 0 then
            SidePanels.Notify('Accessories', 'Could not load asset ' .. id, 4)
            return
        end

        local acc
        for _, o in ipairs(objs) do
            if o:IsA('Accessory') then acc = o break end
            acc = o:FindFirstChildWhichIsA('Accessory', true)
            if acc then break end
        end

        if not acc then
            SidePanels.Notify('Accessories', 'Asset ' .. id .. ' is not an accessory', 4)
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
        SidePanels.Notify('Accessories', 'Added ' .. acc.Name, 3)
    end

    ------------------------------------------------------------------
    -- Animations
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
            SidePanels.Notify('Animations', 'No ID for ' .. tostring(Options.SP_PreviewState.Value), 3)
            return
        end

        ViewerView:Play(tostring(id), Options.SP_PreviewSpeed.Value)
    end

    function SidePanels.ApplyAnimations()
        local char = LocalPlayer.Character
        local animate = char and char:FindFirstChild('Animate')
        local hum = char and char:FindFirstChildOfClass('Humanoid')

        if not animate or not hum then
            SidePanels.Notify('Animations', 'Animate script not found', 4)
            return
        end

        if hum.RigType ~= Enum.HumanoidRigType.R15 then
            SidePanels.Notify('Animations', 'Packs work on R15 only', 4)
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

        SidePanels.Notify('Animations', 'Applied to character', 3)
    end

    ------------------------------------------------------------------
    -- World ESP (other players)
    ------------------------------------------------------------------

    local WorldGui = Instance.new('ScreenGui')
    WorldGui.Name = 'SP_WorldESP'
    WorldGui.ResetOnSpawn = false
    WorldGui.IgnoreGuiInset = true
    WorldGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    pcall(function()
        if syn and syn.protect_gui then syn.protect_gui(WorldGui) end
    end)
    WorldGui.Parent = CoreGui

    local function NewWorldEntry()
        local root = Instance.new('Folder')
        root.Parent = WorldGui

        local box = Instance.new('Frame')
        box.BackgroundTransparency = 1
        box.BorderSizePixel = 0
        box.Visible = false
        box.Parent = root

        local boxStroke = Instance.new('UIStroke')
        boxStroke.Thickness = 1
        boxStroke.Color = Color3.new(1, 1, 1)
        boxStroke.Parent = box

        local outline = Instance.new('Frame')
        outline.BackgroundTransparency = 1
        outline.BorderSizePixel = 0
        outline.Visible = false
        outline.Parent = root

        local outlineStroke = Instance.new('UIStroke')
        outlineStroke.Thickness = 3
        outlineStroke.Color = Color3.new(0, 0, 0)
        outlineStroke.Parent = outline

        local hpBack = Instance.new('Frame')
        hpBack.BackgroundColor3 = Color3.new(0, 0, 0)
        hpBack.BorderSizePixel = 0
        hpBack.Visible = false
        hpBack.Parent = root

        local hpFill = Instance.new('Frame')
        hpFill.BackgroundColor3 = Color3.fromRGB(0, 255, 0)
        hpFill.BorderSizePixel = 0
        hpFill.Parent = hpBack

        local function text()
            local t = Instance.new('TextLabel')
            t.BackgroundTransparency = 1
            t.AnchorPoint = Vector2.new(0.5, 0.5)
            t.Size = UDim2.fromOffset(160, 14)
            t.Font = Enum.Font.Code
            t.TextSize = 13
            t.TextColor3 = Color3.new(1, 1, 1)
            t.TextStrokeTransparency = 0
            t.Visible = false
            t.Parent = root
            return t
        end

        local name, dist, tool = text(), text(), text()

        local tracer = Instance.new('Frame')
        tracer.AnchorPoint = Vector2.new(0.5, 0.5)
        tracer.BorderSizePixel = 0
        tracer.BackgroundColor3 = Color3.new(1, 1, 1)
        tracer.Visible = false
        tracer.Parent = root

        local skel = {}
        for i = 1, #SkeletonR15 do
            local l = Instance.new('Frame')
            l.AnchorPoint = Vector2.new(0.5, 0.5)
            l.BorderSizePixel = 0
            l.BackgroundColor3 = Color3.new(1, 1, 1)
            l.Visible = false
            l.Parent = root
            skel[i] = l
        end

        return {
            Root = root,
            Box = box, BoxStroke = boxStroke,
            Outline = outline,
            HpBack = hpBack, HpFill = hpFill,
            Name = name, Dist = dist, Tool = tool,
            Tracer = tracer, Skeleton = skel,
            Highlight = nil,
        }
    end

    local function HideEntry(e)
        e.Box.Visible = false
        e.Outline.Visible = false
        e.HpBack.Visible = false
        e.Name.Visible = false
        e.Dist.Visible = false
        e.Tool.Visible = false
        e.Tracer.Visible = false
        for _, l in ipairs(e.Skeleton) do l.Visible = false end
        if e.Highlight then
            e.Highlight.Enabled = false
        end
    end

    local function GetEntry(player)
        local e = SidePanels._WorldPool[player]
        if not e then
            e = NewWorldEntry()
            SidePanels._WorldPool[player] = e
        end
        return e
    end

    local function ClearWorldESP(player)
        local e = SidePanels._WorldPool[player]
        if e then
            if e.Highlight then e.Highlight:Destroy() end
            e.Root:Destroy()
            SidePanels._WorldPool[player] = nil
        end
        local ch = SidePanels._ChamsMap[player]
        if ch then
            ch:Destroy()
            SidePanels._ChamsMap[player] = nil
        end
    end

    local function WorldToScreen(pos)
        local v, onScreen = Camera:WorldToViewportPoint(pos)
        if not onScreen or v.Z < 0 then return nil end
        return Vector2.new(v.X, v.Y), v.Z
    end

    local statusAcc = 0
    local lastStatus = ''

    local function UpdateWorldESP()
        if not On('SP_ESP_Enabled') then
            for _, e in pairs(SidePanels._WorldPool) do HideEntry(e) end
            for _, h in pairs(SidePanels._ChamsMap) do if h then h.Enabled = false end end
            if lastStatus ~= 'ESP off' then
                lastStatus = 'ESP off'
                SidePanels.SetLabel('esp_status', 'ESP off')
            end
            return
        end

        local maxDist = Num('SP_ESP_MaxDist', 250)
        local teamCheck = On('SP_ESP_TeamCheck')
        local myTeam = LocalPlayer.Team
        local myRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild('HumanoidRootPart')
        local myPos = myRoot and myRoot.Position

        local inRange, total = 0, 0
        local closestName, closestD = '—', math.huge
        local seen = {}

        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= LocalPlayer then
                total = total + 1
                seen[plr] = true

                local char = plr.Character
                local hum = char and char:FindFirstChildOfClass('Humanoid')
                local hrp = char and char:FindFirstChild('HumanoidRootPart')
                local e = GetEntry(plr)

                local skip = (not char) or (not hum) or (not hrp) or (hum.Health <= 0)
                if not skip and teamCheck and myTeam and plr.Team == myTeam then
                    skip = true
                end

                local dist = 0
                if not skip and myPos then
                    dist = (hrp.Position - myPos).Magnitude
                    if dist < closestD then
                        closestD = dist
                        closestName = plr.DisplayName
                    end
                    if dist > maxDist then
                        skip = true
                    end
                end

                if skip then
                    HideEntry(e)
                else
                    inRange = inRange + 1

                    local okBox, cf, size = pcall(function()
                        return char:GetBoundingBox()
                    end)

                    if not okBox then
                        HideEntry(e)
                    else
                        local hx, hy, hz = size.X / 2, size.Y / 2, size.Z / 2
                        local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
                        local valid = true

                        for x = -1, 1, 2 do
                            for y = -1, 1, 2 do
                                for z = -1, 1, 2 do
                                    local wp = cf:PointToWorldSpace(Vector3.new(hx * x, hy * y, hz * z))
                                    local sp = WorldToScreen(wp)
                                    if sp then
                                        minX = math.min(minX, sp.X)
                                        maxX = math.max(maxX, sp.X)
                                        minY = math.min(minY, sp.Y)
                                        maxY = math.max(maxY, sp.Y)
                                    else
                                        valid = false
                                    end
                                end
                            end
                        end

                        if (not valid) or minX == math.huge then
                            HideEntry(e)
                        else
                            local x0, y0 = math.floor(minX), math.floor(minY)
                            local w, h = math.floor(maxX - minX), math.floor(maxY - minY)
                            local midX = x0 + w / 2

                            local showBox = On('SP_ESP_Box')
                            e.Outline.Visible = showBox
                            e.Box.Visible = showBox
                            if showBox then
                                e.Outline.Position = UDim2.fromOffset(x0, y0)
                                e.Outline.Size = UDim2.fromOffset(w, h)
                                e.Box.Position = UDim2.fromOffset(x0, y0)
                                e.Box.Size = UDim2.fromOffset(w, h)
                                e.BoxStroke.Color = Col('SP_ESP_BoxColor', Color3.new(1, 1, 1))
                            end

                            local frac = hum.MaxHealth > 0 and math.clamp(hum.Health / hum.MaxHealth, 0, 1) or 0
                            e.HpBack.Visible = On('SP_ESP_Health') and true or false
                            if e.HpBack.Visible then
                                e.HpBack.Position = UDim2.fromOffset(x0 - 7, y0 - 1)
                                e.HpBack.Size = UDim2.fromOffset(5, h + 2)
                                e.HpFill.Position = UDim2.fromOffset(1, 1 + h * (1 - frac))
                                e.HpFill.Size = UDim2.fromOffset(3, math.max(0, h * frac))
                                e.HpFill.BackgroundColor3 = Color3.fromHSV(frac * 0.33, 1, 1)
                            end

                            e.Name.Visible = On('SP_ESP_Name') and true or false
                            if e.Name.Visible then
                                e.Name.Position = UDim2.fromOffset(midX, y0 - 9)
                                e.Name.Text = plr.DisplayName
                                e.Name.TextColor3 = Col('SP_ESP_NameColor', Color3.new(1, 1, 1))
                            end

                            local below = y0 + h + 9
                            e.Dist.Visible = On('SP_ESP_Distance') and true or false
                            if e.Dist.Visible then
                                e.Dist.Position = UDim2.fromOffset(midX, below)
                                e.Dist.Text = string.format('[%dm]', math.floor(dist + 0.5))
                                e.Dist.TextColor3 = Col('SP_ESP_DistanceColor', Color3.new(1, 1, 1))
                                below = below + 13
                            end

                            local tool = char:FindFirstChildOfClass('Tool')
                            e.Tool.Visible = (On('SP_ESP_Tool') and tool) and true or false
                            if e.Tool.Visible then
                                e.Tool.Position = UDim2.fromOffset(midX, below)
                                e.Tool.Text = tool.Name
                                e.Tool.TextColor3 = Col('SP_ESP_ToolColor', Color3.new(1, 1, 1))
                            end

                            e.Tracer.Visible = On('SP_ESP_Tracer') and true or false
                            if e.Tracer.Visible then
                                local vp = Camera.ViewportSize
                                e.Tracer.BackgroundColor3 = Col('SP_ESP_TracerColor', Color3.new(1, 1, 1))
                                SetLine(e.Tracer, Vector2.new(vp.X / 2, vp.Y), Vector2.new(midX, y0 + h), 1)
                            end

                            local showSkel = On('SP_ESP_Skeleton')
                            local pairsList = char:FindFirstChild('UpperTorso') and SkeletonR15 or SkeletonR6
                            local skelColor = Col('SP_ESP_SkeletonColor', Color3.new(1, 1, 1))

                            for i, line in ipairs(e.Skeleton) do
                                local joint = pairsList[i]
                                local drawn = false
                                if showSkel and joint then
                                    local a = char:FindFirstChild(joint[1])
                                    local b = char:FindFirstChild(joint[2])
                                    if a and b then
                                        local pa = WorldToScreen(a.Position)
                                        local pb = WorldToScreen(b.Position)
                                        if pa and pb then
                                            line.BackgroundColor3 = skelColor
                                            SetLine(line, pa, pb, 1)
                                            drawn = true
                                        end
                                    end
                                end
                                line.Visible = drawn
                            end

                            local useChams = On('SP_ESP_Chams')
                            local hl = SidePanels._ChamsMap[plr]
                            if useChams then
                                if not hl or not hl.Parent then
                                    hl = Instance.new('Highlight')
                                    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                                    hl.FillTransparency = 0.55
                                    hl.OutlineTransparency = 0.2
                                    hl.Parent = char
                                    SidePanels._ChamsMap[plr] = hl
                                end
                                hl.Adornee = char
                                hl.Enabled = true
                                local c = Col('SP_ESP_ChamsColor', Color3.fromRGB(170, 0, 255))
                                hl.FillColor = c
                                hl.OutlineColor = c
                            elseif hl then
                                hl.Enabled = false
                            end
                        end
                    end
                end
            end
        end

        for plr, e in pairs(SidePanels._WorldPool) do
            if not seen[plr] then
                ClearWorldESP(plr)
            end
        end

        do
            local msg = string.format(
            'in range %d / %d\nclosest %s · %s',
            inRange, total, closestName,
            closestD < math.huge and string.format('%.1fm', closestD) or '—'
        )
            if msg ~= lastStatus then
                lastStatus = msg
                SidePanels.SetLabel('esp_status', msg)
            end
        end
    end

    Library:GiveSignal(Players.PlayerRemoving:Connect(function(plr)
        ClearWorldESP(plr)
    end))

    ------------------------------------------------------------------
    -- Rebuild
    ------------------------------------------------------------------

    function SidePanels.Rebuild()
        ESPView:SetClone(CloneCharacter())
        ViewerView:SetClone(CloneCharacter())

        if ESPView.Clone then SnapshotBody(ESPView.Clone) end
        if ViewerView.Clone then SnapshotBody(ViewerView.Clone) end
        if LocalPlayer.Character then SnapshotBody(LocalPlayer.Character) end

        ESPView:Play(tostring(AnimPacks['Default R15'].Idle), 1)
        SidePanels.PlayPreview()
        RefreshAccList()
    end

    ------------------------------------------------------------------
    -- Callbacks + loop
    ------------------------------------------------------------------

    if Options.SP_AnimPack then Options.SP_AnimPack:OnChanged(SidePanels.PlayPreview) end
    if Options.SP_PreviewState then Options.SP_PreviewState:OnChanged(SidePanels.PlayPreview) end
    if Options.SP_PreviewSpeed then Options.SP_PreviewSpeed:OnChanged(SidePanels.PlayPreview) end
    if Toggles.SP_CustomAnim then Toggles.SP_CustomAnim:OnChanged(SidePanels.PlayPreview) end
    for _, key in ipairs(AnimKeys) do
        local o = Options['SP_Anim_' .. key]
        if o then o:OnChanged(SidePanels.PlayPreview) end
    end

    Library:GiveSignal(LocalPlayer.CharacterAdded:Connect(function(char)
        task.spawn(function()
            char:WaitForChild('Humanoid', 10)
            task.wait(1.5)

            Snapshot()
            SidePanels.Rebuild()

                        ReapplyAvatarOnChar(char)

            if On('SP_AutoApply') then
                char:WaitForChild('Animate', 10)
                task.wait(0.5)
                SidePanels.ApplyAnimations()
            end
        end)
    end))

    -- World ESP runs even when menu is closed (throttled ~30 Hz)
    local espAcc = 0
    Library:GiveSignal(RunService.Heartbeat:Connect(function(dt)
        if not On('SP_ESP_Enabled') then
            -- fully off: still clean once in a while
            espAcc += dt
            if espAcc >= 0.5 then
                espAcc = 0
                UpdateWorldESP()
            end
            return
        end

        espAcc += dt
        if espAcc < (1 / 30) then return end
        espAcc = 0
        UpdateWorldESP()
    end))

    -- Preview / camera only while menu is open
    Library:GiveSignal(RunService.RenderStepped:Connect(function(dt)
        if not Window.Holder.Visible then return end

        if ESPView and ESPView.NeedFit then ESPView:Fit() end
        if ESPView then ESPView:Step(dt) end
        UpdatePreviewESP()

        if ViewerView and ViewerView.NeedFit then ViewerView:Fit() end
        if On('SP_AutoRotate') and not Dragging then
            Yaw = Yaw + dt * (Options.SP_RotateSpeed and Options.SP_RotateSpeed.Value or 1)
        end
        if ViewerView then
            ViewerView:PlaceCamera(Yaw, Pitch, Zoom)
            ViewerView:Step(dt)
        end
    end))

    Snapshot()
    SidePanels.Rebuild()

    task.delay(0.6, function()
        SidePanels.Notify('Panels', 'Top stick hides a side menu · Open in UI Settings', 4)
    end)

    return SidePanels
end

----------------------------------------------------------------------
-- BuildESPTab — вкладка с настройками ESP (можно вызвать отдельно)
----------------------------------------------------------------------

function SidePanels:BuildESPTab(Tab)
    assert(Tab, 'BuildESPTab: нужен Tab')

    local Left = Tab:AddLeftGroupbox('ESP elements')
    local Right = Tab:AddRightGroupbox('Filters & status')

    Left:AddLabel('Toggles are shared with the left\nside panel and apply to other players.', true)

    local function ensureToggle(group, idx, text, default, color)
        if Toggles['SP_ESP_' .. idx] then
            group:AddLabel('• ' .. text .. '  (already created)', true)
            return
        end
        local t = group:AddToggle('SP_ESP_' .. idx, { Text = text, Default = default })
        if color then
            t:AddColorPicker('SP_ESP_' .. idx .. 'Color', { Default = color, Title = text .. ' color' })
        end
    end

    ensureToggle(Left, 'Enabled', 'Enabled', true)
    ensureToggle(Left, 'Box', 'Box', true, Color3.fromRGB(255, 255, 255))
    ensureToggle(Left, 'Name', 'Name', true, Color3.fromRGB(255, 255, 255))
    ensureToggle(Left, 'Health', 'Health bar', true)
    ensureToggle(Left, 'Distance', 'Distance', true, Color3.fromRGB(200, 200, 200))
    ensureToggle(Left, 'Tool', 'Tool', false, Color3.fromRGB(255, 220, 120))
    ensureToggle(Left, 'Tracer', 'Tracer', false, Color3.fromRGB(255, 255, 255))
    ensureToggle(Left, 'Skeleton', 'Skeleton', false, Color3.fromRGB(255, 255, 255))
    ensureToggle(Left, 'Chams', 'Chams', false, Color3.fromRGB(170, 0, 255))

    if not Options.SP_ESP_MaxDist then
        Left:AddSlider('SP_ESP_MaxDist', {
            Text = 'Max distance', Default = 250, Min = 10, Max = 2000, Rounding = 0, Suffix = 'm',
        })
    end

    if not Toggles.SP_ESP_TeamCheck then
        Right:AddToggle('SP_ESP_TeamCheck', { Text = 'Team check', Default = false })
    else
        Right:AddLabel('• Team check  (already created)', true)
    end

    local live = Right:AddLabel('in range —', true)
    SidePanels.RegisterLabel('esp_tab_status', live)

    local old = SidePanels.SetLabel
    function SidePanels.SetLabel(id, text)
        old(id, text)
        if id == 'esp_status' then
            old('esp_tab_status', text)
        end
    end

    Right:AddButton('Test notify', function()
        SidePanels.Notify('ESP', 'Showing boxes on other players', 3)
    end)

    Right:AddButton('Rebuild preview', function()
        if SidePanels.Rebuild then SidePanels.Rebuild() end
    end)
end

function SidePanels:BuildPanelControls(Groupbox)
    assert(Groupbox, 'BuildPanelControls: нужен Groupbox')

    Groupbox:AddLabel('Top stick on a side panel hides it.\nOpen brings both panels back.', true)

    Groupbox:AddButton('Open', function()
        SidePanels.Open()
        SidePanels.Notify('Panels', 'Side menus open', 2)
    end):AddButton('Hide', function()
        SidePanels.Hide()
        SidePanels.Notify('Panels', 'Hidden to the top stick', 2)
    end)

    Groupbox:AddButton('Open left', function()
        SidePanels.ShowPanel('Left')
    end):AddButton('Open right', function()
        SidePanels.ShowPanel('Right')
    end)

    Groupbox:AddButton('Hide left', function()
        SidePanels.HidePanel('Left')
    end):AddButton('Hide right', function()
        SidePanels.HidePanel('Right')
    end)
end

return SidePanels
