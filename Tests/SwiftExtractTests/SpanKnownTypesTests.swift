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

/// Verifies that the `Span` family (`Span`, `MutableSpan`, `RawSpan`,
/// `MutableRawSpan`, `OutputSpan`, `OutputRawSpan`) resolves to the Swift
/// stdlib known types, so code generators can recognize
/// them instead of seeing an unresolved type reference.
@Suite("Span known types")
struct SpanKnownTypesSuite {

  // ==== -----------------------------------------------------------------------
  // MARK: Parameters

  @Test func spanParameterResolvesToKnownSpan() throws {
    let result = try analyze(
      sources: [
        (
          "/fake/Source.swift",
          """
          public func sum(_ values: Span<Float>) -> Float { 0 }
          """
        )
      ],
      moduleName: "Test"
    )

    let fn = try #require(result.extractedGlobalFuncs.first { $0.name == "sum" })
    let parameter = try #require(fn.functionSignature.parameters.first)
    #expect(parameter.convention == .byValue)

    guard case .span(let element) = parameter.type.asNominalType?.asKnownType else {
      Issue.record("expected .span, got \(parameter.type)")
      return
    }
    #expect(element.asNominalTypeDeclaration?.knownTypeKind == .float)
    #expect(parameter.type.description == "Span<Float>")
  }

  @Test func inoutMutableSpanParameterResolvesToKnownMutableSpan() throws {
    let result = try analyze(
      sources: [
        (
          "/fake/Source.swift",
          """
          public func scale(_ values: inout MutableSpan<Double>, by factor: Double) {}
          """
        )
      ],
      moduleName: "Test"
    )

    let fn = try #require(result.extractedGlobalFuncs.first { $0.name == "scale" })
    let parameter = try #require(fn.functionSignature.parameters.first)
    #expect(parameter.convention == .inout)

    guard case .mutableSpan(let element) = parameter.type.asNominalType?.asKnownType else {
      Issue.record("expected .mutableSpan, got \(parameter.type)")
      return
    }
    #expect(element.asNominalTypeDeclaration?.knownTypeKind == .double)
    #expect(parameter.type.description == "MutableSpan<Double>")
  }

  @Test func rawSpanParametersResolveToKnownRawSpans() throws {
    let result = try analyze(
      sources: [
        (
          "/fake/Source.swift",
          """
          public func copy(from source: RawSpan, to destination: inout MutableRawSpan) {}
          """
        )
      ],
      moduleName: "Test"
    )

    let fn = try #require(result.extractedGlobalFuncs.first { $0.name == "copy" })
    let parameters = fn.functionSignature.parameters
    #expect(parameters.map(\.convention) == [.byValue, .inout])
    #expect(parameters[0].type.asNominalType?.asKnownType == .rawSpan)
    #expect(parameters[1].type.asNominalType?.asKnownType == .mutableRawSpan)
    #expect(parameters.map(\.type.description) == ["RawSpan", "MutableRawSpan"])
  }

  @Test func inoutOutputSpanParameterResolvesToKnownOutputSpan() throws {
    let result = try analyze(
      sources: [
        (
          "/fake/Source.swift",
          """
          public func fill(into output: inout OutputSpan<UInt8>) {}
          """
        )
      ],
      moduleName: "Test"
    )

    let fn = try #require(result.extractedGlobalFuncs.first { $0.name == "fill" })
    let parameter = try #require(fn.functionSignature.parameters.first)
    #expect(parameter.convention == .inout)

    guard case .outputSpan(let element) = parameter.type.asNominalType?.asKnownType else {
      Issue.record("expected .outputSpan, got \(parameter.type)")
      return
    }
    #expect(element.asNominalTypeDeclaration?.knownTypeKind == .uint8)
    #expect(parameter.type.description == "OutputSpan<UInt8>")
  }

  @Test func inoutOutputRawSpanParameterResolvesToKnownOutputRawSpan() throws {
    let result = try analyze(
      sources: [
        (
          "/fake/Source.swift",
          """
          public func fillBytes(into output: inout OutputRawSpan) {}
          """
        )
      ],
      moduleName: "Test"
    )

    let fn = try #require(result.extractedGlobalFuncs.first { $0.name == "fillBytes" })
    let parameter = try #require(fn.functionSignature.parameters.first)
    #expect(parameter.convention == .inout)
    #expect(parameter.type.asNominalType?.asKnownType == .outputRawSpan)
    #expect(parameter.type.description == "OutputRawSpan")
  }

  @Test func spanOfUserTypeKeepsUserElementType() throws {
    let result = try analyze(
      sources: [
        (
          "/fake/Source.swift",
          """
          public struct Fish {}
          public func count(_ fish: Span<Fish>) -> Int { 0 }
          """
        )
      ],
      moduleName: "Test"
    )

    let fn = try #require(result.extractedGlobalFuncs.first { $0.name == "count" })
    let parameter = try #require(fn.functionSignature.parameters.first)

    guard case .span(let element) = parameter.type.asNominalType?.asKnownType else {
      Issue.record("expected .span, got \(parameter.type)")
      return
    }
    let elementDecl = try #require(element.asNominalTypeDeclaration)
    #expect(elementDecl.name == "Fish")
    #expect(elementDecl.moduleName == "Test")
    #expect(elementDecl.knownTypeKind == nil)
  }

  // ==== -----------------------------------------------------------------------
  // MARK: SwiftKnownTypes accessors

  @Test func knownTypesBuildSpanFamilyTypes() throws {
    let symbolTable = makeSymbolTable(sources: ["public struct X {}"])
    let known = SwiftKnownTypes(symbolTable: symbolTable)

    #expect(known.span(known.int32).asNominalType?.asKnownType == .span(known.int32))
    #expect(known.mutableSpan(known.float).asNominalType?.asKnownType == .mutableSpan(known.float))
    #expect(known.rawSpan.asNominalType?.asKnownType == .rawSpan)
    #expect(known.mutableRawSpan.asNominalType?.asKnownType == .mutableRawSpan)
    #expect(known.outputSpan(known.double).asNominalType?.asKnownType == .outputSpan(known.double))
    #expect(known.outputRawSpan.asNominalType?.asKnownType == .outputRawSpan)

    #expect(known.span(known.int32).description == "Span<Int32>")
    #expect(known.mutableSpan(known.float).description == "MutableSpan<Float>")
    #expect(known.rawSpan.description == "RawSpan")
    #expect(known.mutableRawSpan.description == "MutableRawSpan")
    #expect(known.outputSpan(known.double).description == "OutputSpan<Double>")
    #expect(known.outputRawSpan.description == "OutputRawSpan")
  }
}
