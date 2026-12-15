# How the engine picks cards

All numbers live in `Engine/Sources/Engine/Tuning.swift`.

## A round, one card at a time

`RoundSession.next(at:)` picks the next card. Highest priority first:

1. A missed card (back 3 to 5 cards later) or a first sight's follow-up (2 or 3 later) whose slot has come up.
2. Warm-ups only: a new card, in level order, if the last card wasn't new, the learning pool has room, the accuracy gate is open, and the round's share of new cards is under target (50% minus 1 point per 4 stale items, at least 20%; at most 20% while any tower block is cracked).
3. Learning-pool practice: cards seen but not yet right twice.
4. Review slots, Foundations first (`Foundations.swift`):
   1. cards from cracked blocks (under 70%), lowest level first, stalest card first;
   2. up to 3 cards from blocks that will crack within 24 hours;
   3. every other due card, lowest freshness first.
   Which blocks count as cracked is fixed at the start of the round. At most 10 cards more than 30 days overdue per round. A leech (missed 6 times) appears at most once a day, with its hint and hook.
5. Warm-ups only: a quick refresher of this level's cards, so follow-ups don't land too early.
6. Anything still scheduled.

A speed run is fixed at the start: the level's 20 cards plus 10 recent cards at 60 to 90% freshness, nothing under 60%. Early levels with too few other cards repeat their own. Missed cards come back as extras that don't count towards the 30.

`RoundSession.record(...)` grades the tap, updates FSRS, logs it, and records a confusion when a wrong option was picked.

## Timer

Level N starts at 6 s × 0.98^(N−1), never under 2.5 s. In a speed run each right answer takes 3% off the clock, up to 15 steps (63% of the start); a miss drops 6 steps. Nothing is ever under 1.8 s. The Timer setting is Relaxed (1.5× time), Normal or No timer. After two falls in a row the summary offers Relaxed once.

Power-ups, speed runs only, paid in coins: Congela (15) stops the clock on one card. Rebobina (30) shows for 2 s after a miss and takes it back for the tower: the casteller climbs back and the speed stays. The word still counts as missed for learning, and the run can't be perfect. Each use doubles that power-up's price for the rest of the session (15, 30, 60...; 30, 60, 120...; capped at 32x). Prices go back to base once the player is home. No per-run limit: the price does that job. Every level, chained or not, starts with a fresh tower.

## Freshness

Freshness is FSRS retrievability, computed live and never stored. v1 uses the FSRS-5 curve (decay 0.5): R = (1 + 19/81 × t/S)^−0.5.

## Wrong answers

`DistractorPicker` never shows the answer, an alternate, a do-not-pair entry or a card with the same English. All four options share a style: nouns all with an article or none, all capitalised or none. A proper noun answer (Catalunya, Sant Jordi) is exempt from the capital rule, since the capital is part of the word.
