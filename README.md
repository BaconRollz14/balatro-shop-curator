# Shop Curator

Shop Curator is a Balatro mod for Steamodded that adds an in-game config menu for choosing which shop cards, vouchers, and booster packs are allowed to appear during a run.

Anything you turn off is filtered out of the shop and booster packs. Tarot, Planet, Spectral, voucher and booster odds stay as normal. For Jokers you choose the odds with the `Joker odds` button: balanced (every enabled Joker equally likely) or the game's original rarity odds (see [Joker Odds](#joker-odds)).

## Features

- In-game config menu through the Steamodded Mods screen
- Toggle individual shop cards on or off
- Toggle vouchers and booster packs on or off
- Bulk controls for the visible category with `All On` and `All Off`
- Joker categories split by rarity:
  - Common Jokers
  - Uncommon Jokers
  - Rare Jokers
  - Legendary Jokers
  - Other Jokers
- Separate categories for Tarot, Planet, Spectral, Vouchers, and Boosters
- Two-column paged list for easier browsing
- Green `On` and red `Off` buttons, so you can see at a glance what is allowed
- Three preset slots to save and load your favourite set-ups, plus 13 ready-made presets
- Hover tooltips with each card's real description, including its numbers

## Requirements

- Balatro
- Lovely
- Steamodded

## Installation

1. Install Lovely and Steamodded for Balatro. https://github.com/Steamodded/smods/wiki/Installing-Steamodded-windows
2. Download this repository (`Code` > `Download ZIP`) and unzip it.
3. Copy the unzipped folder into your Balatro Mods folder:

```text
%AppData%/Balatro/Mods
```

The folder name does not matter (you can rename it to `ShopCurator`), but the three mod files must sit directly inside it, not in a second nested folder:

```text
%AppData%/Balatro/Mods/ShopCurator/ShopCurator.json
%AppData%/Balatro/Mods/ShopCurator/main.lua
%AppData%/Balatro/Mods/ShopCurator/config.lua
```

4. Launch Balatro.
5. Open `Mods`.
6. Select `Shop Curator`.
7. Open the `Config` tab.

## Usage

Use the category arrows to switch between item groups.

Use the page arrows to browse through each group.

Each item has an `On` or `Off` button:

- `On` (green) means the item is allowed to appear.
- `Off` (red) means the item is filtered out of the shop or pack pool.
- Grey buttons mean that whole group (Shop cards, Vouchers or Boosters) is switched off at the top, so your choices are saved but not currently applied.

The `All On` and `All Off` buttons apply to the currently visible category, not every category at once.

### Presets

**My presets** (slots 1–3): use the arrows to pick a slot.

- `Save` stores every category's On/Off choices in that slot, replacing whatever was there.
- `Load` replaces your current choices with the ones saved in that slot.

The slot label shows how many items that preset turns off.

**Ready-made** presets have their own row and can only be loaded, not saved over. Loading one replaces your current choices in every category, so save to a slot first if you want to keep them.

- `Everything On`: turns every item back on.
- `No Commons`: turns off all Common Jokers.
- `Rare & Legendary`: turns off all Common and Uncommon Jokers.
- `Legendary Party`: turns off all Common, Uncommon and Rare Jokers.
- `Best Only`: turns off the Jokers and vouchers usually rated weakest (a judgement call).
- `Money Maker`: only money-making Jokers.
- `Mult Mayhem`: only Jokers that add or multiply Mult.
- `Chip Stacker`: only Jokers that add Chips.
- `Showman's Circus`: only copying and retriggering Jokers (Blueprint, Brainstorm, Showman, Hack and friends).
- `Safe Spectrals`: turns off Spectral cards that destroy cards, Jokers, money or hand size.
- `Mega Packs Only`: turns off normal-size booster packs, leaving Jumbo and Mega.
- `Buffoon Bonanza`: only Buffoon (Joker) packs.
- `Vanilla Only`: turns off everything added by other mods. Base-game cards that another mod has tweaked stay on.

Themed Joker presets include modded Jokers only when your Steamodded version tags them with a matching type. Small themed pools can run dry once you own every Joker in them; the shop then shows a plain Joker instead.

## What It Affects

Shop Curator can filter:

- Normal shop Joker, Tarot, Planet, and Spectral card generation
- Buffoon pack Joker generation
- Arcana pack Tarot generation
- Celestial pack Planet generation
- Spectral pack generation
- Voucher selection
- Booster pack selection
- Cards that create random cards during a run, such as Judgment, Riff-raff, The Emperor, Purple Seal, Wraith and The Soul

Cards created as one specific card (for example from a Tag or a Joker that always makes the same card) are not affected.

## Joker Odds

The `Joker odds` button under the main switches picks how shop, pack and other random Jokers are chosen. It only applies while the mod is enabled and `Shop cards` is `On` (otherwise it turns grey).

**Balanced** (purple, the default): every enabled Joker goes into one combined pool with the same chance of appearing, whatever its rarity. For example, with 1 Uncommon and 99 Rare Jokers enabled, each one has a 1 in 100 chance. Rare Jokers turn up much more often than usual, and Legendary Jokers can appear in the shop and Buffoon packs. Turn them `Off` in the Legendary Jokers category to keep them out.

**Original** (blue): the game's normal rarity odds (roughly 70% Common, 25% Uncommon, 5% Rare), with your `Off` Jokers removed from each rarity. Legendaries stay out of the shop as usual. If every Joker of the rolled rarity is `Off`, one of your other enabled Jokers is picked instead; Legendaries are only used for this when nothing else is on.

## Fallback Behavior

Balatro expects some generated pools to always produce a valid item. If every possible item for a required generated type is turned `Off`, the game may use a last-resort default instead of leaving the shop or pack empty.

For best results, leave at least one item enabled in each category you expect the game to generate.

The first shop of a run always offers a normal Buffoon pack. If you turn off one of the two normal Buffoon packs, the other is offered instead; turn off both and the guaranteed pack is skipped.

## Version

Current version: `1.1.0`

## Author

BaconRollz
