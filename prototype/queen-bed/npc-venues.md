# How NPCs choose a venue

For an autonomous invitation or **Have Sex** from the Romance menu, HZoi looks
for a reachable indoor room near the pair. The venue can be across a lot line.
Private residential rooms can have any purpose or no assigned purpose. At a
public or commercial site, the room must have a native active accommodation
booking for both Zois. This applies to bookings that identify the site and
room purpose. Shared areas and whole-site bookings do not qualify on their own.
The search first looks for rooms with no other Zois. If every vacant option
fails, it considers occupied rooms.

Within each pass, [venue rotation](../../docs/encounter-design.md#automatic-venue-selection)
puts the inviter's last venue type at the end. Beds normally come first,
with the inviter's assigned bed ahead of double beds and then single beds.
The other types enter a weighted draw without replacement. A sofa with
two adjacent seats and a free shower booth each have weight 9. Standing
has weight 2. Each type enters once, however many objects or spots qualify.
HZoi tries the nearest eligible furniture in each tier.

A standing scene can use clear floor space in any eligible room.
Within that room, the standing search favors
walkable spots near the center with more room around them. It tries alternate
spots if furniture or a blocked path makes the preferred spot unusable.
Both Zois must be able to reach their spots and
have permission to enter the room. The venue must support their scene and
be free to reserve.

The pair claims the room until the attempt is canceled or the session ends.
When they arrive, HZoi rechecks the room, its booking and permissions if
applicable, and furniture availability. It applies the
[arrival privacy rules](../../docs/encounter-design.md#arrival-privacy-check)
to nearby living observers who can see either arrival point. An observer
who fails the check causes both Zois to call off the encounter.

Room occupancy and privacy are separate checks. The vacancy search counts
other spawned characters by position, so a ghost can affect which room the
pair tries first. A ghost at the chosen venue can't cause a privacy denial
or a walk-in reaction.

## Follow the search in Lua

[`NpcVenue.lua`](HZoiGameplay_4BD2AC16/lua/B2/NpcVenue.lua) gathers the native
room, booking and path facts. [`NpcVenuePlanner.lua`](HZoiGameplay_4BD2AC16/lua/B2/NpcVenuePlanner.lua)
draws one order and uses it for the entire search. Each rejected SceneZOI
preflight advances through that list. A booth uses its furniture ID and
two reachable approach points, preferably at the entrance. A sofa also
needs an exact seat pair. The first compatible option gets a room claim.

[VenueInvite.lua](HZoiGameplay_4BD2AC16/lua/B2/Components/VenueInvite.lua)
records the inviter's type only once playback is confirmed. A refusal,
failed walk or explicit **Have Sex Here** selection leaves the record
alone. The table resets on shutdown or a game clock rewind. The record
survives a change of partner or control and an individual Zoi unloading.
For a floor-only room, see
[how the standing search picks a spot away from the door](standing-anchors.md).

## Test the venue search

Use a disposable household with several indoor rooms at the same residence.
Include free compatible single and double beds, a sofa, a shower booth and clear floor space.
Leave at least one room without an assigned purpose.

| Setup | Expected result |
| --- | --- |
| Use an inviter with no history. Assign a free, compatible single bed to the initiator through the game's bed assignment. Offer a nearer double bed in the same search pass. | The initiator's assigned bed wins. |
| After a bed encounter, let the same inviter try again with all four types available in empty rooms. | A sofa, shower booth or standing spot wins. Both bed sizes wait until the next search. |
| After a shower encounter, offer a free double and single bed with no assignment. | The nearest suitable double bed wins. If all doubles fail, a single bed can win. |
| Keep a repeat bed as the only compatible option in an empty room. Put someone else in the bathroom. | The free bed beats a shower in the occupied room. |
| Switch partners, decline a request or choose a spot with **Have Sex Here**. | The last type used by a successful automatic search stays with its inviter. |
| Put another Zoi in the room with the free bed. Leave an unassigned room with two reachable standing spots vacant. | The vacant standing venue wins in the first pass. |
| Start the pair near an empty room's doorway. Repeat with furniture blocking the center or an L-shaped floor plan. | The pair walks farther into the room to a clear area. Both reach separate walkable spots before playback. |
| Leave no vacant venue. Keep the free furniture in an occupied room, or offer enough clear floor space there when the furniture is unavailable. | The occupied room can qualify in the second pass. A blocked sightline or qualifying observer allows the start. A visible observer who fails the check cancels it and releases the claim. |
| Take one seat of an adjacent sofa pair, occupy a bed or shower booth, or block a path. Then free the seat or clear the route and try again. | Only free furniture and paths both Zois can use qualify. Standing requires two separate reachable spots inside one room. Repeat by occupying the chosen furniture during the walk to check arrival revalidation. |
| Invite two disjoint pairs in separate rooms and try competing starts with a shared room or participant. | Separate sessions can overlap. A conflicting start leaves the existing claim and session intact. |
| Start with a pair on opposite sides of a lot boundary. Try a room both can reach and then block one Zoi's route. | The reachable room can qualify. The blocked route prevents the selection. |
| Use a commercial site's specific room booking containing both Zois, then test an unbooked common area or expire the booking while they approach. | The booked room can qualify even for standing. The common area stays out of the search and an expired booking invalidates the claim. |

Confirm that both walk routes respect locked doors and floor boundaries, and that outdoor
spots stay outside the NPC search.
