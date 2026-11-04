import Foundation
import Testing
@testable import ReceiptLensCore

/// Tests use the real files in config/, so a broken rules file fails here first.
private let configFolder = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent() // ReceiptLensCoreTests
    .deletingLastPathComponent() // Tests
    .deletingLastPathComponent() // ReceiptLensCore
    .deletingLastPathComponent() // repo root
    .appendingPathComponent("config")

private let rules = try! Rules.load(from: Data(contentsOf: configFolder.appendingPathComponent("rules.json")))
private let glossary = try! Glossary.load(from: Data(contentsOf: configFolder.appendingPathComponent("glossary.json")))
private let thisYear = 2026

private func date(_ lines: [String]) -> DateResult {
    readDate(lines: lines, rules: rules, currentYear: thisYear)
}

// MARK: - Config files

@Test func configFilesLoad() {
    #expect(rules.minSignalsCashCard == 2)
    #expect(Set(rules.payment.keys) == Set(PaymentMethod.allCases))
    #expect(rules.dates.patterns.allSatisfy { (try? NSRegularExpression(pattern: $0.regex)) != nil })
    #expect(glossary.entries.count >= 50)
}

// MARK: - Payment

@Test func cashReceiptIsRed() {
    let result = readPayment(lines: ["領収書", "合計 ¥1,200", "お預り ¥2,000", "お釣り ¥800"], rules: rules)
    #expect(result.banner == .red)
    #expect(result.method == .cash)
}

@Test func cardReceiptIsBlueWithBrand() {
    let result = readPayment(lines: ["クレジット", "VISA", "承認番号 123456", "合計 ¥3,300"], rules: rules)
    #expect(result.banner == .blue)
    #expect(result.cardBrand == "VISA")
}

@Test func fullWidthLettersMatch() {
    let result = readPayment(lines: ["クレジット ＶＩＳＡ"], rules: rules)
    #expect(result.banner == .blue)
    #expect(result.cardBrand == "VISA")
}

@Test func halfWidthKatakanaMatches() {
    // ｸﾚｼﾞｯﾄ is half-width クレジット, common on older printers.
    let result = readPayment(lines: ["ｸﾚｼﾞｯﾄ", "JCB"], rules: rules)
    #expect(result.banner == .blue)
}

@Test func oneCardWordAloneIsYellow() {
    // クレジットカード contains クレジット and カード but is one signal, and blue needs two.
    let result = readPayment(lines: ["クレジットカード"], rules: rules)
    #expect(result.banner == .yellow)
    #expect(result.signals[.card] == ["クレジットカード"])
}

@Test func oneCashWordAloneIsYellow() {
    #expect(readPayment(lines: ["現金 ¥500"], rules: rules).banner == .yellow)
}

@Test func sameWordTwiceIsStillOneSignal() {
    #expect(readPayment(lines: ["現金", "現金"], rules: rules).banner == .yellow)
}

@Test func conflictingCashAndCardIsYellow() {
    let result = readPayment(lines: ["現金", "お釣り", "クレジット", "VISA"], rules: rules)
    #expect(result.banner == .yellow)
    #expect(result.method == nil)
}

@Test func payPayIsGreen() {
    #expect(readPayment(lines: ["PayPay ¥980"], rules: rules).banner == .green)
}

@Test func suicaIsGreen() {
    #expect(readPayment(lines: ["交通系IC", "残高 ¥1,234"], rules: rules).banner == .green)
}

@Test func nothingFoundIsYellow() {
    #expect(readPayment(lines: ["合計 ¥500"], rules: rules).banner == .yellow)
}

@Test func wholeWordDoesNotMatchInsideOtherWords() {
    // "iD" must not match inside "Paid"; "VISA" must not match inside "ADVISAR".
    let result = readPayment(lines: ["Paid", "ADVISAR"], rules: rules)
    #expect(result.scores[.other] == nil)
    #expect(result.scores[.card] == nil)
}

@Test func wholeWordMatchesNextToJapanese() {
    // Japanese has no spaces, so VISA right before 決済 still counts.
    let result = readPayment(lines: ["VISA決済", "承認番号 0001"], rules: rules)
    #expect(result.banner == .blue)
}

// MARK: - Dates

@Test func westernKanjiDate() {
    #expect(date(["2026年10月3日"]).best?.date == ReceiptDate(year: 2026, month: 10, day: 3))
}

