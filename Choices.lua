-- The player's choice of provider for an options page: what there is to choose from, and a ready-made
-- AceConfig select. The library's few texts are here in every language of the game, as CurseForge's
-- packager fills in no translations in a library that an addon embeds.

local lib = LibStub("LibGoThere-1.0") --[[@as LibGoThere]]
if not lib.pending then return end
lib.pending = nil

local AUTO = lib.AUTO

-- name and desc: the option's own. auto: the choice that leaves it to the library. waypoint, pinlink:
-- the providers that are no addon. notInstalled, switchedOff, notWorking: why an addon cannot be
-- chosen now, %s its name.
---@type table<string, LibGoThereWords>
local WORDS = {
    enUS = {
        name = "Route addon",
        desc = "What shows you the way. If you remove the addon you chose, the best of the others takes over until it is back.",
        auto = "The best one I have",
        waypoint = "The game's own map pin",
        pinlink = "A link in the chat",
        notInstalled = "%s (not installed)",
        switchedOff = "%s (switched off)",
        notWorking = "%s (not working)",
    },
    deDE = {
        name = "Routen-Addon",
        desc = "Was dir den Weg zeigt. Entfernst du das gewählte Addon, übernimmt das beste der anderen, bis es wieder da ist.",
        auto = "Das beste, das ich habe",
        waypoint = "Die Kartenmarkierung des Spiels",
        pinlink = "Ein Link im Chat",
        notInstalled = "%s (nicht installiert)",
        switchedOff = "%s (ausgeschaltet)",
        notWorking = "%s (funktioniert nicht)",
    },
    esES = {
        name = "Addon de rutas",
        desc = "Lo que te muestra el camino. Si quitas el addon elegido, el mejor de los demás lo sustituye hasta que vuelva.",
        auto = "El mejor que tengo",
        waypoint = "La marca del mapa del juego",
        pinlink = "Un enlace en el chat",
        notInstalled = "%s (no instalado)",
        switchedOff = "%s (desactivado)",
        notWorking = "%s (no funciona)",
    },
    frFR = {
        name = "Addon d'itinéraire",
        desc = "Ce qui vous montre le chemin. Si vous retirez l'addon choisi, le meilleur des autres le remplace jusqu'à son retour.",
        auto = "Le meilleur que j'ai",
        waypoint = "Le repère de carte du jeu",
        pinlink = "Un lien dans la discussion",
        notInstalled = "%s (non installé)",
        switchedOff = "%s (désactivé)",
        notWorking = "%s (ne fonctionne pas)",
    },
    itIT = {
        name = "Addon per i percorsi",
        desc = "Ciò che ti mostra la strada. Se togli l'addon scelto, lo sostituisce il migliore degli altri finché non torna.",
        auto = "Il migliore che ho",
        waypoint = "Il segnaposto della mappa del gioco",
        pinlink = "Un collegamento in chat",
        notInstalled = "%s (non installato)",
        switchedOff = "%s (disattivato)",
        notWorking = "%s (non funziona)",
    },
    koKR = {
        name = "길 안내 애드온",
        desc = "길을 안내할 애드온입니다. 선택한 애드온을 제거하면 다시 설치할 때까지 나머지 중 가장 좋은 것을 사용합니다.",
        auto = "가지고 있는 것 중 가장 좋은 것",
        waypoint = "게임 기본 지도 핀",
        pinlink = "대화창 링크",
        notInstalled = "%s (설치되지 않음)",
        switchedOff = "%s (꺼짐)",
        notWorking = "%s (작동하지 않음)",
    },
    ptBR = {
        name = "Addon de rotas",
        desc = "O que mostra o caminho. Se você remover o addon escolhido, o melhor dos outros assume até ele voltar.",
        auto = "O melhor que eu tenho",
        waypoint = "O marcador de mapa do jogo",
        pinlink = "Um link no bate-papo",
        notInstalled = "%s (não instalado)",
        switchedOff = "%s (desativado)",
        notWorking = "%s (não funciona)",
    },
    ruRU = {
        name = "Аддон маршрутов",
        desc = "Что показывает вам путь. Если удалить выбранный аддон, его заменит лучший из остальных, пока он не вернётся.",
        auto = "Лучший из имеющихся",
        waypoint = "Метка на карте самой игры",
        pinlink = "Ссылка в чате",
        notInstalled = "%s (не установлен)",
        switchedOff = "%s (выключен)",
        notWorking = "%s (не работает)",
    },
    zhCN = {
        name = "路线插件",
        desc = "由哪个插件为你指路。如果移除了所选插件，在它恢复之前将使用其余插件中最好的一个。",
        auto = "我拥有的最佳插件",
        waypoint = "游戏自带的地图标记",
        pinlink = "聊天中的链接",
        notInstalled = "%s（未安装）",
        switchedOff = "%s（已停用）",
        notWorking = "%s（无法使用）",
    },
    zhTW = {
        name = "路線插件",
        desc = "由哪個插件為你指路。如果移除了所選插件，在它恢復之前會改用其餘插件中最好的一個。",
        auto = "我擁有的最佳插件",
        waypoint = "遊戲內建的地圖標記",
        pinlink = "聊天中的連結",
        notInstalled = "%s（未安裝）",
        switchedOff = "%s（已停用）",
        notWorking = "%s（無法使用）",
    },
}
WORDS.esMX = WORDS.esES
local words = WORDS[GetLocale()] or WORDS.enUS

