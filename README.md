# The Office

A mod for **DataCenter Tycoon** that lets you buy an office room behind the south wall of your hall. Walk in through
a real doorway, run power and data through the wall, and furnish it with the game's own desks, workstations, chairs,
sofas and plants.

> Unofficial community mod. Not affiliated with or endorsed by the developer of DataCenter Tycoon.

## What you get

- **An office room** behind the south wall of the hall you play in, with carpet, walls, a ceiling and ceiling
  lights. The door is on the south wall, 1.9 m from the west corner. The office grows with your hall:

  | Hall | Office |
  |---|---|
  | Garage | 7 x 7 m |
  | Warehouse | 9 x 7 m |
  | Logistics | 13 x 8 m |
  | Datacenter | 18 x 10 m |

- **Moves along when you upgrade your hall:** what you built in the office, the wall sockets and the staff sitting
  there move to the same places in the new, bigger office.
- **A 110 x 210 cm doorway** with a wooden frame. By default it shows a **live view** of the other side when you are
  near it: from the hall you see into the office, and from the office you see into the hall. From further away it
  shows a closed wooden door. An **OFFICE** plaque hangs above it on the hall side.
- **Power and data through the wall:** a power socket and a data socket on the hall wall next to the door, and the
  matching sockets on the office side, each marked by a sign above it on both sides (a yellow lightning bolt for
  power, a green network symbol for data). Plug your hall's power and network in on one side and cable your
  workstations on the other.
- **Building inside:** everything the build menu offers can be placed in the office as in the hall. Workstations
  work too: staff can walk in.
- **A second floor** (bought separately, once the office is yours): an upper storey over the whole office, reached
  by a stairwell built onto the office's west side, with its own ceiling lights. Through a second door above the
  office door you step out onto a **balcony over your hall** (with a railing). The wall sockets get a second power
  and data socket upstairs, right above the ones on the ground floor, so you can cable desks on both floors.
- **Desk banks:** four new build items, **Desk bank 2 x 1** to **Desk bank 2 x 4**: two rows of workstations back
  to back, already cabled to an 8-way power box and an 8-way network switch at the end of the bank. Plug power and
  network into those two boxes and every desk in the bank is connected. They work anywhere you can build, office
  or not.

## Requirements

