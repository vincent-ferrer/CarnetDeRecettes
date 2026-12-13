import SwiftUI
import UserNotifications

struct RunningTimer: Identifiable {
    let id = UUID()
    let label: String
    let end: Date
}

final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}

@MainActor
final class TimerManager: ObservableObject {
    @Published var timers: [RunningTimer] = []
    private let delegate = NotificationDelegate()

    init() {
        UNUserNotificationCenter.current().delegate = delegate
    }

    func start(label: String, seconds: Int) {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { _, _ in }
        let timer = RunningTimer(label: label, end: Date().addingTimeInterval(Double(seconds)))
        timers.append(timer)
        let content = UNMutableNotificationContent()
        content.title = "Minuteur terminé"
        content.body = label
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, Double(seconds)), repeats: false)
        let request = UNNotificationRequest(identifier: timer.id.uuidString, content: content, trigger: trigger)
        center.add(request)
    }

    func cancel(_ timer: RunningTimer) {
        timers.removeAll { $0.id == timer.id }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [timer.id.uuidString])
    }
}
