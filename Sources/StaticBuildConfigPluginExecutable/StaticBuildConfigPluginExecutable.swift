//===----------------------------------------------------------------------===//
//
// This source file is part of the Swift.org open source project
//
// Copyright (c) 2026 Apple Inc. and the Swift.org project authors
// Licensed under Apache License v2.0
//
// See LICENSE.txt for license information
// See CONTRIBUTORS.txt for the list of Swift.org project authors
//
// SPDX-License-Identifier: Apache-2.0
//
//===----------------------------------------------------------------------===//

import Foundation
import SwiftIfConfig

@main struct StaticBuildConfigPluginExecutable {
  static func main() throws {
    let args = CommandLine.arguments
    guard args.count > 1 else {
      fail("Usage: \(args[0]) <destination_path> [<swiftc_path>]")
    }
    let dst = URL(fileURLWithPath: args[1])

    let data = try loadStaticBuildConfig(swiftc: args.dropFirst(2).first)
    try data.write(to: dst, options: .atomic)
  }

  static func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(EXIT_FAILURE)
  }

  static func loadStaticBuildConfig(swiftc: String?) throws -> Data {
    #if compiler(>=6.3)
    guard let swiftc else {
      fail("Missing the path to swiftc")
    }
    let process = Process()
    process.executableURL = URL(fileURLWithPath: swiftc)
    process.arguments = ["-frontend", "-print-static-build-config", "-target", "aarch64-unknown-linux-gnu"]
    let output = Pipe()
    process.standardOutput = output
    try process.run()
    let data = output.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    switch process.terminationReason {
    case .exit where process.terminationStatus == 0:
      return data
    case .exit:
      fail("\(swiftc) -frontend -print-static-build-config exited with status \(process.terminationStatus)")
    case .uncaughtSignal:
      fail("\(swiftc) -frontend -print-static-build-config was terminated by signal \(process.terminationStatus)")
    @unknown default:
      fail("\(swiftc) -frontend -print-static-build-config failed")
    }
    #else
    #if compiler(>=6.2)
    let configuration = StaticBuildConfiguration(
      languageVersion: .init(components: [5, 10]),
      compilerVersion: .init(components: [6, 2])
    )
    #else
    let configuration = StaticBuildConfiguration(
      languageVersion: .init(components: [5, 10]),
      compilerVersion: .init(components: [6, 1])
    )
    #endif
    let encoder = JSONEncoder()
    return try encoder.encode(configuration)
    #endif
  }
}
