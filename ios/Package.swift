// swift-tools-version: 5.7
// Test-only package. This is not Flutter Swift Package Manager integration.
import PackageDescription

let package = Package(
  name: "flutter_tts_ios_token_tests",
  platforms: [.macOS(.v10_15)],
  targets: [
    .target(
      name: "flutter_tts_token_support",
      path: "Classes",
      sources: ["UtteranceTokenSupport.swift"]
    ),
    .testTarget(
      name: "flutter_tts_token_support_tests",
      dependencies: ["flutter_tts_token_support"],
      path: "Tests"
    ),
  ]
)
