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

/// An `@autoclosure` parameter is a function type whose call site passes an expression, not a closure.
@Suite("@autoclosure parameters")
struct AutoclosureParameterSuite {
  let source = """
    public func plain(_ value: @autoclosure () -> Int) {}
    public func escaping(_ value: @autoclosure @escaping () -> Int) {}
    public func closure(_ body: () -> Int) {}
    """

  func parameterType(of name: String) throws -> SwiftFunctionType {
    let result = try analyze(sources: [("/fake/Source.swift", source)], moduleName: "Autoclosures")
    let function = try #require(result.extractedGlobalFuncs.first { $0.name == name })
    let functionType: SwiftFunctionType? =
      if case .function(let functionType) = function.functionSignature.parameters[0].type { functionType } else { nil }
    return try #require(functionType)
  }

  @Test func plainAutoclosure() throws {
    let type = try parameterType(of: "plain")
    #expect(type.isAutoclosure)
    #expect(!type.isEscaping)
  }

  @Test func escapingAutoclosure() throws {
    let type = try parameterType(of: "escaping")
    #expect(type.isAutoclosure)
    #expect(type.isEscaping)
  }

  @Test func plainClosureIsUnchanged() throws {
    let type = try parameterType(of: "closure")
    #expect(!type.isAutoclosure)
    #expect(!type.isEscaping)
  }
}
