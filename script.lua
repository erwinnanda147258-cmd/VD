--[[
    ============================================================================
    ViolenceDistrict Pro v1.0 (Delta Executor - Mobile & PC)
    ============================================================================
    Fitur Utama:
      - Role Survivor + Killer (Khusus Myers / The Masked)
      - ESP Lengkap: Killer, Survivor (+ Myers LOS Stalk), Generator, Pallet,
        Window, Hook, & Exit Gate
      - Auto Skill Check (Kunci Zona PUTIH / Great terus! Circular & Linear UI)
      - Anti-Slow Vault (Jendela & Pallet)
      - Auto Parry Dagger (Deteksi ayunan/lunge/suara serangan Killer)
      - Fullbright / No Fog + Radar Jarak Killer real-time
      - HUD Gelap Modern + Minimize Bubble (_) + UI Scale + Auto-Save Config
      - Built-in Game & UI Scanner (1-klik copy struktur Workspace/PlayerGui)
    ============================================================================
]]

-- // 0. ANTI-DUPLICATE EXECUTION //
if _G.ViolenceDistrictCleanup then
    pcall(_G.ViolenceDistrictCleanup, true)
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local HttpService = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")

local okVim, VirtualInputManager = pcall(function()
    return game:GetService("VirtualInputManager")
end)
if not okVim then VirtualInputManager = nil end

local GuiParent = (typeof(gethui) == "function" and gethui()) or CoreGui
local GUI_NAME = "ViolenceDistrictPro_HUD"
local existingGui = GuiParent:FindFirstChild(GUI_NAME)
if existingGui then
    existingGui:Destroy()
end

-- // 1. KONFIGURASI (AUTO-SAVE KE JSON) //
local CONFIG = {
    CONFIG_FILE = "ViolenceDistrictPro_Config.json",
    WINDOW_WIDTH = 344,
    HEADER_HEIGHT = 26,
    UI_SCALE = 1.0,
    HUD_POS_X = -1,
    HUD_POS_Y = -1,
    PC_HOTKEYS = false,

    -- Peran aktif: "AUTO" (deteksi otomatis), "SURV", atau "MYERS"
    ROLE_MODE = "AUTO",

    -- Visual & ESP
    ESP_ENABLED = true,
    ESP_KILLER = true,
    ESP_SURVIVOR = true,
    ESP_GENERATOR = true,
    ESP_PALLET = true,
    ESP_WINDOW = true,
    ESP_HOOK = true,
    ESP_GATE = true,
    ESP_SHOW_LABELS = true,
    ESP_MAX_DIST = 260,
    FULLBRIGHT = false,
    KILLER_RADAR = true,

    -- Survivor Utility
    AUTO_SKILLCHECK = true,
    SKILLCHECK_WHITE_ONLY = true,   -- Wajib target zona PUTIH (Great) terus!
    SKILLCHECK_LEAD_DEG = 5.5,      -- Kompensasi ping/frame (derajat) sebelum jarum menyentuh zona putih
    SKILLCHECK_OFFSET_DEG = 104,    -- Kalibrasi zona putih (Great) pada tekstur Goal Violence District
    SKILLCHECK_LEAD_PX = 4,         -- Kompensasi piksel untuk bar skillcheck linear
    ANTI_SLOW_VAULT = true,
    VAULT_SPEED_MULT = 1.85,        -- Kecepatan Fast Vault (default 1.85x agar selalu loncat cepat)
    AUTO_PARRY_DAGGER = true,
    PARRY_RANGE = 8.5,              -- Jarak ketat (hanya saat ayunan/lunge Killer benar-benar bakal kena badan!)
    PARRY_AUTO_EQUIP = true,        -- Otomatis equip Parrying Dagger dari Backpack jika belum dipegang

    -- Killer Helper (Khusus Myers / The Masked)
    MYERS_STALK_LOS = true,         -- Tampilkan status LOS ("STALK OK" vs "TERHALANG") di ESP Survivor
    MYERS_AUTO_STALK = false,       -- Bantu tahan tombol stalk saat melihat Survivor dengan LOS jelas
    MYERS_NO_BLIND = true,          -- Redam efek silau/flash putih di layar
}

local COLORS = {
    BG_MAIN       = Color3.fromRGB(15, 23, 42),    -- #0F172A
    BG_HEADER     = Color3.fromRGB(17, 24, 39),    -- #111827
    BG_SURFACE    = Color3.fromRGB(30, 41, 59),    -- #1E293B
    BG_HOVER      = Color3.fromRGB(51, 65, 85),    -- #334155
    BORDER        = Color3.fromRGB(51, 65, 85),    -- #334155
    ACCENT        = Color3.fromRGB(16, 185, 129),  -- Emerald
    ACCENT_DARK   = Color3.fromRGB(6, 78, 59),
    ACCENT_TEXT   = Color3.fromRGB(110, 231, 183),
    DANGER        = Color3.fromRGB(239, 68, 68),   -- Merah Killer
    DANGER_BG     = Color3.fromRGB(127, 29, 29),
    DANGER_TEXT   = Color3.fromRGB(252, 165, 165),
    WARN          = Color3.fromRGB(245, 158, 11),  -- Amber Generator / Peringatan
    WARN_BG       = Color3.fromRGB(120, 53, 15),
    WARN_TEXT     = Color3.fromRGB(252, 211, 77),
    CYAN          = Color3.fromRGB(56, 189, 248),  -- Pallet / Info
    CYAN_BG       = Color3.fromRGB(12, 74, 110),
    PURPLE        = Color3.fromRGB(192, 132, 252), -- Window / Myers
    PURPLE_BG     = Color3.fromRGB(88, 28, 135),
    TEXT_PRIMARY  = Color3.fromRGB(248, 250, 252),
    TEXT_MUTED    = Color3.fromRGB(148, 163, 184),
}

-- // 2. SINGLE STATE TABLE (HEMAT REGISTER LOKAL LUAU) //
local VD = {
    Destroyed = false,
    Connections = {},
    ActiveTab = "SURV", -- "SURV" | "MYERS" | "ESP" | "CFG"
    DetectedRole = "SURV", -- "SURV" | "MYERS" | "KILLER"
    KillerPlayer = nil,
    KillerModel = nil,
    KillerName = "",
    KillerDistance = 9999,
    IsMyersMatch = false,
    LastStatus = "Siap • Violence District Pro v1.1 Mobile",
    Stats = {
        SkillChecksHit = 0,
        ParriesTriggered = 0,
        FastVaults = 0,
    },
    ESP = {
        Folder = nil,
        Entries = {},      -- [instance] = { kind, hl, bb, lbl, part }
        WorldObjects = {}, -- cached map objects
        LastWorldScan = 0,
        LastPlayerScan = 0,
    },
    LightingBackup = nil,
    SkillCheck = {
        LastTriggerAt = 0,
        ActiveGui = nil,
        NeedleObj = nil,
        WhiteZoneObj = nil,
        Mode = nil, -- "ROT" | "BAR"
    },
    Parry = {
        LastParryAt = 0,
        LastRechargeStr = nil,
        LastRechargeTickAt = 0,
        HookedAnimators = setmetatable({}, { __mode = "k" }),
        HookedSounds = setmetatable({}, { __mode = "k" }),
    },
    Vault = {
        LastBoostAt = 0,
        LastActionTapAt = 0,
        LastVaultItem = nil,
        HookedAnimators = setmetatable({}, { __mode = "k" }),
    },
    Myers = {
        StalkingNow = false,
        VisibleSurvivors = 0,
        NearestStalkTarget = nil,
        NearestStalkDist = 9999,
    },
    UI = {
        ScreenGui = nil,
        MainFrame = nil,
        Bubble = nil,
        Minimized = false,
        RadarLabel = nil,
        RadarBar = nil,
        StatusLabel = nil,
        RefreshCallbacks = {},
    },
    Cfg = {
        Keys = {
            "UI_SCALE", "HUD_POS_X", "HUD_POS_Y", "PC_HOTKEYS", "ROLE_MODE",
            "ESP_ENABLED", "ESP_KILLER", "ESP_SURVIVOR", "ESP_GENERATOR",
            "ESP_PALLET", "ESP_WINDOW", "ESP_HOOK", "ESP_GATE", "ESP_SHOW_LABELS", "ESP_MAX_DIST",
            "FULLBRIGHT", "KILLER_RADAR",
            "AUTO_SKILLCHECK", "SKILLCHECK_WHITE_ONLY", "SKILLCHECK_LEAD_DEG", "SKILLCHECK_OFFSET_DEG", "SKILLCHECK_LEAD_PX",
            "ANTI_SLOW_VAULT", "VAULT_SPEED_MULT",
            "AUTO_PARRY_DAGGER", "PARRY_RANGE", "PARRY_AUTO_EQUIP",
            "MYERS_STALK_LOS", "MYERS_AUTO_STALK", "MYERS_NO_BLIND",
        },
        Defaults = {},
    },
    Actions = {},
}

-- // 3. UTILITAS DASAR, CONFIG AUTO-SAVE & CLIPBOARD //
do
    for _, k in ipairs(VD.Cfg.Keys) do
        VD.Cfg.Defaults[k] = CONFIG[k]
    end

    function VD.Track(conn)
        if conn then
            table.insert(VD.Connections, conn)
        end
        return conn
    end

    function VD.CopyToClipboard(text)
        local fn = setclipboard or toclipboard or (Clipboard and Clipboard.set)
        if typeof(fn) == "function" then
            local ok = pcall(fn, text)
            return ok
        end
        return false
    end

    function VD.SafeFireSignal(signal, ...)
        if typeof(firesignal) == "function" and signal then
            return pcall(firesignal, signal, ...)
        end
        return false
    end

    function VD.SendKey(keyCode, holdSec)
        if VirtualInputManager then
            pcall(function()
                VirtualInputManager:SendKeyEvent(true, keyCode, false, game)
            end)
            if holdSec and holdSec > 0 then
                task.wait(holdSec)
            end
            pcall(function()
                VirtualInputManager:SendKeyEvent(false, keyCode, false, game)
            end)
            return true
        end
        if typeof(keypress) == "function" and typeof(keyrelease) == "function" then
            local kcNum = keyCode.Value
            pcall(keypress, kcNum)
            if holdSec and holdSec > 0 then
                task.wait(holdSec)
            end
            pcall(keyrelease, kcNum)
            return true
        end
        return false
    end

    function VD.ClickButton(btn)
        if not btn or not btn.Parent then return false end
        local fired = false
        if typeof(firesignal) == "function" then
            -- Mobile Roblox: firesignal langsung memicu tombol TANPA mengganggu sentuhan joystick gerak!
            if btn.MouseButton1Down then
                local ok = pcall(firesignal, btn.MouseButton1Down)
                if ok then fired = true end
            end
            if btn.Activated then
                local ok = pcall(firesignal, btn.Activated)
                if ok then fired = true end
            end
            if btn.MouseButton1Click then
                local ok = pcall(firesignal, btn.MouseButton1Click)
                if ok then fired = true end
            end
            if btn.MouseButton1Up then
                pcall(firesignal, btn.MouseButton1Up)
            end
        end
        -- PENTING UNTUK MOBILE: JANGAN jalankan VirtualInputManager touch/mouse jika firesignal sudah sukses,
        -- karena SendMouseButtonEvent akan memutus/melepas drag joystick gerak (bikin karakter diam)!
        if fired then
            return true
        end
        if VirtualInputManager then
            pcall(function()
                local guiSvc = game:GetService("GuiService")
                local inset = guiSvc and guiSvc:GetGuiInset() or Vector2.new(0, 36)
                local pos = btn.AbsolutePosition
                local sz = btn.AbsoluteSize
                if sz.X > 2 and sz.Y > 2 then
                    local cx = pos.X + sz.X * 0.5 + inset.X
                    local cy = pos.Y + sz.Y * 0.5 + inset.Y
                    VirtualInputManager:SendMouseButtonEvent(cx, cy, 0, true, game, 1)
                    task.wait(0.025)
                    VirtualInputManager:SendMouseButtonEvent(cx, cy, 0, false, game, 1)
                    fired = true
                end
            end)
        end
        return fired
    end

    function VD.GetLocalRoot()
        local lp = Players.LocalPlayer
        local char = lp and lp.Character
        if not char then return nil, nil, nil end
        local hum = char:FindFirstChildOfClass("Humanoid")
        local root = char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart
        return char, hum, root
    end

    function VD.GetEffectiveRole()
        if CONFIG.ROLE_MODE == "SURV" or CONFIG.ROLE_MODE == "MYERS" then
            return CONFIG.ROLE_MODE
        end
        return VD.DetectedRole
    end

    function VD.SetStatus(text, color)
        VD.LastStatus = text
        if VD.UI.StatusLabel and VD.UI.StatusLabel.Parent then
            VD.UI.StatusLabel.Text = text
            VD.UI.StatusLabel.TextColor3 = color or COLORS.TEXT_MUTED
        end
    end

    function VD.Cfg.Load()
        if typeof(isfile) ~= "function" or typeof(readfile) ~= "function" then return false end
        local okEx, exists = pcall(isfile, CONFIG.CONFIG_FILE)
        if not okEx or not exists then return false end
        local okRd, raw = pcall(readfile, CONFIG.CONFIG_FILE)
        if not okRd or typeof(raw) ~= "string" or #raw < 2 then return false end
        local okDec, data = pcall(function() return HttpService:JSONDecode(raw) end)
        if not okDec or typeof(data) ~= "table" then return false end
        for _, k in ipairs(VD.Cfg.Keys) do
            local v = data[k]
            if v ~= nil and typeof(v) == typeof(VD.Cfg.Defaults[k]) then
                CONFIG[k] = v
            end
        end
        return true
    end

    function VD.Cfg.Save()
        if typeof(writefile) ~= "function" then return false end
        local payload = {}
        for _, k in ipairs(VD.Cfg.Keys) do
            payload[k] = CONFIG[k]
        end
        local okEnc, raw = pcall(function() return HttpService:JSONEncode(payload) end)
        if okEnc and typeof(raw) == "string" then
            pcall(writefile, CONFIG.CONFIG_FILE, raw)
            return true
        end
        return false
    end

    function VD.Cfg.ResetDefaults()
        for _, k in ipairs(VD.Cfg.Keys) do
            CONFIG[k] = VD.Cfg.Defaults[k]
        end
        VD.Cfg.Save()
    end

    VD.Cfg.Load()
end
    -- // 4. ENGINE VISUAL, ESP ADAPTIF, FULLBRIGHT, RADAR KILLER & MYERS LOS //
