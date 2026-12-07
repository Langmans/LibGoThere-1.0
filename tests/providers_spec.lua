-- Waypoint UI and Carbonite: each takes a target before TomTom, since each does more than an arrow
-- in a straight line (Waypoint UI plans the way on WoW: Forever and retail, Carbonite has its own
-- map and arrow on every client), and gives it back on Cancel.

local WESTFALL = 1436

describe("Providers", function()
    it("come in order: SPF, Polestar, Move Fast, Waypoint UI, Carbonite, TomTom, the game's, a pin link", function()
        local client = NewClient({
            spf = true,
            polestar = true,
            moveFast = true,
            waypointUI = true,
            carbonite = true,
            tomTom = true,
        })
        local ids = {}
        for i, provider in ipairs(client.lib:Providers()) do
            ids[i] = provider.id
        end
        assert.are.same(
            { "spf", "polestar", "movefast", "waypointui", "carbonite", "tomtom", "waypoint", "pinlink" },
            ids
        )
    end)

    describe("Polestar", function()
        it("routes to the target with its label after SPF, before the rest", function()
            local client = NewClient({ polestar = true, moveFast = true, tomTom = true })
            assert.are.equal("polestar", client.lib:Navigate("Kennel", WESTFALL, 0.4, 0.6, "Here"))
            assert.are.same({ { "Kennel", WESTFALL, 0.4, 0.6, "Here" } }, client:called("polestar.Navigate"))
            assert.are.equal(
                "spf",
                NewClient({ spf = true, polestar = true }).lib:Navigate("Kennel", WESTFALL, 0.4, 0.6)
            )
        end)

        it("cancels the owner's target", function()
            local client = NewClient({ polestar = true })
            client.lib:Navigate("Kennel", WESTFALL, 0.4, 0.6, "Here")
            assert.is_true(client.lib:Cancel("Kennel"))
            assert.are.same({ { "Kennel" } }, client:called("polestar.Cancel"))
        end)

        it("gives its travel times, from where the player stands", function()
            local client = NewClient({ polestar = true })
            client.estimates[WESTFALL .. ":0.4:0.6"] = 95
            assert.is_true(client.lib:HasTravelTimes())
            local seconds, id = client.lib:TravelTime(WESTFALL, 0.4, 0.6)
            assert.are.equal(95, seconds)
            assert.are.equal("polestar", id)
            assert.are.same({ { 1429, 0.5, 0.5, WESTFALL, 0.4, 0.6 } }, client:called("polestar.Estimate"))
            assert.is_nil(client.lib:TravelTime(WESTFALL, 0.1, 0.1), "no route known")
        end)

        it("is skipped without its Nav API, or with too old a one", function()
            local client = NewClient({ polestar = { version = 0 }, tomTom = true })
            assert.are.equal("tomtom", client.lib:Navigate("Kennel", WESTFALL, 0.4, 0.6))
            Polestar = {}
            assert.are.equal("tomtom", client.lib:Navigate("Kennel", WESTFALL, 0.4, 0.6))
        end)
    end)

    describe("Waypoint UI", function()
        it("tracks the target with its label before TomTom", function()
            local client = NewClient({ waypointUI = true, tomTom = true })
            assert.are.equal("waypointui", client.lib:Navigate("Kennel", WESTFALL, 0.4, 0.6, "Here"))
            assert.are.same({ { WESTFALL, 0.4, 0.6, "Here" } }, client:called("wui.NewUserNavigation"))
            assert.are.same({}, client:called("tt.AddWaypoint"))
        end)

        it("clears the target again, but not one the player set since", function()
            local client = NewClient({ waypointUI = true })
            client.lib:Navigate("Kennel", WESTFALL, 0.4, 0.6, "Here")
            assert.is_true(client.lib:Cancel("Kennel"))
            assert.are.same({ { "Here" } }, client:called("wui.ClearUserNavigation"))
            client.lib:Navigate("Kennel", WESTFALL, 0.4, 0.6, "Here")
            client.waypointUI.NewUserNavigation({ mapID = WESTFALL, x = 0.1, y = 0.1, name = "Mine" })
            assert.is_false(client.lib:Cancel("Kennel"))
            assert.are.equal(1, #client:called("wui.ClearUserNavigation"), "the player's own stays")
        end)

        it("goes on to TomTom when it takes no target", function()
            local client = NewClient({
                waypointUI = {
                    NewUserNavigation = function() end,
                },
                tomTom = true,
            })
            assert.are.equal("tomtom", client.lib:Navigate("Kennel", WESTFALL, 0.4, 0.6, "Here"))
        end)
    end)

    describe("Carbonite", function()
        it("sets its target with the label before TomTom, and takes it back", function()
            local client = NewClient({ carbonite = true, tomTom = true })
            assert.are.equal("carbonite", client.lib:Navigate("Kennel", WESTFALL, 0.4, 0.6, "Here"))
            assert.are.same({ { WESTFALL, 0.4, 0.6, "Here" } }, client:called("nx.TTAddWaypoint"))
            assert.is_true(client.lib:Cancel("Kennel"))
            assert.are.same({ { 1 } }, client:called("nx.TTRemoveWaypoint"))
        end)
    end)
end)
