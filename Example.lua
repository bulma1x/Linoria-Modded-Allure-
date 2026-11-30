-- Example: Linoria + SidePanels
-- Library:SetLabel / Library:Notify live in Library.lua

local repo = 'https://raw.githubusercontent.com/violin-suzutsuki/LinoriaLib/main/'

-- Prefer local Library (with SetLabel + improved Notify)
local Library = loadstring(readfile('Library.lua'))()
local ThemeManager = loadstring(readfile('ThemeManager.lua'))()
local SaveManager = loadstring(readfile('SaveManager.lua'))()
local SidePanels = loadstring(readfile('SidePanels.lua'))()

local Window = Library:CreateWindow({
    Title = 'Example menu',
    Center = true,
    AutoShow = true,
    TabPadding = 8,
    MenuFadeTime = 0.2,
})

local Tabs = {
    Main = Window:AddTab('Main'),
    ESP = Window:AddTab('ESP'),
    ['UI Settings'] = Window:AddTab('UI Settings'),
}

SidePanels:Setup(Library, Window)
SidePanels:BuildESPTab(Tabs.ESP)

-- Main: Library:SetLabel via registered index
local StatusBox = Tabs.Main:AddLeftGroupbox('Status')

-- Indexed label → Library:SetLabel('MainStatus', text)
StatusBox:AddLabel('MainStatus', 'Waiting…', true)

StatusBox:AddButton('Refresh label', function()
    local n = #game:GetService('Players'):GetPlayers() - 1
    Library:SetLabel('MainStatus', ('Players online: %d\nUpdated via Library:SetLabel'):format(n))
    Library:Notify('Status', 'Label refreshed', 2)
end)

StatusBox:AddButton('Test notify', function()
    Library:Notify('Notice', 'Title + body + progress bar', 4)
end)

local InfoBox = Tabs.Main:AddRightGroupbox('Info')
InfoBox:AddLabel('Left panel = ESP preview\nRight panel = Character · Headless / Korblox\nTop stick hides a panel\nUI Settings → Open brings them back', true)

local MenuGroup = Tabs['UI Settings']:AddLeftGroupbox('Menu')
MenuGroup:AddButton('Unload', function() Library:Unload() end)
MenuGroup:AddLabel('Menu bind'):AddKeyPicker('MenuKeybind', { Default = 'End', NoUI = true, Text = 'Menu keybind' })
Library.ToggleKeybind = Options.MenuKeybind

local PanelGroup = Tabs['UI Settings']:AddLeftGroupbox('Side panels')
SidePanels:BuildPanelControls(PanelGroup)

ThemeManager:SetLibrary(Library)
SaveManager:SetLibrary(Library)
SaveManager:IgnoreThemeSettings()
SaveManager:SetIgnoreIndexes({ 'MenuKeybind' })
SaveManager:SetIgnoreIndexes(SidePanels.IgnoreIndexes)

ThemeManager:SetFolder('MyScriptHub')
SaveManager:SetFolder('MyScriptHub/specific-game')

SaveManager:BuildConfigSection(Tabs['UI Settings'])
ThemeManager:ApplyToTab(Tabs['UI Settings'])

local FrameTimer = tick()
local FrameCounter = 0
local FPS = 60

Library:SetWatermarkVisibility(true)

local WatermarkConnection = game:GetService('RunService').RenderStepped:Connect(function()
    FrameCounter += 1
    if (tick() - FrameTimer) >= 1 then
        FPS = FrameCounter
        FrameTimer = tick()
        FrameCounter = 0

        local n = #game:GetService('Players'):GetPlayers() - 1
        Library:SetLabel('MainStatus', ('Players: %d  ·  %d fps\nESP tab = world overlays'):format(n, FPS))
    end

    Library:SetWatermark(('Linoria | %s fps'):format(math.floor(FPS)))
end)

Library:OnUnload(function()
    WatermarkConnection:Disconnect()
    Library.Unloaded = true
end)

SaveManager:LoadAutoloadConfig()
