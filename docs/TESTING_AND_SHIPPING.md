# Step 9: test on real receipts, then ship

## 1. Test the rules on about 30 receipts (on the Mac)

1. Take clear photos of about 30 receipts with the iPhone. Mix card, cash, Suica/PayPay, and a few that are not receipts.
2. Make a folder named `samples` inside `receipt-lens-jp` and copy the photos in. This folder is never uploaded to GitHub.
3. Rename each photo so it starts with the right answer:

   | Start the name with | When the receipt was paid by |
   | --- | --- |
   | `card-` | credit card (blue) |
   | `cash-` | cash (red) |
   | `other-` | Suica, PASMO, PayPay and similar (green) |
   | `check-` | you are not sure yourself (yellow) |
   | `not-` | it is not a receipt (gray) |

   For example `card-01.jpg`, `cash-02.heic`, `other-03.jpg`.
4. Run the checker in the Terminal app:

   ```
   cd ~/Documents/receipt-lens-jp/ReceiptLensCore && swift run receipt-check
   ```

It reads each photo on the Mac the same way the app does, and prints one line per photo: expected color, the color the app chose, the date and the category. At the end it shows how many were right. Nothing is saved.

To see why one was wrong, add `--show-failures`. That prints the text it read from the wrong receipts, on screen only. Only share that text with Claude if you are happy to; it is receipt content.

The rules are fixed from the failures, not by guessing. Most fixes are a word added or turned off in `config/rules.json`. The owner can also do this from Settings in the app, but changes to `config/rules.json` reach everyone through the next build.

## 2. Privacy (already done)

- Camera permission text: "Receipt Lens uses the camera to read receipts on your iPhone. Nothing is saved or sent anywhere."
- Privacy manifest `PrivacyInfo.xcprivacy`: no tracking, no data collected.
- Release build checked: no network code, no logging of receipt text, and the only file written is the settings file.
- In App Store Connect, answer the App Privacy question **"Do you or your third-party partners collect data from this app?"** with **No**. The App Store then shows "Data Not Collected".

## 3. Upload to TestFlight

This needs a paid Apple Developer Program account.

1. In Xcode, at the top, choose **Any iOS Device (arm64)** as the destination.
2. Menu **Product > Archive**. Wait for the Organizer window.
3. Click **Distribute App**, choose **App Store Connect**, then **Upload**, and accept the defaults.
4. In [App Store Connect](https://appstoreconnect.apple.com), open the app, go to **TestFlight**, and add the team under **Internal Testing**. Team members install the **TestFlight** app on their iPhones and accept the invite.
5. Each build works for 90 days. Someone must upload a new build before then (see the open question in DECISIONS.md).