@Test func reiwaEraDate() {
    let result = date(["令和8年10月3日"])
    #expect(result.best?.date == ReceiptDate(year: 2026, month: 10, day: 3))
    #expect(result.confidence == .high)
}

@Test func reiwaFirstYear() {
    #expect(date(["令和元年5月1日"]).best?.date == ReceiptDate(year: 2019, month: 5, day: 1))
}

@Test func heiseiEraDate() {
    #expect(date(["平成30年4月1日"]).best?.date == ReceiptDate(year: 2018, month: 4, day: 1))
}

@Test func dateBeforeEraStartIsIgnored() {
    // Reiwa began 2019-05-01, so 令和元年4月1日 does not exist.
    #expect(date(["令和元年4月1日"]).best == nil)
}

@Test func eraLetterDateIsOneDateNotTwo() {
    let result = date(["R08.10.03"])
    #expect(result.best?.date == ReceiptDate(year: 2026, month: 10, day: 3))
    #expect(result.candidates.count == 1)
    #expect(result.confidence == .high)
}

@Test func slashDateIsOneDateNotTwo() {
    let result = date(["2026/10/03 12:30"])
    #expect(result.candidates.count == 1)
    #expect(result.best?.patternID == "western_separated")
}

@Test func fullWidthDigits() {
    #expect(date(["２０２６年１０月３日"]).best?.date == ReceiptDate(year: 2026, month: 10, day: 3))
}

@Test func impossibleDateIsIgnored() {
    #expect(date(["2026/02/30"]).best == nil)
}

@Test func yearTooFarAheadIsIgnored() {
    #expect(date(["2099/01/01"]).best == nil)
}

@Test func shortYearIsLowConfidence() {
    let result = date(["26/10/03"])
    #expect(result.best?.date == ReceiptDate(year: 2026, month: 10, day: 3))
    #expect(result.confidence == .low)
}

@Test func sameDatePrintedTwiceIsHighConfidence() {
    let result = date(["2026年10月3日", "令和8年10月3日"])
    #expect(result.confidence == .high)
}

@Test func dateNextToTimeWins() {
    let result = date(["有効期限 2027/01/31", "2026/10/03 14:05"])
    #expect(result.best?.date == ReceiptDate(year: 2026, month: 10, day: 3))
    #expect(result.confidence == .high)
}

@Test func twoDatesWithoutTimeIsTopButLowConfidence() {
    let result = date(["2026/10/03", "2026/09/30"])
    #expect(result.best?.date == ReceiptDate(year: 2026, month: 10, day: 3))
    #expect(result.confidence == .low)
}

@Test func priceIsNotADate() {
    #expect(date(["合計 ¥1,200", "TEL 03-1234-5678"]).best == nil)
}

// MARK: - Categories

@Test func singleCategory() {
    let result = readCategories(lines: ["タクシー料金"], rules: rules)
    #expect(result.found.map(\.id) == ["transportation"])
    #expect(!result.isMixed)
}

@Test func twoCategoriesIsMixed() {
    let result = readCategories(lines: ["弁当 ¥500", "ノート ¥200"], rules: rules)
    #expect(Set(result.found.map(\.id)) == ["food", "supplies"])
    #expect(result.isMixed)
}

@Test func noCategory() {
    #expect(readCategories(lines: ["合計 ¥500"], rules: rules).found.isEmpty)
}

// MARK: - Glossary

@Test func glossaryFindsWords() {
    let matches = glossaryMatches(in: "合計 ¥1,200 (税込)", glossary: glossary)
    #expect(matches.map(\.entry.en) == ["Total", "Tax included"])
}

@Test func glossaryPrefersLongestWord() {
    // お支払方法 contains 支払; only the longer entry should show.
    let matches = glossaryMatches(in: "お支払方法", glossary: glossary)
    #expect(matches.map(\.entry.jp) == ["お支払方法"])
}

// MARK: - Whole receipt

@Test func fullCashReceipt() {
    let lines = [
        "ファミリーマート",
        "領収書",
        "2026年10月3日(土) 12:30",
        "おにぎり ¥150",
        "ノート ¥200",
        "合計 ¥350",
        "お預り ¥1,000",
        "お釣り ¥650",
    ]
    let result = readReceipt(lines: lines, rules: rules, currentYear: thisYear)
    #expect(result.payment.banner == .red)
    #expect(result.date.best?.date == ReceiptDate(year: 2026, month: 10, day: 3))
    #expect(result.date.best?.lineIndex == 2)
    #expect(result.categories.isMixed)
}

