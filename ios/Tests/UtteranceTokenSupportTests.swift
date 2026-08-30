import AVFoundation
import XCTest
#if canImport(flutter_tts)
@testable import flutter_tts
#else
@testable import flutter_tts_token_support
#endif

final class UtteranceTokenSupportTests: XCTestCase {
  func testBackgroundDelegateWorkIsMarshaledToMainThread() {
    let delivered = expectation(description: "delivered on main")

    DispatchQueue.global().async {
      UtteranceTokenSupport.onMain {
        XCTAssertTrue(Thread.isMainThread)
        delivered.fulfill()
      }
    }

    wait(for: [delivered], timeout: 2)
  }

  func testTokenIsAttachedToTheExactUtteranceAndCannotBeRelabeled() {
    let old = UtteranceTokenSupport.makeUtterance(
      text: "old",
      token: "old-token"
    )
    let new = UtteranceTokenSupport.makeUtterance(
      text: "new",
      token: "new-token"
    )

    XCTAssertEqual(UtteranceTokenSupport.token(for: old), "old-token")
    XCTAssertEqual(UtteranceTokenSupport.token(for: new), "new-token")
  }

  func testTokenizedPausedSpeakMustCreateANewUtterance() {
    XCTAssertFalse(
      UtteranceTokenSupport.shouldContinuePausedUtterance(token: "new-token")
    )
    XCTAssertTrue(
      UtteranceTokenSupport.shouldContinuePausedUtterance(token: nil)
    )
  }

  func testEveryDelegatePayloadUsesTheSuppliedUtteranceIdentity() {
    let old = UtteranceTokenSupport.makeUtterance(
      text: "old words",
      token: "old-token"
    )
    let new = UtteranceTokenSupport.makeUtterance(
      text: "new words",
      token: "new-token"
    )

    XCTAssertEqual(
      UtteranceTokenSupport.callbackArguments(for: old) as? [String: String],
      ["utteranceToken": "old-token"]
    )
    XCTAssertEqual(
      UtteranceTokenSupport.callbackArguments(for: new) as? [String: String],
      ["utteranceToken": "new-token"]
    )
    let progress = UtteranceTokenSupport.progressArguments(
      for: old,
      range: NSRange(location: 4, length: 5)
    )
    XCTAssertEqual(progress["utteranceToken"] as? String, "old-token")
    XCTAssertEqual(progress["start"] as? String, "4")
    XCTAssertEqual(progress["end"] as? String, "9")
    XCTAssertEqual(progress["word"] as? String, "words")
  }

  func testRapidSpeakStopSpeakNeedsNoSharedMutableRegistry() {
    let old = UtteranceTokenSupport.makeUtterance(
      text: "old",
      token: "duplicate-token"
    )
    // Stop has no token operation: the association remains on `old`.
    let new = UtteranceTokenSupport.makeUtterance(
      text: "new",
      token: "duplicate-token"
    )

    XCTAssertEqual(UtteranceTokenSupport.token(for: old), "duplicate-token")
    XCTAssertEqual(UtteranceTokenSupport.token(for: new), "duplicate-token")
    XCTAssertFalse(old === new)
  }

  func testTokenlessUtteranceKeepsLegacyNilCallbackArguments() {
    let utterance = UtteranceTokenSupport.makeUtterance(
      text: "legacy",
      token: nil
    )

    XCTAssertNil(UtteranceTokenSupport.callbackArguments(for: utterance))
  }
}
