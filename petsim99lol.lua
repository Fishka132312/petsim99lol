local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/Fishka132312/MeowlGui/refs/heads/main/source/library.lua"))()
local CheatName = "Evade"

-- ===== RUN TOKEN =====
-- Every run gets a number, so loops of an older run can stop themselves (use alive()).
local genv0 = (getgenv and getgenv()) or _G
genv0.__PetsGuiGen = (genv0.__PetsGuiGen or 0) + 1
local GUI_GEN = genv0.__PetsGuiGen

-- ===== GUI CLOSE SIGNAL =====
-- Loaded scripts subscribe to it and stop themselves when the GUI is closed.
-- Usage inside a loaded script:
--   local Sig = (getgenv and getgenv() or _G).PetsSignal
--   if Sig then
--       Sig.OnClose(function() --[[ stop loops, disconnect, remove GUI ]] end)
--   end
--   -- and in loops: while not (Sig and Sig.Closed) do ... end
-- The signal is created BEFORE the scripts load.
do
	local prev = genv0.PetsSignal
	if prev and not prev.Closed and prev.Fire then
		pcall(prev.Fire)
	end

	local listeners = {}
	local Sig = { Closed = false, Gen = GUI_GEN }

	function Sig.OnClose(fn)
		if type(fn) ~= "function" then return { Disconnect = function() end } end
		if Sig.Closed then
			task.spawn(fn)
			return { Disconnect = function() end }
		end
		local entry = { fn = fn }
		listeners[#listeners + 1] = entry
		return {
			Disconnect = function()
				entry.fn = nil
			end
		}
	end

	function Sig.Wait()
		while not Sig.Closed do task.wait(0.1) end
	end

	function Sig.Fire()
		if Sig.Closed then return end
		Sig.Closed = true
		for _, entry in ipairs(listeners) do
			local fn = entry.fn
			entry.fn = nil
			if fn then
				task.spawn(function()
					pcall(fn)
				end)
			end
		end
		listeners = {}
	end

	genv0.PetsSignal = Sig
end

local function alive()
	return genv0.__PetsGuiGen == GUI_GEN and not Library.Unloaded and not (genv0.PetsSignal and genv0.PetsSignal.Closed)
end

-- ===== SCRIPTS =====
-- Put your new list and link here.
local scripts = {
	-- 'Folder/Script.lua',
}

local baseUrl = 'PUT_NEW_BASE_URL_HERE/'
local failedScripts = {}

-- Parallel loading with a small offset to keep the launch order.
-- If something breaks because of __namecall hooks, load sequentially (task.wait(0.1) between scripts).
do
	local pending = #scripts
	for _, scriptName in ipairs(scripts) do
		task.spawn(function()
			local ok = pcall(function()
				local code = game:HttpGet(baseUrl .. scriptName)
				if not code then error("empty response") end
				loadstring(code)()
			end)
			if not ok then
				table.insert(failedScripts, scriptName)
			end
			pending -= 1
		end)
		task.wait(0.05)
	end
	local waited = 0
	while pending > 0 and waited < 30 do
		task.wait(0.1)
		waited += 0.1
	end
end

Library.Folders = {
	Directory = CheatName,
	Configs = CheatName .. "/Configs",
	Assets = CheatName .. "/Assets",
}

-- ===== THEME =====
-- "Neon" | "Ocean" | "Toxic" | "Sunset" | "Rose"
local THEME = "Neon"

local THEMES = {
	Neon   = { Accent = Color3.fromRGB(150, 90, 255),  Gradient = Color3.fromRGB(255, 70, 170) },
	Ocean  = { Accent = Color3.fromRGB(0, 162, 255),   Gradient = Color3.fromRGB(0, 80, 180)   },
	Toxic  = { Accent = Color3.fromRGB(80, 255, 140),  Gradient = Color3.fromRGB(0, 160, 110)  },
	Sunset = { Accent = Color3.fromRGB(255, 150, 50),  Gradient = Color3.fromRGB(235, 50, 90)  },
	Rose   = { Accent = Color3.fromRGB(255, 110, 170), Gradient = Color3.fromRGB(150, 60, 220) },
}

local picked = THEMES[THEME] or THEMES.Neon
local Accent = picked.Accent
local Gradient = picked.Gradient

Library.Theme.Accent = Accent
Library.Theme.AccentGradient = Gradient
Library:ChangeTheme("Accent", Accent)
Library:ChangeTheme("AccentGradient", Gradient)

-- ===== HIDE GUI UNTIL THE SAVED PRESET IS APPLIED =====
local Holder = Library.Holder and Library.Holder.Instance
local Window
local guiRevealed = false
local hasPreset = false

pcall(function()
	local name = Library:GetAutoLoadConfig()
	hasPreset = name ~= nil and isfile(Library.Folders.Configs .. "/" .. name)
end)

local function revealGui()
	if guiRevealed then return end
	guiRevealed = true
	if Holder then Holder.Enabled = true end
	if Window and not Window.IsOpen then
		pcall(Window.RawSetOpen, Window, true)
	end
end

if hasPreset and Holder then
	Holder.Enabled = false
	task.delay(25, revealGui)
end

Window = Library:Window({
	Name = "Pet Sim X",
	SubName = "Meowl Sploit",
	Logo = "https://i.postimg.cc/R09KZw72/Bez-imeni-1.png"
})

-- ===== LOADING A PRESET MUST NOT CLOSE THE WINDOW =====
-- The config holds the menu keybind; its callback toggles the window on load.
-- Window:SetOpen is blocked while LoadConfig runs.
local loadingPreset = 0
do
	local origLoad = Library.LoadConfig
	Library.LoadConfig = function(self, ...)
		loadingPreset += 1
		local ok, a, b = pcall(origLoad, self, ...)
		task.delay(0.5, function() loadingPreset -= 1 end)
		if not ok then error(a, 0) end
		return a, b
	end

	local origSetOpen = Window.SetOpen
	Window.RawSetOpen = origSetOpen
	Window.SetOpen = function(self, Bool)
		if loadingPreset > 0 then return end
		return origSetOpen(self, Bool)
	end
end

-- On GUI close: turn off all enabled toggles (their callbacks stop the modules) and fire the close signal
do
	local origUnload = Library.Unload
	Library.Unload = function(self, ...)
		local enabled = {}
		for flag, value in pairs(self.Flags) do
			if value == true and self.SetFlags[flag] then
				table.insert(enabled, self.SetFlags[flag])
			end
		end
		for _, set in ipairs(enabled) do
			pcall(set, false)
		end

		local sig = genv0.PetsSignal
		if sig and sig.Fire then pcall(sig.Fire) end

		return origUnload(self, ...)
	end
end

-- If the window was created hidden and centering failed (size 0), center it again
if hasPreset and Holder then
	local main = Window.Items and Window.Items["MainFrame"] and Window.Items["MainFrame"].Instance
	if main and main.AbsoluteSize.X == 0 then
		Holder.Enabled = true
		main.AnchorPoint = Vector2.new(0.5, 0.5)
		main.Position = UDim2.new(0.5, 0, 0.5, 0)
		task.wait()
		pcall(function() Window:SetCenter() end)
		Holder.Enabled = false
	end
end

------------------------- Your pages go here -----------------------
-- local MyCat = Window:Category("Main")
-- local MyPage = Window:Page({ Name = "Main", Icon = "", Category = MyCat })

------------------------- Settings -----------------------

local SettingsCat = Window:Category("Settings")

local UiPage = Library:CreateUiPage(Window)
table.insert(SettingsCat.Elements, UiPage)
local SettingsPage = Library:CreateSettingsPage(Window)
table.insert(SettingsCat.Elements, SettingsPage)
Window:Init()

task.defer(function()
	task.wait(0.3)
	revealGui()
end)

task.defer(function()
	local desc = "All modules loaded"
	if #failedScripts > 0 then
		desc = "Failed to load: " .. table.concat(failedScripts, ", ")
	end
	pcall(function()
		Library:Notification({
			Title = "Pet Sim X",
			Description = desc,
			Duration = 5
		})
	end)
end)
