local M = {}
local DEFAULT_SPEECH_SECONDS = 5
local speechDeadlines = {}

local function id(actor)
    local value = actor:GetEntityId()
    return tostring(type(value) == "number" and value or value.Value)
end

function M.isGhost(witness)
    local ok, ghost = pcall(function()
        local who = witness:GetEntityId()
        local context = inzoi.FB2ScriptContext(who, who, inzoi.EB1ScriptReason.Coop)
        local condition = inzoi.FB1Condition()
        condition.Command = inzoi.EB1ConditionType.IsGhostCharacter
        condition.BaseObject = inzoi.EB1BaseObject.Self
        condition.CompareType = inzoi.EB1CompareType.Equal
        condition.UseHand = inzoi.EB1UseHandType.Default
        condition.S1, condition.S2 = "None", "None"
        condition.F1, condition.F2 = 0, 0
        return inzoi.FB2Script_Character.Condition_IsGhostCharacter(context, condition)
    end)
    if ok and type(ghost) == "boolean" then return ghost end
    local checked, reason = pcall(function() return witness:CheckGhostInteractionReason("Ghost") end)
    return checked and reason == true
end

function M.isOfficialPartner(witness, participant)
    local components = inzoi.EB2ComponentType
    local bio = witness:GetComponent(components.Bio)
    local spouse = bio and bio:GetSpouseCharacter()
    if spouse and id(spouse) == id(participant) then return true end
    local relation = witness:GetComponent(components.Relationship)
    local data = relation and relation:FindRelationshipData(participant:GetEntityId())
    if not data then return false end
    for _, entry in ipairs(data.RelationshipInfoList or {}) do
        local name = tostring(entry.Id):lower()
        if name == "youth_lover" or name == "engagement" then return true end
    end
    return false
end

function M.relationshipScore(person, target, stat)
    local relationships = person:GetComponent(inzoi.EB2ComponentType.Relationship)
    if not relationships then return end
    local entry = relationships:FindRelationshipStatData(target:GetEntityId(), stat)
    if not entry then return 0 end
    local value = entry.Value
    if type(value) == "number" and math.abs(value) < math.huge then return value end
end

function M.hasTrait(character, trait)
    local view = character:GetComponent(inzoi.EB2ComponentType.Trait)
    return view and view:HasTrait(trait) == true
end

function M.addMoodlet(character, buffId, initiator)
    local buffs = character and character:GetComponent(inzoi.EB2ComponentType.Buff)
    if not buffs then return false end

    -- Retail's Lua binding requires an explicit detail and emotion argument.
    local detail = inzoi.FB1BuffDetail()
    detail.Initiator = (initiator or character):GetEntityId()
    detail.Reason = inzoi.EB1ScriptReason.Howling
    buffs:AddBuff(buffId, detail, "None")
    return true
end

-- Respect anything the player queued during the reaction, even on the controlled Zoi.
function M.walkAway(witness, near)
    if not witness or not near then return nil, "unavailable" end
    local interaction = witness:GetComponent(inzoi.EB2ComponentType.Interaction)
    if not interaction or interaction:IsQueueEmpty() ~= true or interaction:IsPlayingInteraction() ~= false then return nil, "busy" end

    local here, scene = witness:GetLocation(), near:GetLocation()
    local dx, dy = here.X - scene.X, here.Y - scene.Y
    if dx * dx + dy * dy < 1 then return nil, "no_direction" end
    local siteManager = inzoi.getB2Manager("FB2SiteManager")
    local site = siteManager and siteManager:FindClosestSite(here, false)
    local grid = inzoi.getB2Subsystem("FB2PathFindSystem")
    if not site or not grid or not siteManager:IsLocatedInSite(site:GetSiteId(), here) then return nil, "no_site" end

    local query = inzoi.FB1NavigationQueryParams()
    query.EntityId = witness:GetEntityId()
    query.bIgnorePermission = false
    local away = math.atan(dy, dx)
    for _, offset in ipairs({0, .4, -.4, .8, -.8}) do
        local angle = away + offset
        local point = UE.FVector(here.X + math.cos(angle) * 180, here.Y + math.sin(angle) * 180, here.Z)
        if grid:IsOnWalkableGrid(point) and site:CheckReachablePoint(point) and site:IsExistInternalPath(here, point, query) then
            return interaction:AddInteractionQueueByParam(
                inzoi.FB1EntityId(), point, "HZoiGameplay_WitnessWalk", inzoi.EB1InteractionPlayReason.Reaction,
                false, false, "HZoi Gameplay witness", true, false)
        end
    end
    return nil, "no_route"
end

local function speechCommand(kind, bubble)
    local command = inzoi.FB1Execute()
    command.BaseObject = inzoi.EB1BaseObject.Self
    command.Command = kind
    command.S1, command.S2, command.Prob = bubble, "None", 1
    return command
end

function M.say(speaker, target, bubble, durationSeconds)
    local owner = speaker:GetEntityId()
    local context = inzoi.FB2ScriptContext(owner, target:GetEntityId(), inzoi.EB1ScriptReason.Howling)
    local command = speechCommand(inzoi.EB1ExecuteType.AddSpeechBubble, bubble)
    inzoi.FB2Script_SpeechBubble.Execute_AddSpeechBubble(context, command)

    local who = id(speaker)
    local deadlines = speechDeadlines[who] or {}
    deadlines[bubble] = os.time() + (durationSeconds or DEFAULT_SPEECH_SECONDS)
    speechDeadlines[who] = deadlines
end

local function removeSpeech(who, bubble)
    local speaker = inzoi.FB1EntityId()
    speaker.Value = tonumber(who)
    local context = inzoi.FB2ScriptContext(speaker, speaker, inzoi.EB1ScriptReason.Howling)
    local command = speechCommand(inzoi.EB1ExecuteType.RemoveSpeechBubble, bubble)
    inzoi.FB2Script_SpeechBubble.Execute_RemoveSpeechBubble(context, command)
end

local function expireSpeech(now)
    for who, deadlines in pairs(speechDeadlines) do
        for bubble, deadline in pairs(deadlines) do
            if now >= deadline then
                deadlines[bubble] = nil
                local ok, err = pcall(removeSpeech, who, bubble)
                if not ok then
                    print("[HZoiGameplay] Could not remove speech bubble " .. bubble .. " for " .. who .. ": " .. tostring(err))
                end
            end
        end
        if not next(deadlines) then speechDeadlines[who] = nil end
    end
end

function M.tickSpeech()
    -- The native row expires in game time, which can advance slowly.
    if next(speechDeadlines) then expireSpeech(os.time()) end
end

function M.clearSpeech()
    expireSpeech(math.huge)
end

function M.hasAdultBody(person)
    local ages = inzoi.EB1BodyAgeType
    local adult = ages and ages.Adult
    return adult ~= nil and person ~= nil and person:GetBodyAgeType() == adult
end

function M.sayAsWitness(witness, participant, pool, say)
    if not M.hasAdultBody(witness) then return end
    local bubble = "HZoiGameplay_Witness" .. pool .. math.random(5)
    local speak = say or M.say
    speak(witness, participant, bubble)
    return bubble
end

return M
