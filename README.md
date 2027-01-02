# Inventory Tetris

Inventory Tetris turns your inventory in **S.T.A.L.K.E.R. Anomaly** into a grid of compartments. Your rig, pockets, hip pouch and backpack each have their own layout. Where you pack supplies affects what you can reach in a fight. Rigs and backpacks keep their contents when you swap them or leave them in a stash.

> [!IMPORTANT]
> **Modpack authors need prior written permission from MichaelHochriegl/Dr_Cox1911.** This applies to the original mod and modified versions, including packs that download the mod during installation. See the [Inventory Tetris License 1.0](LICENSE).

## Requirements

**GAMMA 0.9.5.1** includes everything you need for the grid and gear. Its standard installation provides **DLTX** support for the new items and the crafting materials for workshop recipes. Standalone Anomaly compatibility is unverified.

These integrations are optional.

| Feature | Mod needed |
| --- | --- |
| Nearby stash supplies at the workshop | Craft From Stashes |
| In-game settings and recovery menu | Mod Configuration Menu (MCM) |
| Free faction rig at character creation | MCM and New Game Loadout Items Injector |
| Wearable Devices slots | Custom slots to store the Wearable Devices equipment |
| Reloading detachable magazines from your rig | GAMMA Mags Reloaded (Priler’s fork) |
| READY and PACK indicators on the wheel | Haru’s Quick Action Wheel |
| Backpack search animations | FDDA Redone with backpack animations enabled |
| Filling cardboard ammo boxes by dragging loose rounds | Ammunition Management 0.1.0-alpha.4 |

## Install with Mod Organizer 2

Start a new character for a first install or a switch from Pack-Grid. Keep Pack-Grid saves in their original profile. Existing Inventory Tetris dev.029 saves can continue with empty backpack mounts. Keep a pre-upgrade save for switching back.

1. Close the game. Download the `Inventory-Tetris-vX.Y.Z.zip` asset from the release and select it in MO2’s archive installer. The **Source code** downloads are for development.
2. Install it as a separate mod with `gamedata` at the top level. Enable only one version of Inventory Tetris and leave Pack-Grid disabled.
3. Launch the game through MO2 and open **Inventory**.

## Pack your first loadout

- **Equip your rig.** Drag your starting rig onto the square below **Tactical Rig** and your pack onto **Backpack**. You can also craft rigs or find them as rare loot.
- **Check the fit.** Green means place or swap, a **cyan +** means merge or fill and red means the drop is blocked. Tap **R** while dragging to rotate. Items can’t cross dividers, and weight limits still apply.
- **Combine loose ammo.** Drag matching rounds onto each other. Two 15-round 9×19 AP packets should show **30** in the target cell. Match the exact variant and lock state.
- **Split loose ammo.** Hold **Shift** as you start dragging to an empty cell. You move the fullest packet. For example, splitting 20 rounds of 9×19 FMJ packed as 15 + 5 moves 15 and leaves 5.
- **Fill a cardboard ammo box.** With Ammunition Management, drag loose rounds onto either half of a matching partial box in inventory or loot mode. A **cyan +** marks the box. Shift-drag to draw from the fullest packet only. Unlock the box and rounds first.
- **Keep essentials handy.** Store bandages and loose ammo in your pockets, hip pouch or worn rig for quick use and reloads. You can still use backpack medicine from the open inventory.
- **Leave room for reloads.** With Mags Reloaded, keep spare magazines in your rig or a mounted magazine pouch. By default, the outgoing magazine needs space that was free *before* the swap. If it won’t fit, you drop it.

**Check for DROP before closing inventory.** Overflow appears below the backpack grid. Move it into free cells or a stash. Items still marked **DROP** can fall to the ground when you close inventory from **All**. **HOLD** means no drop is scheduled.

## Fit backpack pouches

Drag a pouch onto **L** or **R** under a worn backpack or in an open spare. Check **Details** for compatible sides. Right-click a fitted pouch to take it off with its contents. Leave room for its loose icon. You can also drag between compatible mounts.

The new cells appear below the existing compartments. Backpack supplies still take time to retrieve under the normal search rules. Keep emergency medicine on your rig, in your hip pouch or in your pockets. Pouches add their own weight without increasing your carry limit.

- **Medical** adds a 2×2 compartment for medicine. **Utility** adds a 2×1 pocket and two single cells for supplies. Both also fit compatible rigs.
- **Ration** adds two vertical 1×2 sleeves and two single cells for food and drink. **Salvage** adds a 2×2 pocket and a 2×1 pocket for parts. Each takes 2×3 cells when detached. Craft Ration with basic tools and Salvage with advanced tools.
- Keep magazines in dedicated rig pouches. No expansion pouch holds another container.

| Backpack | Left | Right | Base → maximum cells |
| --- | --- | --- | ---: |
| Runner | Medical, Utility | — | 60 → 64 |
| Backpack | — | — | 72 |
| Forager | Utility, Ration | — | 84 → 90 |
| Courier | Medical, Utility, Ration | — | 96 → 102 |
| Camping | Medical, Utility | — | 108 → 112 |
| Trapper | Utility, Ration, Salvage | — | 120 → 126 |
| Orderly | Medical | Medical, Utility | 132 → 140 |
| Travel | Medical, Utility | Utility, Ration | 144 → 154 |
| Combat | Medical, Utility | — | 162 → 166 |
| Freighter | Utility, Ration, Salvage | Utility, Ration, Salvage | 162 → 174 |
| Marksman | Medical, Utility | Utility, Ration | 168 → 178 |
| Tourist | — | — | 216 |

**Quick Release** puts eligible supplies from the pouches into the marked stash. Empty it to recover the original backpack with its pouches. If you already put on another backpack, the returned one keeps its attachments as a spare.

