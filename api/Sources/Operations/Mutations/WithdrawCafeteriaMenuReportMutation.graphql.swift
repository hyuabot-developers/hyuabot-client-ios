// @generated
// This file was automatically generated and should not be edited.

@_exported import ApolloAPI
@_spi(Execution) @_spi(Unsafe) import ApolloAPI

nonisolated public struct WithdrawCafeteriaMenuReportMutation: GraphQLMutation {
  public static let operationName: String = "WithdrawCafeteriaMenuReportMutation"
  public static let operationDocument: ApolloAPI.OperationDocument = .init(
    definition: .init(
      #"mutation WithdrawCafeteriaMenuReportMutation($input: CafeteriaMenuReportInput!) { withdrawCafeteriaMenuReport(input: $input) { __typename report { __typename ...CafeteriaMenuReportFields } error } }"#,
      fragments: [CafeteriaMenuReportFields.self]
    ))

  public var input: CafeteriaMenuReportInput

  public init(input: CafeteriaMenuReportInput) {
    self.input = input
  }

  @_spi(Unsafe) public var __variables: Variables? { ["input": input] }

  nonisolated public struct Data: Api.SelectionSet {
    @_spi(Unsafe) public let __data: DataDict
    @_spi(Unsafe) public init(_dataDict: DataDict) { __data = _dataDict }

    @_spi(Execution) public static var __parentType: any ApolloAPI.ParentType { Api.Objects.Mutation }
    @_spi(Execution) public static var __selections: [ApolloAPI.Selection] { [
      .field("withdrawCafeteriaMenuReport", WithdrawCafeteriaMenuReport.self, arguments: ["input": .variable("input")]),
    ] }
    @_spi(Execution) public static var __fulfilledFragments: [any ApolloAPI.SelectionSet.Type] { [
      WithdrawCafeteriaMenuReportMutation.Data.self
    ] }

    ///  이 설치 ID가 남긴 제보를 철회한다.
    public var withdrawCafeteriaMenuReport: WithdrawCafeteriaMenuReport { __data["withdrawCafeteriaMenuReport"] }

    /// WithdrawCafeteriaMenuReport
    ///
    /// Parent Type: `CafeteriaMenuReportResult`
    nonisolated public struct WithdrawCafeteriaMenuReport: Api.SelectionSet {
      @_spi(Unsafe) public let __data: DataDict
      @_spi(Unsafe) public init(_dataDict: DataDict) { __data = _dataDict }

      @_spi(Execution) public static var __parentType: any ApolloAPI.ParentType { Api.Objects.CafeteriaMenuReportResult }
      @_spi(Execution) public static var __selections: [ApolloAPI.Selection] { [
        .field("__typename", String.self),
        .field("report", Report?.self),
        .field("error", GraphQLEnum<Api.CafeteriaMenuReportError>?.self),
      ] }
      @_spi(Execution) public static var __fulfilledFragments: [any ApolloAPI.SelectionSet.Type] { [
        WithdrawCafeteriaMenuReportMutation.Data.WithdrawCafeteriaMenuReport.self
      ] }

      public var report: Report? { __data["report"] }
      public var error: GraphQLEnum<Api.CafeteriaMenuReportError>? { __data["error"] }

      /// WithdrawCafeteriaMenuReport.Report
      ///
      /// Parent Type: `CafeteriaMenuReport`
      nonisolated public struct Report: Api.SelectionSet {
        @_spi(Unsafe) public let __data: DataDict
        @_spi(Unsafe) public init(_dataDict: DataDict) { __data = _dataDict }

        @_spi(Execution) public static var __parentType: any ApolloAPI.ParentType { Api.Objects.CafeteriaMenuReport }
        @_spi(Execution) public static var __selections: [ApolloAPI.Selection] { [
          .field("__typename", String.self),
          .fragment(CafeteriaMenuReportFields.self),
        ] }
        @_spi(Execution) public static var __fulfilledFragments: [any ApolloAPI.SelectionSet.Type] { [
          WithdrawCafeteriaMenuReportMutation.Data.WithdrawCafeteriaMenuReport.Report.self,
          CafeteriaMenuReportFields.self
        ] }

        public var cafeteriaId: Int { __data["cafeteriaId"] }
        public var type: String { __data["type"] }
        public var food: String { __data["food"] }
        public var soldOut: SoldOut { __data["soldOut"] }
        public var changed: Changed { __data["changed"] }
        public var mine: [GraphQLEnum<Api.CafeteriaMenuReportKind>] { __data["mine"] }

        public struct Fragments: FragmentContainer {
          @_spi(Unsafe) public let __data: DataDict
          @_spi(Unsafe) public init(_dataDict: DataDict) { __data = _dataDict }

          public var cafeteriaMenuReportFields: CafeteriaMenuReportFields { _toFragment() }
        }

        public typealias SoldOut = CafeteriaMenuReportFields.SoldOut

        public typealias Changed = CafeteriaMenuReportFields.Changed
      }
    }
  }
}
