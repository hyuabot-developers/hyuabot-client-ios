// @generated
// This file was automatically generated and should not be edited.

@_exported import ApolloAPI
@_spi(Execution) @_spi(Unsafe) import ApolloAPI

nonisolated public struct CafeteriaMenuReportFields: Api.SelectionSet, Fragment {
  public static var fragmentDefinition: StaticString {
    #"fragment CafeteriaMenuReportFields on CafeteriaMenuReport { __typename cafeteriaId type food soldOut { __typename visible confirmed count } changed { __typename visible confirmed count } mine }"#
  }

  @_spi(Unsafe) public let __data: DataDict
  @_spi(Unsafe) public init(_dataDict: DataDict) { __data = _dataDict }

  @_spi(Execution) public static var __parentType: any ApolloAPI.ParentType { Api.Objects.CafeteriaMenuReport }
  @_spi(Execution) public static var __selections: [ApolloAPI.Selection] { [
    .field("__typename", String.self),
    .field("cafeteriaId", Int.self),
    .field("type", String.self),
    .field("food", String.self),
    .field("soldOut", SoldOut.self),
    .field("changed", Changed.self),
    .field("mine", [GraphQLEnum<Api.CafeteriaMenuReportKind>].self),
  ] }
  @_spi(Execution) public static var __fulfilledFragments: [any ApolloAPI.SelectionSet.Type] { [
    CafeteriaMenuReportFields.self
  ] }

  public var cafeteriaId: Int { __data["cafeteriaId"] }
  public var type: String { __data["type"] }
  public var food: String { __data["food"] }
  public var soldOut: SoldOut { __data["soldOut"] }
  public var changed: Changed { __data["changed"] }
  public var mine: [GraphQLEnum<Api.CafeteriaMenuReportKind>] { __data["mine"] }

  /// SoldOut
  ///
  /// Parent Type: `CafeteriaMenuReportState`
  nonisolated public struct SoldOut: Api.SelectionSet {
    @_spi(Unsafe) public let __data: DataDict
    @_spi(Unsafe) public init(_dataDict: DataDict) { __data = _dataDict }

    @_spi(Execution) public static var __parentType: any ApolloAPI.ParentType { Api.Objects.CafeteriaMenuReportState }
    @_spi(Execution) public static var __selections: [ApolloAPI.Selection] { [
      .field("__typename", String.self),
      .field("visible", Bool.self),
      .field("confirmed", Bool.self),
      .field("count", Int?.self),
    ] }
    @_spi(Execution) public static var __fulfilledFragments: [any ApolloAPI.SelectionSet.Type] { [
      CafeteriaMenuReportFields.SoldOut.self
    ] }

    public var visible: Bool { __data["visible"] }
    public var confirmed: Bool { __data["confirmed"] }
    public var count: Int? { __data["count"] }
  }

  /// Changed
  ///
  /// Parent Type: `CafeteriaMenuReportState`
  nonisolated public struct Changed: Api.SelectionSet {
    @_spi(Unsafe) public let __data: DataDict
    @_spi(Unsafe) public init(_dataDict: DataDict) { __data = _dataDict }

    @_spi(Execution) public static var __parentType: any ApolloAPI.ParentType { Api.Objects.CafeteriaMenuReportState }
    @_spi(Execution) public static var __selections: [ApolloAPI.Selection] { [
      .field("__typename", String.self),
      .field("visible", Bool.self),
      .field("confirmed", Bool.self),
      .field("count", Int?.self),
    ] }
    @_spi(Execution) public static var __fulfilledFragments: [any ApolloAPI.SelectionSet.Type] { [
      CafeteriaMenuReportFields.Changed.self
    ] }

    public var visible: Bool { __data["visible"] }
    public var confirmed: Bool { __data["confirmed"] }
    public var count: Int? { __data["count"] }
  }
}
