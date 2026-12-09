// @generated
// This file was automatically generated and should not be edited.

@_spi(Internal) @_spi(Unsafe) import ApolloAPI

nonisolated public struct CafeteriaMenuReportInput: InputObject {
  @_spi(Unsafe) public private(set) var __data: InputDict

  @_spi(Unsafe) public init(_ data: InputDict) {
    __data = data
  }

  public init(
    installationId: String,
    cafeteriaId: Int32,
    type: String,
    food: String,
    kind: GraphQLEnum<CafeteriaMenuReportKind>
  ) {
    __data = InputDict([
      "installationId": installationId,
      "cafeteriaId": cafeteriaId,
      "type": type,
      "food": food,
      "kind": kind
    ])
  }

  public var installationId: String {
    get { __data["installationId"] }
    set { __data["installationId"] = newValue }
  }

  public var cafeteriaId: Int32 {
    get { __data["cafeteriaId"] }
    set { __data["cafeteriaId"] = newValue }
  }

  public var type: String {
    get { __data["type"] }
    set { __data["type"] = newValue }
  }

  public var food: String {
    get { __data["food"] }
    set { __data["food"] = newValue }
  }

  public var kind: GraphQLEnum<CafeteriaMenuReportKind> {
    get { __data["kind"] }
    set { __data["kind"] = newValue }
  }
}