// MARK: - Line translation

@Test func translatesKnownWordsAndKeepsPrices() {
    let line = translateLine("合計 ¥1,200", glossary: glossary)
    #expect(line.english == "Total ¥1,200")
    #expect(!line.hasUnknownJapanese)
}

@Test func translatesWordsWithoutSpaces() {
    #expect(translateLine("現金お釣り", glossary: glossary).english == "Cash Change")
}

@Test func unknownJapaneseIsFlagged() {
    let line = translateLine("ラーメン 900", glossary: glossary)
    #expect(line.english == "ラーメン 900")
    #expect(line.hasUnknownJapanese)
}

@Test func latinOnlyLineIsNotFlagged() {
    #expect(!translateLine("VISA 1234", glossary: glossary).hasUnknownJapanese)
}

// MARK: - Not a receipt

@Test func menuIsNotAReceipt() {
    let result = readReceipt(lines: ["メニュー", "ラーメン 900"], rules: rules, currentYear: thisYear)
    #expect(!result.isReceipt)
    #expect(result.banner == .gray)
}

@Test func receiptWithTotalAndPriceIsAReceipt() {
    let result = readReceipt(lines: ["合計 ¥500"], rules: rules, currentYear: thisYear)
    #expect(result.isReceipt)
    #expect(result.banner == .yellow)
}

@Test func yenSignInFullWidthCounts() {
    #expect(readReceipt(lines: ["お会計 ￥1,000"], rules: rules, currentYear: thisYear).isReceipt)
}

@Test func priceInEnCounts() {
    #expect(readReceipt(lines: ["2026/10/03", "コーヒー 450円"], rules: rules, currentYear: thisYear).isReceipt)
}

// MARK: - Steadiness (auto-hold)

private let start = Date(timeIntervalSinceReferenceDate: 0)
private let sample = ["領収書", "2026年10月3日", "合計 ¥1,200", "現金 ¥2,000", "お釣り ¥800"]

@Test func similarReadingsAreSimilar() {
    // One character read differently should still count as the same receipt.
    let wobble = ["領収書", "2026年10月3日", "合計 ¥1,200", "現金 ¥2,000", "お釣リ ¥800"]
    #expect(textSimilarity(sample, wobble) >= 0.8)
}

@Test func differentReceiptsAreNotSimilar() {
    #expect(textSimilarity(sample, ["JR東日本", "乗車券 ¥1,980", "クレジット VISA"]) < 0.3)
}

/// Feeds readings at the given seconds and returns whether each one said "hold".
private func feed(_ readings: [(lines: [String], isReceipt: Bool, at: Double)]) -> [Bool] {
    var tracker = SteadinessTracker()
    return readings.map { tracker.update(lines: $0.lines, isReceipt: $0.isReceipt, at: start + $0.at) }
}

@Test func holdsAfterOneSteadySecond() {
    let held = feed([(sample, true, 0), (sample, true, 0.4), (sample, true, 0.8), (sample, true, 1.2)])
    #expect(held == [false, false, false, true])
}

@Test func movingTheCameraRestartsTheClock() {
    let other = ["JR東日本", "乗車券 ¥1,980"]
    let held = feed([(sample, true, 0), (sample, true, 0.8), (other, true, 1.2), (other, true, 1.6), (other, true, 2.2)])
    #expect(held == [false, false, false, false, true])
}

@Test func neverHoldsWhenNotAReceipt() {
    let held = feed((0..<10).map { (["メニュー"], false, Double($0)) })
    #expect(!held.contains(true))
}

// MARK: - Owner's settings

@Test func addedWordChangesTheResult() {
    // The Step 6 "done when": a new word changes the next scan.
    let lines = ["ゆうちょ払い", "合計 ¥500"]
    #expect(readPayment(lines: lines, rules: rules).banner == .yellow)
    var settings = UserSettings()
    settings.words = [WordRule(text: "ゆうちょ払い", payment: .other)]
    let edited = applying(settings, to: rules, glossary: glossary)
    #expect(readPayment(lines: lines, rules: edited.rules).banner == .green)
}

