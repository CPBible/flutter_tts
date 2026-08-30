import AVFoundation
import ObjectiveC

private var utteranceTokenAssociationKey: UInt8 = 0

/// Utterance-bound token and callback payload operations used by the plugin.
///
/// The copied, nonatomic association is immutable after attachment. Plugin
/// access is confined to the main thread; Objective-C retains the copied token
/// for exactly as long as the utterance (or until the runtime tears its
/// associations down). There is no independently growing registry.
enum UtteranceTokenSupport {
  static func onMain(_ work: @escaping () -> Void) {
    if Thread.isMainThread {
      work()
    } else {
      DispatchQueue.main.async(execute: work)
    }
  }

  static func attach(_ token: String, to utterance: AVSpeechUtterance) {
    precondition(Thread.isMainThread, "Utterance tokens are main-thread confined")
    precondition(self.token(for: utterance) == nil,
                 "An utterance token cannot be replaced")
    objc_setAssociatedObject(
      utterance,
      &utteranceTokenAssociationKey,
      token as NSString,
      .OBJC_ASSOCIATION_COPY_NONATOMIC
    )
  }

  static func token(for utterance: AVSpeechUtterance) -> String? {
    precondition(Thread.isMainThread, "Utterance tokens are main-thread confined")
    return objc_getAssociatedObject(
      utterance,
      &utteranceTokenAssociationKey
    ) as? String
  }

  static func makeUtterance(text: String, token: String?) -> AVSpeechUtterance {
    precondition(Thread.isMainThread, "Utterances are created on the main thread")
    let utterance = AVSpeechUtterance(string: text)
    if let token = token {
      attach(token, to: utterance)
    }
    return utterance
  }

  static func shouldContinuePausedUtterance(token: String?) -> Bool {
    return token == nil
  }

  static func callbackArguments(for utterance: AVSpeechUtterance) -> Any? {
    precondition(Thread.isMainThread, "Callback payloads are built on the main thread")
    guard let token = token(for: utterance) else { return nil }
    return ["utteranceToken": token]
  }

  static func progressArguments(
    for utterance: AVSpeechUtterance,
    range: NSRange
  ) -> [String: Any] {
    precondition(Thread.isMainThread, "Callback payloads are built on the main thread")
    let text = utterance.speechString
    let nsText = text as NSString
    var arguments: [String: Any] = [
      "text": text,
      "start": String(range.location),
      "end": String(range.location + range.length),
      "word": nsText.substring(with: range),
    ]
    if let token = token(for: utterance) {
      arguments["utteranceToken"] = token
    }
    return arguments
  }
}
