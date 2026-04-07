import Foundation
import Combine

enum MeetingState: Equatable {
    case idle
    case approaching(CalendarEvent) // 15-5 min
    case soon(CalendarEvent)        // 5-1 min
    case imminent(CalendarEvent)    // < 1 min
    case started(CalendarEvent)     // 0-2 min past start
}

@Observable
final class MeetingMonitor {
    var state: MeetingState = .idle
    var countdownText: String = ""
    var nextEvent: CalendarEvent?

    private let calendarService: GoogleCalendarService
    private let authService: GoogleAuthService
    private var pollTimer: Timer?
    private var countdownTimer: Timer?
    private var firedThresholds: Set<String> = []

    var onThresholdCrossed: ((CalendarEvent, Int) -> Void)?
    var onSecondsTick: ((CalendarEvent, Int) -> Void)?
    var onMeetingStarted: ((CalendarEvent) -> Void)?

    init(calendarService: GoogleCalendarService, authService: GoogleAuthService) {
        self.calendarService = calendarService
        self.authService = authService
    }

    func start() {
        startCountdownTimer()
        Task { await fetchAndSchedule() }
    }

    func stop() {
        pollTimer?.invalidate()
        pollTimer = nil
        countdownTimer?.invalidate()
        countdownTimer = nil
    }

    private func startCountdownTimer() {
        countdownTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.updateState()
        }
    }

    private func fetchAndSchedule() async {
        guard authService.isSignedIn else {
            schedulePoll(interval: 300)
            return
        }

        await calendarService.fetchUpcomingEvents()
        updateState()

        let interval: TimeInterval = if let next = calendarService.events.first,
            next.minutesUntilStart <= 30 { 60 } else { 300 }
        schedulePoll(interval: interval)
    }

    private func schedulePoll(interval: TimeInterval) {
        pollTimer?.invalidate()
        pollTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: false) { [weak self] _ in
            Task { await self?.fetchAndSchedule() }
        }
    }

    private func updateState() {
        guard let event = calendarService.events.first else {
            state = .idle
            nextEvent = nil
            countdownText = ""
            return
        }

        nextEvent = event
        let minutes = event.timeUntilStart / 60
        let seconds = event.timeUntilStart

        let previousState = state

        if seconds <= 0 && seconds > -120 {
            let wasStarted = if case .started = previousState { true } else { false }
            state = .started(event)
            countdownText = "Started"
            if !wasStarted {
                onMeetingStarted?(event)
            }
        } else if seconds <= 0 {
            state = .idle
            countdownText = ""
            firedThresholds.removeAll()
        } else if minutes <= 1 {
            state = .imminent(event)
            let secs = Int(seconds)
            countdownText = String(format: "0:%02d", secs)
            checkThreshold(event: event, minutes: 1)
            if secs >= 1 && secs <= 10 {
                onSecondsTick?(event, secs)
            }
        } else if minutes <= 5 {
            state = .soon(event)
            countdownText = "in \(Int(ceil(minutes))) min"
            checkThreshold(event: event, minutes: 5)
        } else if minutes <= 15 {
            state = .approaching(event)
            countdownText = "in \(Int(ceil(minutes))) min"
        } else {
            state = .idle
            countdownText = ""
        }

        if state != previousState && state == .idle {
            firedThresholds.removeAll()
        }
    }

    private func checkThreshold(event: CalendarEvent, minutes: Int) {
        let key = "\(event.id)_\(minutes)"
        guard !firedThresholds.contains(key) else { return }
        firedThresholds.insert(key)
        onThresholdCrossed?(event, minutes)
    }
}