do
    -- PENTING UNTUK DELTA MOBILE:
    -- Highlight & BillboardGui TIDAK dirender oleh Roblox jika ditaruh di gethui()!
    -- Solusi 100% tampil di Mobile:
    --   - BillboardGui -> ditaruh di CoreGui (fallback ke BasePart target)
    --   - Highlight    -> ditaruh langsung di Model/Character target di Workspace
    local bbFolder = nil
    local okCore = pcall(function()
        local old = CoreGui:FindFirstChild("VD_ESP_Billboards")
        if old then old:Destroy() end
        local f = Instance.new("Folder")
        f.Name = "VD_ESP_Billboards"
        f.Parent = CoreGui
        bbFolder = f
    end)
    if not okCore then bbFolder = nil end
    VD.ESP.Folder = bbFolder

    local MYERS_KEYWORDS = { "myers", "shape", "masked", "michael", "stalker" }
    local KILLER_KEYWORDS = {
        "killer", "slasher", "veil", "abyss", "masked", "myers", "shape", "jeff",
        "hunter", "monster", "murder", "beast", "entity", "stalker",
    }

    local function ContainsAny(strLower, list)
        if #strLower == 0 then return false end
        for _, kw in ipairs(list) do
            if string.find(strLower, kw, 1, true) then
                return true
            end
        end
        return false
    end

    local function IsMyersName(raw)
        return ContainsAny(string.lower(raw or ""), MYERS_KEYWORDS)
    end

    -- Deteksi apakah sebuah Player adalah Killer (+ cek apakah Myers)
    function VD.IsPlayerKiller(plr)
        if not plr then return false, false end
        local isMyers = false

        -- 1. Cek Team / TeamName (Violence District: Team "Killer" vs "Survivors")
        if plr.Team then
            local tn = string.lower(plr.Team.Name or "")
            if ContainsAny(tn, KILLER_KEYWORDS) then
                -- Cek SelectedKiller attribute untuk deteksi Myers ("Stalker" / "Masked")
                local okSk, skVal = pcall(function() return plr:GetAttribute("SelectedKiller") end)
                if okSk and skVal ~= nil then
                    isMyers = IsMyersName(tostring(skVal))
                end
                return true, isMyers
            end
            if string.find(tn, "survivor", 1, true) then
                return false, false
            end
        end

        -- 2. Cek Attributes pada Player & Character
        for _, target in ipairs({ plr, plr.Character }) do
            if target then
                for _, attrName in ipairs({ "Role", "Team", "Killer", "KillerName", "SelectedKiller", "Character", "Class", "IsKiller" }) do
                    local okA, val = pcall(function() return target:GetAttribute(attrName) end)
                    if okA and val ~= nil then
                        if val == true and attrName == "IsKiller" then
                            return true, isMyers
                        end
                        if attrName == "SelectedKiller" then
                            -- SelectedKiller ada di semua pemain; hanya valid jika RoundSurvivor ~= true
                            local okRs, rsVal = pcall(function() return plr:GetAttribute("RoundSurvivor") end)
                            if okRs and rsVal == true then
                                continue
                            end
                        end
                        local sv = string.lower(tostring(val))
                        if IsMyersName(sv) then
                            return true, true
                        end
                        if ContainsAny(sv, KILLER_KEYWORDS) then
                            return true, false
                        end
                        if string.find(sv, "survivor", 1, true) then
                            return false, false
                        end
                    end
                end
            end
        end

        -- 3. Cek Character (nama senjata / tool / speed / HP tinggi)
        local char = plr.Character
        if char then
            local hum = char:FindFirstChildOfClass("Humanoid")
            if hum and hum.MaxHealth >= 250 then
                -- Banyak game DBD Roblox memberi MaxHealth besar untuk Killer
                local cn = string.lower(char.Name or "")
                return true, IsMyersName(cn)
            end
            for _, child in ipairs(char:GetChildren()) do
                local n = string.lower(child.Name or "")
                if IsMyersName(n) then
                    return true, true
                end
                if child:IsA("Tool") or child:IsA("Model") then
                    if string.find(n, "knife", 1, true) or string.find(n, "machete", 1, true)
                        or string.find(n, "blade", 1, true) or string.find(n, "cleaver", 1, true)
                        or string.find(n, "weapon", 1, true) or string.find(n, "scythe", 1, true) then
                        -- Pastikan bukan Parrying Dagger milik Survivor!
                        if not string.find(n, "parry", 1, true) and not string.find(n, "dagger", 1, true) then
                            return true, IsMyersName(n)
                        end
                    end
                end
            end
        end

        return false, false
    end

    -- Klasifikasi objek peta (Generator, Pallet, Window, Hook, Exit Gate)
    local function ClassifyWorldObject(inst)
        if not inst or not inst.Parent then return nil, nil end
        if Players:GetPlayerFromCharacter(inst) then return nil, nil end

        local nameL = string.lower(inst.Name or "")
        local parentL = inst.Parent and string.lower(inst.Parent.Name or "") or ""
        local combined = parentL .. "/" .. nameL

        -- Ambil BasePart representatif (rekursif agar model bertingkat tetap terbaca)
        local part = nil
        if inst:IsA("BasePart") then
            part = inst
        elseif inst:IsA("Model") then
            part = inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart", true)
        end
        if not part then return nil, nil end

        -- Jangan tangkap lantai/tembok raksasa
        if part.Size.Magnitude > 55 then return nil, nil end

        if string.find(nameL, "generator", 1, true) or nameL == "gen"
            or string.match(nameL, "^gen%d+$") or string.find(combined, "generators/", 1, true) then
            return "GEN", part
        elseif string.find(nameL, "pallet", 1, true) or string.find(combined, "pallets/", 1, true) then
            return "PALLET", part
        elseif string.find(nameL, "window", 1, true) or string.find(nameL, "vault", 1, true)
            or string.find(combined, "windows/", 1, true) then
            return "WINDOW", part
        elseif string.find(nameL, "hook", 1, true) or string.find(combined, "hooks/", 1, true) then
            return "HOOK", part
        elseif string.find(nameL, "exitgate", 1, true) or string.find(nameL, "exit_gate", 1, true)
            or string.find(nameL, "exit gate", 1, true) or string.find(nameL, "gate", 1, true)
            or string.find(nameL, "escape", 1, true) then
            if string.find(combined, "exit", 1, true) or string.find(combined, "gate", 1, true) then
                return "GATE", part
            end
        end
        return nil, nil
    end

    local function ReadGeneratorProgress(inst)
        if not inst then return nil end
        for _, attr in ipairs({ "Progress", "RepairProgress", "Percent", "Completion", "Charge", "Value" }) do
            local okA, v = pcall(function() return inst:GetAttribute(attr) end)
            if okA and typeof(v) == "number" then
                if v <= 1.05 and v > 0 then
                    return math.clamp(math.floor(v * 100 + 0.5), 0, 100)
                elseif v >= 0 and v <= 100 then
                    return math.floor(v + 0.5)
                end
            end
        end
        for _, child in ipairs(inst:GetDescendants()) do
            if child:IsA("NumberValue") or child:IsA("IntValue") then
                local n = string.lower(child.Name or "")
                if string.find(n, "prog", 1, true) or string.find(n, "repair", 1, true)
                    or string.find(n, "percent", 1, true) or string.find(n, "charge", 1, true) then
                    local v = child.Value
                    if v <= 1.05 and v > 0 then
                        return math.clamp(math.floor(v * 100 + 0.5), 0, 100)
                    elseif v >= 0 and v <= 100 then
                        return math.floor(v + 0.5)
                    end
                end
            elseif child:IsA("BoolValue") then
                local n = string.lower(child.Name or "")
                if (string.find(n, "done", 1, true) or string.find(n, "fixed", 1, true)
                    or string.find(n, "complet", 1, true) or string.find(n, "repaired", 1, true)) and child.Value == true then
                    return 100
                end
            end
        end
        return nil
    end

    local function RemoveEspEntry(inst)
        local entry = VD.ESP.Entries[inst]
        if not entry then return end
        if entry.hl and entry.hl.Parent then pcall(function() entry.hl:Destroy() end) end
        if entry.bb and entry.bb.Parent then pcall(function() entry.bb:Destroy() end) end
        VD.ESP.Entries[inst] = nil
    end

    function VD.ESP.ClearAll()
        for inst in pairs(VD.ESP.Entries) do
            RemoveEspEntry(inst)
        end
        table.clear(VD.ESP.Entries)
    end

    local function EnsureEspEntry(inst, kind, part, color, wantHighlight)
        local useHighlight = (wantHighlight == true)
        local showLabel = (CONFIG.ESP_SHOW_LABELS ~= false)
        local entry = VD.ESP.Entries[inst]
        if entry and entry.bb and entry.bb.Parent then
            entry.kind = kind
            entry.part = part
            entry.bb.Enabled = showLabel
            entry.lbl.TextColor3 = color
            if useHighlight then
                if not (entry.hl and entry.hl.Parent) then
                    local oldHl = inst:FindFirstChild("VD_HL_" .. kind)
                    if oldHl then pcall(function() oldHl:Destroy() end) end
                    local hl = Instance.new("Highlight")
                    hl.Name = "VD_HL_" .. kind
                    hl.Adornee = inst
                    hl.FillColor = color
                    hl.OutlineColor = color
                    hl.FillTransparency = (kind == "KILLER" or kind == "SURV") and 0.55 or 0.68
                    hl.OutlineTransparency = 0.05
                    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                    local okHl = pcall(function() hl.Parent = inst end)
                    if not okHl then pcall(function() hl.Parent = workspace end) end
                    entry.hl = hl
                else
                    entry.hl.FillColor = color
                    entry.hl.OutlineColor = color
                end
            elseif entry.hl then
                pcall(function() entry.hl:Destroy() end)
                entry.hl = nil
            end
            return entry
        end
        RemoveEspEntry(inst)

        local hl = nil
        if useHighlight then
            -- Hapus Highlight bekas jika ada (anti-duplikat saat re-execute)
            local oldHl = inst:FindFirstChild("VD_HL_" .. kind)
            if oldHl then pcall(function() oldHl:Destroy() end) end

            hl = Instance.new("Highlight")
            hl.Name = "VD_HL_" .. kind
            hl.Adornee = inst
            hl.FillColor = color
            hl.OutlineColor = color
            hl.FillTransparency = (kind == "KILLER" or kind == "SURV") and 0.55 or 0.68
            hl.OutlineTransparency = 0.05
            hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            -- Parent langsung ke target di Workspace agar 100% dirender di Delta Mobile!
            local okHl = pcall(function() hl.Parent = inst end)
            if not okHl then
                pcall(function() hl.Parent = workspace end)
            end
        end

        local bb = Instance.new("BillboardGui")
        bb.Name = "VD_BB_" .. kind
        bb.Adornee = part
        bb.Size = UDim2.new(0, 155, 0, 28)
        bb.StudsOffset = Vector3.new(0, (kind == "KILLER" or kind == "SURV") and 3.4 or 2.2, 0)
        bb.AlwaysOnTop = true
        bb.Enabled = showLabel
        -- Parent ke CoreGui (bukan gethui!) dengan fallback langsung ke part target
        if bbFolder and bbFolder.Parent then
            bb.Parent = bbFolder
        else
            pcall(function() bb.Parent = part end)
        end

        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, 0, 1, 0)
        lbl.BackgroundTransparency = 1
        lbl.Font = Enum.Font.GothamBold
        lbl.TextSize = (kind == "KILLER" or kind == "SURV") and 12 or 10
        lbl.TextColor3 = color
        lbl.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
        lbl.TextStrokeTransparency = 0.2
        lbl.Text = kind
        lbl.Parent = bb

        entry = { kind = kind, hl = hl, bb = bb, lbl = lbl, part = part }
        VD.ESP.Entries[inst] = entry
        return entry
    end

    -- Cek Line of Sight (LOS) dari kamera Myers ke Survivor (apakah bisa di-Stalk tanpa terhalang tembok)
    local function CheckMyersStalkLOS(myChar, targetChar, targetPart)
        local cam = workspace.CurrentCamera
        if not cam or not targetPart then return false end
        local origin = cam.CFrame.Position
        local dir = targetPart.Position - origin
        if dir.Magnitude > 140 then return false end

        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = { myChar }
        params.IgnoreWater = true

        local res = workspace:Raycast(origin, dir, params)
        if not res then return true end
        return res.Instance and res.Instance:IsDescendantOf(targetChar)
    end

    -- Scan objek map presisi untuk Violence District (rekursif aman + bebas duplikat sub-part)
    local function ScanWorldObjects()
        table.clear(VD.ESP.WorldObjects)
        local seen = {}

        local function HasSeenAncestor(inst)
            local cur = inst and inst.Parent
            while cur and cur ~= workspace do
                if seen[cur] then return true end
                cur = cur.Parent
            end
            return false
        end

        local function AddObj(inst, kind)
            if not inst or not inst.Parent or seen[inst] or HasSeenAncestor(inst) then return end
            if Players:GetPlayerFromCharacter(inst) then return end
            local part = nil
            if inst:IsA("BasePart") then
                part = inst
            elseif inst:IsA("Model") then
                part = inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart", true)
            end
            if not part or part.Size.Magnitude > 65 then return end
            seen[inst] = true
            table.insert(VD.ESP.WorldObjects, { inst = inst, kind = kind, part = part })
        end

        local function AddFolderChildren(folder, kind)
            if not folder then return end
            for _, obj in ipairs(folder:GetChildren()) do
                if obj:IsA("Model") or obj:IsA("BasePart") then
                    AddObj(obj, kind)
                elseif obj:IsA("Folder") then
                    AddFolderChildren(obj, kind)
                end
            end
        end

        local mapFolder = workspace:FindFirstChild("Map") or workspace:FindFirstChild("map")
        if mapFolder then
            -- 1. Folder khusus yang umum di Violence District
            local folderMap = {
                { names = { "Pallets", "Pallet" }, kind = "PALLET" },
                { names = { "Generators", "Generator", "Gens" }, kind = "GEN" },
                { names = { "Windows", "Window", "Vaults" }, kind = "WINDOW" },
                { names = { "Hooks", "Hook" }, kind = "HOOK" },
                { names = { "ExitGates", "ExitGate", "Gates", "Gate" }, kind = "GATE" },
            }
            for _, entry in ipairs(folderMap) do
                for _, fname in ipairs(entry.names) do
                    local f = mapFolder:FindFirstChild(fname)
                    if f then
                        if f:IsA("Folder") then
                            AddFolderChildren(f, entry.kind)
                        elseif f:IsA("Model") or f:IsA("BasePart") then
                            AddObj(f, entry.kind)
                        end
                    end
                end
            end

            -- 2. Scan rekursif di dalam Workspace.Map untuk Window/Hook/Gate/Gen di dalam bangunan!
            --    (Menggunakan HasSeenAncestor agar sub-part PalletPoint/Intact tidak pernah duplikat)
            for _, inst in ipairs(mapFolder:GetDescendants()) do
                if (inst:IsA("Model") or inst:IsA("BasePart")) and not seen[inst] and not HasSeenAncestor(inst) then
                    local nl = string.lower(inst.Name or "")
                    -- Skip sub-part dekorasi/hitbox kecil jika ada
                    if nl == "generator" or string.find(nl, "generator", 1, true) or string.match(nl, "^gen%d+$") then
                        AddObj(inst, "GEN")
                    elseif nl == "pallet" or (string.find(nl, "pallet", 1, true) and not string.find(nl, "point", 1, true) and not string.find(nl, "hitbox", 1, true)) then
                        AddObj(inst, "PALLET")
                    elseif nl == "window" or string.find(nl, "window", 1, true) or string.find(nl, "vault", 1, true) then
                        if not string.find(nl, "glass", 1, true) and not string.find(nl, "frame", 1, true) then
                            AddObj(inst, "WINDOW")
                        end
                    elseif nl == "hook" or (string.find(nl, "hook", 1, true) and not string.find(nl, "point", 1, true)) then
                        AddObj(inst, "HOOK")
                    elseif nl == "gate" or string.find(nl, "exitgate", 1, true) or string.find(nl, "exit_gate", 1, true) or string.find(nl, "exit gate", 1, true) then
                        AddObj(inst, "GATE")
                    end
                end
            end
        end

        -- 3. Fallback generik jika nama map bukan "Map"
        if #VD.ESP.WorldObjects == 0 then
            for _, inst in ipairs(workspace:GetDescendants()) do
                if (inst:IsA("Model") or inst:IsA("BasePart")) and not seen[inst] and not HasSeenAncestor(inst) then
                    local kind, part = ClassifyWorldObject(inst)
                    if kind and part then
                        seen[inst] = true
                        table.insert(VD.ESP.WorldObjects, { inst = inst, kind = kind, part = part })
                    end
                end
            end
        end
    end

    -- Fullbright & No Fog (dengan backup agar bisa dipulihkan mulus)
    function VD.ApplyFullbright(enabled)
        if enabled then
            if not VD.LightingBackup then
                VD.LightingBackup = {
                    Brightness = Lighting.Brightness,
                    ClockTime = Lighting.ClockTime,
                    FogEnd = Lighting.FogEnd,
                    FogStart = Lighting.FogStart,
                    GlobalShadows = Lighting.GlobalShadows,
                    Ambient = Lighting.Ambient,
                    OutdoorAmbient = Lighting.OutdoorAmbient,
                    Atmospheres = {},
                }
                for _, child in ipairs(Lighting:GetChildren()) do
                    if child:IsA("Atmosphere") then
                        VD.LightingBackup.Atmospheres[child] = child.Density
                    end
                end
            end
            pcall(function()
                Lighting.Brightness = 2.4
                Lighting.ClockTime = 14
                Lighting.FogEnd = 100000
                Lighting.FogStart = 99999
                Lighting.GlobalShadows = false
                Lighting.Ambient = Color3.fromRGB(165, 165, 175)
                Lighting.OutdoorAmbient = Color3.fromRGB(165, 165, 175)
                for _, child in ipairs(Lighting:GetChildren()) do
                    if child:IsA("Atmosphere") then
                        child.Density = 0
                    end
                end
                -- Redam overlay gelap Violence District (PlayerGui.Darkness.lightsout & effects.vignette)
                local lp = Players.LocalPlayer
                local pg = lp and lp:FindFirstChild("PlayerGui")
                if pg then
                    local darkGui = pg:FindFirstChild("Darkness")
                    if darkGui then
                        local lo = darkGui:FindFirstChild("lightsout")
                        if lo and lo:IsA("GuiObject") then lo.Visible = false end
                    end
                    local effGui = pg:FindFirstChild("effects")
                    if effGui then
                        local vig = effGui:FindFirstChild("vignette")
                        if vig and vig:IsA("GuiObject") then vig.Visible = false end
                    end
                end
            end)
        elseif VD.LightingBackup then
            local b = VD.LightingBackup
            pcall(function()
                Lighting.Brightness = b.Brightness
                Lighting.ClockTime = b.ClockTime
                Lighting.FogEnd = b.FogEnd
                Lighting.FogStart = b.FogStart
                Lighting.GlobalShadows = b.GlobalShadows
                Lighting.Ambient = b.Ambient
                Lighting.OutdoorAmbient = b.OutdoorAmbient
                for atm, dens in pairs(b.Atmospheres) do
                    if atm and atm.Parent then
                        atm.Density = dens
                    end
                end
            end)
            VD.LightingBackup = nil
        end
    end

    -- Update Loop ESP + Radar Jarak Killer + Myers LOS (berjalan hemat di 0.22 dtk)
    function VD.StartEspLoop()
        task.spawn(function()
            while not VD.Destroyed do
                local now = os.clock()
                local lp = Players.LocalPlayer
                local myChar, _, myRoot = VD.GetLocalRoot()

                -- 1. Deteksi peran LocalPlayer (Survivor vs Myers/Killer)
                if lp then
                    local amKiller, amMyers = VD.IsPlayerKiller(lp)
                    if amKiller then
                        VD.DetectedRole = amMyers and "MYERS" or "KILLER"
                    else
                        VD.DetectedRole = "SURV"
                    end
                end

                -- 2. Pindai ulang objek map tiap 3.5 detik
                if (now - VD.ESP.LastWorldScan) >= 3.5 then
                    VD.ESP.LastWorldScan = now
                    pcall(ScanWorldObjects)
                end

                -- 3. Pindai semua pemain (Killer & Survivor)
                local activeInstances = {}
                local hlBudget = 28 -- Batas aman di bawah 31 Highlight global Roblox
                local foundKillerPlr = nil
                local foundKillerChar = nil
                local foundKillerDist = 9999
                local isMyers = false
                local myersVisibleCount = 0
                local nearestStalkTarget = nil
                local nearestStalkDist = 9999
                local effectiveRole = VD.GetEffectiveRole()

                for _, plr in ipairs(Players:GetPlayers()) do
                    if plr ~= lp and plr.Character then
                        local char = plr.Character
                        local hum = char:FindFirstChildOfClass("Humanoid")
                        local root = char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart
                        if hum and hum.Health > 0 and root then
                            local dist = myRoot and math.floor((root.Position - myRoot.Position).Magnitude + 0.5) or 0
                            local pIsKiller, pIsMyers = VD.IsPlayerKiller(plr)
                            if pIsKiller then
                                foundKillerPlr = plr
                                foundKillerChar = char
                                foundKillerDist = dist
                                isMyers = pIsMyers
                            end

                            if CONFIG.ESP_ENABLED and dist <= CONFIG.ESP_MAX_DIST then
                                if pIsKiller and CONFIG.ESP_KILLER then
                                    activeInstances[char] = true
                                    local tagColor = pIsMyers and COLORS.PURPLE or COLORS.DANGER
                                    local useHl = hlBudget > 0
                                    if useHl then hlBudget -= 1 end
                                    local e = EnsureEspEntry(char, "KILLER", root, tagColor, useHl)
                                    local kLabel = pIsMyers and "MYERS" or "KILLER"
                                    e.lbl.Text = string.format("%s [%s] • %dm", kLabel, plr.Name, dist)
                                elseif not pIsKiller and CONFIG.ESP_SURVIVOR then
                                    activeInstances[char] = true
                                    local hpPct = math.clamp(math.floor((hum.Health / math.max(1, hum.MaxHealth)) * 100 + 0.5), 0, 100)
                                    local col = (hpPct <= 45) and COLORS.WARN or COLORS.ACCENT
                                    local losTag = ""
                                    if effectiveRole == "MYERS" and CONFIG.MYERS_STALK_LOS and myChar then
                                        local canStalk = CheckMyersStalkLOS(myChar, char, root)
                                        if canStalk then
                                            myersVisibleCount += 1
                                            col = Color3.fromRGB(163, 230, 53) -- Lime terang: siap di-Stalk!
                                            losTag = " [STALK OK]"
                                            if dist < nearestStalkDist then
                                                nearestStalkDist = dist
                                                nearestStalkTarget = char
                                            end
                                        else
                                            col = COLORS.TEXT_MUTED
                                            losTag = " [TERHALANG]"
                                        end
                                    end
                                    local useHl = hlBudget > 0
                                    if useHl then hlBudget -= 1 end
                                    local e = EnsureEspEntry(char, "SURV", root, col, useHl)
                                    e.lbl.Text = string.format("%s (%d%%) • %dm%s", plr.Name, hpPct, dist, losTag)
                                end
                            end
                        end
                    end
                end

                VD.KillerPlayer = foundKillerPlr
                VD.KillerModel = foundKillerChar
                VD.KillerName = foundKillerPlr and foundKillerPlr.Name or ""
                VD.KillerDistance = foundKillerDist
                VD.IsMyersMatch = isMyers or (effectiveRole == "MYERS")
                VD.Myers.VisibleSurvivors = myersVisibleCount
                VD.Myers.NearestStalkTarget = nearestStalkTarget
                VD.Myers.NearestStalkDist = nearestStalkDist

                -- 4. ESP Objek Map (Generator, Pallet, Window, Hook, Gate)
                --    Urutkan berdasarkan prioritas (GEN dulu, lalu PALLET & WINDOW terdekat diberi Highlight warna 3D!)
                if CONFIG.ESP_ENABLED and myRoot then
                    local visibleWorld = {}
                    for _, item in ipairs(VD.ESP.WorldObjects) do
                        local inst, kind, part = item.inst, item.kind, item.part
                        if inst and inst.Parent and part and part.Parent then
                            local show = (kind == "GEN" and CONFIG.ESP_GENERATOR)
                                or (kind == "PALLET" and CONFIG.ESP_PALLET)
                                or (kind == "WINDOW" and CONFIG.ESP_WINDOW)
                                or (kind == "HOOK" and CONFIG.ESP_HOOK)
                                or (kind == "GATE" and CONFIG.ESP_GATE)
                            if show then
                                local dist = math.floor((part.Position - myRoot.Position).Magnitude + 0.5)
                                local maxD = (kind == "PALLET" or kind == "WINDOW") and math.min(CONFIG.ESP_MAX_DIST, 110) or CONFIG.ESP_MAX_DIST
                                if dist <= maxD then
                                    local col = COLORS.WARN
                                    local labelText = kind .. " • " .. tostring(dist) .. "m"
                                    local prio = 3
                                    if kind == "GEN" then
                                        local prog = ReadGeneratorProgress(inst)
                                        if prog ~= nil and prog >= 100 then
                                            show = false
                                        else
                                            col = COLORS.WARN
                                            labelText = prog and string.format("GEN %d%% • %dm", prog, dist) or ("GEN • " .. tostring(dist) .. "m")
                                            prio = 1
                                        end
                                    elseif kind == "PALLET" then
                                        col = COLORS.CYAN
                                        labelText = "PALLET • " .. tostring(dist) .. "m"
                                        prio = 2
                                    elseif kind == "WINDOW" then
                                        col = COLORS.PURPLE
                                        labelText = "WINDOW • " .. tostring(dist) .. "m"
                                        prio = 2
                                    elseif kind == "HOOK" then
                                        col = Color3.fromRGB(248, 113, 113)
                                        labelText = "HOOK • " .. tostring(dist) .. "m"
                                        prio = 3
                                    elseif kind == "GATE" then
                                        col = COLORS.ACCENT
                                        labelText = "EXIT GATE • " .. tostring(dist) .. "m"
                                        prio = 3
                                    end
                                    if show then
                                        table.insert(visibleWorld, {
                                            inst = inst, kind = kind, part = part,
                                            col = col, labelText = labelText, dist = dist, prio = prio,
                                        })
                                    end
                                end
                            end
                        end
                    end

                    -- Urutkan: GEN dulu, lalu PALLET & WINDOW paling dekat ke player agar selalu dapat Highlight warna 3D!
                    table.sort(visibleWorld, function(a, b)
                        if a.prio ~= b.prio then return a.prio < b.prio end
                        return a.dist < b.dist
                    end)

                    for _, w in ipairs(visibleWorld) do
                        local wantHl = (w.kind == "GEN" or w.kind == "PALLET" or w.kind == "WINDOW") and (hlBudget > 0)
                        if wantHl then hlBudget -= 1 end
                        activeInstances[w.inst] = true
                        local e = EnsureEspEntry(w.inst, w.kind, w.part, w.col, wantHl)
                        e.lbl.Text = w.labelText
                    end
                end

                -- 5. Bersihkan ESP objek yang sudah hilang / keluar jarak / dimatikan
                for inst in pairs(VD.ESP.Entries) do
                    if not activeInstances[inst] or not inst.Parent then
                        RemoveEspEntry(inst)
                    end
                end

                -- 6. Update Radar Jarak Killer / Status Myers di HUD
                if VD.UI.RadarLabel and VD.UI.RadarLabel.Parent then
                    if effectiveRole == "MYERS" then
                        VD.UI.RadarLabel.Text = string.format(
                            "MYERS MODE • LOS Stalk: %d Survivor%s",
                            myersVisibleCount,
                            (nearestStalkTarget and (" (terdekat " .. tostring(nearestStalkDist) .. "m)") or "")
                        )
                        VD.UI.RadarLabel.TextColor3 = (myersVisibleCount > 0) and Color3.fromRGB(163, 230, 53) or COLORS.PURPLE
                    elseif CONFIG.KILLER_RADAR then
                        if foundKillerChar then
                            local d = foundKillerDist
                            local tag = isMyers and "MYERS" or "KILLER"
                            if d <= 18 then
                                VD.UI.RadarLabel.Text = string.format("BAHAYA! %s %dm (SIAP PARRY!)", tag, d)
                                VD.UI.RadarLabel.TextColor3 = COLORS.DANGER
                            elseif d <= 38 then
                                VD.UI.RadarLabel.Text = string.format("DEKAT! %s %dm • Waspada kejaran", tag, d)
                                VD.UI.RadarLabel.TextColor3 = COLORS.WARN_TEXT
                            else
                                VD.UI.RadarLabel.Text = string.format("AMAN • %s %dm (%s)", tag, d, VD.KillerName)
                                VD.UI.RadarLabel.TextColor3 = COLORS.ACCENT_TEXT
                            end
                        else
                            VD.UI.RadarLabel.Text = "RADAR: Mencari posisi Killer di match..."
                            VD.UI.RadarLabel.TextColor3 = COLORS.TEXT_MUTED
                        end
                    else
                        VD.UI.RadarLabel.Text = "Radar Killer: NONAKTIF"
                        VD.UI.RadarLabel.TextColor3 = COLORS.TEXT_MUTED
                    end
                end

                -- 7. Jaga Fullbright tetap aktif jika peta mengubah lighting
                if CONFIG.FULLBRIGHT then
                    VD.ApplyFullbright(true)
                end

                task.wait(0.22)
            end
        end)
    end
