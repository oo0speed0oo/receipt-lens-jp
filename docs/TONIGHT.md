# Tonight: make Receipt Lens work (2026-11-04)

Goal: tonight the app on the owner's iPhone shows the right color and the right date on real receipts. Nothing else matters tonight.

## Where things stand
- Steps 1 to 9 part 1 are done (see `git log`). The last commit is "Main menu, photo button for low light, cleaner scan screen".
- Uncommitted today: `config/rules.json` and `config/glossary.json` (data edits only), `docs/RECEIPT_TYPES.md`, `docs/UPGRADE_BRIEF.md`, and this file.
- `samples/` holds 10 receipt photos named by the expected answer. It is git-ignored. Never commit it.
- No Swift code was changed and nothing has been built or tested since these edits. The edits were made in a session without Swift.

## Do in this order, and report after each step
1. `cd ReceiptLensCore && swift test`. Fix only failures caused by today's rules edits, where an old expectation no longer fits the new rule. If a failure is not explained by those edits, say so and do not guess.
2. Commit the data edits and the docs, without `samples/`.
3. `swift run receipt-check`, then add `--show-failures` for any miss. Report the score and each miss.
   - Fix misses in `config/rules.json` first. Touch Swift only if a rule cannot fix it.
   - Risks to look at: the narrow katakana line (ｸﾚｼﾞｯﾄｶｰﾄﾞ) on card-01, card-03 and card-10, and the badly printed title on cash-05.
   - cash-05 is expected red from reading the photo (it prints 投入金額 and 釣銭金額, not 現金). Ask the owner to confirm it was paid in cash.
4. Build to the owner's iPhone from Xcode. Scan four real paper receipts: one card (blue), one cash (red), one IC card (green), one with no payment printed (yellow). Check the date on each. TestFlight is not needed tonight.
5. Only if steps 1 to 4 pass and there is time, do steps 3, 5 and 7 of `docs/UPGRADE_BRIEF.md` (date chosen by label, weekday check, "payment not printed"), one at a time, with tests.

## Done tonight means
- `swift test` passes.
- Every scored photo is right, or each miss is explained in one line.
- The app launches on the iPhone and the four scans above come out right.
- Nothing is saved or sent anywhere.

## Do not do tonight
- The tax-rate badge and invoice-number tick. The owner has not decided.
- New features, signing changes, or a TestFlight upload.
- Real card digits in tests or commits.

## Working rules
`CLAUDE.md` applies. Say plainly what ran and what did not. The owner is not a developer: short replies, and say exactly what to tap in Xcode.

## Result (2026-11-04)
- Step 1: `swift test` passed, 73 tests, no fixes needed.
- Step 2: committed (3b8aaa1), without `samples/`.
- Step 3: `receipt-check` 10 of 10 banners right, all dates high confidence. Owner confirmed cash-05 was paid in cash. Categories look off on some photos (for example 電話 next to a phone number gives "Utilities and phone"); not in scope tonight.
- Step 4: built to the owner's iPhone; card, cash, IC card and no-payment receipts all showed the right color and date.
- Step 5 (UPGRADE_BRIEF 3, 5, 7), each committed with tests:
  - Date chosen by label (精算時刻, 発行 ... win; 入庫時刻 ignored unless alone).
  - Weekday check: 6 of 10 photos print a weekday, all 6 agree with the date.
  - Yellow reason: "Payment not printed", "Card and cash words both found" or "Not enough payment words". check-04 reports not printed.
  - 89 tests pass; receipt-check still 10 of 10 with the same dates. Not yet scanned on the phone after these three changes.
