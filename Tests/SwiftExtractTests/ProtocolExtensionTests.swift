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

@Suite("Protocol extension extraction")
struct ProtocolExtensionTests {
  @Test(arguments: [false, true])
  func basicExtraction(extensionFirst: Bool) throws {
    let declarations = """
      public protocol Table {
        init()
        func name() -> String
        static func make()
        var count: Int { get }
        subscript(index: Int) -> String { get set }
      }
      """
    let implementations = """
      public extension Table {
        init(text: String) { 
          self.init() 
        }
        func name() -> String {
          "default"
        }
        static func make() {}
        func extraHelper() {}
        var count: Int { 
          get { 0 }
          set {}
        }
        var isEmpty: Bool { 
          count == 0 
        }
        subscript(i: Int) -> String { 
          get { "" } 
          set {}
        }
        subscript(key: String) -> String { 
          key
        }
      }
      """
    var sources = [("Types.swift", declarations), ("Helpers.swift", implementations)]
    if extensionFirst { sources.reverse() }
    let result = try analyze(sources: sources, moduleName: "Example")
    let table = try #require(result.extractedTypes["Table"])

    #expect(table.initializers.map { $0.functionSignature.parameters.first?.argumentLabel } == [nil])
    #expect(table.methods.map(\.name) == ["name", "make"])
    #expect(table.variables.map(\.apiKind) == [.getter, .subscriptGetter, .subscriptSetter])

    #expect(table.protocolExtensionInitializers.map { $0.functionSignature.parameters.first?.argumentLabel } == ["text"])
    #expect(table.protocolExtensionMethods.map(\.name) == ["name", "make", "extraHelper"])
    #expect(table.protocolExtensionVariables.map(\.apiKind) == [.getter, .setter, .getter, .subscriptGetter, .subscriptSetter, .subscriptGetter])
  }

  @Test func nestedProtocolDecl() throws {
    let source = """
      public enum Namespace {}
      extension Namespace {
        public protocol Nested {
        }
      }
      extension Namespace.Nested {
        public func use() {}
      }
      """
    let result = try analyze(sources: [("Nested.swift", source)], moduleName: "Example")
    let nested = try #require(result.extractedTypes["Namespace.Nested"])
    #expect(nested.methods.isEmpty)
    #expect(nested.protocolExtensionMethods.map(\.name) == ["use"])
  }
}
