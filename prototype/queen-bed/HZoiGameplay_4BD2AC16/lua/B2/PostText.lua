-- SPDX-License-Identifier: GPL-3.0-only
-- Plan a possible closing for each button when inZOI creates the thread.
-- Apply just the private response to a verified answer, never on dispatch.
local Style = require("TextPersonality")
local Native = require("WitnessNative")
local M = {}

-- Preferred reply weights (praise, tease, challenge), then how much the
-- original sender likes receiving each one, from -2 to +2.
local profiles = {
    plain           = {50,35,15, 2, 1, 0},
    Perfectionist   = {46,24,30, 2, 0,-1},
    Activist        = {29,40,31, 1, 2, 2},
    Helper          = {65,28, 7, 2, 0,-2},
    Popular         = {38,46,16, 2, 2,-1},
    Achiever        = {38,22,40, 2, 0, 2},
    Artist          = {40,44,16, 1, 2, 0},
    Independent     = {34,37,29, 1, 1,-1},
    Observer        = {41,42,17, 1, 2, 0},
    Intellect       = {48,30,22, 1, 1, 1},
    ["Risk-averse"] = {72,24, 4, 2,-1,-2},
    Cooperator      = {23,41,36, 0, 2, 2},
    Entertainer     = {19,55,26, 1, 2, 1},
    Adventurer      = {23,36,41, 1, 2, 2},
    Arrogant        = {23,20,57, 2, 0,-2},
    Leader          = {36,22,42, 1, 1, 1},
    Peacemaker      = {68,29, 3, 2, 1,-2},
    Dreamer         = {59,34, 7, 2, 1,-1},
    Romantic        = {44,44,12, 2, 2, 0},
}

M.slots = {
    after = {"echo", "ask", "end"},
    mutual = {"praise", "tease", "challenge"},
}
local mood = {Excited=1, Funny=1, Enchanting=1, Touched=1, Uneasy=-1,
    Sad=-1, Irritated=-2, Tired=-1, Cringing=-1, Worried=-1, Uncomfortable=-1}
local function trait(person, key)
    local ok, found = pcall(Native.hasTrait, person, key)
    return ok and found == true
end

local function closeness(a,b)
    local rel = a:GetComponent(inzoi.EB2ComponentType.Relationship)
    local id = b:GetEntityId()
    local data = rel:FindRelationshipData(id)
    local stat = data and data.bIsFamilyRelationship and "Family" or "Romance"
    local row = rel:FindRelationshipStatData(id,stat)
    return row and row.Value
end

-- Use both people's perspectives. A trusted partner can get away with
-- teasing more often, but repeated challenges wear thin.
function M.plan(a,b,sender,recipient,family,prior,roll)
    roll = roll or math.random
    local p, other = profiles[sender] or profiles.plain, profiles[recipient] or profiles.plain
    local feeling = Style.getMood(a)
    local ok, score = pcall(closeness,a,b)
    local trust = ok and score and (score >= 80 and 1 or score < 40 and -1 or 0) or 0
    local sensitive = trait(a,"Needy") or trait(a,"Gloomy")
    local bold = trait(a,"Mean") or trait(a,"Flirt")
    local plan = {sender=sender,recipient=recipient,family=family,feeling=feeling,
        previous=prior.previous,streak=prior.streak or 0,results={},variants={}}
    for i, branch in ipairs(M.slots[family]) do
        local repeats = prior.previous == branch and plan.streak or 0
        local level = (family=="mutual" and p[3+i] or 1) + (mood[feeling] or 0)
        if branch=="challenge" or branch=="tease" then
            level = level + trust + (bold and 1 or 0) - (sensitive and 1 or 0)
            if branch=="challenge" then
                level = level - math.min(3,repeats) + (other[3]>=35 and p[6]>0 and 1 or 0)
            elseif other[2]>=40 and p[5]>0 then level = level + 1 end
        end
        -- A small amount of surprise without making personality irrelevant.
        local r=roll(100)
        level = level + (r<=15 and -1 or r>85 and 1 or 0)
        local reaction
        if branch=="challenge" then
            if level>=1 then reaction="Determined"
            elseif level==0 then reaction="Amused"
            elseif feeling=="Irritated" or sender=="Arrogant" or bold or repeats>=2 then reaction="Stung"
            else reaction="SecondGuessing" end
        elseif branch=="tease" then
            reaction = level>=2 and "Thrilled" or level>=0 and "Amused" or "SecondGuessing"
        elseif branch=="praise" then
            reaction = level>=3 and "Thrilled" or "Cherished"
        elseif branch=="ask" then
            reaction = level<0 and "SecondGuessing" or "Cherished"
        else
            reaction = "Cherished"
        end
        plan.results[branch] = reaction
        -- Keep the authored voice on first use. On repeats rotate two
        -- alternate attitudes before returning to that voice. An insecure
        -- sender can still put on a brave face in their public closing.
        local last = prior.lastAck and prior.lastAck[branch]
        if last then
            local preferred = (reaction=="Thrilled" or reaction=="Determined"
                or reaction=="Amused" or sender=="Arrogant") and "bold" or "soft"
            if last=="primary" then plan.variants[branch]=preferred
            elseif last==preferred then plan.variants[branch]=roll(2)==1 and "primary" or
                (last=="bold" and "soft" or "bold")
            else plan.variants[branch]=roll(2)==1 and "primary" or preferred end
        end
    end
    return plan
end

-- The recipient's nature owns the answer. Respond to their present mood,
-- the other person's style and their own recent treatment of this partner.
function M.choose(plan,person,roll)
    local p=profiles[plan.recipient] or profiles.plain
    local partner=profiles[plan.sender] or profiles.plain
    local current = mood[Style.getMood(person)] or 0
    local weights
    if plan.family=="mutual" then
        weights={p[1]+(partner[6]<0 and 6 or 0),p[2]+current*4,
            p[3]+current*3+(partner[6]>0 and 6 or 0)+(trait(person,"Mean") and 15 or 0)}
    else
        -- An ordinary closing is neither a rejection nor a challenge.
        weights={p[1],p[2]+8,20+math.max(0,-current)*16}
    end
    local slots=M.slots[plan.family]
    local total=0
    for i,branch in ipairs(slots) do
        if plan.previous==branch then weights[i]=math.floor(weights[i]/(1+plan.streak)) end
        weights[i]=math.max(1,weights[i])
        total=total+weights[i]
    end
    local n=(roll or math.random)(total)
    for i,branch in ipairs(slots) do
        n=n-weights[i]
        if n<=0 then return branch end
    end
end

function M.apply(plan,branch,sender,recipient)
    local feeling=plan.results[branch]
    if not feeling then return end
    local ok,applied=pcall(Native.addMoodlet,sender,"HZoiGameplay_Text"..feeling,recipient)
    return feeling,ok and applied==true
end
return M
