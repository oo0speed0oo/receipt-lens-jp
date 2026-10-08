# Build plan

Do one step at a time. After each step: say how to test it, then commit.

## Step 1: Project and repo
- Check Xcode is installed (`xcodebuild -version`) and which iOS SDK it has.
- Guide the owner to create the Xcode project: File > New > Project > iOS > App. Name `ReceiptLens`, interface SwiftUI, language Swift. Save it inside this folder in `app/`. Ask for the owner's reverse-domain id (the one used for their other apps) for the bundle id.
- Set the minimum iOS version to 16.0.
- Run `git init`, make the first commit, and create the private GitHub repo `receipt-lens-jp`.
- Done when: the empty app runs on the owner's iPhone 14.

## Step 2: Camera and Japanese text reading
- Check Apple's documentation, then choose between DataScannerViewController and AVCaptureSession with Vision text recognition (`VNRecognizeTextRequest`, language `ja-JP`). Do not assume Japanese works in the first one: test on the phone.
- Show the recognized lines as plain text on screen. No colors yet.
- Done when: pointing the phone at a real receipt shows readable Japanese lines. Nothing is stored or logged.

## Step 3: ReceiptLensCore
- Create the Swift package. Write pure functions from lines of text to a result: payment method, date, categories, and a confidence level.
- Load `config/rules.json` and `config/glossary.json`.
- Normalize each line first (Unicode NFKC) so full-width letters and digits match the rules.
- Payment rule: each keyword has a weight. A method needs a total of at least `minScore`. Cash and card also need at least two different keywords (`minSignalsCashCard`); overlapping keywords count once. If two methods both reach it, the result is yellow.
- Date rule: use the patterns and era table in the rules file. Drop matches that overlap an earlier pattern's match. Ignore impossible dates. If several dates are found, prefer the one next to a time (HH:MM), then the one nearest the top. If it is still unclear, show yellow.
- Write unit tests with sample strings, including era dates, full-width text, card receipts, cash receipts, a card receipt that only says クレジットカード (must be yellow), and receipts with conflicting words.
- Done when: `swift test` passes.

## Step 4: The overlay
- Banner (blue, red, green, yellow, gray), date highlight, translated lines in the banner color, category label with "Mixed".
- Match docs/receipt-lens-demo.gif.
- Done when: it looks like the GIF on the phone.

## Step 5: Hold, light, and not-a-receipt
- Auto-hold: when the same text is steady for about a second, lock the overlay until the user taps X.
- Manual freeze button as a backup. Light button using the camera torch.
- "Doesn't look like a receipt" message when too few receipt signals are found.
- Done when: all three work with real receipts.

## Step 6: Settings
- Edit rules (word, color, label, category), card nicknames (brand plus last 4 digits), import and export as JSON.
- Done when: a new word added in Settings changes the next scan without an app update.

## Step 7: Study words and quiz
- Study word list, purple underline in the scan, tap for meaning and reading, "add to quiz", and a separate quiz screen.
- Done when: the quiz never covers the main banner.

## Step 8: Tax tips
- For each category, search official Japanese sources (for example the National Tax Agency, nta.go.jp). Open each page. Write a short tip with the source link and a last-checked date.
- Unverifiable points are labeled as unverified.
- The owner takes the tips to the accountant for review.
- Done when: every tip has a source, a date, and the "accountant decides" note.

## Step 9: Test and ship
- Test on about 30 real receipts. Fix rules from the failures, not by guessing.
- Add camera permission text and answer the App Store privacy form with "no data collected".
- Upload to TestFlight and invite the team.
- Done when: the team can install it and scan.
