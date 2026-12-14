// @generated
// This file was automatically generated and should not be edited.

import ApolloAPI

nonisolated public protocol SelectionSet: ApolloAPI.SelectionSet & ApolloAPI.RootSelectionSet
where Schema == Api.SchemaMetadata {}

nonisolated public protocol InlineFragment: ApolloAPI.SelectionSet & ApolloAPI.InlineFragment
where Schema == Api.SchemaMetadata {}

nonisolated public protocol MutableSelectionSet: ApolloAPI.MutableRootSelectionSet
where Schema == Api.SchemaMetadata {}

nonisolated public protocol MutableInlineFragment: ApolloAPI.MutableSelectionSet & ApolloAPI.InlineFragment
where Schema == Api.SchemaMetadata {}

nonisolated public enum SchemaMetadata: ApolloAPI.SchemaMetadata {
  public static let configuration: any ApolloAPI.SchemaConfiguration.Type = SchemaConfiguration.self

  private static let objectTypeMap: [String: ApolloAPI.Object] = [
    "AcademicCalendar": Api.Objects.AcademicCalendar,
    "AcademicCalendarCategory": Api.Objects.AcademicCalendarCategory,
    "AcademicCalendarEvent": Api.Objects.AcademicCalendarEvent,
    "Building": Api.Objects.Building,
    "BusApproachStation": Api.Objects.BusApproachStation,
    "BusArrival": Api.Objects.BusArrival,
    "BusCompany": Api.Objects.BusCompany,
    "BusDepartureLog": Api.Objects.BusDepartureLog,
    "BusDestinationTravelMinutes": Api.Objects.BusDestinationTravelMinutes,
    "BusMinimumDispatchInterval": Api.Objects.BusMinimumDispatchInterval,
    "BusRoute": Api.Objects.BusRoute,
    "BusRouteStop": Api.Objects.BusRouteStop,
    "BusRouteType": Api.Objects.BusRouteType,
    "BusRunningTime": Api.Objects.BusRunningTime,
    "BusRunningTimeEntry": Api.Objects.BusRunningTimeEntry,
    "BusStop": Api.Objects.BusStop,
    "BusTimetable": Api.Objects.BusTimetable,
    "BusVehicle": Api.Objects.BusVehicle,
    "Cafeteria": Api.Objects.Cafeteria,
    "CafeteriaMenuReport": Api.Objects.CafeteriaMenuReport,
    "CafeteriaMenuReportResult": Api.Objects.CafeteriaMenuReportResult,
    "CafeteriaMenuReportState": Api.Objects.CafeteriaMenuReportState,
    "CafeteriaReports": Api.Objects.CafeteriaReports,
    "CafeteriaRunningTime": Api.Objects.CafeteriaRunningTime,
    "CommuteShuttleDescription": Api.Objects.CommuteShuttleDescription,
    "CommuteShuttleRoute": Api.Objects.CommuteShuttleRoute,
    "CommuteShuttleStop": Api.Objects.CommuteShuttleStop,
    "CommuteShuttleTimetable": Api.Objects.CommuteShuttleTimetable,
    "HomeWeather": Api.Objects.HomeWeather,
    "Menu": Api.Objects.Menu,
    "Mutation": Api.Objects.Mutation,
    "Notice": Api.Objects.Notice,
    "NoticeCategory": Api.Objects.NoticeCategory,
    "Phonebook": Api.Objects.Phonebook,
    "PhonebookCategory": Api.Objects.PhonebookCategory,
    "PhonebookEntry": Api.Objects.PhonebookEntry,
    "Query": Api.Objects.Query,
    "ReadingRoom": Api.Objects.ReadingRoom,
    "ReadingRoomSeat": Api.Objects.ReadingRoomSeat,
    "Room": Api.Objects.Room,
    "Shuttle": Api.Objects.Shuttle,
    "ShuttleArrival": Api.Objects.ShuttleArrival,
    "ShuttleGeoPoint": Api.Objects.ShuttleGeoPoint,
    "ShuttleHoliday": Api.Objects.ShuttleHoliday,
    "ShuttleInitialStopRule": Api.Objects.ShuttleInitialStopRule,
    "ShuttlePeriod": Api.Objects.ShuttlePeriod,
    "ShuttleRoute": Api.Objects.ShuttleRoute,
    "ShuttleServiceNotice": Api.Objects.ShuttleServiceNotice,
    "ShuttleStop": Api.Objects.ShuttleStop,
    "ShuttleTimetable": Api.Objects.ShuttleTimetable,
    "ShuttleTimetableEntry": Api.Objects.ShuttleTimetableEntry,
    "ShuttleTimetableGroup": Api.Objects.ShuttleTimetableGroup,
    "SubwayArrival": Api.Objects.SubwayArrival,
    "SubwayArrivalGroup": Api.Objects.SubwayArrivalGroup,
    "SubwayFirstLast": Api.Objects.SubwayFirstLast,
    "SubwayOriginTerminal": Api.Objects.SubwayOriginTerminal,
    "SubwayStation": Api.Objects.SubwayStation,
    "SubwayTimetable": Api.Objects.SubwayTimetable
  ]

  @_spi(Execution) public static func objectType(forTypename typename: String) -> ApolloAPI.Object? {
    objectTypeMap[typename]
  }
}

nonisolated public enum Objects {}
nonisolated public enum Interfaces {}
nonisolated public enum Unions {}
