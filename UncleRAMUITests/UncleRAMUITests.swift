//
//  UncleRAMUITests.swift
//  UncleRAMUITests
//
//  Created by 村石 拓海 on 2024/05/12.
//

import XCTest

final class UncleRAMUITests: XCTestCase {
    override func setUpWithError() throws {
        // UI テストでは失敗した時点で即座に止める
        continueAfterFailure = false
    }

    /// 起動する。初回の案内を閉じたかは、起動引数（UserDefaults の引数のドメイン）で決めて、前のテストの状態に左右されないようにする
    @MainActor
    private func launch(
        acknowledgedSafetyNotice: Bool = true,
        tapToDonate: Bool = false,
        completedFirstRound: Bool? = nil,
        showsBenchButton: Bool = false
    ) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-hasAcknowledgedSafetyNotice", acknowledgedSafetyNotice ? "YES" : "NO"]
        app.launchArguments += ["-tapToDonate", tapToDonate ? "YES" : "NO"]
        app.launchArguments += ["-showsBenchButton", showsBenchButton ? "YES" : "NO"]
        // Game Center のサインインの画面が出ると流れが止まるので、UI テストでは始めない
        app.launchArguments += ["-disableGameCenter", "YES"]
        if let completedFirstRound {
            // デイリーの欄を出すかどうかと、今日のデイリーの記録（文字を渡すとデータとして読めず、記録なしになる）
            app.launchArguments += ["-hasCompletedFirstRound", completedFirstRound ? "YES" : "NO", "-dailyRecord.v1", "none"]
        }
        app.launch()
        return app
    }

    /// タイトルの「献上をはじめる」から、速達便のラウンド画面に入る
    @MainActor
    private func openRound(_ app: XCUIApplication) {
        let start = app.buttons["献上をはじめる"]
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        start.tap()
        XCTAssertTrue(app.buttons["献上する"].waitForExistence(timeout: 5))
    }

    /// 最初の起動では、初回の案内が出る。「承知しました」で閉じると、タイトルが使えるようになる
    @MainActor
    func testFirstLaunchShowsSafetyNotice() throws {
        let app = launch(acknowledgedSafetyNotice: false)

        let acknowledge = app.buttons["承知しました"]
        XCTAssertTrue(acknowledge.waitForExistence(timeout: 5))
        acknowledge.tap()
        let dismissed = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: acknowledge)
        wait(for: [dismissed], timeout: 5)
        XCTAssertTrue(app.buttons["献上をはじめる"].isHittable)
    }

    /// 起動するとタイトルが出て、「献上をはじめる」で速達便のラウンド画面（長押しのボタン）に入る。
    /// 開発用の「計測」ボタンは、既定では出さない（#51）
    @MainActor
    func testTitleStartsExpressRound() throws {
        let app = launch()

        openRound(app)
        XCTAssertFalse(app.buttons["計測"].exists)
    }

    /// 右上の「計測」を押すと、計測のメニューが開く（紙の画像などの飾りがタップを吸い取らないこと）
    @MainActor
    func testBenchMenuOpens() throws {
        let app = launch(showsBenchButton: true)
        openRound(app)

        let bench = app.buttons["計測"]
        XCTAssertTrue(bench.waitForExistence(timeout: 5))
        bench.tap()
        XCTAssertTrue(app.buttons["100 ラウンド（全体を乱数で埋める）"].waitForExistence(timeout: 5))
    }

    /// 長押しして離すと、結果（もう一度献上する）が出る。1.5 秒では枠の 15% ほどなので、回収ラインには届かない。
    /// 結果の「タイトルへ」でタイトルに戻る
    @MainActor
    func testHoldAndReleaseShowsResult() throws {
        let app = launch()
        openRound(app)

        app.buttons["献上する"].press(forDuration: 1.5)
        XCTAssertTrue(app.buttons["もう一度献上する"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["ラインはここだった"].exists)

        app.buttons["タイトルへ"].tap()
        XCTAssertTrue(app.buttons["献上をはじめる"].waitForExistence(timeout: 5))
    }

    /// 設定「タップで献上」のときは、1 回目のタップで献上を始め、もう一度タップすると納品する
    @MainActor
    func testTapToDonateStartsAndDelivers() throws {
        let app = launch(tapToDonate: true)
        openRound(app)

        let button = app.buttons["献上する"]
        button.tap()
        sleep(1)
        button.tap()
        XCTAssertTrue(app.buttons["もう一度献上する"].waitForExistence(timeout: 5))
    }

    /// 練習ラウンドを終えるまでは、タイトルにデイリーの欄を出さない
    @MainActor
    func testDailyIsHiddenBeforeFirstRound() throws {
        let app = launch(completedFirstRound: false)

        XCTAssertTrue(app.buttons["献上をはじめる"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["挑戦する"].exists)
    }

    /// デイリーは 1 日 1 回。結果には「もう一度献上する」を出さず、タイトルの欄は「本日は献上済み」になる
    @MainActor
    func testDailyIsPlayableOncePerDay() throws {
        let app = launch(completedFirstRound: true)

        let challenge = app.buttons["挑戦する"]
        XCTAssertTrue(challenge.waitForExistence(timeout: 5))
        challenge.tap()
        let button = app.buttons["献上する"]
        XCTAssertTrue(button.waitForExistence(timeout: 5))
        button.press(forDuration: 1.5)

        let backToTitle = app.buttons["タイトルへ"]
        XCTAssertTrue(backToTitle.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["もう一度献上する"].exists)
        backToTitle.tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '本日は献上済み'")).firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["挑戦する"].exists)
    }

    /// タイトルの「ランキング」でランキングが開き、サインインしていなくても自分の最高記録が見られる
    @MainActor
    func testRankingOpensWithPersonalBests() throws {
        let app = launch()

        let ranking = app.buttons["ランキング"]
        XCTAssertTrue(ranking.waitForExistence(timeout: 5))
        ranking.tap()
        XCTAssertTrue(app.staticTexts["自分の最高記録"].waitForExistence(timeout: 5))
        app.buttons["閉じる"].tap()
        XCTAssertTrue(app.buttons["献上をはじめる"].waitForExistence(timeout: 5))
    }

    /// タイトルの「?」で遊び方の 3 コマが開き、「閉じる」（×）で閉じる
    @MainActor
    func testHowToPlayOpensAndCloses() throws {
        let app = launch()

        let help = app.buttons["遊び方"]
        XCTAssertTrue(help.waitForExistence(timeout: 5))
        help.tap()
        let close = app.buttons["閉じる"]
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        close.tap()
        let dismissed = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: close)
        wait(for: [dismissed], timeout: 5)
        XCTAssertTrue(app.buttons["献上をはじめる"].isHittable)
    }

    /// タイトルの「設定」で設定が開き、「閉じる」でタイトルに戻る
    @MainActor
    func testSettingsOpensAndCloses() throws {
        let app = launch()

        let settings = app.buttons["設定"]
        XCTAssertTrue(settings.waitForExistence(timeout: 5))
        settings.tap()
        XCTAssertTrue(app.switches.firstMatch.waitForExistence(timeout: 5))
        // いちばん下の著作権表示（#55）。年と名義は訳さない
        XCTAssertEqual(app.staticTexts["settingsCopyright"].label, "© 2026 Takumi Muraishi")
        app.buttons["閉じる"].tap()
        XCTAssertTrue(app.buttons["献上をはじめる"].waitForExistence(timeout: 5))
    }

    /// 設定のバージョン表記を続けて 5 回タップすると、ラウンドの画面に「計測」ボタンが出る（#51。Debug ビルドなので切り替えられる）
    @MainActor
    func testVersionTapsShowBenchButton() throws {
        let app = launch()

        let settings = app.buttons["設定"]
        XCTAssertTrue(settings.waitForExistence(timeout: 5))
        settings.tap()
        let version = app.staticTexts["settingsVersion"]
        XCTAssertTrue(version.waitForExistence(timeout: 5))
        // 1 回ずつ tap() すると、負荷の高い CI ではタップの間が 2 秒を越えて数え直しになることがあるので、5 回を 1 つの操作で送る
        // （複数回のタップを 1 つで送る API は iOS にしか無い。Mac の UI テストはビルドだけで、流していない）
        #if os(iOS)
        version.tap(withNumberOfTaps: 5, numberOfTouches: 1)
        #else
        for _ in 0..<5 {
            version.click()
        }
        #endif
        XCTAssertTrue(app.staticTexts["計測ボタンを出しました"].waitForExistence(timeout: 5))
        app.buttons["閉じる"].tap()

        openRound(app)
        XCTAssertTrue(app.buttons["計測"].waitForExistence(timeout: 5))
    }

    /// 回収されたら、結果の前に回収演出が出る。演出の終わりに出る「結果を見る」で、結果（ラインを明かす画面）に進む。
    /// 遊んで回収させると時間がかかり、ラインも乱数で決まるので、撮影モードの回収演出の場面で確かめる
    @MainActor
    func testCollectEffectLeadsToResult() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-screenshot-demo", "-screenshot-scene", "collect"]
        app.launch()

        let showResult = app.buttons["結果を見る"]
        XCTAssertTrue(showResult.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["端末のメモリはすでに解放済みです"].exists)
        showResult.tap()
        XCTAssertTrue(app.buttons["もう一度献上する"].waitForExistence(timeout: 5))
        XCTAssertFalse(showResult.exists)
    }

    /// 結果の「明細書をシェア」で共有のプレビューが開き、画像の大きさと、画像・文字を切り替えられる。「閉じる」で結果に戻る
    @MainActor
    func testShareStatementOpensPreview() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-screenshot-demo", "-screenshot-scene", "delivered"]
        app.launch()

        let share = app.buttons["明細書をシェア"]
        XCTAssertTrue(share.waitForExistence(timeout: 5))
        share.tap()
        let story = app.buttons["9:16 ストーリー用"]
        XCTAssertTrue(story.waitForExistence(timeout: 5))
        story.tap()
        XCTAssertTrue(app.buttons["画像を保存"].exists)

        app.buttons["文字"].tap()
        XCTAssertTrue(app.buttons["文字をコピー"].waitForExistence(timeout: 5))

        let close = app.buttons["閉じる"]
        close.tap()
        let dismissed = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: close)
        wait(for: [dismissed], timeout: 5)
        XCTAssertTrue(app.buttons["もう一度献上する"].exists)
    }

    /// 長押しして離した結果から、共有のプレビューの「動画」を選ぶと、記録からリプレイ動画を作り、「共有する…」「動画を保存」が出る
    @MainActor
    func testShareVideoMakesReplayFromRecordedRound() throws {
        let app = launch()
        openRound(app)

        app.buttons["献上する"].press(forDuration: 1.5)
        let share = app.buttons["明細書をシェア"]
        XCTAssertTrue(share.waitForExistence(timeout: 5))
        share.tap()
        let videoTab = app.buttons["動画"]
        XCTAssertTrue(videoTab.waitForExistence(timeout: 5))
        videoTab.tap()

        // 書き出しは 1 秒ほど（混んだ CI でも長めに待つ）
        let done = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "動画ができました")).firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: 90))
        XCTAssertTrue(app.buttons["動画を保存"].exists)
        XCTAssertTrue(app.buttons["共有する…"].exists)

        app.buttons["閉じる"].tap()
        XCTAssertTrue(app.buttons["もう一度献上する"].waitForExistence(timeout: 5))
    }
}