## Move several stacks together

On **All**, left-drag from an empty cell. Release to select the stacks completely inside the rectangle. On a full grid, hold **`[`** (left bracket) to start on an item. Hold the same key and click a stack to add or remove it.

Release the key and drag any gold-highlighted stack. Tap **R** to turn the group clockwise around the cell you grabbed. Hold the pointer near the top or bottom of the player panel to scroll. Green means the group fits. A red drop leaves everything in place so you can try again. **Esc** cancels the selection. A successful move clears it.

- **On your character**, select from one grid and move the group to your backpack, rig, pockets or equipped hip pouch. Each stack needs a legal spot in one compartment. Pockets take single-cell items. Pouch filters, stack limits and the combined weight still apply.
- **Open containers** accept groups from your character or another open grid. Drag back to a player grid to withdraw. The group keeps its spacing. Leave room for every stack. File lists and stack pickers keep their usual controls.
- **Loot and stashes** use **`[` + left-click** on each revealed stack. Release the key and drag a highlighted stack onto your character or into an open container. The grabbed stack goes under the pointer and the others fill free cells. One loot icon can need several cells. Drag a group onto the loot panel to deposit in an ordinary stash or unpack into its original loot source.
- **Quick transfers** use the existing bindings. **Alt + left-click** a selected stack to send the group to the focused window, or from that window to your backpack. **Shift + left-click** moves a backpack group to your rig and other groups to your backpack. Quick transfers find space for each stack. An explicit selection always moves whole stacks, even if a single-item shortcut would take just one.
- **Locked items** and containers with locked contents stay put by default. Group moves never swap items, top up other stacks or leave part of a selected stack behind. Selection is unavailable during overflow review and in filtered tabs, trade and repair.

If a transfer is interrupted, give the game time to return the items. A delayed handover can keep storage busy until the original owner is available again.

Change **Select items** under **MCM → Inventory Tetris → Key bindings**, or turn off **Multi-selection** under **Menus & controls**. Under **Field kit**, adjust **Selection scroll speed** and **Selection scroll delay**. Speed 0 turns off edge scrolling. Apply and reopen inventory.

## Default controls

Click **?** beside **Tactical Rig** to see your active shortcuts.

| Control | Action |
| --- | --- |
| Shift + click | Move a stack between rig and backpack. |
| Shift + drag | Move the fullest loose ammo packet from a stack on **All**. |
| Enter | Open the container under the pointer. |
| Alt + click | Move items between your inventory and the focused container. |
| Ctrl + Alt + click | Lock or unlock a stack to keep it in place during sorting. |
| Alt + Backspace | Sort the grid under the pointer. |
| Insert | Show all actions for the item under the pointer. |

To organize loot as you go, drag items straight onto a closed case or right-click the case and choose **Mark for automatic loot**. Compatible pickups go into the case when there’s room.

## Keep your backpack layout while looting

By default, the backpack can rearrange unlocked items to make room. To keep your layout, turn off **MCM → Inventory Tetris → Loot & sorting → Auto-sort backpack when looting** and reopen inventory.

Loose items that need a repack stay on the ground, in the stash or on the body. **Take All** in the loot window takes what fits. **Ctrl + double-click** needs room for the whole stack. When skinning a mutant, parts that don’t fit stay on the carcass and cost no knife wear.

New items can still turn to fit a gap or join a compatible stack. You can sort manually with **Alt + Backspace** or drag loot to a free rig cell or case. Quick Release recovery still works when your pack is off.

## Bolt Pocket

Loose throwing bolts and empty throwable cartridges go straight into two stacks beside or below **Pockets**. They still weigh what they did before. They use no backpack cells and stay with you during Quick Release. The throwable equipped in slot 6 stays separate.

While trading, double-click a Bolt Pocket stack to offer one item or **Ctrl** + double-click to offer the whole stack. You can include other items from your inventory and open containers in the same sale. If you load a save taken before payment, the unpaid offer is cancelled. Give packed items time to return.

To put throwables in a stash or a nested container, pack them first.

1. Open **All** in your inventory. Leave room in the backpack for a **Pack of Throwables**.
2. With at least **20** loose throwables, right-click either stack and choose **Pack throwables**. The selected type goes in first. For example, clicking 15 bolts uses those bolts and 5 empty cartridges.
3. Store or sell the pack like any other GAMMA pack. To get the same mix back, return it to your inventory and use it. If it would put you over GAMMA’s loose throwable limit, make room first.

## Sell from a container

While trading, right-click a carried container or press **Enter** to open it. You can open another container inside it. Drag an item to your sale offer or use these shortcuts in the container window.

| Control | Adds to your offer |
| --- | --- |
| Double-click | One item |
| Ctrl + double-click | The whole stack |
| Hold Shift and move the pointer over items | Each stack you enter |

To Shift-drag one packet from a case, point at the stack **before** pressing Shift.

Double-click an item in the offer to remove it. Closing trade before pressing **Sell** cancels the offer. Once you press **Sell**, the exchange can finish after the window closes.

## Settings and help

Under **MCM → Inventory Tetris**, use **Field kit** for grid size, **Field access** for quick use and reloads, or **Key bindings** for shortcuts.

If a container won’t open after travel, give it a moment to load. If the problem persists, make a separate save and close inventory. Under **Support & recovery**, choose **Inspect storage and find a spare**, resume play, then select **Show last recovery result**. This check leaves your items in place.

## License

The [Inventory Tetris License 1.0](LICENSE) allows private edits. If you share a copy, include the complete editable source, keep the original credits and distribute it under the same license. Mark modified versions clearly and describe your changes. Modpacks also require prior written permission.
