# Upgrade brief, 2026-11-04

Based on nine real receipts (ten photos, one is the same receipt twice) and docs/RECEIPT_TYPES.md.

## Changed today (data only, nothing committed, nothing built)

Swift was not available in the session that made these edits, so no test was run. Run the tests first (step 1 below). To undo everything: `git checkout config/` and delete `samples/`.

- `config/rules.json`
  - Date patterns western_kanji and era_kanji now allow spaces, so 2026年10月 4日 reads.
  - Cash: added 投入金額 (weight 1).
  - Card: added 承認No (weight 1), because receipts print 承認No. and not 承認番号.
  - Parking keywords: added 駐輪, 自転車, 車室. Label changed from "Car and parking" to "Parking".
- `config/glossary.json`: 65 new words read off the receipts (now 114).
- `samples/` (git-ignored): the photos, named by the answer expected.

| File | Expected | Note |
| --- | --- | --- |
| card-01, card-03, card-10 | blue | Ace Takasago bike parking |
| card-08 | blue | FamilyMart, AMEX |
| cash-02, cash-06 | red | Repark, 現金入金額 |
| cash-05 | red | Soka Station short-term bike parking: no word 現金. This is a reading from the photo. If it was not paid in cash, rename it. |
| other-07, other-09 | green | Same IC card receipt, two photos |
| check-04 | yellow | Daiwa House Parking prints no payment method |

## Replay on clean text

A Python copy of the payment and date logic, run on hand-typed lines from the nine receipts:

| | Payment right | Date right and confident |
| --- | --- | --- |
| Rules before today | 5 of 9 | 5 of 9 |
| Rules after today | 9 of 9 | 9 of 9 |

The failures before: the Ace slips came out yellow (承認No. unknown, so only one card signal), the Soka bike receipt came out yellow (one cash signal), and every date with a space ("10月 4日") was missed. This is not a test of the camera reading. Vision may misread the narrow katakana line (ｸﾚｼﾞｯﾄｶｰﾄﾞ) or the badly printed title, and only `receipt-check` shows that.

## Steps for Claude Code, in order

1. Run `cd ReceiptLensCore && swift test`. The rules changed, so a test that expects the old values may need updating. Fix the test only if the old expectation was wrong.
2. Run `swift run receipt-check`, then `--show-failures` for any miss. Compare with the table above.
3. **Pick the date by label.** If a date sits on a line with a payment label (精算時刻, 出場時刻, 利用日時, 取引日, 発行), prefer it. Ignore 入庫時刻 and 入場時刻 unless nothing else exists. Today the code picks by "has a time", which fails on overnight stays (two different dates, both with times) and falls back to the top line with low confidence.
4. **Count 18時03分 as a time.** It is how one receipt writes the time.
5. **Use the weekday as a check.** If a date is followed by (月)–(日) in brackets and it does not match the calendar, set confidence to low. Tests, using real calendar days: 2026年10月 6日(火) high; 2026年10月 6日(水) low.
6. **Year from another line.** Entry and payment lines may have no year (10月23日) while the 発行 line has one (2026年10月23日19時12分). Accept a single distinct full date and do not fail on the yearless ones.
7. **"Payment not printed".** When the text looks like a receipt and no payment signals exist, keep the yellow banner and say why. A receipt with only 受領金額 600円 is the test.
8. **Card nicknames.** Check how UserSettings matches. A nickname should hold a brand or company word (VISA, AMEX, SMCC) plus 3 or 4 digits, and match when the printed digits end with the saved ones. Receipts show last 4 digits on some terminals and last 3 on others.
9. **Tax badge and invoice-number tick** (owner decision needed; do not build before the owner says yes). After NFKC, join a registration number split across two lines, then match `T\d{13}`. Show the rate that is printed (`(\d{1,2})\s*%\s*対象`, `適用税率`, `消費税率`) and never assume 8%. Treat 軽, ※, ＊ as reduced-rate marks only when the receipt's own legend line says so.
10. Put the test lines below in as unit tests with made-up numbers. Do not put real card digits in tests, and keep `samples/` out of Git.

Test lines (made-up numbers):

```
cash, no word 現金:        ["投入金額 500円", "釣銭金額 0円"]                        -> red
card, slip style:          ["ｸﾚｼﾞｯﾄｶｰﾄﾞ 100円", "承認No. 0000001"]                 -> blue
IC card:                   ["<交通系電子マネー情報>", "カード番号 : JE*****0000", "カード残高 : 990円"] -> green
nothing printed:           ["受領金額 600円", "適用税率:10%(税込)"]                 -> yellow, reason "payment not printed"
padded day:                ["精算時刻 2026年10月 4日(日) 09:16"]                    -> 2026-10-04, high
overnight:                 ["入庫時刻 2026年10月 5日(月) 22:10", "精算時刻 2026年10月 6日(火) 07:30"] -> 2026-10-06, high
no year on entry lines:    ["入庫時刻 10月23日 18時03分", "2026年10月23日19時12分 発行"] -> 2026-10-23, high
```

## Needs photos before the rules can be trusted

QR payments (PayPay and similar), taxis, supermarket self-checkout, drugstores, home centers, restaurants, train stations and online orders. Cash receipts that do not say 現金 are the highest value.
