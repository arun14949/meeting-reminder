import Foundation

@Observable
final class GoogleCalendarService {
    private let authService: GoogleAuthService
    private let calendarEndpoint = "https://www.googleapis.com/calendar/v3/calendars/primary/events"

    var events: [CalendarEvent] = []
    var lastFetchError: String?
    var debugInfo: String = ""

    init(authService: GoogleAuthService) {
        self.authService = authService
    }

    func fetchUpcomingEvents() async {
        guard let token = await authService.getValidAccessToken() else {
            lastFetchError = "Not signed in"
            return
        }

        let now = Date()
        let tomorrow = Calendar.current.date(byAdding: .hour, value: 24, to: now)!
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]

        var components = URLComponents(string: calendarEndpoint)!
        components.queryItems = [
            URLQueryItem(name: "timeMin", value: formatter.string(from: now)),
            URLQueryItem(name: "timeMax", value: formatter.string(from: tomorrow)),
            URLQueryItem(name: "singleEvents", value: "true"),
            URLQueryItem(name: "orderBy", value: "startTime"),
            URLQueryItem(name: "maxResults", value: "10")
        ]

        var request = URLRequest(url: components.url!)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            let httpResponse = response as? HTTPURLResponse
            let statusCode = httpResponse?.statusCode ?? 0
            let rawBody = String(data: data.prefix(500), encoding: .utf8) ?? "N/A"
            debugInfo = "HTTP \(statusCode): \(rawBody)"

            guard statusCode == 200 else {
                lastFetchError = "API error (HTTP \(statusCode))"
                return
            }
            let decoded = try JSONDecoder().decode(GoogleEventsResponse.self, from: data)
            let rawCount = decoded.items?.count ?? 0
            let parsed = (decoded.items ?? []).compactMap { $0.toCalendarEvent() }
            let filtered = parsed.filter { $0.startTime > now }
            debugInfo += " | raw:\(rawCount) parsed:\(parsed.count) future:\(filtered.count)"
            events = filtered.sorted { $0.startTime < $1.startTime }
            lastFetchError = nil
        } catch {
            lastFetchError = error.localizedDescription
            debugInfo = "Exception: \(error)"
        }
    }
}
