# Claude Zombies — The Deep under the Crossroads Inn

North is decreasing Z. Coordinates are metres in world X,Z, with floor Y in each heading.
The generator adds rooms at match start, preserving the baked Inn and the frozen quest data.
A double line is a connection. An asterisk marks a breakable seal. A plus marks a paid descent.
The coordinates below identify the centres of the landings, before wall offsets.

## Undercroft — −3.2

    church stair gate == crypt 19..30.4, −51.6..−42   + ossuary 28,−46
                         |
                tunnel 20.6..22.8
                store 18.7..24.7, −20..−14
                         |
    * west 0,10 == Old Cellar 0..24, 0..16 == bar hatch 5.45,5.6
                     wine room to Z 18.5
                         |
           yard well 10,42 on surface Y 0  +

The founder's tomb occupies 28.9..30.3, −48..−45.6. Use the accessible side.
Both directions require Door_Krypta itself. Door_Tunnel also opens the KRYPTA zone.
That zone alone must never grant access from below. All existing spawns and purchases stay.

## Smugglers' Galleries — −10

                                   Ossuary landing 26,−46
                                     |
                                  north drift
                                     |
    west 2,10 == Root Hall 10,10 == Chapel 18,10
         |             |                |
    Tally 2,18 == Brine 10,18 == Collapse 18,18 * Cache 26,18
       + lift          |
                   well drift
                       |
                  rope 10,42

The west room contains the Crawl. Two loops share the Root to Brine passage.
Buy ammo in Tally, Mole Rat Rum at the chapel altar. Ceiling roots, the cistern floor,
the collapse and the chapel corpse are tells. Ground rises in Root, Brine and Collapse.

## Workings — −19

    Pump 2,10 == switch 10,10 == Survey 18,10 * descent 26,10
        |             *               |
    Lift 2,18 == Rail 10,18 ====== cart 18,18

Turn the supply on in Pump. Second blast opens a central return. The outer ring stays
walkable. A charge crate is on the survey side of the descent. Rises in Pump and Rail,
scares on the lift side and in Survey.

## Bottom — −27

    descent 26,10 == root chamber, inscription, one ground rise

The field record is a witness account. Nothing changes the cause of STAUB or grants
progress on an Easter egg. Return by the same shaft.

## Build sequence

1. Generate rooms, light, state, travel, navigation, HUD and bot hooks. Verify both approaches.
2. Seal passages, add demolition purchases, then add the chapel drink and dig rewards.
3. Reuse the sprinter clutch and extend the existing terror presentation.
4. Change the shared creature and add the on-foot encounter separately from flight.
5. Add the survivors' reactions and found objects.
6. Capture, review, check live decision numbers, integrate master here and verify.