@Test func addedWordCanSetCategoryAndEnglish() {
    var settings = UserSettings()
    settings.words = [WordRule(text: "ラーメン", categoryID: "food", english: "Ramen")]
    let edited = applying(settings, to: rules, glossary: glossary)
    #expect(readCategories(lines: ["ラーメン 900"], rules: edited.rules).found.map(\.id) == ["food"])
    #expect(translateLine("ラーメン 900", glossary: edited.glossary).english == "Ramen 900")
}

@Test func turnedOffWordIsIgnored() {
    #expect(readCategories(lines: ["渋谷駅前店"], rules: rules).found.map(\.id) == ["transportation"])
    var settings = UserSettings()
    settings.disabledDefaults = [WordKey.category("transportation", "駅")]
    let edited = applying(settings, to: rules, glossary: glossary)
    #expect(readCategories(lines: ["渋谷駅前店"], rules: edited.rules).found.isEmpty)
}

@Test func settingsRoundTripAsJSON() throws {
    var settings = UserSettings()
    settings.words = [WordRule(text: "ゆうちょ", payment: .other, strong: false)]
    settings.disabledDefaults = ["category.transportation:駅"]
    settings.cardNicknames = [CardNickname(brand: "VISA", last4: "1234", nickname: "School Visa")]
    #expect(try UserSettings.load(from: settings.encoded()) == settings)
}

@Test func importRejectsMoreThanFourDigits() {
    let json = #"{"cardNicknames":[{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","brand":"VISA","last4":"4111111111111111","nickname":"x"}]}"#
    #expect(throws: (any Error).self) { try UserSettings.load(from: Data(json.utf8)) }
}

@Test func emptyFileImportsAsNoEdits() throws {
    #expect(try UserSettings.load(from: Data("{}".utf8)) == UserSettings())
}

@Test func findsMaskedLastFourDigits() {
    #expect(printedCardLast4(lines: ["カード番号 ************1234"]) == ["1234"])
    #expect(printedCardLast4(lines: ["XXXX-XXXX-XXXX-5678"]) == ["5678"])
    #expect(printedCardLast4(lines: ["＊＊＊＊ ９９９９"]) == ["9999"])
    #expect(printedCardLast4(lines: ["TEL 03-1234-5678", "承認番号 123456"]).isEmpty)
}

@Test func nicknameMatchesBrandAndDigits() {
    let lines = ["クレジット VISA", "承認番号 0001", "************1234"]
    let payment = readPayment(lines: lines, rules: rules)
    let nicknames = [
        CardNickname(brand: "JCB", last4: "1234", nickname: "Wrong brand"),
        CardNickname(brand: "VISA", last4: "1234", nickname: "School Visa"),
    ]
    #expect(cardNickname(for: payment, lines: lines, nicknames: nicknames)?.nickname == "School Visa")
}

@Test func noNicknameForCash() {
    let lines = ["現金", "お釣り", "************1234"]
    let payment = readPayment(lines: lines, rules: rules)
    #expect(cardNickname(for: payment, lines: lines, nicknames: [CardNickname(brand: nil, last4: "1234", nickname: "x")]) == nil)
}

// MARK: - Study words and quiz

@Test func segmentsMarkGlossaryWords() {
    let line = translateLine("乗車券 ¥1,980", glossary: glossary)
    #expect(line.segments.map(\.text) == ["Train ticket", "¥1,980"])
    #expect(line.segments[0].entry?.jp == "乗車券")
    #expect(line.segments[1].entry == nil)
}

@Test func studyWordUnknownToGlossaryIsAdded() {
    var settings = UserSettings()
    settings.studyWords = [StudyWord(jp: "ランチ", reading: "ranchi", en: "Lunch")]
    let edited = applying(settings, to: rules, glossary: glossary)
    let line = translateLine("ランチ", glossary: edited.glossary)
    #expect(line.english == "Lunch")
    #expect(line.segments.first?.entry?.reading == "ranchi")
}

@Test func studyWordsSurviveSaving() throws {
    var settings = UserSettings()
    settings.studyWords = [StudyWord(jp: "乗車券", reading: "jōshaken", en: "Train ticket", inQuiz: true)]
    #expect(try UserSettings.load(from: settings.encoded()) == settings)
}

@Test func quizUsesOnlyQuizWords() {
    let words = [StudyWord(jp: "a", reading: "", en: "A", inQuiz: true), StudyWord(jp: "b", reading: "", en: "B")]
    #expect(QuizSession(words: words).remaining.map(\.jp) == ["a"])
}

