// @generated
// This file was automatically generated and should not be edited.

@_exported import ApolloAPI
@_spi(Execution) @_spi(Unsafe) import ApolloAPI

nonisolated public struct BusAlternativeRouteQuery: GraphQLQuery {
  public static let operationName: String = "BusAlternativeRouteQuery"
  public static let operationDocument: ApolloAPI.OperationDocument = .init(
    definition: .init(
      #"query BusAlternativeRouteQuery($shuttleStops: [ShuttleStopInput!]!, $after: LocalTime, $date: Date, $subwayLanguage: String!, $subwayKeys: [SubwayStationInput!]!, $busInput: [BusRouteStopInput!]!) { shuttle(input: { stops: $shuttleStops, date: $date, after: $after }) { __typename stops { __typename name timetable { __typename order { __typename route { __typename tag } stops { __typename stop time } } } } } subway(input: { language: $subwayLanguage, keys: $subwayKeys }) { __typename stationID minutes arrival { __typename direction entries { __typename minutes isRealtime terminal { __typename stationID } } } } bus(input: $busInput) { __typename route { __typename seq } stop { __typename seq } minutes arrival { __typename minutes isRealtime time arrivalTime destinationTravelMinutes { __typename destinationStopId minutes } } } }"#
    ))

  public var shuttleStops: [ShuttleStopInput]
  public var after: GraphQLNullable<LocalTime>
  public var date: GraphQLNullable<Date>
  public var subwayLanguage: String
  public var subwayKeys: [SubwayStationInput]
  public var busInput: [BusRouteStopInput]

  public init(
    shuttleStops: [ShuttleStopInput],
    after: GraphQLNullable<LocalTime>,
    date: GraphQLNullable<Date>,
    subwayLanguage: String,
    subwayKeys: [SubwayStationInput],
    busInput: [BusRouteStopInput]
  ) {
    self.shuttleStops = shuttleStops
    self.after = after
    self.date = date
    self.subwayLanguage = subwayLanguage
    self.subwayKeys = subwayKeys
    self.busInput = busInput
  }

  @_spi(Unsafe) public var __variables: Variables? { [
    "shuttleStops": shuttleStops,
    "after": after,
    "date": date,
    "subwayLanguage": subwayLanguage,
    "subwayKeys": subwayKeys,
    "busInput": busInput
  ] }

  nonisolated public struct Data: Api.SelectionSet {
    @_spi(Unsafe) public let __data: DataDict
    @_spi(Unsafe) public init(_dataDict: DataDict) { __data = _dataDict }

    @_spi(Execution) public static var __parentType: any ApolloAPI.ParentType { Api.Objects.Query }
    @_spi(Execution) public static var __selections: [ApolloAPI.Selection] { [
      .field("shuttle", Shuttle.self, arguments: ["input": [
        "stops": .variable("shuttleStops"),
        "date": .variable("date"),
        "after": .variable("after")
      ]]),
      .field("subway", [Subway].self, arguments: ["input": [
        "language": .variable("subwayLanguage"),
        "keys": .variable("subwayKeys")
      ]]),
      .field("bus", [Bus].self, arguments: ["input": .variable("busInput")]),
    ] }
    @_spi(Execution) public static var __fulfilledFragments: [any ApolloAPI.SelectionSet.Type] { [
      BusAlternativeRouteQuery.Data.self
    ] }

    public var shuttle: Shuttle { __data["shuttle"] }
    public var subway: [Subway] { __data["subway"] }
    public var bus: [Bus] { __data["bus"] }

    /// Shuttle
    ///
    /// Parent Type: `Shuttle`
    nonisolated public struct Shuttle: Api.SelectionSet {
      @_spi(Unsafe) public let __data: DataDict
      @_spi(Unsafe) public init(_dataDict: DataDict) { __data = _dataDict }

      @_spi(Execution) public static var __parentType: any ApolloAPI.ParentType { Api.Objects.Shuttle }
      @_spi(Execution) public static var __selections: [ApolloAPI.Selection] { [
        .field("__typename", String.self),
        .field("stops", [Stop].self),
      ] }
      @_spi(Execution) public static var __fulfilledFragments: [any ApolloAPI.SelectionSet.Type] { [
        BusAlternativeRouteQuery.Data.Shuttle.self
      ] }

      public var stops: [Stop] { __data["stops"] }

      /// Shuttle.Stop
      ///
      /// Parent Type: `ShuttleStop`
      nonisolated public struct Stop: Api.SelectionSet {
        @_spi(Unsafe) public let __data: DataDict
        @_spi(Unsafe) public init(_dataDict: DataDict) { __data = _dataDict }

        @_spi(Execution) public static var __parentType: any ApolloAPI.ParentType { Api.Objects.ShuttleStop }
        @_spi(Execution) public static var __selections: [ApolloAPI.Selection] { [
          .field("__typename", String.self),
          .field("name", String.self),
          .field("timetable", Timetable.self),
        ] }
        @_spi(Execution) public static var __fulfilledFragments: [any ApolloAPI.SelectionSet.Type] { [
          BusAlternativeRouteQuery.Data.Shuttle.Stop.self
        ] }

        public var name: String { __data["name"] }
        public var timetable: Timetable { __data["timetable"] }

        /// Shuttle.Stop.Timetable
        ///
        /// Parent Type: `ShuttleTimetable`
        nonisolated public struct Timetable: Api.SelectionSet {
          @_spi(Unsafe) public let __data: DataDict
          @_spi(Unsafe) public init(_dataDict: DataDict) { __data = _dataDict }

          @_spi(Execution) public static var __parentType: any ApolloAPI.ParentType { Api.Objects.ShuttleTimetable }
          @_spi(Execution) public static var __selections: [ApolloAPI.Selection] { [
            .field("__typename", String.self),
            .field("order", [Order].self),
          ] }
          @_spi(Execution) public static var __fulfilledFragments: [any ApolloAPI.SelectionSet.Type] { [
            BusAlternativeRouteQuery.Data.Shuttle.Stop.Timetable.self
          ] }

          public var order: [Order] { __data["order"] }

          /// Shuttle.Stop.Timetable.Order
          ///
          /// Parent Type: `ShuttleTimetableEntry`
          nonisolated public struct Order: Api.SelectionSet {
            @_spi(Unsafe) public let __data: DataDict
            @_spi(Unsafe) public init(_dataDict: DataDict) { __data = _dataDict }

            @_spi(Execution) public static var __parentType: any ApolloAPI.ParentType { Api.Objects.ShuttleTimetableEntry }
            @_spi(Execution) public static var __selections: [ApolloAPI.Selection] { [
              .field("__typename", String.self),
              .field("route", Route.self),
              .field("stops", [Stop].self),
            ] }
            @_spi(Execution) public static var __fulfilledFragments: [any ApolloAPI.SelectionSet.Type] { [
              BusAlternativeRouteQuery.Data.Shuttle.Stop.Timetable.Order.self
            ] }

            public var route: Route { __data["route"] }
            public var stops: [Stop] { __data["stops"] }

            /// Shuttle.Stop.Timetable.Order.Route
            ///
            /// Parent Type: `ShuttleRoute`
            nonisolated public struct Route: Api.SelectionSet {
              @_spi(Unsafe) public let __data: DataDict
              @_spi(Unsafe) public init(_dataDict: DataDict) { __data = _dataDict }

              @_spi(Execution) public static var __parentType: any ApolloAPI.ParentType { Api.Objects.ShuttleRoute }
              @_spi(Execution) public static var __selections: [ApolloAPI.Selection] { [
                .field("__typename", String.self),
                .field("tag", String.self),
              ] }
              @_spi(Execution) public static var __fulfilledFragments: [any ApolloAPI.SelectionSet.Type] { [
                BusAlternativeRouteQuery.Data.Shuttle.Stop.Timetable.Order.Route.self
              ] }

              public var tag: String { __data["tag"] }
            }

            /// Shuttle.Stop.Timetable.Order.Stop
            ///
            /// Parent Type: `ShuttleArrival`
            nonisolated public struct Stop: Api.SelectionSet {
              @_spi(Unsafe) public let __data: DataDict
              @_spi(Unsafe) public init(_dataDict: DataDict) { __data = _dataDict }

              @_spi(Execution) public static var __parentType: any ApolloAPI.ParentType { Api.Objects.ShuttleArrival }
              @_spi(Execution) public static var __selections: [ApolloAPI.Selection] { [
                .field("__typename", String.self),
                .field("stop", String.self),
                .field("time", Api.LocalTime.self),
              ] }
              @_spi(Execution) public static var __fulfilledFragments: [any ApolloAPI.SelectionSet.Type] { [
                BusAlternativeRouteQuery.Data.Shuttle.Stop.Timetable.Order.Stop.self
              ] }

              public var stop: String { __data["stop"] }
              public var time: Api.LocalTime { __data["time"] }
            }
          }
        }
      }
    }

    /// Subway
    ///
    /// Parent Type: `SubwayStation`
    nonisolated public struct Subway: Api.SelectionSet {
      @_spi(Unsafe) public let __data: DataDict
      @_spi(Unsafe) public init(_dataDict: DataDict) { __data = _dataDict }

      @_spi(Execution) public static var __parentType: any ApolloAPI.ParentType { Api.Objects.SubwayStation }
      @_spi(Execution) public static var __selections: [ApolloAPI.Selection] { [
        .field("__typename", String.self),
        .field("stationID", String.self),
        .field("minutes", Int.self),
        .field("arrival", [Arrival].self),
      ] }
      @_spi(Execution) public static var __fulfilledFragments: [any ApolloAPI.SelectionSet.Type] { [
        BusAlternativeRouteQuery.Data.Subway.self
      ] }

      public var stationID: String { __data["stationID"] }
      public var minutes: Int { __data["minutes"] }
      public var arrival: [Arrival] { __data["arrival"] }

      /// Subway.Arrival
      ///
      /// Parent Type: `SubwayArrivalGroup`
      nonisolated public struct Arrival: Api.SelectionSet {
        @_spi(Unsafe) public let __data: DataDict
        @_spi(Unsafe) public init(_dataDict: DataDict) { __data = _dataDict }

        @_spi(Execution) public static var __parentType: any ApolloAPI.ParentType { Api.Objects.SubwayArrivalGroup }
        @_spi(Execution) public static var __selections: [ApolloAPI.Selection] { [
          .field("__typename", String.self),
          .field("direction", String.self),
          .field("entries", [Entry].self),
        ] }
        @_spi(Execution) public static var __fulfilledFragments: [any ApolloAPI.SelectionSet.Type] { [
          BusAlternativeRouteQuery.Data.Subway.Arrival.self
        ] }

        public var direction: String { __data["direction"] }
        public var entries: [Entry] { __data["entries"] }

        /// Subway.Arrival.Entry
        ///
        /// Parent Type: `SubwayArrival`
        nonisolated public struct Entry: Api.SelectionSet {
          @_spi(Unsafe) public let __data: DataDict
          @_spi(Unsafe) public init(_dataDict: DataDict) { __data = _dataDict }

          @_spi(Execution) public static var __parentType: any ApolloAPI.ParentType { Api.Objects.SubwayArrival }
          @_spi(Execution) public static var __selections: [ApolloAPI.Selection] { [
            .field("__typename", String.self),
            .field("minutes", Int.self),
            .field("isRealtime", Bool.self),
            .field("terminal", Terminal.self),
          ] }
          @_spi(Execution) public static var __fulfilledFragments: [any ApolloAPI.SelectionSet.Type] { [
            BusAlternativeRouteQuery.Data.Subway.Arrival.Entry.self
          ] }

          public var minutes: Int { __data["minutes"] }
          public var isRealtime: Bool { __data["isRealtime"] }
          public var terminal: Terminal { __data["terminal"] }

          /// Subway.Arrival.Entry.Terminal
          ///
          /// Parent Type: `SubwayOriginTerminal`
          nonisolated public struct Terminal: Api.SelectionSet {
            @_spi(Unsafe) public let __data: DataDict
            @_spi(Unsafe) public init(_dataDict: DataDict) { __data = _dataDict }

            @_spi(Execution) public static var __parentType: any ApolloAPI.ParentType { Api.Objects.SubwayOriginTerminal }
            @_spi(Execution) public static var __selections: [ApolloAPI.Selection] { [
              .field("__typename", String.self),
              .field("stationID", String.self),
            ] }
            @_spi(Execution) public static var __fulfilledFragments: [any ApolloAPI.SelectionSet.Type] { [
              BusAlternativeRouteQuery.Data.Subway.Arrival.Entry.Terminal.self
            ] }

            public var stationID: String { __data["stationID"] }
          }
        }
      }
    }

    /// Bus
    ///
    /// Parent Type: `BusRouteStop`
    nonisolated public struct Bus: Api.SelectionSet {
      @_spi(Unsafe) public let __data: DataDict
      @_spi(Unsafe) public init(_dataDict: DataDict) { __data = _dataDict }

      @_spi(Execution) public static var __parentType: any ApolloAPI.ParentType { Api.Objects.BusRouteStop }
      @_spi(Execution) public static var __selections: [ApolloAPI.Selection] { [
        .field("__typename", String.self),
        .field("route", Route.self),
        .field("stop", Stop.self),
        .field("minutes", Int.self),
        .field("arrival", [Arrival].self),
      ] }
      @_spi(Execution) public static var __fulfilledFragments: [any ApolloAPI.SelectionSet.Type] { [
        BusAlternativeRouteQuery.Data.Bus.self
      ] }

      public var route: Route { __data["route"] }
      public var stop: Stop { __data["stop"] }
      public var minutes: Int { __data["minutes"] }
      public var arrival: [Arrival] { __data["arrival"] }

      /// Bus.Route
      ///
      /// Parent Type: `BusRoute`
      nonisolated public struct Route: Api.SelectionSet {
        @_spi(Unsafe) public let __data: DataDict
        @_spi(Unsafe) public init(_dataDict: DataDict) { __data = _dataDict }

        @_spi(Execution) public static var __parentType: any ApolloAPI.ParentType { Api.Objects.BusRoute }
        @_spi(Execution) public static var __selections: [ApolloAPI.Selection] { [
          .field("__typename", String.self),
          .field("seq", Int.self),
        ] }
        @_spi(Execution) public static var __fulfilledFragments: [any ApolloAPI.SelectionSet.Type] { [
          BusAlternativeRouteQuery.Data.Bus.Route.self
        ] }

        public var seq: Int { __data["seq"] }
      }

      /// Bus.Stop
      ///
      /// Parent Type: `BusStop`
      nonisolated public struct Stop: Api.SelectionSet {
        @_spi(Unsafe) public let __data: DataDict
        @_spi(Unsafe) public init(_dataDict: DataDict) { __data = _dataDict }

        @_spi(Execution) public static var __parentType: any ApolloAPI.ParentType { Api.Objects.BusStop }
        @_spi(Execution) public static var __selections: [ApolloAPI.Selection] { [
          .field("__typename", String.self),
          .field("seq", Int.self),
        ] }
        @_spi(Execution) public static var __fulfilledFragments: [any ApolloAPI.SelectionSet.Type] { [
          BusAlternativeRouteQuery.Data.Bus.Stop.self
        ] }

        public var seq: Int { __data["seq"] }
      }

      /// Bus.Arrival
      ///
      /// Parent Type: `BusArrival`
      nonisolated public struct Arrival: Api.SelectionSet {
        @_spi(Unsafe) public let __data: DataDict
        @_spi(Unsafe) public init(_dataDict: DataDict) { __data = _dataDict }

        @_spi(Execution) public static var __parentType: any ApolloAPI.ParentType { Api.Objects.BusArrival }
        @_spi(Execution) public static var __selections: [ApolloAPI.Selection] { [
          .field("__typename", String.self),
          .field("minutes", Int?.self),
          .field("isRealtime", Bool.self),
          .field("time", Api.LocalTime?.self),
          .field("arrivalTime", Api.LocalTime?.self),
          .field("destinationTravelMinutes", [DestinationTravelMinute].self),
        ] }
        @_spi(Execution) public static var __fulfilledFragments: [any ApolloAPI.SelectionSet.Type] { [
          BusAlternativeRouteQuery.Data.Bus.Arrival.self
        ] }

        public var minutes: Int? { __data["minutes"] }
        public var isRealtime: Bool { __data["isRealtime"] }
        public var time: Api.LocalTime? { __data["time"] }
        public var arrivalTime: Api.LocalTime? { __data["arrivalTime"] }
        public var destinationTravelMinutes: [DestinationTravelMinute] { __data["destinationTravelMinutes"] }

        /// Bus.Arrival.DestinationTravelMinute
        ///
        /// Parent Type: `BusDestinationTravelMinutes`
        nonisolated public struct DestinationTravelMinute: Api.SelectionSet {
          @_spi(Unsafe) public let __data: DataDict
          @_spi(Unsafe) public init(_dataDict: DataDict) { __data = _dataDict }

          @_spi(Execution) public static var __parentType: any ApolloAPI.ParentType { Api.Objects.BusDestinationTravelMinutes }
          @_spi(Execution) public static var __selections: [ApolloAPI.Selection] { [
            .field("__typename", String.self),
            .field("destinationStopId", Int.self),
            .field("minutes", Int.self),
          ] }
          @_spi(Execution) public static var __fulfilledFragments: [any ApolloAPI.SelectionSet.Type] { [
            BusAlternativeRouteQuery.Data.Bus.Arrival.DestinationTravelMinute.self
          ] }

          public var destinationStopId: Int { __data["destinationStopId"] }
          public var minutes: Int { __data["minutes"] }
        }
      }
    }
  }
}
