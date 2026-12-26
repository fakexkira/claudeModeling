# Wickfall

A solo, turn-based card roguelike for Roblox. You are a small living candle climbing down a sunken, upside-down
bell tower. Trinkets found in the rooms shape your deck and visibly change your candle.

Chapter one: 40 cards, 30 trinkets, 8 enemies, 2 bosses, 4 playable candles (2 are hard versions), 1 ending, 15 achievements,
a daily run with the same map for everyone, and difficulty levels 0 to 5.

| Folder | What is in it |
| --- | --- |
| `src/shared` | Game rules and data (cards, trinkets, enemies, map). No Roblox calls, so they can be tested anywhere. |
| `src/server` | Checks every action, owns every run, saves progress. |
| `src/client` | Drawing, animation, interface, input. |
| `art/build.py` | Builds every model in Blender and writes `art/wickfall.glb` and `src/shared/Models.luau`. |
| `tools/publish.py` | Uploads the models and publishes the place through Roblox Open Cloud. |

## Commands

    rojo build . -o Wickfall.rbxl              # make the place file
    lune run tests/sim.luau 300                # rules tests and balance simulation
    lune run tests/e2e.luau 3                  # full games through the real server and client scripts, in a mock Roblox
    python art/build.py export                 # rebuild the models (needs Blender's bpy module)
    python tools/publish.py kit <userId>       # upload the models
    python tools/publish.py place <universeId> <placeId>

`tests/e2e.luau` does not simulate physics, rendering or frame rate. Until the model kit is uploaded, the game draws
every model from simple built-in shapes.

Controls: tap or click a card, then tap it again or tap an enemy. Keyboard: 1 to 0 pick a card, Q/R change target,
Space ends the turn, E interacts. Controller: X interacts, Y ends the turn, L1/R1 change target.
