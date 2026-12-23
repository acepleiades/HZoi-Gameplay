const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const bagPath = path.join(__dirname, 'HZoiGameplay_4BD2AC16/Content/JsonPatch/InteractionBag_patch.json');
const bags = JSON.parse(fs.readFileSync(bagPath, 'utf8')).PatchList;
const witnessWalk = bags.find(({Value}) => Value.Id === 'HZoiGameplay_WitnessWalk');
assert(witnessWalk.Enabled && witnessWalk.Method === 'Append');
assert.deepEqual(witnessWalk.Value.InteractionSequence[0].InteractionInfos, [{InteractionId: 'ClickMove', Label: 'A'}]);
assert.equal(witnessWalk.Value.AgingConditionFlags, 508, 'Use the native ClickMove age mask for bystanders');
for (const age of [4, 8, 16, 32, 64, 128, 256]) {
    assert.equal(witnessWalk.Value.AgingConditionFlags & age, age);
}
assert.notEqual(witnessWalk.Value.Id, 'HZoiGameplay_Walk');

// Reuse the stock interaction alone. Chaining the native bathroom bag would
// also send the witness running, independently of Gameplay's departure logic.
const startled = bags.find(({Value}) => Value.Id === 'HZoiGameplay_WitnessStartled');
assert(startled.Enabled && startled.Method === 'Append');
const reaction = startled.Value;
assert.equal(reaction.PostureGroupId, 'StandGroup');
assert.equal(reaction.bAddSameInteractionToGroupMember, false);
assert.equal(reaction.bGhostAvailable, false);
assert.equal(reaction.RepeatCount, 1);
assert.deepEqual(reaction.InteractionSequence.flatMap(row => row.InteractionInfos.map(info => info.InteractionId)),
    ['Next_Self_Surprised_02']);
assert.doesNotMatch(JSON.stringify(reaction), /Next_Self_MoveAway|Use_Toilet|Surprised_By_Toilet/);
console.log('Witness movement and standalone surprise animation verified.');
