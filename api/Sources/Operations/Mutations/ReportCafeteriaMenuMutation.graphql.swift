// @generated
// This file was automatically generated and should not be edited.

@_exported import ApolloAPI
@_spi(Execution) @_spi(Unsafe) import ApolloAPI

nonisolated public struct ReportCafeteriaMenuMutation: GraphQLMutation {
  public static let operationName: String = "ReportCafeteriaMenuMutation"
  public static let operationDocument: ApolloAPI.OperationDocument = .init(
    definition: .init(
      #"mutation ReportCafeteriaMenuMutation($input: CafeteriaMenuReportInput!) { reportCafeteriaMenu(input: $input) { __typename report { __typename ...CafeteriaMenuReportFields } error } }"#,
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
      .field("reportCafeteriaMenu", ReportCafeteriaMenu.self, arguments: ["input": .variable("input")]),
    ] }
    @_spi(Execution) public static var __fulfilledFragments: [any ApolloAPI.SelectionSet.Type] { [
      ReportCafeteriaMenuMutation.Data.self
    ] }

    ///  오늘 메뉴 한 행에 대한 익명 제보. 같은 설치 ID의 같은 제보는 한 번만 센다.
    public var reportCafeteriaMenu: ReportCafeteriaMenu { __data["reportCafeteriaMenu"] }

    /// ReportCafeteriaMenu
    ///
    /// Parent Type: `CafeteriaMenuReportResult`
    nonisolated public struct ReportCafeteriaMenu: Api.SelectionSet {
      @_spi(Unsafe) public let __data: DataDict
      @_spi(Unsafe) public init(_dataDict: DataDict) { __data = _dataDict }

      @_spi(Execution) public static var __parentType: any ApolloAPI.ParentType { Api.Objects.CafeteriaMenuReportResult }
      @_spi(Execution) public static var __selections: [ApolloAPI.Selection] { [
        .field("__typename", String.self),
        .field("report", Report?.self),
        .field("error", GraphQLEnum<Api.CafeteriaMenuReportError>?.self),
      ] }
      @_spi(Execution) public static var __fulfilledFragments: [any ApolloAPI.SelectionSet.Type] { [
        ReportCafeteriaMenuMutation.Data.ReportCafeteriaMenu.self
      ] }

      public var report: Report? { __data["report"] }
      public var error: GraphQLEnum<Api.CafeteriaMenuReportError>? { __data["error"] }

      /// ReportCafeteriaMenu.Report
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
          ReportCafeteriaMenuMutation.Data.ReportCafeteriaMenu.Report.self,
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
