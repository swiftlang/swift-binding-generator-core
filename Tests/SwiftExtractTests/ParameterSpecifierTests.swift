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
import Testing

@Suite
struct ParameterSpecifierSuite {

  @Test
  func specifiersSetConventionOfFunctionAndClosureParameters() throws {
    let result = try analyze(
      sources: [
        (
          "/fake/Source.swift",
          """
          public struct Tank: ~Copyable {}
          public func take(
            _ borrowed: borrowing Tank,
            _ consumed: consuming Tank,
            _ cb: (borrowing Tank, consuming Tank, inout Int) -> Void
          ) {}
          """
        )
      ],
      moduleName: "Test"
    )

    let fn = try #require(result.extractedGlobalFuncs.first { $0.name == "take" })
    let parameters = fn.functionSignature.parameters
    #expect(parameters.map(\.convention) == [.byValue, .consuming, .byValue])
    #expect(parameters[0].type.description == "Tank")
    #expect(parameters[1].type.description == "Tank")

    guard case .function(let closure) = parameters[2].type else {
      Issue.record("expected .function parameter, got \(parameters[2].type)")
      return
    }
    #expect(closure.parameters.map(\.convention) == [.byValue, .consuming, .inout])
    #expect(closure.parameters.map(\.type.description) == ["Tank", "Tank", "Int"])
  }
}
