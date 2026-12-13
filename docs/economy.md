# The coin economy

How Ràpid pays out coins and prices cosmetics, and why. Read this before changing any price or payout.
The numbers live in `Game/Sources/Game/Rewards.swift` (`Combo`, `DailyGoals`, `Catalogue`) and
`Game/Sources/Game/Ledger.swift`.

## Rules that don't change

- **Cosmetics are earned, never bought with money.** No coin packs, no paid cosmetics, no paid boosts.
- **Nothing random.** No loot boxes or draws. Every unlock has a known price or a known goal.
- **Rewards never touch learning.** Coins and cosmetics don't change which cards come up or when.
- **No streaks.** Days played count whether or not they are in a row. Missing a day costs nothing.
- **Nothing is ever taken away.** Coins, unlocks and punch cards are kept for good.

## What we're aiming for

Learning is the point; cosmetics are the reason to come back tomorrow. So:

1. **Something small within a few days.** A new player should get a gift on day 1 and afford a first
   common in their first two or three days.
2. **Something big to save for most weeks.** The scenes and icons should take weeks, so buying one feels
   like a moment.
3. **A long tail.** Gold leaf takes months. Or Pur is the one nobody is meant to get.
4. **Milestones beat coins for the special things.** The best items (Diccionari, Mar, Muntanya, most icons)
   come from punch card holes, which you can only get by learning, not grinding.
5. **Festivals are about turning up.** Seasons and Catalan festivals give their item for playing one round
   while they're on. Free, but you have to be there.

## Income

Built for a typical player who plays about 10 to 15 minutes a day.

| Source | Pays | Notes |
|---|---|---|
| Right answers | 1 coin per 20 points | 10 points a right answer × combo (up to ×5 for quick answers), golden cards ×3 |
| Daily goals | 20 coins each, 3 a day | the main steady income |
| First round of the day | 25 coins | or a gift on gift days (below) |
| Gift days | a free common cosmetic | day 1 played, then every 5th day played (6, 11, 16, ...) |
| Crosswords | 2 coins a word (1 with hints) + Expert accents | |
| Crossword speed bonus | +1 a solved word under the target time (Ràpid), +2 under 60% of it (Llampec) | from PR 18; shown words earn nothing; tune in `CrosswordPace` in `CrosswordPlay.swift` |

Rough coins per day (simulated combo, 3 warm-ups + 1 speed run per level):

| Player | Per level | Typical day |
|---|---|---|
| Beginner | ~70 | ~150 to 200 |
| Average | ~120 | ~250 |
| Strong | ~165 | ~330 |

Call it **about 1,500 to 1,800 coins a week** for someone who plays daily.

## Price bands

| Band | Price | Time at ~250 a day | Items |
|---|---|---|---|
| Starter colours | 300 to 600 | 1 to 3 days | plain shirts, rope, ribbon, bunting, pennants, kraft |
| Mid | 1,000 to 3,500 | 4 days to 2 weeks | faixa, garlands, fanalets, newsprint, stripes, checks, aquarel·la, string lights |
| Big | 4,000 to 10,000 | 2 to 6 weeks | Night and Poster icons, Nit and Alba scenes, gold thread, marbled paper |
| Long tail | 25,000 | 3 to 4 months | gold leaf |
| Mythic | 250,000 | years | Or Pur |

All coin items together cost about 339,000, so nobody runs out of things to save for.

## Milestone unlocks

Rare and legendary items can't be bought. They come from punch card holes, the summit trophies, or festivals.
Icons and scenes from milestones are set at holes most players reach in weeks to months:
À icon at 200 words at top strength, Castell card icon at 30 levels cleared, Speed icon at 1,000 fast answers,
Mar at 40 levels, Muntanya at 30 daily crosswords.

## Changes, 12 December 2026 (build 21)

Alexander found unlocks too easy. Before this, a typical player made about 2,000 coins an hour and got a free
cosmetic every day, so the commons (120 coins) cost about 3 minutes of play.

- Coins per point halved (1 per 20 points, was 1 per 10).
- The daily gift is now on day 1 and every 5th day played; other days pay 25 coins.
- Prices raised about 3× (commons 120 → 400, Nit 3,000 → 6,000, gold leaf 8,000 → 25,000).
- À icon moved from 100 to 200 top-strength words; Castell card icon from 10 to 30 levels.
- Coins already earned and items already owned are kept.

## If ads come in

The ads plan (not decided) has a "watch an ad, double your coins" button. If it ships, cap it at once a day,
on the round summary only, so it adds at most about 10 to 20% to a day's coins. Don't lower prices to make
ads feel needed, and never sell coins or cosmetics.

## Changing the numbers

- Change `Combo.pointsPerCoin` and every price shifts in real terms, so re-check the bands above.
- Keep commons under a week, big items under two months, and Or Pur out of reach.
- Update this file and the tests in `Tests/GameTests/RewardsTests.swift` and `LedgerTests.swift`.