@Test func quizAgainMovesCardToTheBack() {
    let words = ["a", "b"].map { StudyWord(jp: $0, reading: "", en: $0, inQuiz: true) }
    var quiz = QuizSession(words: words, shuffle: false)
    quiz.answer(knewIt: false)
    #expect(quiz.remaining.map(\.jp) == ["b", "a"])
    quiz.answer(knewIt: true)
    quiz.answer(knewIt: true)
    #expect(quiz.isFinished)
    #expect(quiz.answered == 3)
}

// MARK: - Tax tips (CLAUDE.md rule 6)

@Test func everyTipHasAnOfficialSourceAndDate() throws {
    for category in rules.categories {
        let tip = try #require(category.tip, "\(category.id) has no tip")
        #expect(!tip.text.isEmpty)
        #expect(!tip.sources.isEmpty, "\(category.id) tip has no source")
        for source in tip.sources {
            let host = URL(string: source.url)?.host ?? ""
            #expect(source.url.hasPrefix("https://") && host.hasSuffix("nta.go.jp"), "\(category.id): \(source.url) is not an official NTA page")
        }
        #expect(tip.lastChecked.wholeMatch(of: /\d{4}-\d{2}-\d{2}/) != nil, "\(category.id) tip has no last-checked date")
    }
}

// MARK: - Joining pieces into lines

@Test func piecesAtTheSameHeightBecomeOneLine() {
    let pieces = [
        TextPiece(box: CGRect(x: 0.6, y: 0.70, width: 0.2, height: 0.04), text: "¥650"),
        TextPiece(box: CGRect(x: 0.1, y: 0.80, width: 0.3, height: 0.04), text: "領収書"),
        TextPiece(box: CGRect(x: 0.1, y: 0.705, width: 0.2, height: 0.04), text: "弁当"),
    ]
    #expect(joinIntoRows(pieces) == ["領収書", "弁当  ¥650"])
}

// MARK: - Summary card: company name and time

private func store(_ lines: [String]) -> StoreName? {
    readReceipt(lines: lines, rules: rules, currentYear: thisYear).store
}

@Test func storeWithMarkerIsConfident() {
    let found = store(["ローソン 渋谷駅前店", "2026年10月3日 12:30", "合計 ¥500"])
    #expect(found?.name == "ローソン 渋谷駅前店")
    #expect(found?.confident == true)
}

@Test func customerNameWithSamaIsSkipped() {
    // On a formal 領収書 the top name with 様 is the customer; the issuer is lower down.
    let found = store(["領収書", "212イングリッシュ 様", "¥5,000", "上記正に領収いたしました", "株式会社 山田文具"])
    #expect(found?.name == "株式会社 山田文具")
    #expect(found?.confident == true)
}

@Test func topLineWithoutMarkerIsCheck() {
    let found = store(["JR東日本", "令和8年10月5日", "乗車券 ¥1,980"])
    #expect(found?.name == "JR東日本")
    #expect(found?.confident == false)
}

@Test func phoneAndPriceLinesAreNotStores() {
    #expect(store(["TEL 03-1234-5678", "¥500", "2026/10/03"]) == nil)
}

@Test func kanaNameGetsRomaji() {
    #expect(romajiIfKana("ローソン") == "rōson")
    #expect(romajiIfKana("山田文具") == nil)
}

@Test func timeIsKeptWithTheDate() {
    let result = date(["2026年10月5日(月) 12:30"])
    #expect(result.best?.time == "12:30")
    #expect(date(["2026年10月5日"]).best?.time == nil)
}

@Test func shopBranchNameDoesNotSetCategory() {
    let result = readReceipt(lines: ["ローソン 渋谷駅前店", "2026年10月5日 12:30", "弁当 ¥650", "合計 ¥650"], rules: rules, currentYear: thisYear)
    #expect(result.categories.found.map(\.id) == ["food"])
}

@Test func unmarkedStoreMustBeAboveTheDate() {
    #expect(store(["領収書", "26/10/06", "合計 ¥500", "カード"]) == nil)
}

@Test func paymentWordsAreNotStoreNames() {
    #expect(store(["クレジット", "2026/10/03", "合計 ¥500"]) == nil)
}