end
-- // 5. COMBAT & UTILITY: AUTO SKILL CHECK (PUTIH), ANTI-SLOW VAULT, AUTO PARRY DAGGER, MYERS HELPER & SCANNER //
do
    -- =========================================================================
    -- 5A. AUTO SKILL CHECK (WAJIB ZONA PUTIH / GREAT TERUS!)
    --     Mendukung UI Circular (Rotation) maupun Linear Bar (AbsolutePosition)
    -- =========================================================================
    local function IsGuiActuallyVisible(obj, rootGui)
        local cur = obj
        while cur and cur ~= rootGui do
            if cur:IsA("GuiObject") and not cur.Visible then
                return false
            elseif cur:IsA("ScreenGui") and not cur.Enabled then
                return false
            end
            cur = cur.Parent
        end
        return true
    end

    local function IsWhiteGreatColor(col)
        if typeof(col) ~= "Color3" then return false end
        -- Warna putih terang (Great Skill Check): R, G, B semuanya tinggi (>= 0.80) & rendah saturasi
        local maxC = math.max(col.R, col.G, col.B)
        local minC = math.min(col.R, col.G, col.B)
        return (minC >= 0.78 and maxC >= 0.88 and (maxC - minC) <= 0.16)
    end

    local function GetElementColor(obj)
        if obj:IsA("ImageLabel") or obj:IsA("ImageButton") then
            return obj.ImageColor3
        elseif obj:IsA("Frame") or obj:IsA("TextLabel") or obj:IsA("TextButton") then
            return obj.BackgroundColor3
        end
        return nil
    end

    local function NormalizeDeg(deg)
        deg = deg % 360
        if deg < 0 then deg += 360 end
        return deg
    end

    local function AngularDiffSigned(targetDeg, currentDeg)
        local d = (targetDeg - currentDeg + 180) % 360 - 180
        return d
    end

    local function TriggerSkillCheckInput(playerGui, container)
        local triggered = false

        -- 1. PRIORITAS UTAMA MOBILE VIOLENCE DISTRICT:
        --    Klik tombol bulat besar "action" di PlayerGui["Survivor-mob"].Controls.action!
        if playerGui then
            local survMob = playerGui:FindFirstChild("Survivor-mob")
            local controls = survMob and survMob:FindFirstChild("Controls")
            if controls then
                local actBtn = controls:FindFirstChild("action") or controls:FindFirstChild("Action")
                if actBtn and actBtn:IsA("GuiButton") and IsGuiActuallyVisible(actBtn, playerGui) then
                    if VD.ClickButton(actBtn) then
                        triggered = true
                    end
                end
            end

            -- 2. Fallback: cek GuiButton di SkillCheckPromptGui jika ada
            if not triggered then
                local scGui = playerGui:FindFirstChild("SkillCheckPromptGui") or playerGui:FindFirstChild("SkillCheckPromptGui-con")
                local scopes = {}
                if container then table.insert(scopes, container) end
                if scGui and scGui ~= container then table.insert(scopes, scGui) end
                for _, scope in ipairs(scopes) do
                    if (scope:IsA("TextButton") or scope:IsA("ImageButton")) and IsGuiActuallyVisible(scope, playerGui) then
                        if VD.ClickButton(scope) then triggered = true break end
                    end
                    for _, obj in ipairs(scope:GetDescendants()) do
                        if (obj:IsA("TextButton") or obj:IsA("ImageButton")) and IsGuiActuallyVisible(obj, playerGui) then
                            if VD.ClickButton(obj) then triggered = true break end
                        end
                    end
                    if triggered then break end
                end
            end
        end

        -- 3. Backup Spacebar (jika firesignal tombol action belum cukup)
        if not triggered then
            VD.SendKey(Enum.KeyCode.Space, 0.025)
        end
        return triggered
    end

    local function FindActiveSkillCheck(playerGui)
        if not playerGui then return nil end

        -- Prioritas 1: Langsung baca GUI resmi Violence District -> PlayerGui.SkillCheckPromptGui.Check
        local function InspectSkillCheckScope(scope)
            if not scope or not IsGuiActuallyVisible(scope, playerGui) then return nil end
            local needle, whiteZone, goodZone = nil, nil, nil
            local rotCandidates = {}
            for _, c in ipairs(scope:GetDescendants()) do
                if c:IsA("GuiObject") and c.Visible and IsGuiActuallyVisible(c, playerGui) then
                    local cn = string.lower(c.Name or "")
                    local col = GetElementColor(c)
                    if not needle and (string.find(cn, "needle", 1, true)
                        or string.find(cn, "pointer", 1, true)
                        or string.find(cn, "cursor", 1, true)
                        or string.find(cn, "indicator", 1, true)
                        or string.find(cn, "arrow", 1, true)
                        or string.find(cn, "line", 1, true)
                        or string.find(cn, "hand", 1, true)
                        or string.find(cn, "spinner", 1, true)) then
                        needle = c
                    end
                    local isNamedGreat = string.find(cn, "great", 1, true)
                        or string.find(cn, "white", 1, true)
                        or string.find(cn, "perfect", 1, true)
                        or string.find(cn, "bonus", 1, true)
                        or string.find(cn, "crit", 1, true)
                        or string.find(cn, "gold", 1, true)
                    local isNamedZone = string.find(cn, "zone", 1, true)
                        or string.find(cn, "goal", 1, true)
                        or string.find(cn, "target", 1, true)
                        or string.find(cn, "success", 1, true)
                        or string.find(cn, "good", 1, true)
                        or string.find(cn, "hit", 1, true)
                        or string.find(cn, "bar", 1, true)

                    if isNamedGreat then
                        whiteZone = c
                    elseif isNamedZone and col and IsWhiteGreatColor(col) then
                        whiteZone = c
                    elseif not whiteZone and col and IsWhiteGreatColor(col)
                        and (c:IsA("ImageLabel") or c:IsA("Frame"))
                        and not string.find(cn, "bg", 1, true)
                        and not string.find(cn, "back", 1, true)
                        and not string.find(cn, "ring", 1, true)
                        and not string.find(cn, "circle", 1, true)
                        and c ~= needle then
                        table.insert(rotCandidates, c)
                    elseif not goodZone and isNamedZone then
                        goodZone = c
                    end
                end
            end

            if not whiteZone and #rotCandidates > 0 then
                -- Pilih elemen putih non-background terkecil (biasanya strip zona putih Great!)
                table.sort(rotCandidates, function(a, b)
                    return (a.AbsoluteSize.X * a.AbsoluteSize.Y) < (b.AbsoluteSize.X * b.AbsoluteSize.Y)
                end)
                whiteZone = rotCandidates[1]
            end

            local targetZone = whiteZone or ((not CONFIG.SKILLCHECK_WHITE_ONLY) and goodZone or nil)
            if needle and targetZone and needle ~= targetZone then
                local sz = targetZone.AbsoluteSize
                local nSz = needle.AbsoluteSize
                local mode = "ROT"
                if math.abs(needle.Rotation) > 0.01 or math.abs(targetZone.Rotation) > 0.01
                    or (sz.X > 30 and sz.Y > 30 and math.abs(sz.X - sz.Y) < 25) then
                    mode = "ROT"
                elseif nSz.X > 0 and sz.X > 0 then
                    mode = "BAR"
                end
                return scope, needle, targetZone, mode
            end
            return nil
        end

        for _, guiName in ipairs({ "SkillCheckPromptGui", "SkillCheckPromptGui-con" }) do
            local scGui = playerGui:FindFirstChild(guiName)
            if scGui and scGui:IsA("ScreenGui") and scGui.Enabled then
                local chk = scGui:FindFirstChild("Check") or scGui
                local c, n, z, m = InspectSkillCheckScope(chk)
                if n and z then
                    return c, n, z, m
                end
            end
        end

        -- Fallback generik jika nama GUI berubah
        for _, gui in ipairs(playerGui:GetChildren()) do
            if gui:IsA("ScreenGui") and gui.Enabled and gui.Name ~= GUI_NAME then
                local gName = string.lower(gui.Name or "")
                if string.find(gName, "skill", 1, true) or string.find(gName, "check", 1, true) then
                    local c, n, z, m = InspectSkillCheckScope(gui)
                    if n and z then
                        return c, n, z, m
                    end
                end
            end
        end
        return nil
    end

    function VD.StartAutoSkillCheck()
        local lastScanAt = 0
        local prevRot = nil
        local rotDir = 1 -- +1 = searah jarum jam, -1 = berlawanan
        local motionCache = setmetatable({}, { __mode = "k" }) -- deteksi jarum otomatis dari gerak Rotation/X tanpa tebak nama!

        local function DetectMovingNeedleInCheck(chk, pg)
            if not chk or not IsGuiActuallyVisible(chk, pg) then return nil, nil end
            local movingRot, movingBar = nil, nil
            for _, d in ipairs(chk:GetDescendants()) do
                if d:IsA("GuiObject") and d.Visible and IsGuiActuallyVisible(d, pg) then
                    local curR = d.Rotation
                    local curX = d.AbsolutePosition.X
                    local prev = motionCache[d]
                    if prev then
                        if math.abs(curR - prev.r) > 0.25 and math.abs(curR - prev.r) < 60 then
                            movingRot = d
                        elseif math.abs(curX - prev.x) > 0.6 and math.abs(curX - prev.x) < 80 then
                            movingBar = d
                        end
                    end
                    motionCache[d] = { r = curR, x = curX }
                end
            end
            if movingRot then return movingRot, "ROT" end
            if movingBar then return movingBar, "BAR" end
            return nil, nil
        end

        local function PickWhiteZoneInCheck(chk, needle, pg)
            local bestGreat, bestGoal, bestSameSize = nil, nil, nil
            local nSz = needle and needle.AbsoluteSize or Vector2.new(0, 0)
            local bestSizeDiff = 1e9

            for _, d in ipairs(chk:GetDescendants()) do
                if d ~= needle and d:IsA("GuiObject") and d.Visible and IsGuiActuallyVisible(d, pg) then
                    local cn = string.lower(d.Name or "")
                    -- Abaikan background, tombol teks, atau teks prompt
                    if string.find(cn, "bg", 1, true) or string.find(cn, "back", 1, true)
                        or string.find(cn, "ring", 1, true) or string.find(cn, "circle", 1, true)
                        or string.find(cn, "key", 1, true) or string.find(cn, "prompt", 1, true)
                        or d:IsA("TextLabel") then
                        continue
                    end

                    -- Prioritas 1: Elemen khusus Great / White / Perfect / Bonus
                    if string.find(cn, "great", 1, true) or string.find(cn, "white", 1, true)
                        or string.find(cn, "perfect", 1, true) or string.find(cn, "bonus", 1, true)
                        or string.find(cn, "gold", 1, true) then
                        bestGreat = d
                        break
                    end

                    -- Prioritas 2: Elemen bernama Goal / Zone / Target / Success / Good (umum di SkillCheckPromptGui)
                    if string.find(cn, "goal", 1, true) or string.find(cn, "zone", 1, true)
                        or string.find(cn, "target", 1, true) or string.find(cn, "success", 1, true)
                        or string.find(cn, "good", 1, true) or string.find(cn, "bar", 1, true) then
                        bestGoal = d
                    end

                    -- Prioritas 3 (Circular): ImageLabel/Frame dengan ukuran mirip jarum (berputar di poros yang sama!)
                    if (d:IsA("ImageLabel") or d:IsA("Frame")) and nSz.X > 20 and nSz.Y > 20 then
                        local sz = d.AbsoluteSize
                        if sz.X > 20 and sz.Y > 20 then
                            local sizeDiff = math.abs(sz.X - nSz.X) + math.abs(sz.Y - nSz.Y)
                            if sizeDiff < bestSizeDiff and sizeDiff <= math.max(nSz.X, nSz.Y) * 0.45 then
                                bestSizeDiff = sizeDiff
                                bestSameSize = d
                            end
                        end
                    end
                end
            end
            return bestGreat or bestGoal or bestSameSize
        end

        VD.Track(RunService.RenderStepped:Connect(function()
            if VD.Destroyed or not CONFIG.AUTO_SKILLCHECK then return end
            if VD.GetEffectiveRole() == "MYERS" then return end

            local now = os.clock()
            if (now - VD.SkillCheck.LastTriggerAt) < 0.42 then return end

            local lp = Players.LocalPlayer
            local pg = lp and lp:FindFirstChild("PlayerGui")
            if not pg then return end

            local needle = VD.SkillCheck.NeedleObj
            local zone = VD.SkillCheck.WhiteZoneObj
            local container = VD.SkillCheck.ActiveGui

            -- Validasi objek skillcheck yang sedang aktif
            if not (needle and needle.Parent and zone and zone.Parent
                and IsGuiActuallyVisible(needle, pg) and IsGuiActuallyVisible(zone, pg)) then
                VD.SkillCheck.NeedleObj = nil
                VD.SkillCheck.WhiteZoneObj = nil
                VD.SkillCheck.ActiveGui = nil
                prevRot = nil

                -- Fast-path RESMI Violence District (hasil Live Scan):
                -- PlayerGui.SkillCheckPromptGui.Check -> Line (jarum) + TrapPerfect / Goal (zona target)
                local scGui = pg:FindFirstChild("SkillCheckPromptGui") or pg:FindFirstChild("SkillCheckPromptGui-con")
                local chk = scGui and scGui.Enabled and (scGui:FindFirstChild("Check") or scGui)
                if chk and IsGuiActuallyVisible(chk, pg) then
                    local vdLine = chk:FindFirstChild("Line")
                    local vdTrapPerf = chk:FindFirstChild("TrapPerfect")
                    local vdGoal = (vdTrapPerf and vdTrapPerf:IsA("GuiObject") and vdTrapPerf.Visible and vdTrapPerf)
                        or chk:FindFirstChild("Goal")
                    if vdLine and vdGoal and vdLine:IsA("GuiObject") and vdGoal:IsA("GuiObject")
                        and vdLine.Visible and vdGoal.Visible then
                        VD.SkillCheck.ActiveGui = chk
                        VD.SkillCheck.NeedleObj = vdLine
                        VD.SkillCheck.WhiteZoneObj = vdGoal
                        VD.SkillCheck.Mode = "ROT"
                        needle, zone, container = vdLine, vdGoal, chk
                    else
                        -- Fallback deteksi gerak otomatis jika nama berubah
                        local movNeedle, movMode = DetectMovingNeedleInCheck(chk, pg)
                        if movNeedle then
                            local wZone = PickWhiteZoneInCheck(chk, movNeedle, pg)
                            if wZone then
                                VD.SkillCheck.ActiveGui = chk
                                VD.SkillCheck.NeedleObj = movNeedle
                                VD.SkillCheck.WhiteZoneObj = wZone
                                VD.SkillCheck.Mode = movMode
                                needle, zone, container = movNeedle, wZone, chk
                            end
                        end
                    end
                end

                if not (needle and zone) then
                    if (now - lastScanAt) < 0.12 then return end
                    lastScanAt = now
                    local c, n, z, m = FindActiveSkillCheck(pg)
                    if n and z then
                        VD.SkillCheck.ActiveGui = c
                        VD.SkillCheck.NeedleObj = n
                        VD.SkillCheck.WhiteZoneObj = z
                        VD.SkillCheck.Mode = m
                        needle, zone, container = n, z, c
                    else
                        return
                    end
                end
            end

            local mode = VD.SkillCheck.Mode or "ROT"
            if mode == "ROT" then
                local curRot = NormalizeDeg(needle.Rotation)
                local offsetDeg = (zone.Name == "TrapPerfect") and 0 or (tonumber(CONFIG.SKILLCHECK_OFFSET_DEG) or 104)
                local zoneRot = NormalizeDeg(zone.Rotation + offsetDeg)
                if prevRot ~= nil then
                    local step = AngularDiffSigned(curRot, prevRot)
                    if math.abs(step) > 0.15 and math.abs(step) < 45 then
                        rotDir = (step >= 0) and 1 or -1
                    end
                end
                prevRot = curRot

                -- Hitung jarak sudut searah gerak jarum ke zona PUTIH
                local lead = tonumber(CONFIG.SKILLCHECK_LEAD_DEG) or 5.5
                local diff = AngularDiffSigned(zoneRot, curRot) * rotDir
                -- Tembak tepat saat jarum masuk jendela zona putih (memperhitungkan lead kompensasi ping)
                if diff <= lead and diff >= -6.5 then
                    VD.SkillCheck.LastTriggerAt = now
                    VD.Stats.SkillChecksHit += 1
                    task.spawn(TriggerSkillCheckInput, pg, container)
                    VD.SetStatus(string.format("SkillCheck #%d (L=%.0f G=%.0f+%d)",
                        VD.Stats.SkillChecksHit, curRot, zone.Rotation, offsetDeg), COLORS.ACCENT_TEXT)
                end
            else
                -- Mode Linear Bar (X): tembak saat tengah jarum masuk ke kotak zona PUTIH
                local nCenterX = needle.AbsolutePosition.X + (needle.AbsoluteSize.X * 0.5)
                local zLeft = zone.AbsolutePosition.X
                local zRight = zLeft + zone.AbsoluteSize.X
                local leadPx = tonumber(CONFIG.SKILLCHECK_LEAD_PX) or 4
                if nCenterX >= (zLeft - leadPx) and nCenterX <= (zRight + 2) then
                    VD.SkillCheck.LastTriggerAt = now
                    VD.Stats.SkillChecksHit += 1
                    TriggerSkillCheckInput(pg, container)
                    VD.SetStatus("Auto Skill Check (PUTIH) #" .. tostring(VD.Stats.SkillChecksHit), COLORS.ACCENT_TEXT)
                end
            end
        end))
    end

    -- =========================================================================
    -- 5B. ANTI-SLOW VAULT (JENDELA & PALLET - 3 LAPIS FAST VAULT MOBILE)
    -- =========================================================================
    local function FindNearestVaultObject(myRoot, maxDist)
        if not myRoot then return nil, 9999 end
        local bestObj, bestDist = nil, maxDist or 13.0
        for _, item in ipairs(VD.ESP.WorldObjects) do
            if (item.kind == "WINDOW" or item.kind == "PALLET") and item.part and item.part.Parent then
                local d = (item.part.Position - myRoot.Position).Magnitude
                if d < bestDist then
                    bestDist = d
                    bestObj = item
                end
            end
        end
        return bestObj, bestDist
    end

    local function FindMobileSprintButton(pg)
        if not pg then return nil end
        local sm = pg:FindFirstChild("Survivor-mob")
        local ctrl = sm and sm:FindFirstChild("Controls")
        if not ctrl then return nil end
        local spr = ctrl:FindFirstChild("sprint") or ctrl:FindFirstChild("Sprint")
        if spr and spr:IsA("GuiButton") then return spr end
        for _, d in ipairs(ctrl:GetDescendants()) do
            if d:IsA("GuiButton") then
                local dn = string.lower(d.Name or "")
                if string.find(dn, "sprint", 1, true) or string.find(dn, "run", 1, true) then
                    return d
                end
            end
        end
        return nil
    end

    local function BoostVaultCrossing(char, root, vaultItem, track, mult)
        -- 1. Percepat BodyVelocity / LinearVelocity yang dibuat game saat vault
        for _, d in ipairs(root:GetChildren()) do
            if d:IsA("BodyVelocity") then
                pcall(function() d.Velocity = d.Velocity * math.min(mult, 2.0) end)
            elseif d:IsA("LinearVelocity") then
                pcall(function() d.VectorVelocity = d.VectorVelocity * math.min(mult, 2.0) end)
            end
        end

        -- 2. Bantu dorong halus melintasi jendela/pallet agar cepat selesai seperti Fast Vault
        if not vaultItem or not vaultItem.part or not vaultItem.part.Parent then return end
        local startPos = root.Position
        local vp = vaultItem.part.Position
        local flatDir = Vector3.new(vp.X - startPos.X, 0, vp.Z - startPos.Z)
        if flatDir.Magnitude < 0.25 or flatDir.Magnitude > 11.0 then return end
        local unitDir = flatDir.Unit

        task.spawn(function()
            local t0 = os.clock()
            local boostDur = math.clamp(0.42 / math.max(1.0, mult * 0.7), 0.16, 0.34)
            while not VD.Destroyed and root and root.Parent and (os.clock() - t0) < boostDur do
                if track and not track.IsPlaying then break end
                pcall(function()
                    if not root.Anchored then
                        local curVel = root.AssemblyLinearVelocity
                        local fwdSpeed = Vector3.new(curVel.X, 0, curVel.Z):Dot(unitDir)
                        local targetSpeed = math.clamp(16.5 * mult, 20, 34)
                        if fwdSpeed < targetSpeed then
                            root.AssemblyLinearVelocity = Vector3.new(
                                unitDir.X * targetSpeed,
                                curVel.Y,
                                unitDir.Z * targetSpeed
                            )
                        end
                    end
                end)
                RunService.Heartbeat:Wait()
            end
        end)
    end

    local function HookLocalVaultAnimator(char)
        if not char then return end
        local hum = char:FindFirstChildOfClass("Humanoid")
        local animator = hum and hum:FindFirstChildOfClass("Animator")
        if not animator or VD.Vault.HookedAnimators[animator] then return end
        VD.Vault.HookedAnimators[animator] = true

        VD.Track(animator.AnimationPlayed:Connect(function(track)
            if VD.Destroyed or not CONFIG.ANTI_SLOW_VAULT then return end
            if VD.GetEffectiveRole() == "MYERS" then return end
            if not track then return end

            local anim = track.Animation
            local aname = string.lower((track.Name or "") .. " " .. (anim and anim.Name or ""))
            -- Abaikan animasi jalan/lari/diam/lompat biasa
            if string.find(aname, "walk", 1, true) or string.find(aname, "run", 1, true)
                or string.find(aname, "idle", 1, true) or string.find(aname, "crouch", 1, true)
                or string.find(aname, "heal", 1, true) or string.find(aname, "repair", 1, true) then
                return
            end

            local isNamedVault = string.find(aname, "vault", 1, true)
                or string.find(aname, "window", 1, true)
                or string.find(aname, "pallet", 1, true)
                or string.find(aname, "climb", 1, true)
                or string.find(aname, "mantle", 1, true)
                or string.find(aname, "hop", 1, true)
                or string.find(aname, "slow", 1, true)

            local _, _, myRoot = VD.GetLocalRoot()
            local now = os.clock()
            local recentActionTap = (now - (VD.Vault.LastActionTapAt or 0)) <= 0.95
            local vaultItem = VD.Vault.LastVaultItem
            if myRoot and (not vaultItem or not vaultItem.part or not vaultItem.part.Parent) then
                vaultItem = FindNearestVaultObject(myRoot, 13.0)
            end

            local isActionNearVault = false
            if not isNamedVault and myRoot and vaultItem then
                local prio = track.Priority
                local isActionPrio = (prio == Enum.AnimationPriority.Action or prio == Enum.AnimationPriority.Action2
                    or prio == Enum.AnimationPriority.Action3 or prio == Enum.AnimationPriority.Action4)
                if recentActionTap or isActionPrio then
                    isActionNearVault = true
                end
            end

            if isNamedVault or isActionNearVault then
                local mult = math.clamp(tonumber(CONFIG.VAULT_SPEED_MULT) or 1.85, 1.15, 2.8)
                pcall(function()
                    track:AdjustSpeed(mult)
                end)
                -- Terapkan ulang AdjustSpeed di frame berikutnya (mencegah game menimpa speed animasi)
                task.delay(0.04, function()
                    if track and track.IsPlaying then
                        pcall(function() track:AdjustSpeed(mult) end)
                    end
                end)
                if myRoot then
                    BoostVaultCrossing(char, myRoot, vaultItem, track, mult)
                end
                if (now - VD.Vault.LastBoostAt) > 0.75 then
                    VD.Vault.LastBoostAt = now
                    VD.Stats.FastVaults += 1
                    local kindTag = (vaultItem and vaultItem.kind) or "VAULT"
                    VD.SetStatus(string.format("Fast Vault! (%s %.2fx)", kindTag, mult), COLORS.CYAN)
                end
            end
        end))
    end

    local function AssistFastVaultAlignment()
        if VD.Destroyed or not CONFIG.ANTI_SLOW_VAULT then return end
        if VD.GetEffectiveRole() == "MYERS" then return end
        -- Jangan ganggu saat sedang Skill Check!
        local lp = Players.LocalPlayer
        local pg = lp and lp:FindFirstChild("PlayerGui")
        local scGui = pg and pg:FindFirstChild("SkillCheckPromptGui")
        local chk = scGui and scGui:FindFirstChild("Check")
        if chk and chk:IsA("GuiObject") and chk.Visible then return end

        local char, hum, root = VD.GetLocalRoot()
        if not char or not hum or not root then return end
        local vaultItem = FindNearestVaultObject(root, 13.0)
        if not vaultItem or not vaultItem.part then return end

        VD.Vault.LastActionTapAt = os.clock()
        VD.Vault.LastVaultItem = vaultItem

        pcall(function()
            local targetPos = Vector3.new(vaultItem.part.Position.X, root.Position.Y, vaultItem.part.Position.Z)
            local dir = targetPos - root.Position
            if dir.Magnitude > 0.35 then
                -- 1. Luruskan badan tegak lurus ke Jendela/Pallet (syarat utama Fast Vault!)
                root.CFrame = CFrame.lookAt(root.Position, targetPos)
                -- 2. Beri dorongan momentum sprint ke depan agar game membaca status "lari kencang"
                if not root.Anchored then
                    local u = dir.Unit
                    root.AssemblyLinearVelocity = Vector3.new(u.X * 22, root.AssemblyLinearVelocity.Y, u.Z * 22)
                end
            end
            -- 3. Aktifkan tombol Sprint Mobile sesaat agar syarat sprint Fast Vault terpenuhi
            local lp = Players.LocalPlayer
            local pg = lp and lp:FindFirstChild("PlayerGui")
            local sprBtn = FindMobileSprintButton(pg)
            if sprBtn then
                VD.SafeFireSignal(sprBtn.MouseButton1Down)
                task.delay(0.35, function()
                    if not VD.Destroyed and sprBtn and sprBtn.Parent then
                        VD.SafeFireSignal(sprBtn.MouseButton1Up)
                    end
                end)
            end
        end)
    end

    function VD.StartAntiSlowVault()
        local lp = Players.LocalPlayer
        if lp then
            if lp.Character then
                HookLocalVaultAnimator(lp.Character)
            end
            VD.Track(lp.CharacterAdded:Connect(function(ch)
                task.wait(0.6)
                if not VD.Destroyed then
                    HookLocalVaultAnimator(ch)
                end
            end))

            -- Hook tombol Action / Vault Mobile di Survivor-mob.Controls (InputBegan Touch + MouseButton1Down)
            task.spawn(function()
                local hookedAction = setmetatable({}, { __mode = "k" })
                while not VD.Destroyed do
                    local pg = lp:FindFirstChild("PlayerGui")
                    local sm = pg and pg:FindFirstChild("Survivor-mob")
                    local ctrl = sm and sm:FindFirstChild("Controls")
                    if ctrl then
                        for _, obj in ipairs(ctrl:GetDescendants()) do
                            if obj:IsA("GuiButton") and not hookedAction[obj] then
                                local on = string.lower(obj.Name or "")
                                local pn = obj.Parent and string.lower(obj.Parent.Name or "") or ""
                                if string.find(on, "action", 1, true) or string.find(pn, "action", 1, true)
                                    or string.find(on, "vault", 1, true) or string.find(pn, "vault", 1, true)
                                    or string.find(on, "interact", 1, true) or string.find(pn, "interact", 1, true) then
                                    hookedAction[obj] = true
                                    -- InputBegan (Touch) terpicu LEBIH AWAL dari Activated, jadi Fast Vault siap sebelum game proses!
                                    VD.Track(obj.InputBegan:Connect(function(inp)
                                        if inp.UserInputType == Enum.UserInputType.Touch
                                            or inp.UserInputType == Enum.UserInputType.MouseButton1 then
                                            AssistFastVaultAlignment()
                                        end
                                    end))
                                    VD.Track(obj.MouseButton1Down:Connect(AssistFastVaultAlignment))
                                end
                            end
                        end
                    end
                    task.wait(2.0)
                end
            end)
        end
    end

    -- =========================================================================
    -- 5C. AUTO PARRY DAGGER (KALIBRASI VIOLENCE DISTRICT: EquippedItem + Mobile Item Btn + PC RMB)
    -- =========================================================================
    local function HasParryDaggerEquippedAttr(lp)
        if not lp then return false end
        local okA, eq = pcall(function() return lp:GetAttribute("EquippedItem") end)
        if okA and typeof(eq) == "string" then
            local eql = string.lower(eq)
            if string.find(eql, "parry", 1, true) or string.find(eql, "dagger", 1, true) then
                return true
            end
        end
        return false
    end

    local function FindParryDagger(lp)
        if not lp then return nil, false end
        local function IsDaggerTool(obj)
            if not obj or not obj:IsA("Tool") then return false end
            local n = string.lower(obj.Name or "")
            return string.find(n, "parry", 1, true) ~= nil
                or string.find(n, "dagger", 1, true) ~= nil
                or string.find(n, "counter", 1, true) ~= nil
        end
        local char = lp.Character
        if char then
            for _, child in ipairs(char:GetChildren()) do
                if IsDaggerTool(child) then
                    return child, true
                end
            end
        end
        local bp = lp:FindFirstChild("Backpack")
        if bp then
            for _, child in ipairs(bp:GetChildren()) do
                if IsDaggerTool(child) then
                    return child, false
                end
            end
        end
        return nil, false
    end

    local function FindMobileItemButton(pg)
        if not pg then return nil end
        local survMob = pg:FindFirstChild("Survivor-mob")
        local controls = survMob and survMob:FindFirstChild("Controls")
        if controls then
            local itemObj = controls:FindFirstChild("Item", true)
            if itemObj then
                if (itemObj:IsA("TextButton") or itemObj:IsA("ImageButton")) and IsGuiActuallyVisible(itemObj, pg) then
                    return itemObj
                end
                local innerBtn = itemObj:FindFirstChildWhichIsA("GuiButton", true)
                if innerBtn and IsGuiActuallyVisible(innerBtn, pg) then
                    return innerBtn
                end
            end
        end
        return nil
    end

    local function IsParryDaggerOnCooldown(lp, pg, itemBtn, dagger)
        if not lp then return false end
        local now = os.clock()

        -- 1. Cek atribut Cooldown / ItemRechargeClock pada Player & Character
        local okRc, rcVal = pcall(function() return lp:GetAttribute("ItemRechargeClock") end)
        if okRc and rcVal ~= nil then
            local rcStr = tostring(rcVal)
            if VD.Parry.LastRechargeStr ~= nil and rcStr ~= VD.Parry.LastRechargeStr then
                VD.Parry.LastRechargeTickAt = now
            end
            VD.Parry.LastRechargeStr = rcStr

            if typeof(rcVal) == "number" then
                if rcVal > 1e8 then
                    if workspace:GetServerTimeNow() < rcVal then return true end
                elseif rcVal > 0.05 and rcVal < 120 then
                    return true
                end
            elseif typeof(rcVal) == "Vector2" then
                -- Jika X > 0 dan sedang aktif ticking (atau X < Y sebagai progress recharge)
                if (rcVal.Y > 0 and rcVal.X < rcVal.Y) then return true end
                if rcVal.X > 0.05 and (now - (VD.Parry.LastRechargeTickAt or 0)) <= 0.75 then
                    return true
                end
            elseif typeof(rcVal) == "NumberRange" then
                if rcVal.Min > 0.05 and (now - (VD.Parry.LastRechargeTickAt or 0)) <= 0.75 then
                    return true
                end
            end
        else
            VD.Parry.LastRechargeStr = nil
        end

        for _, target in ipairs({ lp, lp.Character, dagger }) do
            if target then
                for _, attr in ipairs({ "ItemCooldown", "ParryCooldown", "OnCooldown", "ItemOnCooldown", "Cooldown" }) do
                    local okA, v = pcall(function() return target:GetAttribute(attr) end)
                    if okA and v ~= nil then
                        if v == true then return true end
                        if typeof(v) == "number" and v > 0.05 then return true end
                    end
                end
                local okCan, canUse = pcall(function() return target:GetAttribute("CanUseItem") end)
                if okCan and canUse == false then return true end
            end
        end

        -- 2. Cek tampilan tombol Item Mobile di Survivor-mob.Controls (angka CD, overlay CD, atau tombol redup/nonaktif)
        local checkRoots = {}
        if itemBtn and itemBtn.Parent then
            table.insert(checkRoots, itemBtn)
            if itemBtn.Parent.Name ~= "Controls" then
                table.insert(checkRoots, itemBtn.Parent)
            end
        elseif pg then
            local sm = pg:FindFirstChild("Survivor-mob")
            local ctrl = sm and sm:FindFirstChild("Controls")
            local it = ctrl and ctrl:FindFirstChild("Item", true)
            if it then table.insert(checkRoots, it) end
        end

        for _, rootObj in ipairs(checkRoots) do
            if rootObj:IsA("GuiButton") then
                if rootObj.Active == false then return true end
                local okInt, inter = pcall(function() return rootObj.Interactable end)
                if okInt and inter == false then return true end
            end
            for _, d in ipairs(rootObj:GetDescendants()) do
                if d:IsA("GuiObject") and d.Visible and IsGuiActuallyVisible(d, pg) then
                    local dn = string.lower(d.Name or "")
                    -- Teks angka cooldown (mis. "15", "8.4", "12s")
                    if d:IsA("TextLabel") or d:IsA("TextButton") then
                        local txt = string.gsub(d.Text or "", "%s+", "")
                        local num = tonumber(string.match(txt, "^(%d+%.?%d*)s?$"))
                        if num and num > 0.05 then
                            return true
                        end
                    end
                    -- Overlay bar/frame khusus cooldown yang sedang terlihat
                    if string.find(dn, "cooldown", 1, true) or dn == "cd"
                        or string.find(dn, "recharge", 1, true) or string.find(dn, "timer", 1, true)
                        or string.find(dn, "lock", 1, true) or string.find(dn, "disabled", 1, true) then
                        if d.AbsoluteSize.X > 2 and d.AbsoluteSize.Y > 2 then
                            local visAlpha = true
                            if d:IsA("Frame") and d.BackgroundTransparency >= 0.95 then visAlpha = false end
                            if d:IsA("ImageLabel") and d.ImageTransparency >= 0.95 then visAlpha = false end
                            if visAlpha then return true end
                        end
                    end
                end
            end
        end

        -- 3. Cek Value Object di dalam Tool Dagger (jika ada)
        if dagger then
            for _, child in ipairs(dagger:GetDescendants()) do
                local cn = string.lower(child.Name or "")
                if string.find(cn, "cooldown", 1, true) or cn == "cd" or string.find(cn, "recharge", 1, true) then
                    if child:IsA("BoolValue") and child.Value == true then return true end
                    if (child:IsA("NumberValue") or child:IsA("IntValue")) and child.Value > 0.05 then return true end
                end
            end
        end

        return false
    end

    local function TriggerParryDagger(reason)
        local now = os.clock()
        if (now - VD.Parry.LastParryAt) < 1.1 then return false end

        local lp = Players.LocalPlayer
        local char, hum = VD.GetLocalRoot()
        if not lp or not char or not hum or hum.Health <= 0 then return false end

        local hasVDParryAttr = HasParryDaggerEquippedAttr(lp)
        local dagger, isEquipped = FindParryDagger(lp)
        if not hasVDParryAttr and not dagger then
            return false
        end

        local pg = lp:FindFirstChild("PlayerGui")
        local itemBtn = FindMobileItemButton(pg)

        -- JANGAN trigger auto parry jika Parrying Dagger sedang Cooldown!
        if IsParryDaggerOnCooldown(lp, pg, itemBtn, dagger) then
            return false, "cooldown"
        end

        VD.Parry.LastParryAt = now
        VD.Stats.ParriesTriggered += 1

        -- 1. Jika ada Tool Roblox (fallback)
        if dagger then
            if not isEquipped and CONFIG.PARRY_AUTO_EQUIP then
                pcall(function() hum:EquipTool(dagger) end)
                task.wait(0.03)
            end
            pcall(function() dagger:Activate() end)
        end

        -- 2. Sistem resmi Violence District:
        --    Mobile -> klik tombol "Item" di PlayerGui["Survivor-mob"].Controls
        --    PC     -> kirim MouseButton2 (kb_item = MouseButton2)
        local clickedMob = false
        if itemBtn then
            clickedMob = VD.ClickButton(itemBtn)
        end
        if not clickedMob and VirtualInputManager then
            pcall(function()
                -- kb_item = MouseButton2 (button index 1)
                VirtualInputManager:SendMouseButtonEvent(0, 0, 1, true, game, 1)
                task.wait(0.03)
                VirtualInputManager:SendMouseButtonEvent(0, 0, 1, false, game, 1)
            end)
        end

        VD.SetStatus("AUTO PARRY DAGGER! (" .. (reason or "serangan") .. ") #" .. tostring(VD.Stats.ParriesTriggered), COLORS.WARN_TEXT)
        return true
    end

    VD.Actions.TestParryDagger = function()
        VD.Parry.LastParryAt = 0
        local ok, err = TriggerParryDagger("manual test")
        if not ok then
            if err == "cooldown" then
                VD.SetStatus("Dagger sedang Cooldown (Auto Parry ditahan)", COLORS.TEXT_MUTED)
            else
                VD.SetStatus("Dagger tidak terdeteksi (pastikan bawa Parrying Dagger)", COLORS.DANGER_TEXT)
            end
        end
        return ok
    end

    local function HasObstacleOrWindowBetween(killerChar, myChar, kPos, myPos)
        local exclude = { killerChar, myChar }
        for _, p in ipairs(Players:GetPlayers()) do
            if p.Character and p.Character ~= killerChar and p.Character ~= myChar then
                table.insert(exclude, p.Character)
            end
        end
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = exclude
        params.IgnoreWater = true

        local function IsBlockingHit(res)
            if not res or not res.Instance then return false end
            local hit = res.Instance
            -- 1. Jika menabrak objek padat (tembok, bingkai jendela, pallet tertutup, batu, pohon)
            if hit.CanCollide then
                return true
            end
            -- 2. Jika menabrak hitbox/part Window / Vault / Pallet (walau CanCollide=false!)
            local cur = hit
            for _ = 1, 3 do
                if not cur or cur == workspace then break end
                local nl = string.lower(cur.Name or "")
                if string.find(nl, "window", 1, true) or string.find(nl, "vault", 1, true)
                    or string.find(nl, "pallet", 1, true) or string.find(nl, "wall", 1, true) then
                    return true
                end
                cur = cur.Parent
            end
            return false
        end

        -- Cek 2 garis raycast: dada (+0.4) dan pinggang/sill jendela (-1.1)
        -- Jika salah satu terhalang tembok/jendela/pallet -> serangan Killer TIDAK tembus!
        for _, yOff in ipairs({ 0.4, -1.1 }) do
            local origin = kPos + Vector3.new(0, yOff, 0)
            local target = myPos + Vector3.new(0, yOff, 0)
            local dir = target - origin
            if dir.Magnitude > 0.2 then
                local res = workspace:Raycast(origin, dir, params)
                if IsBlockingHit(res) then
                    return true
                end
            end
        end
        return false
    end

    local function IsKillerThreateningMe(killerChar, maxRange)
        local myChar, myHum, myRoot = VD.GetLocalRoot()
        if not myChar or not myRoot or not myHum or myHum.Health <= 0 or not killerChar then return false end
        local kRoot = killerChar:FindFirstChild("HumanoidRootPart") or killerChar.PrimaryPart
        if not kRoot then return false end

        -- 1. Cek beda ketinggian (lantai atas/bawah tidak bisa kena!)
        local yDiff = math.abs(myRoot.Position.Y - kRoot.Position.Y)
        if yDiff > 4.5 then
            return false
        end

        local toMe = myRoot.Position - kRoot.Position
        local dist = toMe.Magnitude
        local capRange = math.clamp(tonumber(maxRange or CONFIG.PARRY_RANGE) or 8.5, 5.5, 12.0)
        if dist > capRange or dist < 0.05 then
            return false
        end

        -- 2. Cek arah hadap Killer ketat (Killer harus benar-benar mengarah ke kita, bukan ke teman/udara)
        local horizToMe = Vector3.new(toMe.X, 0, toMe.Z)
        local horizLook = Vector3.new(kRoot.CFrame.LookVector.X, 0, kRoot.CFrame.LookVector.Z)
        local facingDot = 1
        if horizToMe.Magnitude > 0.1 and horizLook.Magnitude > 0.1 then
            facingDot = horizLook.Unit:Dot(horizToMe.Unit)
        end
        if dist > 4.2 then
            if facingDot < 0.62 then return false end -- Harus menghadap langsung (~50 derajat)
        else
            if facingDot < 0.25 then return false end -- Sangat dekat tapi tetap tidak boleh membelakangi
        end

        -- 3. Cek jangkauan hit nyata (membedakan Killer diam/jalan biasa vs Lunge kencang ke arah kita)
        local kVel = kRoot.AssemblyLinearVelocity
        local approachSpeed = (horizToMe.Magnitude > 0.1) and Vector3.new(kVel.X, 0, kVel.Z):Dot(horizToMe.Unit) or 0
        local predictedPos = kRoot.Position + kVel * 0.18
        local predictedDist = (myRoot.Position - predictedPos).Magnitude

        if approachSpeed < 10.0 then
            -- Pukulan M1 biasa (non-lunge): hanya masuk jika jarak <= 7.2 stud
            if dist > math.min(capRange, 7.2) then
                return false
            end
        else
            -- Lunge ke arah kita: pastikan prediksi 0.18 dtk ke depan benar-benar menyentuh hitbox kita
            if dist > 6.0 and predictedDist > 6.8 then
                return false
            end
        end

        -- 4. Cek penghalang Tembok / Jendela / Pallet (Anti-Parry saat di seberang jendela!)
        if HasObstacleOrWindowBetween(killerChar, myChar, kRoot.Position, myRoot.Position) then
            return false
        end

        return true
    end

    local function HookKillerCombatSignals(killerChar)
        if not killerChar then return end
        -- Layer 1: Hook animasi serangan Killer (deteksi Priority Action/Action2/3/4 -> bekerja walau animasi bernama "Animation"!)
        local kHum = killerChar:FindFirstChildOfClass("Humanoid")
        local kAnim = kHum and kHum:FindFirstChildOfClass("Animator")
        if kAnim and not VD.Parry.HookedAnimators[kAnim] then
            VD.Parry.HookedAnimators[kAnim] = true
            VD.Track(kAnim.AnimationPlayed:Connect(function(track)
                if VD.Destroyed or not CONFIG.AUTO_PARRY_DAGGER then return end
                if VD.GetEffectiveRole() == "MYERS" then return end
                local prio = track and track.Priority
                local isActionPrio = (prio == Enum.AnimationPriority.Action
                    or prio == Enum.AnimationPriority.Action2
                    or prio == Enum.AnimationPriority.Action3
                    or prio == Enum.AnimationPriority.Action4)
                local anim = track and track.Animation
                local aname = string.lower((track and track.Name or "") .. " " .. (anim and anim.Name or ""))
                local isNamedAtk = string.find(aname, "attack", 1, true) or string.find(aname, "swing", 1, true)
                    or string.find(aname, "slash", 1, true) or string.find(aname, "lunge", 1, true)
                    or string.find(aname, "stab", 1, true) or string.find(aname, "hit", 1, true)
                    or string.find(aname, "strike", 1, true) or string.find(aname, "m1", 1, true)
                -- Abaikan animasi non-serangan (stun, vault, break pallet, kick gen, pickup, hook, stalk, emote)
                local isIgnore = string.find(aname, "stun", 1, true) or string.find(aname, "vault", 1, true)
                    or string.find(aname, "break", 1, true) or string.find(aname, "pick", 1, true)
                    or string.find(aname, "kick", 1, true) or string.find(aname, "hook", 1, true)
                    or string.find(aname, "carry", 1, true) or string.find(aname, "drop", 1, true)
                    or string.find(aname, "window", 1, true) or string.find(aname, "pallet", 1, true)
                    or string.find(aname, "stalk", 1, true) or string.find(aname, "emote", 1, true)
                if (isNamedAtk or (isActionPrio and not isIgnore)) then
                    if IsKillerThreateningMe(killerChar, CONFIG.PARRY_RANGE) then
                        TriggerParryDagger(isNamedAtk and "anim" or "action")
                    end
                end
            end))
        end

        -- Layer 2: Hook suara ayunan senjata Killer (termasuk suara baru yang di-spawn saat mukul!)
        local function HookSound(snd)
            if not snd or not snd:IsA("Sound") or VD.Parry.HookedSounds[snd] then return end
            local sn = string.lower(snd.Name or "")
            if string.find(sn, "swing", 1, true) or string.find(sn, "slash", 1, true)
                or string.find(sn, "whoosh", 1, true) or string.find(sn, "attack", 1, true)
                or string.find(sn, "stab", 1, true) or string.find(sn, "knife", 1, true)
                or string.find(sn, "lunge", 1, true) or string.find(sn, "hit", 1, true) then
                VD.Parry.HookedSounds[snd] = true
                VD.Track(snd.Played:Connect(function()
                    if VD.Destroyed or not CONFIG.AUTO_PARRY_DAGGER then return end
                    if VD.GetEffectiveRole() == "MYERS" then return end
                    if IsKillerThreateningMe(killerChar, CONFIG.PARRY_RANGE) then
                        TriggerParryDagger("sound")
                    end
                end))
            end
        end
        for _, d in ipairs(killerChar:GetDescendants()) do
            if d:IsA("Sound") then HookSound(d) end
        end
        if not VD.Parry.HookedSounds[killerChar] then
            VD.Parry.HookedSounds[killerChar] = true
            VD.Track(killerChar.DescendantAdded:Connect(function(d)
                if d:IsA("Sound") then
                    HookSound(d)
                    if d.IsPlaying and CONFIG.AUTO_PARRY_DAGGER and VD.GetEffectiveRole() ~= "MYERS"
                        and IsKillerThreateningMe(killerChar, CONFIG.PARRY_RANGE) then
                        local sn = string.lower(d.Name or "")
                        if string.find(sn, "swing", 1, true) or string.find(sn, "slash", 1, true)
                            or string.find(sn, "whoosh", 1, true) or string.find(sn, "attack", 1, true) then
                            TriggerParryDagger("sound+")
                        end
                    end
                end
            end))
        end
    end

    function VD.StartAutoParryAndMyersHelper()
        -- Loop ringan untuk:
        -- 1) Hook animasi/suara Killer terbaru + deteksi Lunge velocity (Layer 3 Parry)
        -- 2) Myers Auto-Stalk Assist & No-Blind Cleaner
        VD.Track(RunService.Heartbeat:Connect(function()
            if VD.Destroyed then return end
            local role = VD.GetEffectiveRole()

            -- A. Survivor: Auto Parry Dagger
            if role ~= "MYERS" and CONFIG.AUTO_PARRY_DAGGER then
                -- Pantau perubahan ItemRechargeClock agar deteksi cooldown selalu akurat real-time
                local lp = Players.LocalPlayer
                if lp then
                    local okRc, rcVal = pcall(function() return lp:GetAttribute("ItemRechargeClock") end)
                    if okRc and rcVal ~= nil then
                        local rcStr = tostring(rcVal)
                        if VD.Parry.LastRechargeStr ~= nil and rcStr ~= VD.Parry.LastRechargeStr then
                            VD.Parry.LastRechargeTickAt = os.clock()
                        end
                        VD.Parry.LastRechargeStr = rcStr
                    else
                        VD.Parry.LastRechargeStr = nil
                    end
                end
            end

            if role ~= "MYERS" and CONFIG.AUTO_PARRY_DAGGER and VD.KillerModel and VD.KillerModel.Parent then
                HookKillerCombatSignals(VD.KillerModel)
                local _, myHum, myRoot = VD.GetLocalRoot()
                local kRoot = VD.KillerModel:FindFirstChild("HumanoidRootPart") or VD.KillerModel.PrimaryPart
                if myRoot and myHum and myHum.Health > 0 and kRoot then
                    local toMe = myRoot.Position - kRoot.Position
                    local dist = toMe.Magnitude
                    local maxR = math.clamp(tonumber(CONFIG.PARRY_RANGE) or 8.5, 5.5, 12.0)
                    if dist > 0.5 and dist <= maxR then
                        local dir = toMe.Unit
                        local vel = kRoot.AssemblyLinearVelocity
                        local approachSpeed = vel:Dot(dir)
                        local facingDot = kRoot.CFrame.LookVector:Dot(dir)
                        -- Deteksi lonjakan kecepatan lunge ke arah kita + wajib lolos cek jendela/tembok & hitbox!
                        if approachSpeed >= 18.0 and facingDot >= 0.72 and IsKillerThreateningMe(VD.KillerModel, maxR) then
                            TriggerParryDagger("lunge")
                        end
                    end
                end
            end

            -- B. Killer (Khusus Myers): Auto-Stalk Assist (Mobile + Fallback) & No-Blind
            if role == "MYERS" then
                local lp = Players.LocalPlayer
                local pg = lp and lp:FindFirstChild("PlayerGui")

                if CONFIG.MYERS_AUTO_STALK then
                    local shouldStalk = (VD.Myers.VisibleSurvivors > 0 and VD.Myers.NearestStalkDist <= 65)
                    -- Cari tombol Stalk / Power / Ability di GUI Mobile Killer (mis. Killer-mob.Controls)
                    local stalkBtn = nil
                    if pg then
                        for _, g in ipairs(pg:GetChildren()) do
                            if g:IsA("ScreenGui") and g.Enabled and g.Name ~= GUI_NAME then
                                local gn = string.lower(g.Name or "")
                                if string.find(gn, "killer", 1, true) or string.find(gn, "mob", 1, true) or string.find(gn, "stalk", 1, true) then
                                    local ctrl = g:FindFirstChild("Controls") or g
                                    for _, d in ipairs(ctrl:GetDescendants()) do
                                        if d:IsA("GuiButton") and IsGuiActuallyVisible(d, pg) then
                                            local dn = string.lower(d.Name or "")
                                            local pn = d.Parent and string.lower(d.Parent.Name or "") or ""
                                            if dn == "move1" or pn == "move1"
                                                or string.find(dn, "stalk", 1, true) or string.find(pn, "stalk", 1, true)
                                                or string.find(dn, "power", 1, true) or string.find(pn, "power", 1, true)
                                                or string.find(dn, "ability", 1, true) or string.find(pn, "ability", 1, true)
                                                or string.find(dn, "secondary", 1, true) then
                                                stalkBtn = d
                                                break
                                            end
                                        end
                                    end
                                end
                            end
                            if stalkBtn then break end
                        end
                    end

                    if shouldStalk and not VD.Myers.StalkingNow then
                        VD.Myers.StalkingNow = true
                        if stalkBtn then
                            VD.SafeFireSignal(stalkBtn.MouseButton1Down)
                        elseif VirtualInputManager then
                            pcall(function() VirtualInputManager:SendMouseButtonEvent(0, 0, 1, true, game, 1) end)
                        end
                    elseif not shouldStalk and VD.Myers.StalkingNow then
                        VD.Myers.StalkingNow = false
                        if stalkBtn then
                            VD.SafeFireSignal(stalkBtn.MouseButton1Up)
                        elseif VirtualInputManager then
                            pcall(function() VirtualInputManager:SendMouseButtonEvent(0, 0, 1, false, game, 1) end)
                        end
                    end
                elseif VD.Myers.StalkingNow then
                    VD.Myers.StalkingNow = false
                    if VirtualInputManager then
                        pcall(function() VirtualInputManager:SendMouseButtonEvent(0, 0, 1, false, game, 1) end)
                    end
                end

                if CONFIG.MYERS_NO_BLIND then
                    for _, eff in ipairs(Lighting:GetChildren()) do
                        if eff:IsA("ColorCorrectionEffect") and eff.Brightness > 0.65 then
                            pcall(function() eff.Brightness = 0.15 end)
                        elseif eff:IsA("BloomEffect") and eff.Intensity > 1.5 then
                            pcall(function() eff.Intensity = 0.2 end)
                        end
                    end
                    -- Redam overlay flash putih di PlayerGui (sering dipakai senter di Mobile)
                    if pg then
                        for _, g in ipairs(pg:GetChildren()) do
                            if g:IsA("ScreenGui") and g.Enabled and g.Name ~= GUI_NAME then
                                local gn = string.lower(g.Name or "")
                                if string.find(gn, "effect", 1, true) or string.find(gn, "flash", 1, true) or string.find(gn, "blind", 1, true) then
                                    for _, d in ipairs(g:GetDescendants()) do
                                        if (d:IsA("Frame") or d:IsA("ImageLabel")) and d.Visible then
                                            local dn = string.lower(d.Name or "")
                                            if string.find(dn, "flash", 1, true) or string.find(dn, "blind", 1, true) or string.find(dn, "white", 1, true) then
                                                pcall(function() d.Visible = false end)
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end))
    end

    -- =========================================================================
    -- 5D. BUILT-IN LIVE GAME & UI SCANNER (1-KLIK COPY KE CLIPBOARD)
    --     Membantu kalibrasi 100% nama asli SkillCheck / Generator / Myers / Dagger
    -- =========================================================================
    VD.Actions.RunLiveScanner = function()
        local lines = {}
        table.insert(lines, "=== VIOLENCE DISTRICT LIVE SCAN ===")
        table.insert(lines, "PlaceId: " .. tostring(game.PlaceId) .. " | Role: " .. tostring(VD.DetectedRole))

        -- 1. Daftar Player & Team/Attributes
        table.insert(lines, "\n[PLAYERS]")
        for _, p in ipairs(Players:GetPlayers()) do
            local tName = p.Team and p.Team.Name or "nil"
            local isK, isM = VD.IsPlayerKiller(p)
            local attrs = {}
            pcall(function()
                for k, v in pairs(p:GetAttributes()) do
                    table.insert(attrs, tostring(k) .. "=" .. tostring(v))
                end
            end)
            table.insert(lines, string.format("- %s | Team:%s | Killer:%s Myers:%s | Attrs:{%s}",
                p.Name, tName, tostring(isK), tostring(isM), table.concat(attrs, ", ")))
        end

        -- 2. Tools di Character & Backpack
        local lp = Players.LocalPlayer
        table.insert(lines, "\n[LOCAL TOOLS]")
        if lp then
            for _, src in ipairs({ lp.Character, lp:FindFirstChild("Backpack") }) do
                if src then
                    for _, c in ipairs(src:GetChildren()) do
                        if c:IsA("Tool") then
                            table.insert(lines, "- " .. src.Name .. "/" .. c.Name)
                        end
                    end
                end
            end
        end

        -- 3. Sampel Objek Map terdeteksi
        table.insert(lines, "\n[WORLD OBJECTS: " .. tostring(#VD.ESP.WorldObjects) .. "]")
        local shownPerKind = {}
        for _, item in ipairs(VD.ESP.WorldObjects) do
            shownPerKind[item.kind] = (shownPerKind[item.kind] or 0) + 1
            if shownPerKind[item.kind] <= 4 then
                table.insert(lines, string.format("- [%s] %s", item.kind, item.inst:GetFullName()))
            end
        end

        -- 4. ScreenGuis di PlayerGui (cari SkillCheck & tombol mobile)
        table.insert(lines, "\n[PLAYERGUI]")
        local pg = lp and lp:FindFirstChild("PlayerGui")
        if pg then
            for _, g in ipairs(pg:GetChildren()) do
                if g:IsA("ScreenGui") and g.Name ~= GUI_NAME then
                    local childrenNames = {}
                    for _, ch in ipairs(g:GetChildren()) do
                        table.insert(childrenNames, ch.Name .. "(" .. ch.ClassName .. ")")
                        if #childrenNames >= 8 then break end
                    end
                    table.insert(lines, string.format("- %s (Enabled=%s): %s",
                        g.Name, tostring(g.Enabled), table.concat(childrenNames, ", ")))
                end
            end
        end

        -- 4. Detail SkillCheckPromptGui.Check & semua GUI *-mob Controls
        if pg then
            local scGui = pg:FindFirstChild("SkillCheckPromptGui") or pg:FindFirstChild("SkillCheckPromptGui-con")
            local chk = scGui and (scGui:FindFirstChild("Check") or scGui)
            if chk then
                table.insert(lines, "\n[SkillCheckPromptGui]")
                for _, d in ipairs(chk:GetDescendants()) do
                    if d:IsA("GuiObject") then
                        local col = GetElementColor(d)
                        local colStr = col and string.format("%.2f,%.2f,%.2f", col.R, col.G, col.B) or "-"
                        table.insert(lines, string.format("- %s (%s) Vis=%s Rot=%.1f Col=%s Sz=%.0fx%.0f",
                            d.Name, d.ClassName, tostring(d.Visible), d.Rotation, colStr, d.AbsoluteSize.X, d.AbsoluteSize.Y))
                    end
                end
            end
            for _, g in ipairs(pg:GetChildren()) do
                if g:IsA("ScreenGui") and string.find(string.lower(g.Name or ""), "mob", 1, true) then
                    local ctrl = g:FindFirstChild("Controls") or g
                    table.insert(lines, "\n[" .. g.Name .. "]")
                    for _, d in ipairs(ctrl:GetChildren()) do
                        table.insert(lines, string.format("- %s (%s) Vis=%s", d.Name, d.ClassName, tostring(d:IsA("GuiObject") and d.Visible or true)))
                    end
                end
            end
        end

        -- 5. Struktur anak langsung Workspace.Map (untuk cek folder Gen/Window/Hook/Gate)
        local mapF = workspace:FindFirstChild("Map") or workspace:FindFirstChild("map")
        if mapF then
            local mNames = {}
            for _, ch in ipairs(mapF:GetChildren()) do
                table.insert(mNames, ch.Name .. "(" .. ch.ClassName .. ")")
                if #mNames >= 25 then break end
            end
            table.insert(lines, "\n[Workspace.Map]: " .. table.concat(mNames, ", "))
        end

        local report = table.concat(lines, "\n")
        local ok = VD.CopyToClipboard(report)
        if ok then
            VD.SetStatus("Scan disalin ke clipboard! (" .. tostring(#lines) .. " baris)", COLORS.ACCENT_TEXT)
        else
            VD.SetStatus("Clipboard tidak didukung executor", COLORS.DANGER_TEXT)
        end
        return ok
    end
end
-- // 6. FLOATING HUD MODERN (DELTA MOBILE & PC), BUBBLE MINIMIZE, TABS, HOTKEYS & CLEANUP //
do
    local ScreenGui = Instance.new("ScreenGui")
    ScreenGui.Name = GUI_NAME
    ScreenGui.ResetOnSpawn = false
    ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    ScreenGui.DisplayOrder = 999
    ScreenGui.Parent = GuiParent
    VD.UI.ScreenGui = ScreenGui

    local WINDOW_HEIGHT = 278
    local MainFrame = Instance.new("Frame")
    MainFrame.Name = "MainFrame"
    MainFrame.Size = UDim2.new(0, CONFIG.WINDOW_WIDTH, 0, WINDOW_HEIGHT)
    MainFrame.Position = UDim2.new(0.5, -math.floor(CONFIG.WINDOW_WIDTH / 2), 0, 12)
    MainFrame.BackgroundColor3 = COLORS.BG_MAIN
    MainFrame.BackgroundTransparency = 0.1
    MainFrame.BorderSizePixel = 0
    MainFrame.ClipsDescendants = true
    MainFrame.ZIndex = 10
    MainFrame.Parent = ScreenGui
    VD.UI.MainFrame = MainFrame

    local mainCorner = Instance.new("UICorner")
    mainCorner.CornerRadius = UDim.new(0, 10)
    mainCorner.Parent = MainFrame

    local mainStroke = Instance.new("UIStroke")
    mainStroke.Color = COLORS.BORDER
    mainStroke.Thickness = 1.2
    mainStroke.Transparency = 0.2
    mainStroke.Parent = MainFrame

    local mainScale = Instance.new("UIScale")
    mainScale.Scale = tonumber(CONFIG.UI_SCALE) or 1.0
    mainScale.Parent = MainFrame

    local topAccent = Instance.new("Frame")
    topAccent.Size = UDim2.new(1, 0, 0, 2)
    topAccent.BackgroundColor3 = COLORS.DANGER
    topAccent.BorderSizePixel = 0
    topAccent.ZIndex = 12
    topAccent.Parent = MainFrame

    -- // 6A. HEADER BAR //
    local Header = Instance.new("Frame")
    Header.Name = "Header"
    Header.Size = UDim2.new(1, 0, 0, CONFIG.HEADER_HEIGHT)
    Header.BackgroundColor3 = COLORS.BG_HEADER
    Header.BorderSizePixel = 0
    Header.Active = true
    Header.ZIndex = 11
    Header.Parent = MainFrame

    local dot = Instance.new("Frame")
    dot.Size = UDim2.new(0, 7, 0, 7)
    dot.Position = UDim2.new(0, 8, 0.5, -3)
    dot.BackgroundColor3 = COLORS.ACCENT
    dot.BorderSizePixel = 0
    dot.ZIndex = 12
    dot.Parent = Header
    local dotC = Instance.new("UICorner")
    dotC.CornerRadius = UDim.new(1, 0)
    dotC.Parent = dot

    local titleLbl = Instance.new("TextLabel")
    titleLbl.Size = UDim2.new(1, -130, 1, 0)
    titleLbl.Position = UDim2.new(0, 20, 0, 0)
    titleLbl.BackgroundTransparency = 1
    titleLbl.Font = Enum.Font.GothamBold
    titleLbl.Text = "Violence District Pro • Mobile"
    titleLbl.TextColor3 = COLORS.TEXT_PRIMARY
    titleLbl.TextSize = 10
    titleLbl.TextXAlignment = Enum.TextXAlignment.Left
    titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
    titleLbl.ZIndex = 12
    titleLbl.Parent = Header

    local function MakeHdrBtn(txt, w, rx, bg, fg)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(0, w, 0, 18)
        b.Position = UDim2.new(1, rx, 0.5, -9)
        b.BackgroundColor3 = bg
        b.BorderSizePixel = 0
        b.AutoButtonColor = false
        b.Font = Enum.Font.GothamBold
        b.Text = txt
        b.TextColor3 = fg
        b.TextSize = 8
        b.ZIndex = 12
        b.Parent = Header
        local c = Instance.new("UICorner")
        c.CornerRadius = UDim.new(0, 5)
        c.Parent = b
        return b
    end

    local roleBtn = MakeHdrBtn("AUTO", 44, -92, COLORS.PURPLE_BG, COLORS.PURPLE)
    local minBtn = MakeHdrBtn("_", 20, -45, COLORS.BG_SURFACE, COLORS.TEXT_MUTED)
    local closeBtn = MakeHdrBtn("X", 20, -23, COLORS.DANGER_BG, COLORS.DANGER_TEXT)

    -- // 6B. RADAR KILLER / MYERS STATUS STRIP //
    local radarBar = Instance.new("Frame")
    radarBar.Size = UDim2.new(1, -12, 0, 20)
    radarBar.Position = UDim2.new(0, 6, 0, CONFIG.HEADER_HEIGHT + 4)
    radarBar.BackgroundColor3 = COLORS.BG_SURFACE
    radarBar.BorderSizePixel = 0
    radarBar.ZIndex = 11
    radarBar.Parent = MainFrame
    local rCorner = Instance.new("UICorner")
    rCorner.CornerRadius = UDim.new(0, 6)
    rCorner.Parent = radarBar

    local radarLbl = Instance.new("TextLabel")
    radarLbl.Size = UDim2.new(1, -10, 1, 0)
    radarLbl.Position = UDim2.new(0, 6, 0, 0)
    radarLbl.BackgroundTransparency = 1
    radarLbl.Font = Enum.Font.GothamBold
    radarLbl.Text = "RADAR: Menunggu match..."
    radarLbl.TextColor3 = COLORS.TEXT_MUTED
    radarLbl.TextSize = 9
    radarLbl.TextXAlignment = Enum.TextXAlignment.Left
    radarLbl.TextTruncate = Enum.TextTruncate.AtEnd
    radarLbl.ZIndex = 12
    radarLbl.Parent = radarBar
    VD.UI.RadarBar = radarBar
    VD.UI.RadarLabel = radarLbl

    -- // 6C. TAB BAR (SURV | MYERS | ESP | CFG) //
    local tabBar = Instance.new("Frame")
    tabBar.Size = UDim2.new(1, -12, 0, 22)
    tabBar.Position = UDim2.new(0, 6, 0, CONFIG.HEADER_HEIGHT + 28)
    tabBar.BackgroundTransparency = 1
    tabBar.ZIndex = 11
    tabBar.Parent = MainFrame

    local tabLayout = Instance.new("UIListLayout")
    tabLayout.FillDirection = Enum.FillDirection.Horizontal
    tabLayout.Padding = UDim.new(0, 4)
    tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
    tabLayout.Parent = tabBar

    local tabDefs = {
        { id = "SURV",  label = "SURVIVOR", color = COLORS.ACCENT, bg = COLORS.ACCENT_DARK, fg = COLORS.ACCENT_TEXT },
        { id = "MYERS", label = "MYERS",    color = COLORS.PURPLE, bg = COLORS.PURPLE_BG,   fg = COLORS.PURPLE },
        { id = "ESP",   label = "VISUAL",   color = COLORS.CYAN,   bg = COLORS.CYAN_BG,     fg = COLORS.CYAN },
        { id = "CFG",   label = "CONFIG",   color = COLORS.WARN,   bg = COLORS.WARN_BG,     fg = COLORS.WARN_TEXT },
    }
    local tabButtons = {}
    local tabPages = {}

    -- // 6D. CONTENT AREA (SCROLLABLE PER TAB) //
    local contentHost = Instance.new("Frame")
    contentHost.Size = UDim2.new(1, -12, 1, -(CONFIG.HEADER_HEIGHT + 78))
    contentHost.Position = UDim2.new(0, 6, 0, CONFIG.HEADER_HEIGHT + 54)
    contentHost.BackgroundTransparency = 1
    contentHost.ZIndex = 11
    contentHost.Parent = MainFrame

    for idx, def in ipairs(tabDefs) do
        local tb = Instance.new("TextButton")
        tb.Size = UDim2.new(0.25, -3, 1, 0)
        tb.LayoutOrder = idx
        tb.BackgroundColor3 = COLORS.BG_SURFACE
        tb.BorderSizePixel = 0
        tb.AutoButtonColor = false
        tb.Font = Enum.Font.GothamBold
        tb.Text = def.label
        tb.TextColor3 = COLORS.TEXT_MUTED
        tb.TextSize = 8
        tb.ZIndex = 12
        tb.Parent = tabBar
        local tc = Instance.new("UICorner")
        tc.CornerRadius = UDim.new(0, 5)
        tc.Parent = tb

        local page = Instance.new("ScrollingFrame")
        page.Name = "Page_" .. def.id
        page.Size = UDim2.new(1, 0, 1, 0)
        page.BackgroundTransparency = 1
        page.BorderSizePixel = 0
        page.ScrollBarThickness = 3
        page.ScrollBarImageColor3 = COLORS.BORDER
        page.CanvasSize = UDim2.new(0, 0, 0, 0)
        page.AutomaticCanvasSize = Enum.AutomaticSize.Y
        page.Visible = (def.id == VD.ActiveTab)
        page.ZIndex = 11
        page.Parent = contentHost

        local pl = Instance.new("UIListLayout")
        pl.Padding = UDim.new(0, 4)
        pl.SortOrder = Enum.SortOrder.LayoutOrder
        pl.Parent = page

        tabButtons[def.id] = { btn = tb, def = def }
        tabPages[def.id] = page
    end

    local function SelectTab(tabId)
        VD.ActiveTab = tabId
        for id, item in pairs(tabButtons) do
            local active = (id == tabId)
            item.btn.BackgroundColor3 = active and item.def.bg or COLORS.BG_SURFACE
            item.btn.TextColor3 = active and item.def.fg or COLORS.TEXT_MUTED
            tabPages[id].Visible = active
            if active then
                topAccent.BackgroundColor3 = item.def.color
            end
        end
    end

    for id, item in pairs(tabButtons) do
        VD.Track(item.btn.MouseButton1Click:Connect(function()
            SelectTab(id)
        end))
    end

    -- Helper baris pengaturan
    local function CycleChoice(cur, choices)
        for i, v in ipairs(choices) do
            if typeof(v) == "number" and typeof(cur) == "number" then
                if math.abs(v - cur) < 0.001 then
                    return choices[(i % #choices) + 1]
                end
            elseif v == cur then
                return choices[(i % #choices) + 1]
            end
        end
        return choices[1]
    end

    local function AddRow(tabId, order, labelText, onClick, getDisplay)
        local page = tabPages[tabId]
        local row = Instance.new("Frame")
        row.Size = UDim2.new(1, -4, 0, 23)
        row.BackgroundColor3 = COLORS.BG_SURFACE
        row.BorderSizePixel = 0
        row.LayoutOrder = order
        row.ZIndex = 12
        row.Parent = page
        local rc = Instance.new("UICorner")
        rc.CornerRadius = UDim.new(0, 5)
        rc.Parent = row

        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, -92, 1, 0)
        lbl.Position = UDim2.new(0, 7, 0, 0)
        lbl.BackgroundTransparency = 1
        lbl.Font = Enum.Font.GothamMedium
        lbl.Text = labelText
        lbl.TextColor3 = COLORS.TEXT_PRIMARY
        lbl.TextSize = 9
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.TextTruncate = Enum.TextTruncate.AtEnd
        lbl.ZIndex = 13
        lbl.Parent = row

        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(0, 78, 0, 17)
        btn.Position = UDim2.new(1, -82, 0.5, -8)
        btn.BackgroundColor3 = COLORS.ACCENT_DARK
        btn.BorderSizePixel = 0
        btn.AutoButtonColor = false
        btn.Font = Enum.Font.GothamBold
        btn.Text = ""
        btn.TextColor3 = COLORS.ACCENT_TEXT
        btn.TextSize = 8
        btn.ZIndex = 13
        btn.Parent = row
        local bc = Instance.new("UICorner")
        bc.CornerRadius = UDim.new(0, 4)
        bc.Parent = btn

        local function refresh()
            local txt, state = getDisplay()
            btn.Text = txt
            if state == true then
                btn.BackgroundColor3 = COLORS.ACCENT_DARK
                btn.TextColor3 = COLORS.ACCENT_TEXT
            elseif state == false then
                btn.BackgroundColor3 = COLORS.DANGER_BG
                btn.TextColor3 = COLORS.DANGER_TEXT
            else
                btn.BackgroundColor3 = COLORS.CYAN_BG
                btn.TextColor3 = COLORS.CYAN
            end
        end

        table.insert(VD.UI.RefreshCallbacks, refresh)
        VD.Track(btn.MouseButton1Click:Connect(function()
            onClick()
            VD.Cfg.Save()
            for _, fn in ipairs(VD.UI.RefreshCallbacks) do
                pcall(fn)
            end
        end))
        refresh()
    end

    local function AddActionButton(tabId, order, text, bg, fg, onClick)
        local page = tabPages[tabId]
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(1, -4, 0, 24)
        b.LayoutOrder = order
        b.BackgroundColor3 = bg
        b.BorderSizePixel = 0
        b.AutoButtonColor = false
        b.Font = Enum.Font.GothamBold
        b.Text = text
        b.TextColor3 = fg
        b.TextSize = 9
        b.ZIndex = 12
        b.Parent = page
        local bc = Instance.new("UICorner")
        bc.CornerRadius = UDim.new(0, 6)
        bc.Parent = b
        VD.Track(b.MouseButton1Click:Connect(onClick))
        return b
    end

    -- // 6E. ISI TAB SURVIVOR //
    AddRow("SURV", 1, "Auto Skill Check (Warna Putih)", function()
        CONFIG.AUTO_SKILLCHECK = not CONFIG.AUTO_SKILLCHECK
    end, function()
        return CONFIG.AUTO_SKILLCHECK and "AKTIF" or "MATI", CONFIG.AUTO_SKILLCHECK
    end)

    AddRow("SURV", 2, "Wajib Zona Putih (Great Only)", function()
        CONFIG.SKILLCHECK_WHITE_ONLY = not CONFIG.SKILLCHECK_WHITE_ONLY
    end, function()
        return CONFIG.SKILLCHECK_WHITE_ONLY and "PUTIH" or "SEMUA", CONFIG.SKILLCHECK_WHITE_ONLY
    end)

    AddRow("SURV", 3, "Kompensasi Ping Skill Check", function()
        CONFIG.SKILLCHECK_LEAD_DEG = CycleChoice(CONFIG.SKILLCHECK_LEAD_DEG, { 3.5, 5.5, 7.5, 9.5 })
    end, function()
        return tostring(CONFIG.SKILLCHECK_LEAD_DEG) .. " deg", nil
    end)

    AddRow("SURV", 4, "Offset Sudut Zona Putih", function()
        CONFIG.SKILLCHECK_OFFSET_DEG = CycleChoice(CONFIG.SKILLCHECK_OFFSET_DEG or 104, { 104, 108, 112, 116, 0, 96, 100 })
    end, function()
        return tostring(CONFIG.SKILLCHECK_OFFSET_DEG or 104) .. " deg", nil
    end)

    AddRow("SURV", 5, "Anti-Slow Vault (Jendela/Pallet)", function()
        CONFIG.ANTI_SLOW_VAULT = not CONFIG.ANTI_SLOW_VAULT
    end, function()
        return CONFIG.ANTI_SLOW_VAULT and "AKTIF" or "MATI", CONFIG.ANTI_SLOW_VAULT
    end)

    AddRow("SURV", 6, "Kecepatan Animasi Vault", function()
        CONFIG.VAULT_SPEED_MULT = CycleChoice(CONFIG.VAULT_SPEED_MULT, { 1.5, 1.85, 2.2, 2.6 })
    end, function()
        return tostring(CONFIG.VAULT_SPEED_MULT) .. "x", nil
    end)

    AddRow("SURV", 7, "Auto Parry Dagger (Saat Dipukul)", function()
        CONFIG.AUTO_PARRY_DAGGER = not CONFIG.AUTO_PARRY_DAGGER
    end, function()
        return CONFIG.AUTO_PARRY_DAGGER and "AKTIF" or "MATI", CONFIG.AUTO_PARRY_DAGGER
    end)

    AddRow("SURV", 8, "Jarak Deteksi Ayunan Killer", function()
        CONFIG.PARRY_RANGE = CycleChoice(CONFIG.PARRY_RANGE, { 7.5, 8.5, 9.5, 11.0 })
    end, function()
        return tostring(CONFIG.PARRY_RANGE) .. " stud", nil
    end)

    AddRow("SURV", 9, "Auto-Equip Dagger dari Tas", function()
        CONFIG.PARRY_AUTO_EQUIP = not CONFIG.PARRY_AUTO_EQUIP
    end, function()
        return CONFIG.PARRY_AUTO_EQUIP and "AKTIF" or "MATI", CONFIG.PARRY_AUTO_EQUIP
    end)

    AddActionButton("SURV", 10, "TEST PARRY DAGGER (Cek Tombol Item)", COLORS.WARN_BG, COLORS.WARN_TEXT, function()
        if VD.Actions.TestParryDagger then
            VD.Actions.TestParryDagger()
        end
    end)

    -- // 6F. ISI TAB MYERS (KHUSUS KILLER MYERS) //
    AddRow("MYERS", 1, "Mode Peran (AUTO / SURV / MYERS)", function()
        CONFIG.ROLE_MODE = CycleChoice(CONFIG.ROLE_MODE, { "AUTO", "SURV", "MYERS" })
    end, function()
        return CONFIG.ROLE_MODE, nil
    end)

    AddRow("MYERS", 2, "ESP Survivor + LOS Stalk OK", function()
        CONFIG.MYERS_STALK_LOS = not CONFIG.MYERS_STALK_LOS
    end, function()
        return CONFIG.MYERS_STALK_LOS and "AKTIF" or "MATI", CONFIG.MYERS_STALK_LOS
    end)

    AddRow("MYERS", 3, "Auto-Stalk Assist (Saat LOS Jelas)", function()
        CONFIG.MYERS_AUTO_STALK = not CONFIG.MYERS_AUTO_STALK
    end, function()
        return CONFIG.MYERS_AUTO_STALK and "AKTIF" or "MATI", CONFIG.MYERS_AUTO_STALK
    end)

    AddRow("MYERS", 4, "Anti-Blind / Redam Silau Flash", function()
        CONFIG.MYERS_NO_BLIND = not CONFIG.MYERS_NO_BLIND
    end, function()
        return CONFIG.MYERS_NO_BLIND and "AKTIF" or "MATI", CONFIG.MYERS_NO_BLIND
    end)

    AddRow("MYERS", 5, "ESP Generator (Patroli Progres)", function()
        CONFIG.ESP_GENERATOR = not CONFIG.ESP_GENERATOR
    end, function()
        return CONFIG.ESP_GENERATOR and "AKTIF" or "MATI", CONFIG.ESP_GENERATOR
    end)

    AddRow("MYERS", 6, "ESP Hook (Gantung Survivor)", function()
        CONFIG.ESP_HOOK = not CONFIG.ESP_HOOK
    end, function()
        return CONFIG.ESP_HOOK and "AKTIF" or "MATI", CONFIG.ESP_HOOK
    end)

    -- // 6G. ISI TAB VISUAL / ESP //
    AddRow("ESP", 1, "Master ESP (Semua Highlight)", function()
        CONFIG.ESP_ENABLED = not CONFIG.ESP_ENABLED
        if not CONFIG.ESP_ENABLED then VD.ESP.ClearAll() end
    end, function()
        return CONFIG.ESP_ENABLED and "AKTIF" or "MATI", CONFIG.ESP_ENABLED
    end)

    AddRow("ESP", 2, "ESP Killer / Myers", function()
        CONFIG.ESP_KILLER = not CONFIG.ESP_KILLER
    end, function()
        return CONFIG.ESP_KILLER and "AKTIF" or "MATI", CONFIG.ESP_KILLER
    end)

    AddRow("ESP", 3, "ESP Survivor (+HP%)", function()
        CONFIG.ESP_SURVIVOR = not CONFIG.ESP_SURVIVOR
    end, function()
        return CONFIG.ESP_SURVIVOR and "AKTIF" or "MATI", CONFIG.ESP_SURVIVOR
    end)

    AddRow("ESP", 4, "ESP Generator (+Progres%)", function()
        CONFIG.ESP_GENERATOR = not CONFIG.ESP_GENERATOR
    end, function()
        return CONFIG.ESP_GENERATOR and "AKTIF" or "MATI", CONFIG.ESP_GENERATOR
    end)

    AddRow("ESP", 5, "ESP Pallet (Looping)", function()
        CONFIG.ESP_PALLET = not CONFIG.ESP_PALLET
    end, function()
        return CONFIG.ESP_PALLET and "AKTIF" or "MATI", CONFIG.ESP_PALLET
    end)

    AddRow("ESP", 6, "ESP Window / Jendela", function()
        CONFIG.ESP_WINDOW = not CONFIG.ESP_WINDOW
    end, function()
        return CONFIG.ESP_WINDOW and "AKTIF" or "MATI", CONFIG.ESP_WINDOW
    end)

    AddRow("ESP", 7, "ESP Hook & Exit Gate", function()
        local nextVal = not (CONFIG.ESP_HOOK and CONFIG.ESP_GATE)
        CONFIG.ESP_HOOK = nextVal
        CONFIG.ESP_GATE = nextVal
    end, function()
        local on = CONFIG.ESP_HOOK or CONFIG.ESP_GATE
        return on and "AKTIF" or "MATI", on
    end)

    AddRow("ESP", 8, "Tampilkan Nama / Teks ESP", function()
        CONFIG.ESP_SHOW_LABELS = not CONFIG.ESP_SHOW_LABELS
        for _, entry in pairs(VD.ESP.Entries) do
            if entry.bb and entry.bb.Parent then
                entry.bb.Enabled = CONFIG.ESP_SHOW_LABELS
            end
        end
    end, function()
        return CONFIG.ESP_SHOW_LABELS and "AKTIF" or "MATI", CONFIG.ESP_SHOW_LABELS
    end)

    AddRow("ESP", 9, "Fullbright / Hapus Kabut (No Fog)", function()
        CONFIG.FULLBRIGHT = not CONFIG.FULLBRIGHT
        VD.ApplyFullbright(CONFIG.FULLBRIGHT)
    end, function()
        return CONFIG.FULLBRIGHT and "AKTIF" or "MATI", CONFIG.FULLBRIGHT
    end)

    AddRow("ESP", 10, "Radar Jarak Killer di HUD", function()
        CONFIG.KILLER_RADAR = not CONFIG.KILLER_RADAR
    end, function()
        return CONFIG.KILLER_RADAR and "AKTIF" or "MATI", CONFIG.KILLER_RADAR
    end)

    AddRow("ESP", 11, "Jarak Maksimal ESP", function()
        CONFIG.ESP_MAX_DIST = CycleChoice(CONFIG.ESP_MAX_DIST, { 160, 260, 400 })
    end, function()
        return tostring(CONFIG.ESP_MAX_DIST) .. "m", nil
    end)

    AddActionButton("ESP", 12, "REFRESH SCAN ESP MAP", COLORS.CYAN_BG, COLORS.CYAN, function()
        VD.ESP.LastWorldScan = 0
        VD.ESP.ClearAll()
        VD.SetStatus("ESP di-refresh (" .. tostring(#VD.ESP.WorldObjects) .. " objek map)", COLORS.CYAN)
    end)

    -- // 6H. FLOATING BUBBLE, UI SCALE & SIMPAN POSISI //
    local bubble = Instance.new("TextButton")
    bubble.Name = "VD_Bubble"
    bubble.Size = UDim2.new(0, 82, 0, 26)
    bubble.Position = UDim2.new(0, 12, 0, 12)
    bubble.BackgroundColor3 = COLORS.BG_HEADER
    bubble.BackgroundTransparency = 0.08
    bubble.BorderSizePixel = 0
    bubble.AutoButtonColor = false
    bubble.Text = ""
    bubble.Visible = false
    bubble.ZIndex = 15
    bubble.Parent = ScreenGui
    VD.UI.Bubble = bubble

    local bCorner = Instance.new("UICorner")
    bCorner.CornerRadius = UDim.new(1, 0)
    bCorner.Parent = bubble

    local bStroke = Instance.new("UIStroke")
    bStroke.Color = COLORS.DANGER
    bStroke.Thickness = 1.4
    bStroke.Parent = bubble

    local bScale = Instance.new("UIScale")
    bScale.Scale = tonumber(CONFIG.UI_SCALE) or 1.0
    bScale.Parent = bubble

    local bLbl = Instance.new("TextLabel")
    bLbl.Size = UDim2.new(1, -10, 1, 0)
    bLbl.Position = UDim2.new(0, 5, 0, 0)
    bLbl.BackgroundTransparency = 1
    bLbl.Font = Enum.Font.GothamBold
    bLbl.Text = "VD • SURV"
    bLbl.TextColor3 = COLORS.TEXT_PRIMARY
    bLbl.TextSize = 9
    bLbl.ZIndex = 16
    bLbl.Parent = bubble

    local function ClampToViewport(x, y, w, h)
        local cam = workspace.CurrentCamera
        local vp = (cam and cam.ViewportSize) or Vector2.new(1280, 720)
        return math.clamp(math.floor(x + 0.5), 4, math.max(8, vp.X - math.min(w, vp.X - 16) - 4)),
            math.clamp(math.floor(y + 0.5), 4, math.max(8, vp.Y - math.min(h, vp.Y - 16) - 4))
    end

    local function RefreshRoleAndBubble()
        local r = CONFIG.ROLE_MODE
        roleBtn.Text = r
        if r == "MYERS" then
            roleBtn.BackgroundColor3 = COLORS.PURPLE_BG
            roleBtn.TextColor3 = COLORS.PURPLE
            bLbl.Text = "VD • MYERS"
            bStroke.Color = COLORS.PURPLE
        elseif r == "SURV" then
            roleBtn.BackgroundColor3 = COLORS.ACCENT_DARK
            roleBtn.TextColor3 = COLORS.ACCENT_TEXT
            bLbl.Text = "VD • SURV"
            bStroke.Color = COLORS.ACCENT
        else
            roleBtn.BackgroundColor3 = COLORS.CYAN_BG
            roleBtn.TextColor3 = COLORS.CYAN
            bLbl.Text = "VD • " .. VD.GetEffectiveRole()
            bStroke.Color = COLORS.DANGER
        end
    end
    table.insert(VD.UI.RefreshCallbacks, RefreshRoleAndBubble)

    local function ApplyUiScale(sc)
        sc = math.clamp(tonumber(sc) or 1.0, 0.75, 1.3)
        CONFIG.UI_SCALE = sc
        mainScale.Scale = sc
        bScale.Scale = sc
    end

    local function RestoreHudPos()
        local sc = tonumber(CONFIG.UI_SCALE) or 1.0
        if (CONFIG.HUD_POS_X or -1) >= 0 and (CONFIG.HUD_POS_Y or -1) >= 0 then
            local cx, cy = ClampToViewport(CONFIG.HUD_POS_X, CONFIG.HUD_POS_Y, CONFIG.WINDOW_WIDTH * sc, WINDOW_HEIGHT * sc)
            MainFrame.Position = UDim2.new(0, cx, 0, cy)
        else
            MainFrame.Position = UDim2.new(0.5, -math.floor((CONFIG.WINDOW_WIDTH * sc) / 2), 0, 12)
        end
    end

    local function SetMinimized(mini)
        if VD.Destroyed then return end
        VD.UI.Minimized = (mini == true)
        if VD.UI.Minimized then
            local mp = MainFrame.AbsolutePosition
            local sc = tonumber(CONFIG.UI_SCALE) or 1.0
            local bx, by = ClampToViewport(mp.X, mp.Y, 82 * sc, 26 * sc)
            bubble.Position = UDim2.new(0, bx, 0, by)
            RefreshRoleAndBubble()
            MainFrame.Visible = false
            bubble.Visible = true
        else
            bubble.Visible = false
            MainFrame.Visible = true
        end
    end

    -- // 6I. ISI TAB CONFIG //
    AddRow("CFG", 1, "Skala HUD (UI Scale)", function()
        CONFIG.UI_SCALE = CycleChoice(CONFIG.UI_SCALE or 1.0, { 0.85, 1.0, 1.15 })
        ApplyUiScale(CONFIG.UI_SCALE)
    end, function()
        return tostring(math.floor(((tonumber(CONFIG.UI_SCALE) or 1.0) * 100) + 0.5)) .. "%", nil
    end)

    AddRow("CFG", 2, "Shortcut PC (F1-F4, F6=Mini)", function()
        CONFIG.PC_HOTKEYS = not CONFIG.PC_HOTKEYS
    end, function()
        return CONFIG.PC_HOTKEYS and "AKTIF" or "MATI", CONFIG.PC_HOTKEYS
    end)

    AddActionButton("CFG", 3, "SCAN GAME & UI (Copy ke Clipboard)", COLORS.CYAN_BG, COLORS.CYAN, function()
        VD.Actions.RunLiveScanner()
    end)

    AddActionButton("CFG", 4, "Reset Semua Pengaturan ke Default", COLORS.DANGER_BG, COLORS.DANGER_TEXT, function()
        VD.Cfg.ResetDefaults()
        ApplyUiScale(CONFIG.UI_SCALE)
        RestoreHudPos()
        VD.ApplyFullbright(CONFIG.FULLBRIGHT)
        for _, fn in ipairs(VD.UI.RefreshCallbacks) do pcall(fn) end
        VD.SetStatus("Pengaturan direset ke default!", COLORS.WARN_TEXT)
    end)

    -- // 6J. FOOTER STATUS //
    local footer = Instance.new("Frame")
    footer.Size = UDim2.new(1, 0, 0, 20)
    footer.Position = UDim2.new(0, 0, 1, -20)
    footer.BackgroundColor3 = COLORS.BG_HEADER
    footer.BorderSizePixel = 0
    footer.ZIndex = 11
    footer.Parent = MainFrame

    local statusLbl = Instance.new("TextLabel")
    statusLbl.Size = UDim2.new(1, -14, 1, 0)
    statusLbl.Position = UDim2.new(0, 7, 0, 0)
    statusLbl.BackgroundTransparency = 1
    statusLbl.Font = Enum.Font.GothamMedium
    statusLbl.Text = VD.LastStatus
    statusLbl.TextColor3 = COLORS.ACCENT_TEXT
    statusLbl.TextSize = 9
    statusLbl.TextXAlignment = Enum.TextXAlignment.Left
    statusLbl.TextTruncate = Enum.TextTruncate.AtEnd
    statusLbl.ZIndex = 12
    statusLbl.Parent = footer
    VD.UI.StatusLabel = statusLbl

    -- // 6K. DRAG HEADER & DRAG/TAP BUBBLE (PC + MOBILE TOUCH) //
    local dragging, dragInput, dragStart, startPos = false, nil, nil, nil
    VD.Track(Header.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = MainFrame.Position
        end
    end))
    VD.Track(Header.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end))
    VD.Track(UserInputService.InputChanged:Connect(function(input)
        if dragging and input == dragInput then
            local delta = input.Position - dragStart
            MainFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end))
    VD.Track(UserInputService.InputEnded:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
            dragging = false
            local mp = MainFrame.AbsolutePosition
            CONFIG.HUD_POS_X = math.floor(mp.X + 0.5)
            CONFIG.HUD_POS_Y = math.floor(mp.Y + 0.5)
            VD.Cfg.Save()
        end
    end))

    local bDrag, bMoved, bInput, bStart, bPos = false, false, nil, nil, nil
    VD.Track(bubble.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            bDrag = true
            bMoved = false
            bStart = input.Position
            bPos = bubble.Position
        end
    end))
    VD.Track(bubble.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            bInput = input
        end
    end))
    VD.Track(UserInputService.InputChanged:Connect(function(input)
        if bDrag and input == bInput then
            local d = input.Position - bStart
            if d.Magnitude >= 8 then bMoved = true end
            if bMoved then
                local sc = tonumber(CONFIG.UI_SCALE) or 1.0
                local nx, ny = ClampToViewport(bPos.X.Offset + d.X, bPos.Y.Offset + d.Y, 82 * sc, 26 * sc)
                bubble.Position = UDim2.new(0, nx, 0, ny)
            end
        end
    end))
    VD.Track(UserInputService.InputEnded:Connect(function(input)
        if bDrag and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
            bDrag = false
            if not bMoved then
                SetMinimized(false)
            end
        end
    end))

    -- // 6L. TOMBOL HEADER, SHORTCUT PC & CLEANUP GLOBAL //
    VD.Track(roleBtn.MouseButton1Click:Connect(function()
        CONFIG.ROLE_MODE = CycleChoice(CONFIG.ROLE_MODE, { "AUTO", "SURV", "MYERS" })
        VD.Cfg.Save()
        for _, fn in ipairs(VD.UI.RefreshCallbacks) do pcall(fn) end
        if CONFIG.ROLE_MODE == "MYERS" then
            SelectTab("MYERS")
        elseif CONFIG.ROLE_MODE == "SURV" then
            SelectTab("SURV")
        end
    end))

    VD.Track(minBtn.MouseButton1Click:Connect(function()
        SetMinimized(true)
    end))

    local function Cleanup()
        if VD.Destroyed then return end
        VD.Destroyed = true
        pcall(VD.ApplyFullbright, false)
        pcall(VD.ESP.ClearAll)
        if VD.ESP.Folder and VD.ESP.Folder.Parent then
            pcall(function() VD.ESP.Folder:Destroy() end)
        end
        for _, conn in ipairs(VD.Connections) do
            if conn and conn.Connected then
                pcall(function() conn:Disconnect() end)
            end
        end
        table.clear(VD.Connections)
        if ScreenGui and ScreenGui.Parent then
            pcall(function() ScreenGui:Destroy() end)
        end
        if _G.ViolenceDistrictCleanup == Cleanup then
            _G.ViolenceDistrictCleanup = nil
        end
    end
    _G.ViolenceDistrictCleanup = Cleanup

    VD.Track(closeBtn.MouseButton1Click:Connect(Cleanup))

    -- Shortcut Keyboard PC (bebas bentrok!)
    VD.Track(UserInputService.InputBegan:Connect(function(input, gameProcessed)
        if VD.Destroyed or not CONFIG.PC_HOTKEYS then return end
        if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
        if gameProcessed or UserInputService:GetFocusedTextBox() ~= nil then return end
        local kc = input.KeyCode
        if kc == Enum.KeyCode.F6 then
            SetMinimized(not VD.UI.Minimized)
        elseif kc == Enum.KeyCode.F1 then
            CONFIG.ESP_ENABLED = not CONFIG.ESP_ENABLED
            if not CONFIG.ESP_ENABLED then VD.ESP.ClearAll() end
            VD.Cfg.Save()
            for _, fn in ipairs(VD.UI.RefreshCallbacks) do pcall(fn) end
        elseif kc == Enum.KeyCode.F2 then
            CONFIG.AUTO_SKILLCHECK = not CONFIG.AUTO_SKILLCHECK
            VD.Cfg.Save()
            for _, fn in ipairs(VD.UI.RefreshCallbacks) do pcall(fn) end
        elseif kc == Enum.KeyCode.F3 then
            CONFIG.AUTO_PARRY_DAGGER = not CONFIG.AUTO_PARRY_DAGGER
            VD.Cfg.Save()
            for _, fn in ipairs(VD.UI.RefreshCallbacks) do pcall(fn) end
        elseif kc == Enum.KeyCode.F4 then
            CONFIG.FULLBRIGHT = not CONFIG.FULLBRIGHT
            VD.ApplyFullbright(CONFIG.FULLBRIGHT)
            VD.Cfg.Save()
            for _, fn in ipairs(VD.UI.RefreshCallbacks) do pcall(fn) end
        end
    end))

    -- // 7. INISIALISASI AWAL //
    ApplyUiScale(CONFIG.UI_SCALE)
    RestoreHudPos()
    SelectTab("SURV")
    RefreshRoleAndBubble()
    if CONFIG.FULLBRIGHT then
        VD.ApplyFullbright(true)
    end

    VD.StartEspLoop()
    VD.StartAutoSkillCheck()
    VD.StartAntiSlowVault()
    VD.StartAutoParryAndMyersHelper()
end