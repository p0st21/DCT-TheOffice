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
- **A 110 x 210 cm doorway with a sliding door** and a wooden frame. The door slides open when you or your staff come
  near and closes again behind you. While it is open, a **live view** shows the other side: from the hall you see into
  the office, and from the office you see into the hall. An **OFFICE** plaque hangs above it on the hall side.
- **Power and data through the wall:** a power socket and a data socket on the hall wall next to the door, and the
  matching sockets on the office side, each marked by a sign above it on both sides (a yellow lightning bolt for
  power, a green network symbol for data). Plug your hall's power and network in on one side and cable your
  workstations on the other.
- **Building inside:** everything the build menu offers can be placed in the office as in the hall. Workstations
  work too: staff can walk in.
- **A second floor** (bought separately, once the office is yours): an upper storey over the whole office, reached
  by a stairwell built onto the office's west side, with its own ceiling lights. Through a second door above the
  office door you step out onto a **balcony over your hall** (with a railing); switch it off on the Office card if
  you'd rather keep the hall wall closed. The balcony comes with the Datacenter hall only: the Garage, Warehouse and
  Logistics halls are too low for it, and there the upstairs wall stays closed. The wall sockets get a second power
  and data socket upstairs, right above the ones on the ground floor, so you can cable desks on both floors.
- **Desk banks:** four new build items, **Desk bank 2 x 1** to **Desk bank 2 x 4**: two rows of workstations back
  to back, already cabled to an 8-way power box and an 8-way network switch at the end of the bank. Plug power and
  network into those two boxes and every desk in the bank is connected. They work anywhere you can build, office
  or not. **Desk row 1 x 2** to **1 x 6** do the same with one row of desks side by side, for along a wall.
- **A break area:** bought on the Office card and placed for you in a free corner of the office, or placed
  yourself anywhere with the **Break corner** build item: a whole corner of the game's own break items:
  coffee corner, water cooler, vending machine and two plants along a wall, and two sofas facing each other in front.
- **A second Ops screen:** buy it on the Office card and the mod hangs the game's live Ops screen on a free office
  wall. Look at it and press E for the Agent Console, as at the hall's screen.
- **HR staff:** a seventh kind of staff next to the game's six. HR people sit at a workstation like anyone else but
  do no work points: while they are at work, the whole team's mood goes up, and people joining or leaving upset the
  team less. With the mod's code patches allowed, HR has its own card on the game's Staff page, with candidates and
  a Hire button like the other roles. Name your HR candidates yourself in `names.txt`.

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

### Allow the code patches (optional, recommended)

The mod has two small sets of code patches for rules that are built into the game:

- `patches/stairs.json` lets staff walk up the stairs to desks on the second floor.
- `patches/hr.json` puts HR on the game's Staff page: an HR card with candidates, the game making HR candidates
  (also through the headhunter), and the "N hired" count.

