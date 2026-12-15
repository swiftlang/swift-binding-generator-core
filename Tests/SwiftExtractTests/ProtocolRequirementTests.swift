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

@Suite("Protocol requirement matching")
struct ProtocolRequirementTests {
  @Test(arguments: [false, true])
  func basicMatching(extensionFirst: Bool) throws {
    let declarations = """
      public protocol Base {
        func run(_ value: Int) throws
      }
      public protocol Parent: Base {}
      public protocol Child: Parent {
        func name() -> String
        static func make()
      }
      """
    let implementations = """
      public extension Child {
        func run(_ renamed: Int) -> Void {}
        func run(label: Int) {}
        func run(_ text: String) {}
        func name() -> String {
          "default"
        }
        static func make() {}
        func make() {}
        func extraHelper() {}
      }
      """
    var sources = [("Types.swift", declarations), ("Helpers.swift", implementations)]
    if extensionFirst { sources.reverse() }
    let result = try analyze(sources: sources, moduleName: "Example")
    let child = try #require(result.extractedTypes["Child"])

    let matches = child.protocolExtensionMethods.map {
      result.protocolRequirement(forExtensionMember: $0)
    }
    let base = try #require(result.extractedTypes["Base"])
    let run = try #require(base.methods.first)
    let name = try #require(child.methods.first { $0.name == "name" })
    let make = try #require(child.methods.first { $0.name == "make" })
    #expect(matches == [run, nil, nil, name, make, nil, nil])
  }

  @Test func lookupScope() throws {
    let source = """
      public protocol First { 
        func run() throws
      }
      public protocol Second {
        func run() throws
      }
      public extension Second {
        func run() {}
      }
      """
    let result = try analyze(sources: [("Protocols.swift", source)], moduleName: "Example")
    let second = try #require(result.extractedTypes["Second"])
    let requirement = try #require(second.methods.first)
    let implementation = try #require(second.protocolExtensionMethods.first)
    #expect(implementation.satisfies(requirement))
    #expect(!requirement.satisfies(implementation))
    #expect(result.protocolRequirement(forExtensionMember: implementation) === requirement)
    #expect(result.protocolRequirement(forExtensionMember: requirement) == nil)
  }

  @Test(arguments: [
    (
      "func fetch() async throws",
      "func fetch() {}",
      true
    ),
    (
      "func echo<T: P>(_ value: T) -> T",
      "func echo<U>(_ value: U) -> U where U: P { value }",
      true
    ),
    (
      "func use<T: P>(_ value: T)",
      "func use(_ value: some P) {}",
      true
    ),
    (
      "func use(_ value: some P)",
      "func use<T>(_ value: T) where T: P {}",
      true
    ),
    (
      "func use<T>(_ value: T)",
      "func use(_ value: some P) {}",
      false
    ),
    (
      "func pair<T: P, U: P>(_ a: T, _ b: U)",
      "func pair(_ a: some P, _ b: some P) {}",
      true
    ),
    (
      "func pair(_ a: some P, _ b: some P)",
      "func pair<T: P>(_ a: T, _ b: T) {}",
      false
    ),
    (
      "func consume<T>(_ value: T)",
      "func consume<U: P>(_ value: U) {}",
      false
    ),
    (
      "func refresh()",
      "func refresh() async {}",
      false
    ),
    (
      "func save()",
      "mutating func save() {}",
      false
    ),
  ])
  func effectsAndGenerics(requirement: String, implementation: String, expected: Bool) throws {
    let source = """
      public protocol P {}
      public protocol Service { \(requirement) }
      public extension Service { \(implementation) }
      """
    let result = try analyze(sources: [("Service.swift", source)], moduleName: "Example")
    let service = try #require(result.extractedTypes["Service"])
    let declaration = try #require(service.methods.first)
    let member = try #require(service.protocolExtensionMethods.first)
    #expect(member.satisfies(declaration) == expected)
  }

  @Test func variableAndSubscripts() throws {
    let source = """
      public protocol Table {
        var count: Int { get }
        subscript(index: Int) -> String { get set }
      }
      public extension Table {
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
    let result = try analyze(sources: [("Table.swift", source)], moduleName: "Example")
    let table = try #require(result.extractedTypes["Table"])
    let matches = table.protocolExtensionVariables.map {
      result.protocolRequirement(forExtensionMember: $0)?.apiKind
    }
    #expect(matches == [.getter, nil, nil, .subscriptGetter, .subscriptSetter, nil])
  }

  @Test func initializers() throws {
    let source = """
      public protocol Base { 
        init(value: Int)
      }
      public protocol Child: Base { 
        init() 
      }
      public extension Child {
        init(value: Int) { 
          self.init() 
        }
        init(text: String) { 
          self.init()
        }
      }
      """
    let result = try analyze(sources: [("Types.swift", source)], moduleName: "Example")
    let child = try #require(result.extractedTypes["Child"])
    let initializers = child.protocolExtensionInitializers
    let matches = initializers.map {
      result.protocolRequirement(forExtensionMember: $0)
    }
    let base = try #require(result.extractedTypes["Base"])
    let initInt = try #require(base.initializers.first)
    #expect(matches == [initInt, nil])
  }

  @Test func nestedProtocol() throws {
    let source = """
      public enum Namespace {
        public protocol Nested { 
          func run()
        }
      }
      public extension Namespace.Nested { 
        func run() {}
      }
      """
    let result = try analyze(sources: [("Nested.swift", source)], moduleName: "Example")
    let nested = try #require(result.extractedTypes["Namespace.Nested"])
    let run = try #require(nested.protocolExtensionMethods.first)
    let requirement = try #require(nested.methods.first)
    #expect(result.protocolRequirement(forExtensionMember: run) === requirement)
  }
}
