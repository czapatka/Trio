//
//  PodChangeLinkSettingsView.swift
//  Trio
//
//  Optional "after pod change, open this link" follow-up. The user enters a link
//  template; after a new Omnipod is paired Trio posts a notification, and tapping
//  it opens the link with the new pod's details filled in. Works with any app or
//  web page that accepts a link, e.g. a supply tracker, a note or an iOS Shortcut
//  (shortcuts://run-shortcut?name=...&input=text&text={lot}).
//

import Foundation
import SwiftUI
import UIKit
import UserNotifications

enum PodChangeLink {
    static let templateKey = "podChangeLinkTemplate"
    static let notificationIdentifier = "Trio.podChangeLinkNotification"
    static let userInfoURLKey = "podChangeLinkURL"

    struct PodInfo {
        let lot: String
        let tid: String
        let podType: String
        let activatedAt: Date?
    }

    static var template: String {
        (UserDefaults.standard.string(forKey: templateKey) ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Fills {lot}, {tid}, {podType} and {activatedAt} (ISO 8601) into the template.
    static func url(template: String, pod: PodInfo) -> URL? {
        guard !template.isEmpty else { return nil }
        let activatedAt = pod.activatedAt.map { ISO8601DateFormatter().string(from: $0) } ?? ""
        let values = [
            "{lot}": pod.lot,
            "{tid}": pod.tid,
            "{podType}": pod.podType,
            "{activatedAt}": activatedAt
        ]
        var result = template
        for (placeholder, value) in values {
            let encoded = value.addingPercentEncoding(withAllowedCharacters: queryValueAllowed) ?? value
            result = result.replacingOccurrences(of: placeholder, with: encoded)
        }
        return URL(string: result)
    }

    /// Posts the follow-up notification if a link template is set. Does nothing otherwise.
    static func notifyPodChanged(pod: PodInfo) {
        guard let url = url(template: template, pod: pod) else { return }
        let content = UNMutableNotificationContent()
        content.title = String(localized: "New Pod Paired")
        content.body = String(format: String(localized: "Tap to log this pod (lot %@)."), pod.lot)
        content.sound = .default
        content.userInfo = [userInfoURLKey: url.absoluteString]
        let request = UNNotificationRequest(identifier: notificationIdentifier, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request) { error in
            if let error {
                debug(.default, "Failed to post pod change link notification: \(error)")
            }
        }
    }

    /// Opens the link if this notification is a pod change link. Returns true if it was.
    @discardableResult static func handle(userInfo: [AnyHashable: Any]) -> Bool {
        guard let string = userInfo[userInfoURLKey] as? String, let url = URL(string: string) else { return false }
        DispatchQueue.main.async {
            UIApplication.shared.open(url)
        }
        return true
    }

    private static let queryValueAllowed: CharacterSet = {
        var set = CharacterSet.urlQueryAllowed
        set.remove(charactersIn: "&=?+#")
        return set
    }()
}

struct PodChangeLinkSettingsView: View {
    @AppStorage(PodChangeLink.templateKey) private var template: String = ""

    @Environment(\.colorScheme) var colorScheme
    @Environment(AppState.self) var appState

    private var isTemplateEmpty: Bool {
        template.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        Form {
            Section(
                header: Text("Link"),
                footer: Text(
                    "After a new Omnipod is paired, Trio shows a notification. Tapping it opens this link with the pod's details filled in. Placeholders: {lot}, {tid}, {podType}, {activatedAt}. Leave empty to turn this off."
                )
            ) {
                TextField("https://example.com/log?lot={lot}", text: $template, axis: .vertical)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
            .listRowBackground(Color.chart)

            Section(
                footer: Text("Sends the notification now with sample pod details, so you can check the link.")
            ) {
                Button("Send Test Notification") {
                    PodChangeLink.notifyPodChanged(pod: PodChangeLink.PodInfo(
                        lot: "PR1U07292621",
                        tid: "3400726",
                        podType: "Omnipod 5",
                        activatedAt: Date()
                    ))
                }
                .disabled(isTemplateEmpty)
            }
            .listRowBackground(Color.chart)
        }
        .scrollContentBackground(.hidden)
        .background(appState.trioBackgroundColor(for: colorScheme))
        .navigationTitle("Pod Change Link")
        .navigationBarTitleDisplayMode(.automatic)
    }
}