Code patches are off until you allow them: add a line `TheOffice` to
`DataCenter Tycoon/DCTMods/code_patches.txt` (create the file if it isn't there) and restart the game. Without it,
everything else works: upstairs staff use the game's way (see Good to know), and HR is hired from an **HR** button on
the Office card instead of the Staff page.

## How to use it

1. Open the **Company** menu and go to **Locations**. Below **Milestones** there is an **Office** card.
2. Click **Buy** and then **Confirm** within a few seconds. The money is only taken if the office could be built.
3. The closed door on the south wall of your hall opens into the office.
4. The power and data sockets appear on the wall next to the door (they are the game's own 3-way Power distributor
   and 3-way Network switch, so they cost their normal price). Feed them from your hall, then run cables from the
   sockets on the office side.
5. Build in the office with the game's normal build mode.

### The second floor

1. Once the office is yours, the Office card shows a second button, **2nd floor $1,500,000**. Click it, then click
   **Confirm** within a few seconds. The money is only taken if the floor could be built.
2. The stairs are in a stairwell on the west side of the office: the opening is in the office's west wall, next to
   the hall's wall. They come out on the upper floor at the back of the office.
3. In the Datacenter hall, the door upstairs above the office door leads onto the balcony in the hall. It slides open like the office door,
   but only for people on the upper floor.
4. The upstairs power and data sockets sit on the wall above the ground floor ones. Cable your upstairs desks from
   them.
5. Once the second floor is yours, in the Datacenter hall the Office card's second button switches the balcony: **Balcony: on** or
   **Balcony: off**. Off removes the balcony and the door out to it, and the upstairs wall is closed. Anything you
   built on the balcony stays where it was, in the air, so move it off before switching the balcony off.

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

**Desk rows** work the same way with one row: pick **Desk row 1 x 2** up to **1 x 6** (that many desks side by side).
The row grows to the first desk's right, the two boxes stand in line with the desks at the right-hand end, and the
cables run in the 25 cm the game keeps free behind the desks' sockets, so a row can stand along a wall with just that
gap. Prices: $2,500 per desk plus $900 for the boxes ($5,900 for 1 x 2 up to $15,900 for 1 x 6).

If the whole bank or row doesn't fit where you put it (a wall, the edge of the build area, something in the way),
nothing is built, you get your money back and a message says why.

### Break area

A break area is a coffee corner, a water cooler, a vending machine, a plant and a tall plant against a wall, and two
sofas 1 m out in front, facing each other: about 3.75 x 4.5 m in all. You pay the game's normal prices for the items
($3,180 in all), and they are ordinary items: move or sell them one by one like any other. The game counts them for
your staff's mood as usual.

**From the Office card (easiest):** click **Break area** on the Office card in **Company** → **Locations**, then
**Confirm**. The mod finds a free corner of the office for you, on the ground floor first and then upstairs. It keeps
the door, the wall sockets and the openings to the stairs clear, and leaves 50 cm to walk around what is already
there. If there is no room anywhere, a message says so. The card shows **Break area: built** while a coffee corner
stands in the office.

**Anywhere, from the build menu:**

1. In the build menu, in the same category as the Coffee corner, pick **Break corner**.
2. Place it like the coffee corner, with its back to a wall: where you put it becomes the coffee corner. As you face
   it, the water cooler and a plant go on its left, the vending machine and a tall plant on its right, and the two sofas stand
   1 m out in front, facing each other.
3. The mod replaces the item with the game's own items.

If the coffee corner or a sofa doesn't fit, nothing is built and you get your money back. If only the vending
machine, the water cooler or a plant doesn't fit, the corner is built without it and a message says so.

### Ops screen in the office

Click **Ops screen $250,000** on the Office card, then **Confirm**. The mod finds a free office wall, on the ground floor
first and then upstairs, and hangs the game's Ops screen there: the same frame and live display as the one in the
hall, without the console and keyboards under it. Look at it and press **E** to open the Agent Console, as at the
hall's screen. If no wall has room, a message says so and nothing is charged.

It needs about 4.5 m of wall with nothing tall in front of it (its bottom edge is 62 cm up); if no wall is that long,
it is hung at three quarters of the size. The door, the wall sockets and the stairs stay clear. Once bought, the button
reads **Ops screen: on / off** and switches it for free; switching it on again finds a place again. The screen's place
is kept with your save (in `DCTMods/_saves/TheOffice`), and it moves along with the office when you upgrade your
hall. It is not an item of the game's, so the build tools can't move or sell it.

### HR staff

HR comes with level 2. You need a free workstation for each HR person, as for any hire.

1. With the code patches allowed: open **Company** → **Staff** and scroll to the **HR people** card. It shows how many
   you have and two candidates; click **Hire** like on the other cards. The game charges the signing bonus and the
   new person walks to a free desk.
2. Without the code patches: click **HR** on the Office card (Locations page). A window lists the team, two
   candidates and the free desks; click a candidate to hire them, or **New candidates** for others.

What HR does:

- **Team mood:** every HR person at work adds +5 to everyone's mood (at most +15, with three or more). HR people show
  "Looking after the team (mood +N)" as their activity. The bonus builds up over a few minutes and stays while HR is
  there.
- **Joining and leaving:** when someone leaves the team (fired or otherwise), everyone's mood drops by 10, and by
  3 when someone joins. Each HR person at work halves that: with two HR people, someone leaving costs 2.5. The drop
  fades again over a few minutes like the game's other mood boosts.
- Lower mood means less work done, so hiring and firing cost your company some output for a while; HR softens it.
- **Perks:** while HR people are at work, the wait before you can order pizza again (Staff page) is 25% shorter per
  HR person, and other companies try to poach your staff 25% less often per HR person, both at most 50%. The new wait
  counts from the next pizza you order. With no HR at work, the game's own times are back.
- HR people do no work points and are paid like other staff (salary factor 1.1).

**Names:** HR candidates get their names from `DCTMods/TheOffice/names.txt`, one name per line (lines starting with
`#` are skipped). The mod picks names no one in your team or among the candidates has. A changed list is used after
you load a save. Updating the mod (also with the launcher) replaces this file, so keep a copy of your list.

## Settings

In the DCT Launcher, or in `DCTMods/TheOffice/config.json`:

| Setting | Default | |
|---|---|---|
| Price of the office | $2,500,000 | |
| Price of the second floor | $1,500,000 | Bought on the Office card once the office is yours |
| Price of the office Ops screen | $250,000 | Bought once on the Office card; then switched on and off for free |
| Balcony over the hall (second floor) | on | The balcony and the upstairs door to it, Datacenter hall only. The Office card switches it too |
| Ceiling lights in the office | on | |
| Power and data sockets through the wall | on | Placed once per hall |
| HR: mood bonus per HR person | 5 | 0 to 20; the team gets at most three times this |
| HR: mood lost when someone leaves | 10 | 0 to 50; a third of it when someone joins; halved by each HR person at work |
| HR: pizza sooner, per HR person | 25% | 0 to 50%; the pizza wait is at most 50% shorter |
| HR: fewer poaching offers, per HR person | 25% | 0 to 50%; at most 50% fewer offers |

## Good to know

- **Back up your saves.** The game saves the purchase and everything you build in the office, but not the room
  itself: the mod builds the room again each time a save loads. Without the mod, the things you built in the office
  are still in the save but stand outside the hall, and the wall sockets turn back into normal distributor and switch
  boxes on the hall floor.
- The two socket boxes are hidden but still take up their spot on the hall floor next to the door, about 60 x 70 cm
  each, so you can't build right there.
- The two wall socket boxes by the door **can't be demolished** while the office is yours: the game says "The office's
  wall sockets can't be removed".
- **Wall sockets gone or not working?** Open the game's console with the **`** key and type `office ports`. The mod
  places any missing socket box again (at its normal price) and gives the boxes that stand their office-side sockets
  again, on both floors. Host only. The console needs UE4SS's `ConsoleEnablerMod` (on in a default UE4SS install);
  `office` alone lists the commands.
- The live view costs a little frame rate. It only runs while you are within 15 m of the door and facing it.
- The doorway is drawn by the mod: the hall's own wall is one 3D model that can't be cut, so the open door shows the
  other side on a panel in the opening. If the door opens for a worker while you are far away, the opening shows the
  hall's wall.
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
- **HR and the game's code:** the game has six staff roles built in. The mod adds HR as a seventh to the game's
  role list each time the game starts; the HR patches widen five places in the game's code from six roles to seven
  (making candidates, the headhunter, the Staff page's cards and candidate lists, and the staff summary). HR people
  are saved by the game like other staff. Without the mod, the game doesn't know their role; what it then does with
  them was not tested, so fire your HR people before removing the mod. After a game update the HR patches may stop
  matching; they are then skipped, the reason is in UE4SS.log, and the **HR** button on the Office card is back.
- A desk bank is only a shortcut: once built, it is normal workstations, boxes and cables, saved by the game and
  still there without the mod. You can move, remove or recable any part of it as usual.
- The game sets a power box stacked on a switch slightly into the switch. The mod lifts 8-way power boxes standing
  on an 8-way switch onto the switch's top, for banks and for such stacks you built yourself, when a save loads.

## Tested

In single player: buying, the room and the doorway in all four halls (the sliding door with the live view in the Garage); the
plaque and the socket signs on both sides in the Datacenter hall;
building workstations inside, with staff walking in and working, and the wall sockets carrying power and network;
upgrading Garage to Warehouse to Logistics to Datacenter, with the office's things and sockets moving along; loading
the save again. Desk banks: placing 2 x 1, 2 x 2 and 2 x 4, the cables showing and staying after loading the save, the power
box sitting on the switch, and a bank that doesn't fit being taken back. Desk rows: placing 1 x 3 and 1 x 6, power and
network fed into the boxes lighting up the desks, and a 1 x 5 that didn't fit being taken back.

Second floor (Datacenter hall): buying it, the stairs and the balcony with the live view, placing and moving
workstations upstairs (also above desks downstairs), cables from the upstairs sockets powering a desk, and a worker
taking an upstairs desk (the game's way, see above). With the code patch: workers walking up the stairs to moved
upstairs desks and sitting down, and workers downstairs still walking to their desks normally. Switching the
balcony off and on again from the Office card (the balcony and its door go and come back, the hall wall is closed
while it is off). The second floor in the smaller halls and moving it along with an
upgrade were not tested yet.

HR (Datacenter hall, with the code patches): the HR card on the Staff page with the hired count and the game's own
HR candidates, hiring one there and them sitting down at a new desk, firing (the mood drop on joining and leaving
with two HR people at work), the mood bonus on the team, and candidate names from `names.txt`. Hiring from the
**HR** button on the Office card worked before the Staff page patches existed (an HR person hired that way sat down
at an upstairs desk). Perks: the pizza wait set by the game when ordering follows the HR people at work (6 min with
one, game's 8 min without); fewer poaching offers was not watched long enough to test yet.

Break area (Warehouse hall, with the second floor): the Office card's **Break area** button placing all seven items
in the upstairs east corner (the first place it tried was refused by the game and it went on to the next), and a
**Break corner** that stuck out of the build area being taken back. Its effect on the staff's mood was not measured.

Ops screen in the office (Warehouse, then Logistics hall, upstairs): buying it on the Office card, the live display,
the game's "E Agent Ops" prompt and outline when looking at it, E opening the Agent Console, the screen coming back
after restarting the game and loading the save, and moving along with the office when the hall was upgraded.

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