- DataCenter Tycoon (Windows, Steam)
- [UE4SS](https://github.com/UE4SS-RE/RE-UE4SS/releases) 4.0.0 or newer
- [DCT ModKit](https://github.com/MajinBarx/DCTModKit) 0.8.4 or newer

The [DCT Launcher](https://github.com/MajinBarx/DCT-Launcher) can install UE4SS and the DCT ModKit for you.

## Installation

### With the DCT Launcher (easiest)

1. Download `DCT-Launcher.exe` from the [DCT Launcher releases](https://github.com/MajinBarx/DCT-Launcher/releases)
   and start it. It needs no installation.
2. Choose **Install mod support**. This installs UE4SS and the DCT ModKit.
3. Download `TheOffice-v<version>.zip` from this repository's [releases](https://github.com/p0st21/DCT-TheOffice/releases)
   and drop the ZIP into the launcher's window.
4. Start the game.

The launcher can also turn the mod off, remove it, and change its settings. It is a separate community project; see
its README for details.

### By hand

1. Install UE4SS and DCT ModKit (see the [DCT ModKit README](https://github.com/MajinBarx/DCTModKit#installation)).
2. Unzip the release ZIP and copy the `TheOffice` folder into the `DCTMods` folder of the game:
   ```
   DataCenter Tycoon/
     DCTMods/
       TheOffice/
         mod.json
         main.lua
         ...
   ```
3. Start the game. Mods load when the game starts, not when a save is loaded.

### Let staff use the stairs (optional)

The game's staff only know one floor. A small code patch in the mod (`patches/stairs.json`) lets them walk up
the stairs to desks on the second floor. Code patches are off until you allow them: add a line `TheOffice` to
`DataCenter Tycoon/DCTMods/code_patches.txt` (create the file if it isn't there) and restart the game. Without it,
everything else works and upstairs staff use the game's way (see Good to know).

## How to use it

1. Open the **Company** menu and go to **Locations**. Below **Milestones** there is an **Office** card.
2. Click **Buy** and then **Confirm** within a few seconds. The money is only taken if the office could be built.
3. The closed door on the south wall of your hall opens into the office.
4. The power and data sockets appear on the wall next to the door (they are the game's own 3-way Power distributor
   and 3-way Network switch, so they cost their normal price). Feed them from your hall, then run cables from the
   sockets on the office side.
5. Build in the office with the game's normal build mode.

On the Office card, the button **Live view: on / off** switches the live view. When it is off, the doorway has a
wooden door that you walk through.

### The second floor

1. Once the office is yours, the Office card shows a second button, **2nd floor $1,500,000**. Click it, then click
   **Confirm** within a few seconds. The money is only taken if the floor could be built.
2. The stairs are in a stairwell on the west side of the office: the opening is in the office's west wall, next to
   the hall's wall. They come out on the upper floor at the back of the office.
3. Upstairs, the door above the office door leads onto the balcony in the hall. It follows the Doorway setting
   (live view or door) like the office door.
4. The upstairs power and data sockets sit on the wall above the ground floor ones. Cable your upstairs desks from
   them.

### Desk banks

1. In the build menu, in the same category as the Workstation, pick **Desk bank 2 x 1**, **2 x 2**, **2 x 3** or **2 x 4** (that
   many desks per row, two rows).
2. Place it like a workstation. Where you put it becomes the first desk. The bank grows to that desk's right, and
   the second row stands behind the first, facing the other way, with a 50 cm gap between the rows for the cables.
3. The mod replaces the item with real workstations, an 8-way network switch and an 8-way power box stacked on it at
   the right-hand end of the bank, and cables every desk to both boxes. You pay the normal price of those things:
   $5,900 for 2 x 1, $10,900 for 2 x 2, $15,900 for 2 x 3, $20,900 for 2 x 4.
4. Run one power cable into the power box (on top) and one network cable into the switch (below) at the end of the
   bank.

If the whole bank doesn't fit where you put it (a wall, the edge of the build area, something in the way), nothing
is built, you get your money back and a message says why.

## Settings

In the DCT Launcher, or in `DCTMods/TheOffice/config.json`:

| Setting | Default | |
|---|---|---|
| Price of the office | $2,500,000 | |
| Price of the second floor | $1,500,000 | Bought on the Office card once the office is yours |
| Doorway | Live view | **Live view** or **Door**. The Office card switches it too |
| Ceiling lights in the office | on | |
| Power and data sockets through the wall | on | Placed once per hall |

## Good to know

- **Back up your saves.** The game saves the purchase and everything you build in the office, but not the room
  itself: the mod builds the room again each time a save loads. Without the mod, the things you built in the office
  are still in the save but stand outside the hall, and the wall sockets turn back into normal distributor and switch
  boxes on the hall floor.
- The two socket boxes are hidden but still take up their spot on the hall floor next to the door, about 60 x 70 cm
  each, so you can't build right there.
- The live view costs a little frame rate. It only runs while you are within 15 m of the door and facing it. If you
  want none of it, switch it off.
- The doorway is drawn by the mod: the hall's own wall is one 3D model that can't be cut, so the live view shows the
  other side on a panel in the opening.
- Staff only go where the game counts as part of the hall. While the office is open, the mod makes the hall's area
  cover it (and the same depth past the north wall, where nobody can go). Without the mod, staff at office desks
  can't reach them.
- When you upgrade your hall, the move into the new office happens once. Something whose new place is blocked stays
  where it was, and a message tells you how many things moved.
- **Staff and the second floor:** with the mod's code patch allowed (see Installation), staff walk up the stairs to
  their desks upstairs and sit down there. The patch changes three checks in the game's staff code: a target is
  looked up at its own height and not at the hall floor, a point counts as inside the hall at any height, and a worker
  above or below the hall floor is no longer put back on it (the check that they are inside the hall's outline stays).
  Without the patch, the game's staff only know one floor: a worker with a desk upstairs walks to the spot right below
  it and then appears in the chair upstairs. After a game update the patch may stop matching; it is then skipped and
  the reason is in UE4SS.log.
- **Building on two floors:** the game's rule "leave the cell in front of the sockets free" doesn't know about
  floors, so a desk downstairs would block the same spot upstairs. The mod checks that rule again for the floor you
  build on and allows it when nothing on that floor is in the way. This works with the game in English; in other
  languages the game's own rule stays as it is.
- Moving a desk that has cables plugged in asks you to press twice because the cables "will be disconnected". That
  is the game's own warning; the cables stay plugged in.
- A desk bank is only a shortcut: once built, it is normal workstations, boxes and cables, saved by the game and
  still there without the mod. You can move, remove or recable any part of it as usual.
- The game sets a power box stacked on a switch slightly into the switch. The mod lifts 8-way power boxes standing
  on an 8-way switch onto the switch's top, for banks and for such stacks you built yourself, when a save loads.

## Tested

In single player: buying, the room and the doorway (live view, door, door from far away) in all four halls; the
plaque and the socket signs on both sides in the Datacenter hall;
building workstations inside, with staff walking in and working, and the wall sockets carrying power and network;
upgrading Garage to Warehouse to Logistics to Datacenter, with the office's things and sockets moving along; loading
the save again. Desk banks: placing 2 x 1, 2 x 2 and 2 x 4, the cables showing and staying after loading the save, the power
box sitting on the switch, and a bank that doesn't fit being taken back.

Second floor (Datacenter hall): buying it, the stairs and the balcony with the live view, placing and moving
workstations upstairs (also above desks downstairs), cables from the upstairs sockets powering a desk, and a worker
taking an upstairs desk (the game's way, see above). With the code patch: workers walking up the stairs to moved
upstairs desks and sitting down, and workers downstairs still walking to their desks normally. The second floor in the smaller halls and moving it along with an
upgrade were not tested yet.

Staff moving along with their desks during an upgrade was only tested by moving one desk; the full upgrade with it
was not tested yet. A whole desk bank fed through its two boxes was not tested yet (a cable written the same way
carried power to a desk). Co-op is not tested.

## Co-op

Not supported yet. The mod only does something for the host (or in single player); other players don't see the
room.

## Credits

- The purchase stored in the save, the way the wall's collision is opened and the room built from simple shapes come
  from [Outdoor Area](https://github.com/ModworksDCT/DCT-OutdoorArea) by MajinBarx (MIT License).
- The idea of a card on the Locations page comes from [DCT Second Floor](https://github.com/TheBeepBoop/DCT-Second-Floor)
  by TheBeepBoop.

## License

MIT, see [LICENSE](LICENSE).
