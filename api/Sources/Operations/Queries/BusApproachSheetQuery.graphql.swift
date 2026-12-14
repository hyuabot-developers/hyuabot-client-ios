// @generated
// This file was automatically generated and should not be edited.

@_exported import ApolloAPI
@_spi(Execution) @_spi(Unsafe) import ApolloAPI

nonisolated public struct BusApproachSheetQuery: GraphQLQuery {
  public static let operationName: String = "BusApproachSheetQuery"
  public static let operationDocument: ApolloAPI.OperationDocument = .init(
    definition: .init(
      #"query BusApproachSheetQuery($routeStops: [BusRouteStopInput!]!) { bus(input: $routeStops) { __typename approach(count: 100) { __typename sequence name vehicles { __typename seats } } } }"#
    ))

  public var routeStops: [BusRouteStopInput]

  public init(routeStops: [BusRouteStopInput]) {
    self.routeStops = routeStops
  }

  @_spi(Unsafe) public var __variables: Variables? { ["routeStops": routeStops] }

  nonisolated public struct Data: Api.SelectionSet {
    @_spi(Unsafe) public let __data: DataDict
    @_spi(Unsafe) public init(_dataDict: DataDict) { __data = _dataDict }

    @_spi(Execution) public static var __parentType: any ApolloAPI.ParentType { Api.Objects.Query }
    @_spi(Execution) public static var __selections: [ApolloAPI.Selection] { [
      .field("bus", [Bus].self, arguments: ["input": .variable("routeStops")]),
    ] }
    @_spi(Execution) public static var __fulfilledFragments: [any ApolloAPI.SelectionSet.Type] { [
      BusApproachSheetQuery.Data.self
    ] }

    public var bus: [Bus] { __data["bus"] }

    /// Bus
    ///
    /// Parent Type: `BusRouteStop`
    nonisolated public struct Bus: Api.SelectionSet {
      @_spi(Unsafe) public let __data: DataDict
      @_spi(Unsafe) public init(_dataDict: DataDict) { __data = _dataDict }

      @_spi(Execution) public static var __parentType: any ApolloAPI.ParentType { Api.Objects.BusRouteStop }
      @_spi(Execution) public static var __selections: [ApolloAPI.Selection] { [
        .field("__typename", String.self),
        .field("approach", [Approach]?.self, arguments: ["count": 100]),
      ] }
      @_spi(Execution) public static var __fulfilledFragments: [any ApolloAPI.SelectionSet.Type] { [
        BusApproachSheetQuery.Data.Bus.self
      ] }

      public var approach: [Approach]? { __data["approach"] }

      /// Bus.Approach
      ///
      /// Parent Type: `BusApproachStation`
      nonisolated public struct Approach: Api.SelectionSet {
        @_spi(Unsafe) public let __data: DataDict
        @_spi(Unsafe) public init(_dataDict: DataDict) { __data = _dataDict }

        @_spi(Execution) public static var __parentType: any ApolloAPI.ParentType { Api.Objects.BusApproachStation }
        @_spi(Execution) public static var __selections: [ApolloAPI.Selection] { [
          .field("__typename", String.self),
          .field("sequence", Int.self),
          .field("name", String.self),
          .field("vehicles", [Vehicle].self),
        ] }
        @_spi(Execution) public static var __fulfilledFragments: [any ApolloAPI.SelectionSet.Type] { [
          BusApproachSheetQuery.Data.Bus.Approach.self
        ] }

        public var sequence: Int { __data["sequence"] }
        public var name: String { __data["name"] }
        public var vehicles: [Vehicle] { __data["vehicles"] }

        /// Bus.Approach.Vehicle
        ///
        /// Parent Type: `BusVehicle`
        nonisolated public struct Vehicle: Api.SelectionSet {
          @_spi(Unsafe) public let __data: DataDict
          @_spi(Unsafe) public init(_dataDict: DataDict) { __data = _dataDict }

          @_spi(Execution) public static var __parentType: any ApolloAPI.ParentType { Api.Objects.BusVehicle }
          @_spi(Execution) public static var __selections: [ApolloAPI.Selection] { [
            .field("__typename", String.self),
            .field("seats", Int?.self),
          ] }
          @_spi(Execution) public static var __fulfilledFragments: [any ApolloAPI.SelectionSet.Type] { [
            BusApproachSheetQuery.Data.Bus.Approach.Vehicle.self
          ] }

          public var seats: Int? { __data["seats"] }
        }
      }
    }
  }
}
