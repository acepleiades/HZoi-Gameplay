local ADULT, YOUTH = 2, 3
local model = {romance = 30, family = 30, named = {}, ownerBody = ADULT, partnerBody = ADULT}
local firstId, secondId = {Value = 1}, {Value = 2}
local relationships = {
    FindRelationshipData = function(_, id)
        assert(id == secondId)
        return {bIsFamilyRelationship = model.isFamily, RelationshipInfoList = model.named}
    end,
    FindRelationshipStatData = function(_, id, stat)
        assert(id == secondId)
        return {Value = model[stat:lower()]}
    end,
}
local emotion = {
    IsEmotionAvailableForInteraction = function(_, tags)
        assert(#tags == 1 and tags[1] == "Positive_Talk")
        return not model.moodBlocked
    end,
}
local first = {
    GetEntityId = function() return firstId end,
    GetBodyAgeType = function() return model.ownerBody end,
    GetComponent = function(_, kind)
        if kind == "Emotion" then return emotion end
        assert(kind == "Relationship")
        return relationships
    end,
}
local second = {
    GetEntityId = function() return secondId end,
    GetBodyAgeType = function() return model.partnerBody end,
}

inzoi = {
    EB2ComponentType = {Relationship = "Relationship", Emotion = "Emotion"},
    EB1BodyAgeType = {Adult = ADULT, Youth = YOUTH},
    EB1ScriptReason = {Coop = "Coop"},
    EB1ConditionType = {
        IsLovable = "IsLovable", IsFamilyRelationship = "IsFamilyRelationship", IsFromRemoteCity = "IsFromRemoteCity",
    },
    EB1BaseObject = {Self = "Self", Target = "Target"},
    EB1CompareType = {Equal = "Equal", NotEqual = "NotEqual"},
    EB1UseHandType = {Default = "Default"},
    FB1Condition = function() return {} end,
    FB2ScriptContext = function(owner, partner, reason)
        assert(owner == firstId and partner == secondId and reason == "Coop")
        return reason
    end,
    FB2Script_Relationship = {
        Condition_IsLovable = function(_, condition)
            assert(condition.BaseObject == "Self" and condition.Command == "IsLovable")
            return not model.incompatible
        end,
    },
    FB2Script_Family = {
        Condition_IsFamilyRelationship = function(_, condition)
            assert(condition.BaseObject == "Target" and condition.S1 == "Spouse")
            return model.spouse
        end,
    },
    FB2Script_City = {
        Condition_IsFromRemoteCity = function(_, condition)
            assert(condition.CompareType == "NotEqual")
            return model.remote ~= condition.BaseObject
        end,
    },
}

local eligibility = require("InvitationEligibility")
local canInvite = eligibility.canInvite
local function visible()
    return eligibility.meetsRelationshipThreshold(first, second)
end
local function canText()
    return eligibility.canText(first, second)
end
assert(not eligibility.canText(nil, second) and not eligibility.canText(first, nil))
assert(not eligibility.canText(first, first))
assert(visible(), "At Romance 30 the partner appears")
assert(canText(), "The sender's Romance 30 suffices without reading the recipient's score")
assert(canInvite(first, second), "An ordinary pair at Romance 30 can initiate")
model.moodBlocked = true
assert(canText(), "Invitation mood locks are separate from the underlying text relationship check")
assert(eligibility.canSelect(first, second) and not canInvite(first, second),
    "Only the initiator's native mood blocks a compatible invitation")
model.moodBlocked = false
model.romance = 29.99
assert(not visible() and not canInvite(first, second) and not canText())
for _, named in ipairs({"Youth_Lover", "engagement"}) do
    model.named, model.romance = {{Id = named}}, -30
    assert(canText())
    assert(visible() and canInvite(first, second), "A named partner can ask even when refusal is likely")
    model.romance = -31
    assert(not visible() and not canInvite(first, second) and not canText())
end
model.isFamily, model.spouse = true, false
assert(not visible() and not canInvite(first, second) and not canText(), "Only spouses qualify through the family branch")
model.spouse, model.family = true, -30
assert(visible() and canInvite(first, second) and canText())
model.family = -31
assert(not visible() and not canInvite(first, second) and not canText())
model.family, model.remote = 30, "Target"
assert(visible(), "A remote-city check must not filter picker candidates")
assert(not canInvite(first, second) and canText())
model.remote = "Self"
assert(not canInvite(first, second) and canText())
model.remote, model.incompatible = nil, true
assert(visible(), "Native compatibility is evaluated at invitation time")
assert(not canInvite(first, second) and not canText())
model.incompatible = false
assert(canInvite(first, second), "Adult bodies and native IsLovable qualify without growth stages")
model.ownerBody = YOUTH
assert(not canInvite(first, second))
model.ownerBody, model.partnerBody = ADULT, YOUTH
assert(not canInvite(first, second))
first.GetBodyAgeType, second.GetBodyAgeType, inzoi.FB2Script_City = nil, nil, nil
assert(canText(), "Phone eligibility must be independent of playback body and city checks")
