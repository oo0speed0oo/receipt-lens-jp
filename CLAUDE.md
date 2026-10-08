# Receipt Lens (repo: receipt-lens-jp)

## What this is
A free iPhone app. The owner (cannot read Japanese, not a developer) and the team (read Japanese) point the camera at a Japanese receipt. The app reads it on the phone and shows, in English: how it was paid (a color banner), the date (highlighted), what kind of receipt it is, and a short tax tip. It is a sorter and a teacher. It is not accounting software and does not calculate tax.

Read these first:
- docs/DECISIONS.md: what is decided and why
- docs/BUILD_PLAN.md: the build order, one step at a time
- docs/receipt-lens-demo.gif: how the finished screen should look

## Hard rules
1. On-device only. No network calls, no analytics, no cloud AI, no third-party SDK that sends data out.
2. Nothing saved. No photos, camera frames, or recognized receipt text are written to disk or to logs. The only stored data is settings: rules, card nicknames, study words.
3. Budget is zero. Use only free Apple frameworks.
4. iPhone only. The core job must work on iOS 16 and up. Apple's Translation framework needs iOS 18, so it is an optional extra behind `#available` and the core must never depend on it.
5. Never guess. If unsure, show the yellow "Check this" banner. Blue (card) or red (cash) needs at least two matching signals and no conflict.
6. No tax calculation. Tax tips are general information for learning. Every tip needs an official source URL you actually opened and a last-checked date, and the accountant reviews it before the team relies on it. If you cannot verify something, say so. Never invent law.
7. Privacy: camera permission text in Info.plist, and the App Store privacy answer is "no data collected".

## Colors
Blue = credit card. Red = cash. Green = other (Suica, PayPay and similar). Yellow = check this. Gray = not a receipt. The date gets a yellow highlight. Study words get a purple underline.

## Architecture
- `ReceiptLensCore` (a Swift package with no UI and no camera): pure functions that turn lines of recognized text into a result (payment method, date, categories). It has unit tests built from sample strings. Most bugs get fixed here, and `swift test` runs without a phone.
- The app (SwiftUI): camera, overlay, auto-hold, light button, settings, study words, quiz.
- Rules live in `config/rules.json` and the receipt glossary in `config/glossary.json`. The app ships these as defaults. The owner's edits are stored on the phone and can be exported and imported as JSON.

## How to work with the owner
- The owner is not a developer. Use plain English, keep replies short, and say exactly what to tap in Xcode.
- Do one build-plan step at a time. After each step, say how to test it, then commit.
- Camera and translation must be tested on a real iPhone. The simulator cannot run Translation.
- Do not say something works unless it built or the tests passed. Say what you could not test.
- Check Apple documentation before relying on an API, and cite it. Do not assume a framework behaves a certain way.
- Do not add anything outside the version 1 list in docs/DECISIONS.md without asking.

## Git
- Private GitHub repo named `receipt-lens-jp`.
- `samples/` holds real receipts and is git-ignored. Never commit receipts, signing certificates, provisioning profiles, or Apple team details.
