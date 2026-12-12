# Receipt Lens

An iPhone app that reads Japanese receipts through the camera and shows, in English, how the receipt was paid, the date, and what kind of receipt it is. Everything happens on the phone. Nothing is saved or sent anywhere.

I built it because I am still learning to read Japanese and the receipts that come through my school are hard to sort quickly.

![Design preview](docs/receipt-lens-demo.gif)

*The picture above is the design preview I drew while planning, with made-up receipts. It is not a recording of the app.*

## What it does

- **Colour banner:** blue is credit card, red is cash, green is IC card or PayPay, yellow is "Check this", gray is "not a receipt".
- **Never guesses:** blue or red needs at least two matching signals and no conflict. Otherwise the banner is yellow.
- **Dates:** highlights the date, including Japanese era dates such as 令和8年10月3日, and checks a printed weekday against the calendar to catch a misread digit. When a receipt prints several dates, the one with a payment label wins.
- **Receipt kind:** a category label, with "Mixed" when more than one is found.
- **Auto-hold:** the overlay locks onto a receipt until you tap X. There is a light button for dim rooms and a photo button for one sharp still.
- **Study words:** words from my own list are underlined. Tap one for the meaning and reading, and add it to a quiz.
- **Tax tips:** a short general tip for each receipt type, with an official source link and the date it was last checked. These are not tax advice and they are not yet reviewed by an accountant.
- **Settings:** editable word rules, card nicknames (last 4 digits only), export and import as JSON.

## Rules I set for the project

1. On the device only. No network calls, no analytics, no cloud AI.
2. Nothing saved: no photos, no camera frames, no receipt text. Only settings are stored.
3. No tax calculation.
4. Only free Apple frameworks.

## How it is built

| Part | What it is |
| --- | --- |
| `ReceiptLensCore/` | A Swift package with no screens and no camera. Plain functions turn lines of recognized text into a payment method, a date and a category. It has unit tests written from sample receipt text, so most bugs are fixed without a phone. |
| `app/ReceiptLens/` | The SwiftUI app: camera (Apple Vision text reading), overlay, settings, study words and quiz. |
| `config/rules.json` | The word rules and the date patterns. Edit these to change how receipts are sorted. |
| `config/glossary.json` | A glossary of receipt words with English meanings. |
| `docs/` | Decisions, build plan, receipt types, and tax tips with sources. |

`ReceiptCheck` (in the package) runs the same text reading and rules on photos in a local `samples/` folder and reports how many got the expected banner. `samples/` holds real receipts, so it is git-ignored and never committed.

## Run the tests

On a Mac with Xcode installed:

```
cd ReceiptLensCore
swift test
```

## Build the app

1. Open `app/ReceiptLens/ReceiptLens.xcodeproj` in Xcode.
2. Copy `app/ReceiptLens/Signing.local.example.xcconfig` to `Signing.local.xcconfig` (it is git-ignored) and put your Apple team ID in it.
3. Choose your iPhone and press Run. The camera and Apple's Translation feature need a real iPhone: the Simulator cannot run them.

The core job works on iOS 16 and later. Full-sentence translation needs iOS 18 and is an optional extra.

## Status

Runs on my iPhone. The rules are still being tuned against real receipts, and the tax tips have not been reviewed by an accountant yet. I have not published it to the App Store.
