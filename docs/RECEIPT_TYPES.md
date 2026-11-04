# Types of receipts in Japan, and where the payment method shows

Written 2026-11-04. Each fact says where it came from: an official NTA page, a company or industry page (secondary), or "seen" on the owner's own receipts (nine photos, Oct 2026). Anything without a source is listed under "Gaps".

## 1. The kinds of paper you will meet

| Kind | What it is | Source |
| --- | --- | --- |
| レシート | Printed by the register at a convenience store, supermarket or restaurant. Shows the payment method and change. Usually no buyer name. | [Stripe guide](https://stripe.com/en-pl/resources/more/ryoshusho) (secondary) |
| 領収書 / 領収証 | Proof that money was received, issued on request. The two spellings are used the same way. Should show date, amount, a description and names. | Stripe guide (secondary) |
| 利用明細書 | "Usage statement". Seen on a bicycle-parking machine (Ace Takasago) instead of 領収書. It still works as the receipt. | seen |
| 適格簡易請求書 | The invoice form used for receipts from shops, restaurants and taxis, where the buyer is unknown. It needs five things: issuer name and registration number (T plus 13 digits), date, description, total by tax rate, and the tax rate or the tax amount. No buyer name. | [NTA invoice Q&A 58](https://www.nta.go.jp/taxes/shiraberu/zeimokubetsu/shohi/keigenzeiritsu/pdf/qa/58.pdf) |
| 請求書 | A bill asking for money. Not a receipt. | |
| クレジットカード売上票 | The slip printed by the card terminal. Has お客様控え (customer copy), 加盟店控え (shop copy), sometimes カード会社控え. | [CREX guide](https://crexgroup.com/ja/creditcard/knowledge/credit-card-sales-slip-meaning/) (secondary) |
| 電子マネー売上票 / 決済レシート | Slip for IC card and e-money payments. The receipt title differs by brand. | [GMO e-money manual](https://gmo-fg.com/pdf/manual_e-money.pdf) |

The title word is not reliable. Seen: 領収書, 領収証, 利用明細書, and one receipt whose title printed badly. The app must not depend on the word 領収書.

## 2. How each payment method shows on the paper

| Payment | Words that show it | Source |
| --- | --- | --- |
| Cash | 現金, 現金領収金額, 現金入金額, お預り, お釣り / 釣銭 (printed even when it is 0円), 投入金額 (amount inserted), 釣銭金額 | seen, plus the starter rules. Some machines never print the word 現金 (投入金額 and 釣銭金額 only). |
| Credit card | クレジット支払 / クレジットカード, 承認番号 or 承認No., 会員番号 or 会員No. (number masked with *), 伝票番号 or 伝票No., 会社名 (card brand, for example AMEX), 支払区分 (一括 = one payment) | seen. Field list: CREX guide (secondary): 支払区分 can be 1回, 分割, リボ or ボーナス; the card number is masked and a few digits stay visible; the brand (VISA, Mastercard, JCB, American Express) is a field. |
| IC card (Suica and similar) | 交通系電子マネー情報 heading, カード番号 (masked), カード支払額, カード残高 (balance), 端末番号, 取引通番 | seen. The words カード番号, カード支払額 and カード残高 are not a credit card. |
| E-money slips from some terminals | 問い合わせ番号 (14 digits). The first four digits name the brand: 0002 Rakuten Edy, 0003 iD, 0004 QUICPay, 0005 transit IC, 0006 WAON, 0007 nanaco, 0009 SAPICA. | GMO e-money manual. Not seen on the owner's receipts yet. |
| Nothing printed | Only an amount received, for example 受領金額. The method cannot be known. | seen (Daiwa House Parking) |

Card numbers are shown in different ways. One terminal shows the first six and last four digits. Another shows only the last three digits plus the brand name. Matching a card nickname on "last 4 digits" alone will miss some receipts.

## 3. Tax lines

- Reduced-rate items are marked with a symbol and a legend line. The marker is not fixed: [a payroll-software guide](https://hcm-jinjer.com/blog/keihiseisan/reducedtax_receipt/) (secondary) says there is no rule on which mark to use and that a legend such as 「※印は軽減税率対象品目」 is expected. Seen: 「軽」 with the legend 「軽」は軽減税率対象商品です。
- Totals by rate are printed as 10%対象 and 8%対象 lines. Seen: (内税10%対象額), 適用税率:10%(税込), 消費税率 10%込, (8%対象) with (内消費税等).
- The NTA says the reduced rate covers food and drink (not alcohol, not eating in) and subscription newspapers: [No.6102](https://www.nta.go.jp/taxes/shiraberu/taxanswer/shohi/6102.htm). So a reduced-rate mark is a hint for "food".
- Planned, not yet law as of the NTA's September 2026 Q&A: food rate cut from 8% to 1% for two years from 2027-04-01, only if the Diet passes the bill. The Q&A's sample invoices use "＊" with the note 軽減税率対象. [NTA Q&A](https://www.nta.go.jp/taxes/shiraberu/zeimokubetsu/shohi/keigenzeiritsu/pdf/0026008-127_qa.pdf). Do not hard-code 8%.
- Registration number: T plus 13 digits. [NTA registration page](https://www.invoice-kohyo.nta.go.jp/about-toroku/index.html). Seen on all nine receipts. One prints it in full-width digits split over two lines.

## 4. Dates seen

- 2026年10月 4日(日): the day is padded with a space. This broke the starter date rule.
- 2026/10/09 and 2026-10-13.
- 10月23日 18時03分: no year, time written with 時 and 分. The year appears once, on the 発行 (issued) line.
- Parking receipts print two times: entry (入庫時刻, 入場時刻) and payment (精算時刻, 出場時刻). Other labels for the payment date seen: 利用日時, 取引日, 発行.
- The bracketed weekday agrees with the date on every receipt checked (six of six), so it can be used to catch a misread digit.

## 5. Gaps: no source found, need photos

- QR code payments (PayPay and similar): the PayPay help page opened describes a store-side export, not the printed line.
- Taxi receipts: only that a receipt must be kept for taxis regardless of amount ([Money Forward guide](https://biz.moneyforward.com/invoice/basic/56673/), secondary), nothing on the layout.
- Supermarket semi-self-checkout, drugstores, home centers, restaurants, train stations, and online orders such as Amazon.
