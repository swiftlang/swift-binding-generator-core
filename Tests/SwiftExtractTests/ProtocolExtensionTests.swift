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

@Suite("Protocol extensions")
struct ProtocolExtensionTests {
  @Test(arguments: [false, true])
  func defaultsAndHelpersAcrossFiles(extensionFirst: Bool) throws {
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
        func name() -> String { "default" }
        static func make() {}
        func make() {}
        func extraHelper() {}
      }
      """
    var sources = [("Types.swift", declarations), ("Helpers.swift", implementations)]
    if extensionFirst { sources.reverse() }
    let result = try analyze(sources: sources, moduleName: "Example")
    let child = try #require(result.extractedTypes["Child"])
    #expect(child.methods.map(\.name) == ["name", "make"])
    let methods = child.protocolExtensionMethods
    #expect(methods.map(\.name) == ["run", "run", "run", "name", "make", "make", "extraHelper"])
    #expect(methods.allSatisfy { $0.sourceFilePath == "Helpers.swift" })

    let matches = methods.map { child.findProtocolRequirement(satisfying: $0, in: result.extractedTypes) }
    let base = try #require(result.extractedTypes["Base"])
    let run = try #require(base.methods.first)
    #expect(matches == [run, nil, nil, child.methods.first, child.methods.last, nil, nil])
  }

  @Test func compatibleEffectsAndGenericParameters() throws {
    let source = """
      public protocol Marker {}
      public protocol Service {
        func fetch() async throws
        func echo<T: Marker>(_ value: T) -> T
        func consume<T>(_ value: T)
        func refresh()
        func save()
      }
      public extension Service {
        func fetch() {}
        func echo<U>(_ value: U) -> U where U: Marker { value }
        func consume<U: Marker>(_ value: U) {}
        func refresh() async {}
        mutating func save() {}
      }
      """
    let result = try analyze(sources: [("Service.swift", source)], moduleName: "Example")
    let service = try #require(result.extractedTypes["Service"])
    #expect(service.protocolExtensionMethods.map(\.name) == ["fetch", "echo", "consume", "refresh", "save"])
    let requirements = service.protocolExtensionMethods.compactMap { service.findProtocolRequirement(satisfying: $0) }
    #expect(requirements.map(\.name) == ["fetch", "echo"])
  }

  @Test func propertyAndSubscriptAccessors() throws {
    let source = """
      public protocol Table {
        var count: Int { get }
        subscript(index: Int) -> String { get set }
      }
      public extension Table {
        var count: Int { get { 0 } set {} }
        var isEmpty: Bool { count == 0 }
        subscript(i: Int) -> String { get { "" } set {} }
        subscript(key: String) -> String { key }
      }
      """
    let result = try analyze(sources: [("Table.swift", source)], moduleName: "Example")
    let table = try #require(result.extractedTypes["Table"])
    #expect(table.variables.map(\.apiKind) == [.getter, .subscriptGetter, .subscriptSetter])
    let accessors = table.protocolExtensionVariables
    #expect(accessors.map(\.apiKind) == [.getter, .setter, .getter, .subscriptGetter, .subscriptSetter, .subscriptGetter])
    let matches = accessors.map { table.findProtocolRequirement(satisfying: $0)?.apiKind }
    #expect(matches == [.getter, nil, nil, .subscriptGetter, .subscriptSetter, nil])
  }

  @Test func inheritedInitializerAndConvenienceInitializer() throws {
    let source = """
      public protocol Base { init(value: Int) }
      public protocol Child: Base { init() }
      public extension Child {
        init(value: Int) { self.init() }
        init(text: String) { self.init() }
      }
      """
    let result = try analyze(sources: [("Types.swift", source)], moduleName: "Example")
    let child = try #require(result.extractedTypes["Child"])
    #expect(child.initializers.count == 1)
    let initializers = child.protocolExtensionInitializers
    #expect(initializers.map { $0.functionSignature.parameters.first?.argumentLabel } == ["value", "text"])
    let matches = initializers.map { child.findProtocolRequirement(satisfying: $0, in: result.extractedTypes) }
    let base = try #require(result.extractedTypes["Base"])
    let value = try #require(base.initializers.first)
    #expect(matches == [value, nil])
  }

  @Test func protocolDeclaredInsideConcreteExtension() throws {
    let source = """
      public enum Namespace {}
      extension Namespace {
        public protocol Nested { func run() }
        public static func helper() {}
      }
      public extension Namespace.Nested { func run() {} }
      """
    let result = try analyze(sources: [("Nested.swift", source)], moduleName: "Example")
    let nested = try #require(result.extractedTypes["Namespace.Nested"])
    #expect(nested.methods.map(\.name) == ["run"])
    #expect(nested.protocolExtensionMethods.map(\.name) == ["run"])
    let run = try #require(nested.protocolExtensionMethods.first)
    #expect(nested.findProtocolRequirement(satisfying: run) === nested.methods.first)
    #expect(result.extractedTypes["Namespace"]?.methods.map(\.name) == ["helper"])
  }

  @Test func constrainedDefaultsDoNotApplyToEveryConformer() throws {
    let source = """
      public protocol Marker {}
      public protocol Task { func run() }
      public extension Task where Self: Marker {
        func run() {}
        func helper() {}
      }
      """
    let result = try analyze(sources: [("Task.swift", source)], moduleName: "Example")
    let task = try #require(result.extractedTypes["Task"])
    #expect(task.methods.map(\.name) == ["run"])
    #expect(task.protocolExtensionMethods.isEmpty)
  }

  @Test func foundationTypeReferencedOnlyByHelper() throws {
    let source = """
      import Foundation
      public protocol Clock {}
      public extension Clock { func now() -> Date { Date() } }
      """
    let result = try analyze(sources: [("Clock.swift", source)], moduleName: "Example")
    #expect(result.extractedTypes["Clock"]?.protocolExtensionMethods.map(\.name) == ["now"])
    #expect(result.extractedTypes["Date"] != nil)
  }
}