---What the built-in providers are called.
---@type table<string, string>
local NAMES = {
    [AUTO] = words.auto,
    spf = "Shortest Path Forever",
    pathlab = "PathLab",
    polestar = "Polestar",
    movefast = "Move Fast",
    waypointui = "Waypoint UI",
    carbonite = "Carbonite",
    tomtom = "TomTom",
    waypoint = words.waypoint,
    pinlink = words.pinlink,
}

local interface = select(4, GetBuildInfo())
local onForever = interface >= 16000 and interface < 17000
local onRetail = interface >= 100000

-- The addons that are not made for every client: whether there is one for this client. One that is
-- loaded is in the list whatever this says, as its author may have added the client since.
---@type table<string, boolean>
local MADE_FOR_CLIENT = {
    spf = onForever,
    pathlab = onForever,
    polestar = onForever,
    movefast = onForever,
    waypointui = onForever or onRetail,
}

---What an addon that cannot be chosen now is called: its name and why, in grey.
---@param info LibGoThereProviderInfo
---@param name string
---@return string
local function Greyed(info, name)
    local why = info.loaded and words.notWorking or info.installed and words.switchedOff or words.notInstalled
    return "|cff808080" .. why:format(name) .. "|r"
end

---What the player can choose from: the names by id, and the ids in order: automatic, what works now,
---best first, and then the addons for this client that they do not have or that are off, in grey.
---The third table has those last ones; Navigate passes over them.
---@return table<string, string> names
---@return string[] order
---@return table<string, true> missing
function lib:Choices()
    ---@type table<string, string>, string[], string[], table<string, true>
    local names, order, last, missing = { [AUTO] = words.auto }, { AUTO }, {}, {}
    for i, info in ipairs(self:Providers()) do
        local id = info.id
        local name = NAMES[id] or self.providers[i].name or info.addon or id
        if info.usable then
            names[id] = name
            order[#order + 1] = id
        elseif info.addon and (info.loaded or MADE_FOR_CLIENT[id] ~= false) then
            names[id] = Greyed(info, name)
            last[#last + 1] = id
            missing[id] = true
        end
    end
    for _, id in ipairs(last) do
        order[#order + 1] = id
    end
    return names, order, missing
end

---The choice as an AceConfig select, to put among an addon's options; add an order or a width to it.
---Prefer must have been called for the owner, as that is where it reads the choice.
---@param owner string
---@param Set fun(id: string) keeps the choice in the addon's own settings
---@return LibGoThereOption
function lib:Option(owner, Set)
    return {
        type = "select",
        name = words.name,
        desc = words.desc,
        values = function()
            return (self:Choices())
        end,
        sorting = function()
            local _, order = self:Choices()
            return order
        end,
        get = function()
            return self:Preferred(owner)
        end,
        ---@param _ table AceConfig's info
        ---@param id string
        set = function(_, id)
            local _, _, missing = self:Choices()
            if not missing[id] then Set(id) end
        end,
    }
end

--@debug@
-- Only in a copy straight from the repository: at login a chat line for each addon that is loaded
-- while MADE_FOR_CLIENT says there is none for this client, so the list can be brought up to date.
-- English only. The frame is kept, so a newer copy of the library takes over an older one's.
lib.devFrame = lib.devFrame or CreateFrame("Frame")
lib.devFrame:RegisterEvent("PLAYER_LOGIN")
lib.devFrame:SetScript("OnEvent", function()
    for _, info in ipairs(lib:Providers()) do
        if info.loaded and MADE_FOR_CLIENT[info.id] == false then
            DEFAULT_CHAT_FRAME:AddMessage(
                ("|cffff8800LibGoThere (dev):|r %s is loaded on interface %d, but Choices.lua says it is not made for this client. Update MADE_FOR_CLIENT and the README."):format(
                    NAMES[info.id],
                    interface
                )
            )
        end
    end
end)
--@end-debug@
