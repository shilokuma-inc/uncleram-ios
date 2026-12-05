import Foundation
import Testing
@testable import UncleRAM

/// アプリ内の著作権表示（設定のいちばん下）
struct AppCopyrightTests {
    /// Mac では shared.json を読まない。リポジトリがデスクトップの下にあると、テストを動かすアプリが
    /// ファイルへのアクセスの許可を待って止まるため（LEARNINGS.md「テスト」）。iOS Simulator の Unit テスト（手元と CI）で確かめる
    nonisolated private static let readsRepositoryFiles: Bool = {
        #if os(macOS)
        false
        #else
        true
        #endif
    }()

    /// 年と名義は LICENSE の 1 行目と同じ
    @Test
    func noticeHasYearAndHolder() {
        #expect(AppCopyright.notice == "© 2026 Takumi Muraishi")
    }

    /// アプリ内の著作権表示は、App Store の著作権表示（リポジトリの `AppStore/metadata/shared.json`）と同じ文字にする。
    /// 読めないときは確かめられないので、飛ばさずに失敗にする
    @Test(.enabled(if: readsRepositoryFiles, "Mac ではリポジトリのファイルを読まない"))
    func noticeMatchesAppStoreMetadata() throws {
        let repository = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: repository.appendingPathComponent("AppStore/metadata/shared.json"))
        let metadata = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(metadata["copyright"] as? String == AppCopyright.notice)
    }
}
