import Foundation

struct CalendarEvent: Identifiable, Equatable {
    let id: String
    let title: String
    let startTime: Date
    let endTime: Date
    let meetingLink: URL?
    let calendarLink: URL?

    var timeUntilStart: TimeInterval {
        startTime.timeIntervalSinceNow
    }

    var minutesUntilStart: Int {
        Int(ceil(timeUntilStart / 60))
    }
}

struct GoogleEventsResponse: Decodable {
    let items: [GoogleEvent]?
}

struct GoogleEvent: Decodable {
    let id: String?
    let summary: String?
    let start: GoogleEventDateTime?
    let end: GoogleEventDateTime?
    let status: String?
    let attendees: [GoogleAttendee]?
    let hangoutLink: String?
    let conferenceData: ConferenceData?
    let location: String?
    let htmlLink: String?

    struct GoogleEventDateTime: Decodable {
        let dateTime: String?
        let date: String?
    }

    struct GoogleAttendee: Decodable {
        let email: String?
        let responseStatus: String?
        let `self`: Bool?

        enum CodingKeys: String, CodingKey {
            case email, responseStatus
            case `self` = "self"
        }
    }

    struct ConferenceData: Decodable {
        let entryPoints: [EntryPoint]?

        struct EntryPoint: Decodable {
            let entryPointType: String?
            let uri: String?
        }
    }

    func toCalendarEvent() -> CalendarEvent? {
        guard let id,
              let startDateTimeString = start?.dateTime,
              let endDateTimeString = end?.dateTime else {
            return nil
        }

        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]

        guard let startDate = formatter.date(from: startDateTimeString),
              let endDate = formatter.date(from: endDateTimeString) else {
            return nil
        }

        // Skip if user declined
        if let attendees, let selfAttendee = attendees.first(where: { $0.`self` == true }) {
            if selfAttendee.responseStatus == "declined" {
                return nil
            }
        }

        // Skip cancelled events
        if status == "cancelled" { return nil }

        // Extract meeting link: hangoutLink > conferenceData > location URL
        let link: URL? = {
            if let hangoutLink, let url = URL(string: hangoutLink) { return url }
            if let uri = conferenceData?.entryPoints?.first(where: { $0.entryPointType == "video" })?.uri,
               let url = URL(string: uri) { return url }
            if let location, location.hasPrefix("http"), let url = URL(string: location) { return url }
            return nil
        }()

        let calendarLink: URL? = {
            if let htmlLink, let url = URL(string: htmlLink) { return url }
            return nil
        }()

        return CalendarEvent(id: id, title: summary ?? "(No title)", startTime: startDate, endTime: endDate, meetingLink: link, calendarLink: calendarLink)
    }
}
