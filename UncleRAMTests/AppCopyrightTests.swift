import Foundation
import Testing
@testable import UncleRAM

/// アプリ内の著作権表示（設定のいちばん下）
struct AppCopyrightTests {
    /// App Store の著作権表示（リポジトリの `AppStore/metadata/shared.json`）。読めない環境では nil。
    /// Mac では読まない。リポジトリがデスクトップの下にあると、テストを動かすアプリがファイルへのアクセスの許可を待って止まるため
    /// （LEARNINGS.md「テスト」）。iOS Simulator の Unit テスト（手元と CI）で確かめる
    nonisolated private static let sharedMetadata: Data? = {
        #if os(macOS)
        return nil
        #else
        let repository = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        return try? Data(contentsOf: repository.appendingPathComponent("AppStore/metadata/shared.json"))
        #endif
    }()

    /// 年と名義は LICENSE の 1 行目と同じ
    @Test
    func noticeHasYearAndHolder() {
        #expect(AppCopyright.notice == "© 2026 Takumi Muraishi")
    }

    /// アプリ内の著作権表示は、App Store の著作権表示と同じ文字にする
    @Test(.enabled(if: sharedMetadata != nil, "リポジトリの shared.json を読めない環境（Mac）では確かめない"))
    func noticeMatchesAppStoreMetadata() throws {
        let data = try #require(Self.sharedMetadata)
        let metadata = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(metadata["copyright"] as? String == AppCopyright.notice)
    }
}
