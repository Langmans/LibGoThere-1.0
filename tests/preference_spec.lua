-- The player's choice of provider, kept by the addon that embeds the library: Prefer, Choices and
-- the ready-made AceConfig option.

local WESTFALL, ELWYNN = 1436, 1429

describe("a preferred provider", function()
    local client, lib, choice

    ---A client whose owner "Kennel" prefers whatever `choice` holds.
    local function New(opts)
        client = NewClient(opts)
        lib = client.lib
        choice = nil
        lib:Prefer("Kennel", function()
            return choice
        end)
    end

    it("takes the target before better ones, for its owner only", function()
        New({ spf = true, pathlab = true, tomTom = true })
        choice = "tomtom"
        assert.are.equal("tomtom", lib:Navigate("Kennel", WESTFALL, 0.4, 0.6))
        assert.are.equal("spf", lib:Navigate("Other", WESTFALL, 0.4, 0.6))
        choice = "pathlab"
        assert.are.equal("pathlab", lib:Navigate("Kennel", WESTFALL, 0.4, 0.6), "asked for each time")
        assert.is_true(lib:Cancel("Kennel"))
        assert.are.equal(1, #client:called("pathlab.ClearGoal"))
    end)

    it("is the best one there is for nothing chosen, auto, or one the library does not know", function()
        New({ spf = true, tomTom = true })
        for _, none in ipairs({ "auto", "gone" }) do
            choice = none
            assert.are.equal("spf", lib:Navigate("Kennel", WESTFALL, 0.4, 0.6), none)
        end
        choice = nil
        assert.are.equal("spf", lib:Navigate("Kennel", WESTFALL, 0.4, 0.6))
    end)

    it("leaves the target to the rest, best first, when it is not there or does not take it", function()
        New({ polestar = true, tomTom = true })
        choice = "pathlab"
        assert.are.equal("polestar", lib:Navigate("Kennel", WESTFALL, 0.4, 0.6))
        New({ spf = true, pathlab = true, tomTom = true })
        choice = "pathlab"
        assert.are.equal("spf", lib:Navigate("Kennel", 9999, 0.4, 0.6), "PathLab has no data for the map")
        assert.are.equal(1, #client:called("pathlab.SetGoal"), "it is asked once")
    end)

    it("is asked for its travel times first, with the owner given", function()
        New({ spf = true, polestar = true })
        client.estimates[WESTFALL .. ":0.4:0.6"] = 95
        choice = "polestar"
        assert.are.same({ 95, "spf" }, { lib:TravelTime(WESTFALL, 0.4, 0.6) })
        assert.are.same({ 95, "polestar" }, { lib:TravelTime(WESTFALL, 0.4, 0.6, "Kennel") })
        local points = { { ELWYNN, 0.1, 0.1 }, { WESTFALL, 0.4, 0.6 } }
        assert.are.same({ 95, 2, "polestar" }, { lib:TravelTimeNearest(points, "Kennel") })
        client.calls = {}
        assert.are.same({ 2, 95 }, { lib:Nearest(points, "Kennel") })
        assert.are.same({ "polestar", 2 }, { lib:NavigateNearest("Kennel", points) })
        assert.are.same({}, client:called("spf.Estimate"))
    end)

    it("leaves travel times to the rest when it has none", function()
        New({ spf = true, pathlab = true })
        client.estimates[WESTFALL .. ":0.4:0.6"] = 95
        choice = "pathlab"
        assert.are.same({ 95, "spf" }, { lib:TravelTime(WESTFALL, 0.4, 0.6, "Kennel") })
    end)

    it("is the one Providers calls chosen, for its owner", function()
        New({ spf = true, tomTom = true })
        local function Chosen(owner)
            local found = {}
            for _, provider in ipairs(lib:Providers(owner)) do
                if provider.chosen then found[#found + 1] = provider.id end
            end
            return found
        end
        choice = "tomtom"
        assert.are.same({ "tomtom" }, Chosen("Kennel"))
        assert.are.same({ "spf" }, Chosen())
        choice = "pathlab"
        assert.are.same({ "spf" }, Chosen("Kennel"), "not there")
    end)

    describe("to choose from", function()
        it("are automatic, what the player has, best first, and then in grey what they do not", function()
            New({ pathlab = true, tomTom = true, installed = { "Polestar" } })
            local names, order, missing = lib:Choices()
            assert.are.same({
                "auto",
                "pathlab",
                "tomtom",
                "waypoint",
                "pinlink",
                "spf",
                "polestar",
                "movefast",
                "waypointui",
                "carbonite",
            }, order)
            assert.are.same({
                auto = "The best one I have",
                pathlab = "PathLab",
                tomtom = "TomTom",
                waypoint = "The game's own map pin",
                pinlink = "A link in the chat",
                spf = "|cff808080Shortest Path Forever (not installed)|r",
                polestar = "|cff808080Polestar (switched off)|r",
                movefast = "|cff808080Move Fast (not installed)|r",
                waypointui = "|cff808080Waypoint UI (not installed)|r",
                carbonite = "|cff808080Carbonite (not installed)|r",
            }, names)
            assert.are.same(
                { spf = true, polestar = true, movefast = true, waypointui = true, carbonite = true },
                missing
            )
        end)

        it("leave out addons there are none of for this client, and a game's pin it lacks", function()
            New({ interface = 11509, noWaypoint = true })
            local _, order = lib:Choices()
            assert.are.same({ "auto", "pinlink", "carbonite", "tomtom" }, order, "Classic Era")
            New({ interface = 120007 })
            _, order = lib:Choices()
            assert.are.same({ "auto", "waypoint", "pinlink", "waypointui", "carbonite", "tomtom" }, order, "retail")
            New({ interface = 11509, pathlab = true })
            local names = lib:Choices()
            assert.are.equal("PathLab", names.pathlab, "one that is loaded after all")
            _G.PathlabAPI = nil
            names = lib:Choices()
            assert.are.equal("|cff808080PathLab (not working)|r", names.pathlab, "loaded, but it does not answer")
        end)

        it("say of an addon that is loaded but does not answer that it is not working", function()
            New({ tomTom = true })
            _G.TomTom = {}
            assert.are.equal("|cff808080TomTom (not working)|r", (lib:Choices()).tomtom)
        end)

        it("name a provider another addon registers by its name, its addon or its id", function()
            New()
            local function Yes()
                return true
            end
            lib:RegisterProvider({ id = "a", name = "Router A", addon = "RA", order = 1, Usable = Yes, Navigate = Yes })
            lib:RegisterProvider({ id = "b", addon = "RouterB", order = 2, Usable = Yes, Navigate = Yes })
            lib:RegisterProvider({ id = "c", order = 3, Usable = Yes, Navigate = Yes })
            local names = lib:Choices()
            assert.are.same({ "Router A", "RouterB", "c" }, { names.a, names.b, names.c })
        end)

        it("have every text in every language of the game", function()
            local installed = { "TomTom" }
            local english = NewClient({ installed = installed }).lib:Option("Kennel", function() end)
            local englishNames = english.values()
            for _, locale in ipairs({ "deDE", "esES", "esMX", "frFR", "itIT", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }) do
                local other = NewClient({ locale = locale, installed = installed }).lib
                local option = other:Option("Kennel", function() end)
                assert.are_not.equal(english.name, option.name, locale)
                assert.are_not.equal(english.desc, option.desc, locale)
                local names = option.values()
                -- TomTom's name says "switched off", Carbonite's "not installed".
                for _, id in ipairs({ "auto", "waypoint", "pinlink", "tomtom", "carbonite" }) do
                    assert.is_not_nil(names[id], locale .. " " .. id)
                    assert.are_not.equal(englishNames[id], names[id], locale .. " " .. id)
                end
            end
            assert.are.equal(english.name, NewClient({ locale = "xxXX" }).lib:Option("Kennel", function() end).name)
        end)
    end)

    describe("in a copy straight from the repository", function()
        it("a loaded addon the list says is not made for the client is told at login, once", function()
            New({ interface = 11509, pathlab = true, tomTom = true })
            client:loadAgain()
            assert.are.same({}, client.printed)
            client:fire("PLAYER_LOGIN")
            assert.are.equal(1, #client.printed)
            assert.is_true(client:printedContains("PathLab"))
            assert.is_true(client:printedContains("11509"))
        end)

        it("nothing is told of addons where they belong", function()
            New({ pathlab = true, tomTom = true })
            client:fire("PLAYER_LOGIN")
            assert.are.same({}, client.printed)
        end)
    end)

    it("is an AceConfig select, ready to put among an addon's options", function()
        New({ pathlab = true })
        local option = lib:Option("Kennel", function(id)
            choice = id
        end)
        assert.are.equal("select", option.type)
        assert.are.equal("PathLab", option.values().pathlab)
        assert.are.equal("pathlab", option.sorting()[2])
        assert.are.equal("auto", option.get())
        option.set({}, "waypoint")
        assert.are.equal("waypoint", choice)
        assert.are.equal("waypoint", option.get())
        option.set({}, "tomtom")
        assert.are.equal("waypoint", choice, "an addon that is not there cannot be chosen")
    end)

    it("stays the choice while its addon is gone, and works again once it is back", function()
        New({ tomTom = true })
        choice = "spf"
        assert.are.equal("tomtom", lib:Navigate("Kennel", WESTFALL, 0.4, 0.6))
        local option = lib:Option("Kennel", function() end)
        assert.are.equal("spf", option.get(), "shown in grey")
        choice = "gone"
        assert.are.equal("auto", option.get(), "one the library does not know")
    end)

    it("stays when a second addon embeds the same version", function()
        New({ spf = true, tomTom = true })
        choice = "tomtom"
        assert.are.equal("tomtom", client:loadAgain():Navigate("Kennel", WESTFALL, 0.4, 0.6))
    end)
end)
