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

import SwiftExtract
import SwiftIfConfig
import Testing

@Suite("Build configuration")
struct BuildConfigurationSuite {

  @Test func configuredBuildConfigurationResolvesConditionalCompilation() throws {
    let buildConfiguration = StaticBuildConfiguration(
      customConditions: ["BRIDGED"],
      targetOSs: ["WASI"],
      targetArchitectures: ["wasm32"],
      targetPointerBitWidth: 32,
      languageVersion: VersionTuple(6),
      compilerVersion: VersionTuple(6, 3)
    )
    let result = try analyze(
      sources: [
        (
          "/fake/Source.swift",
          """
          #if os(WASI)
          public func onWASI() {}
          #else
          public func elsewhere() {}
          #endif

          #if arch(wasm32)
          public func onWasm32() {}
          #endif

          #if BRIDGED
          public func bridged() {}
          #endif

          #if NOT_SET
          public func notSet() {}
          #endif
          """
        )
      ],
      moduleName: "Module",
      config: DefaultSwiftExtractConfiguration(
        swiftModule: "Module",
        buildConfiguration: buildConfiguration
      )
    )

    #expect(result.extractedGlobalFuncs.map(\.name).sorted() == ["bridged", "onWASI", "onWasm32"])
  }
}
