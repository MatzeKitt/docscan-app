import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(CrashReporter.enabledKey) private var sendsCrashReports = true

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Send crash reports", isOn: $sendsCrashReports)
                } footer: {
                    Text("When the app crashes, the developer gets a report with technical details, like the place in the code, the app's version and the device model.")
                }
                Section {
                    LabeledContent("Version", value: version)
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
    }
}
