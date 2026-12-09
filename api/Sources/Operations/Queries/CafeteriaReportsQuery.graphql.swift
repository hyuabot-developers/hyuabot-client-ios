// @generated
// This file was automatically generated and should not be edited.

@_exported import ApolloAPI
@_spi(Execution) @_spi(Unsafe) import ApolloAPI

nonisolated public struct CafeteriaReportsQuery: GraphQLQuery {
  public static let operationName: String = "CafeteriaReportsQuery"
  public static let operationDocument: ApolloAPI.OperationDocument = .init(
    definition: .init(
      #"query CafeteriaReportsQuery($campusID: Int!, $installationID: String) { cafeteriaReports(input: { campus: $campusID, installationId: $installationID }) { __typename date reports { __typename ...CafeteriaMenuReportFields } } }"#,
      fragments: [CafeteriaMenuReportFields.self]
    ))

  public var campusID: Int32
  public var installationID: GraphQLNullable<String>

  public init(
    campusID: Int32,
    installationID: GraphQLNullable<String>
  ) {
    self.campusID = campusID
    self.installationID = installationID
  }

  @_spi(Unsafe) public var __variables: Variables? { [
    "campusID": campusID,
    "installationID": installationID
  ] }

  nonisolated public struct Data: Api.SelectionSet {
    @_spi(Unsafe) public let __data: DataDict
    @_spi(Unsafe) public init(_dataDict: DataDict) { __data = _dataDict }

    @_spi(Execution) public static var __parentType: any ApolloAPI.ParentType { Api.Objects.Query }
    @_spi(Execution) public static var __selections: [ApolloAPI.Selection] { [
      .field("cafeteriaReports", CafeteriaReports.self, arguments: ["input": [
        "campus": .variable("campusID"),
        "installationId": .variable("installationID")
      ]]),
    ] }
    @_spi(Execution) public static var __fulfilledFragments: [any ApolloAPI.SelectionSet.Type] { [
      CafeteriaReportsQuery.Data.self
    ] }

    ///  오늘(KST) 학식 메뉴 제보. 메뉴 쿼리와 달리 캐시하지 말고 매번 받아야 한다.
    public var cafeteriaReports: CafeteriaReports { __data["cafeteriaReports"] }

    /// CafeteriaReports
    ///
    /// Parent Type: `CafeteriaReports`
    nonisolated public struct CafeteriaReports: Api.SelectionSet {
      @_spi(Unsafe) public let __data: DataDict
      @_spi(Unsafe) public init(_dataDict: DataDict) { __data = _dataDict }

      @_spi(Execution) public static var __parentType: any ApolloAPI.ParentType { Api.Objects.CafeteriaReports }
      @_spi(Execution) public static var __selections: [ApolloAPI.Selection] { [
        .field("__typename", String.self),
        .field("date", Api.Date.self),
        .field("reports", [Report].self),
      ] }
      @_spi(Execution) public static var __fulfilledFragments: [any ApolloAPI.SelectionSet.Type] { [
        CafeteriaReportsQuery.Data.CafeteriaReports.self
      ] }

      ///  제보가 해당하는 날짜. 앱은 고른 날짜가 이 값과 같을 때만 제보를 보여 준다.
      public var date: Api.Date { __data["date"] }
      public var reports: [Report] { __data["reports"] }

      /// CafeteriaReports.Report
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
          CafeteriaReportsQuery.Data.CafeteriaReports.Report.self,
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
