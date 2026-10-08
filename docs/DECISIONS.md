# Receipt Lens: decisions

Last updated 2026-10-08. The full planning document is saved in Claude as "Receipt Lens: decision document".

## Settled
| Topic | Decision |
| --- | --- |
| Platform | Native iPhone app, iPhone only |
| Where it runs | On the phone, works offline |
| Saving | Nothing saved: no photos, no receipts |
| Budget | $0, no cloud AI, no servers |
| Users | Owner and team, all on iPhone. The team reads Japanese, the owner does not |
| Role | Sorter and teacher. The accountant does the rest after scanning |
| Receipt types | Printed receipts only. Handwriting is not supported at first |
| Install | TestFlight (builds last 90 days) |
| Name | Receipt Lens. Private repo `receipt-lens-jp` |

## Version 1 features
1. Live translation to English with a colored payment banner.
2. Date highlight, including Japanese era dates such as 令和8年.
3. Category label, with "Mixed" at the bottom when more than one is found.
4. Auto-hold: the overlay locks on a receipt until the user taps X. A manual freeze button is the backup.
5. A light button for dim rooms, and a "this doesn't look like a receipt" message.
6. Settings: editable word rules and card nicknames (last 4 digits only, never a full number).
7. Tap-for-tip: a short tax tip with a source link and a last-checked date.
8. Study words: words from the owner's list get a purple underline. Tapping one shows the meaning and reading and offers "add to quiz". The quiz is its own screen.

## Added after the owner's first phone test (2026-10-08)
9. Summary card under the banner: company, date and time, what it is, card or payment.
10. Main menu at launch: Start scanning, set-up steps (add cards, download Japanese translation), quiz, settings.
11. Photo button: reads one sharp still photo (auto flash, quality first) for low light. The photo is not saved.
12. Clean scan screen: only the banner and summary by default; "Show all lines" per scan, or always via Settings.

## Later, only if wanted
- A small tick when a registration number (T plus 13 digits) or a tax-rate marker is printed. It shows what is printed and calculates nothing.
- Handwritten receipts.
- A session counter.

## Dropped
Reading receipts aloud, any tax calculation, saving receipts or photos.

## Banner rules
| Banner | Meaning |
| --- | --- |
| Blue | Credit card (shows the brand, and the card nickname if the last 4 digits match) |
| Red | Cash |
| Green | Other payment: Suica, PASMO, PayPay and similar |
| Yellow | Check this: unsure, nothing clear found, or too dark |
| Gray | Not a receipt |

Blue and red appear only when at least two signals agree. Otherwise the banner is yellow.

## Devices
- Owner's phone: iPhone 14. The team's oldest model is not yet known.
- Core tier, iOS 16 and up: Japanese text reading, payment colors, date, category, study words, receipt glossary.
- Full tier, iOS 18 and up: adds Apple's full-sentence translation for lines the glossary does not cover.
- On the core tier, lines the glossary does not know stay in Japanese with a yellow flag.

## Facts found by search (confirm before relying on them)
- TestFlight builds stay available for 90 days after upload. Builds for members of the App Store Connect team do not need TestFlight App Review.
- Apple's Vision text reader supports Japanese on-device. Confirmed 2026-10-08 on the owner's iPhone 14: ja-JP is listed as supported and reading of a real receipt is good. The app uses camera + Vision (VNRecognizeTextRequest revision 3, iOS 16+) rather than DataScannerViewController, which needs an A12 chip or newer and has no light control.
- Apple's in-app Translation (`translationTask`, `TranslationSession`, `LanguageAvailability`) needs iOS 18 and does not run in the iOS Simulator. Confirmed 2026-10-08 in Apple's documentation (developer.apple.com/documentation/translation) and the WWDC24 session "Meet the Translation API", which says it uses on-device models that iOS downloads once after the person approves. The app only translates when the language is already downloaded; the download starts from Settings. Not yet tested on a real iPhone.

## Open questions
- [ ] What is the oldest iPhone on the team? If all run iOS 18, the two-tier setup can go.
- [ ] Is the Apple account a paid developer account that can use TestFlight?
- [ ] Will the accountant review the tax tips, and in what format?
- [ ] About 30 sample receipts to test the rules (the owner chooses what to share).
- [ ] Which receipt categories does the school use now, and what will be added later?
- [ ] Is "Receipt Lens" available as an app name in App Store Connect?
- [ ] Does the accountant want a registration-number tick?
- [ ] Who uploads a new TestFlight build every 90 days?