// MARK: - Date chosen by label (UPGRADE_BRIEF step 3)

@Test func overnightParkingUsesThePaymentDate() {
    // Both dates have a time; before this rule the top (entry) date won with low confidence.
    let result = date(["入庫時刻 2026年10月 5日(月) 22:10", "精算時刻 2026年10月 6日(火) 07:30"])
    #expect(result.best?.date == ReceiptDate(year: 2026, month: 10, day: 6))
    #expect(result.confidence == .high)
}

@Test func paymentLabelOnTheLineAboveCounts() {
    let result = date(["入場時刻", "2026/10/05 22:10", "出場時刻", "2026/10/06 07:30"])
    #expect(result.best?.date == ReceiptDate(year: 2026, month: 10, day: 6))
    #expect(result.confidence == .high)
}

@Test func entryDateIsIgnoredWhenAnotherDateExists() {
    let result = date(["入庫時刻 2026/10/05 22:10", "2026/10/06"])
    #expect(result.best?.date == ReceiptDate(year: 2026, month: 10, day: 6))
    #expect(result.confidence == .high)
}

@Test func entryDateAloneIsStillUsed() {
    let result = date(["入庫時刻 2026/10/05 22:10"])
    #expect(result.best?.date == ReceiptDate(year: 2026, month: 10, day: 5))
}

@Test func issuedDateWinsOverOtherDates() {
    let result = date(["有効期限 2027/01/31", "2026/10/20", "発行 2026/10/23"])
    #expect(result.best?.date == ReceiptDate(year: 2026, month: 10, day: 23))
    #expect(result.confidence == .high)
}

// MARK: - Weekday check (UPGRADE_BRIEF step 5)

@Test func rightWeekdayKeepsHighConfidence() {
    // 2026-10-06 is a Tuesday (火).
    let result = date(["精算時刻 2026年10月 6日(火) 07:30"])
    #expect(result.best?.date == ReceiptDate(year: 2026, month: 10, day: 6))
    #expect(result.best?.weekdayMatches == true)
    #expect(result.confidence == .high)
}

@Test func wrongWeekdayMeansCheck() {
    let result = date(["2026年10月 6日(水)"])
    #expect(result.best?.weekdayMatches == false)
    #expect(result.confidence == .low)
}

@Test func fullWidthBracketsAreRead() {
    #expect(date(["2026年10月4日（日）"]).best?.weekdayMatches == true)
}

@Test func noWeekdayPrintedIsNotChecked() {
    let result = date(["2026/10/06 07:30"])
    #expect(result.best?.weekdayMatches == nil)
    #expect(result.confidence == .high)
}

// MARK: - Why the banner is yellow (UPGRADE_BRIEF step 7)

@Test func receiptWithNoPaymentWordsSaysNotPrinted() {
    let result = readReceipt(lines: ["受領金額 600円", "適用税率:10%(税込)"], rules: rules, currentYear: thisYear)
    #expect(result.isReceipt)
    #expect(result.banner == .yellow)
    #expect(result.payment.reason == .notPrinted)
}

@Test func cardAndCashTogetherIsAConflict() {
    let reason = readPayment(lines: ["現金", "お釣り", "クレジット", "VISA"], rules: rules).reason
    #expect(reason == .conflict([.cash, .card]))
}

@Test func oneWeakWordIsNotEnough() {
    #expect(readPayment(lines: ["現金 ¥500"], rules: rules).reason == .notEnough)
}

@Test func clearPaymentHasNoReasonToShow() {
    #expect(readPayment(lines: ["お預り ¥1,000", "お釣り ¥350"], rules: rules).reason == .clear)
}

// UPGRADE_BRIEF test lines (made-up numbers): payment from slip and IC wording.

@Test func cashWithoutTheWordGenkinIsRed() {
    #expect(readPayment(lines: ["投入金額 500円", "釣銭金額 0円"], rules: rules).banner == .red)
}

@Test func narrowKatakanaCardSlipIsBlue() {
    #expect(readPayment(lines: ["ｸﾚｼﾞｯﾄｶｰﾄﾞ 100円", "承認No. 0000001"], rules: rules).banner == .blue)
}

@Test func transitICIsGreenNotCard() {
    #expect(readPayment(lines: ["<交通系電子マネー情報>", "カード番号 : JE*****0000", "カード残高 : 990円"], rules: rules).banner == .green)
}
