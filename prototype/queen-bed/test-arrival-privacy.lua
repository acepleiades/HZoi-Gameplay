local Privacy = require("ArrivalPrivacy")
inzoi = {EB1GenderType = {Male = 1, Female = 2}}
local roster = {"1", "2", "3"}
local ghosts = {}
inzoi.EB1ConditionType = {IsGhostCharacter = 202}
inzoi.EB1BaseObject = {Self = 1}
inzoi.EB1CompareType = {Equal = 1}
inzoi.EB1UseHandType = {Default = 1}
inzoi.EB1ScriptReason = {Coop = 1}
inzoi.FB1Condition = function() return {} end
inzoi.FB2ScriptContext = function(who, target, reason)
    assert(who == target and reason == 1)
    return who
end
inzoi.FB2Script_Character = {Condition_IsGhostCharacter = function(who, condition)
    assert(condition.Command == 202 and condition.BaseObject == 1 and condition.CompareType == 1)
    return ghosts[who] == true
end}
local function actor(id, gender)
    return {id = id, GetGenderType = function() return gender end, GetEntityId = function() return id end}
end
local world = {["1"] = actor("1", 1), ["2"] = actor("2", 2), ["3"] = actor("3", 2),
    ["4"] = actor("4", 1), ["5"] = actor("5", 2)}
local scores = {
    ["4"] = {["1"] = {Romance = 9, Friendship = 30}, ["2"] = {Romance = 35}, ["3"] = {Romance = 30}},
    ["5"] = {["1"] = {Romance = 30}, ["2"] = {Romance = 30}, ["3"] = {Romance = 30}},
}
local function evaluate(seen, participants)
    return Privacy.evaluate(participants or roster, seen, function(id) return world[id] end,
        function(observer, participant, stat)
            assert(not ghosts[observer.id], "A ghost cannot participate in relationship scoring")
            assert(scores[observer.id], "Read from observer to participant")
            return scores[observer.id][participant.id][stat]
        end)
end
local two = {{id = "4", visible_target = "2"}, {id = "5"}}
assert(next(evaluate({})) == nil)
local result = evaluate(two)
assert(result["4"] and result["5"], "Both threshold routes qualify independently")
scores["4"]["3"].Romance = 29
local allowed, reason, witness, evidence = evaluate(two)
assert(allowed == false and reason == "observer_not_qualified" and witness == "4")
assert(evidence.visible_target == "2" and evidence.required_score == 30)
assert(evidence.scores["1"].romance == 9 and evidence.scores["1"].friendship == 30
    and evidence.scores["1"].opposite_sex == false)
assert(evidence.scores["3"].romance == 29 and evidence.scores["3"].opposite_sex == true)
scores["4"]["3"].Romance, scores["4"]["1"].Friendship = 30, 29
assert(evaluate(two) == false)
scores["4"]["1"].Friendship = nil
allowed, reason, witness = evaluate(two)
assert(allowed == nil and reason == "friendship_unavailable" and witness == "4", "Technical lookup failure")
assert(evaluate({{id = "1"}}) == nil, "A participant is not an observer")
assert(evaluate({{id = "4"}, {id = "4"}}) == nil, "Duplicate observer data is malformed")
ghosts["4"] = true
local baseline, _, _, _, ignored = evaluate(two)
assert(not baseline["4"] and baseline["5"] and ignored[1] == "4", "Ghosts do not enter the arrival baseline")
assert(next(evaluate({{id = "4", view_unavailable = true}})) == nil, "An untraceable ghost is ignored")
assert(evaluate({{id = "4"}, {id = "4"}}) == nil, "Duplicate ghost observations are still malformed")
ghosts["5"] = false
allowed, reason, witness = evaluate({{id = "4", view_unavailable = true}, {id = "5", view_unavailable = true}})
assert(allowed == nil and reason == "observer_view_unavailable" and witness == "5")
scores["5"]["1"].Romance = 0
assert(evaluate(two) == false, "A living observer still can deny the same arrival")
scores["5"]["1"].Romance = 30
ghosts["4"] = false

scores["5"]["2"].Romance, scores["5"]["2"].Friendship = 0, 100
scores["5"]["3"].Romance, scores["5"]["3"].Friendship = 0, 100
assert(evaluate({{id = "5"}}, {"2", "3"}) == false, "An all-same-sex group requires Romance")
scores["5"]["2"].Romance, scores["5"]["3"].Romance = 30, 30
assert(evaluate({{id = "5"}}, {"2", "3"})["5"], "An all-same-sex group can use the all-Romance route")
print("Arrival privacy passed: directional scores, thresholds, independent observers and technical failures.")
