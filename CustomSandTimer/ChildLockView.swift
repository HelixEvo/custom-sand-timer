import Security
import SwiftUI

/// Only the app can read the PIN. The widget receives the lock state in its timer session.
private enum ChildLockPIN {
    private static let query: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: Bundle.main.bundleIdentifier ?? "CustomSandTimer",
        kSecAttrAccount as String: "childLockPIN"
    ]

    enum StorageError: Error { case unavailable }

    static func read() throws -> Data? {
        var request = query
        request[kSecReturnData as String] = true
        var result: CFTypeRef?
        let status = SecItemCopyMatching(request as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = result as? Data else { throw StorageError.unavailable }
        return data
    }

    static func save(_ pin: String) throws {
        let attributes: [String: Any] = [
            kSecValueData as String: Data(pin.utf8),
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]
        let item = query.merging(attributes) { _, new in new }
        var status = SecItemAdd(item as CFDictionary, nil)
        if status == errSecDuplicateItem {
            status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        }
        guard status == errSecSuccess else { throw StorageError.unavailable }
    }
}

struct ChildLockView: View {
    let model: TimerModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @FocusState private var focused: Bool
    @State private var newPIN = false
    @State private var firstEntry: String?
    @State private var digits = ""
    @State private var error: String?
    @AppStorage("childLockAttempts") private var attempts = 0
    @AppStorage("childLockRetryAfter") private var retryAfter = 0.0

    private var prompt: String {
        if firstEntry != nil { return "Confirm your PIN" }
        if newPIN { return "Create a four-digit PIN" }
        return "Enter your four-digit PIN"
    }

    private var action: String {
        if model.isLocked { return "Unlock controls" }
        if newPIN && firstEntry == nil { return "Continue" }
        switch model.countdown {
        case .running: return "Lock controls"
        case .paused: return "Resume and lock"
        case .ready, .finished: return "Start and lock"
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 36))
                        .foregroundStyle(.tint)
                        .accessibilityHidden(true)
                    Text(prompt).font(.title2.bold())
                    Text(model.isLocked ? "Unlock to edit or control this timer."
                         : "This hides the controls in the app and widget. Tap the padlock and enter your PIN to unlock.")
                        .foregroundStyle(.secondary)
                    SecureField("PIN", text: $digits)
                        .focused($focused)
                        .keyboardType(.numberPad)
                        .textFieldStyle(.plain)
                        .font(.title.monospacedDigit())
                        .padding(12)
                        .background(.quaternary, in: RoundedRectangle(cornerRadius: 14))
                        .frame(maxWidth: 200)
                        .onChange(of: digits) { _, value in
                            digits = String(value.filter { $0.isASCII && $0.isNumber }.prefix(4))
                        }
                        .onSubmit(submit)
                    if let error {
                        Text(error).foregroundStyle(.orange).font(.callout)
                    }
                    Button(action, action: submit)
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .disabled(digits.count != 4)
                    if !model.isLocked && !newPIN {
                        Button("Set a new PIN") {
                            newPIN = true
                            digits = ""
                            error = nil
                            focused = true
                        }
                    }
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: 380)
                .padding(24)
                .frame(maxWidth: .infinity)
            }
            .navigationTitle("Child lock")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
        .onAppear {
            do {
                if !model.isLocked { newPIN = try ChildLockPIN.read() == nil }
                focused = true
            } catch {
                error = "Couldn’t access your PIN. Cancel and try again."
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { dismiss() }
        }
    }

    private func submit() {
        guard digits.count == 4, digits.allSatisfy({ $0.isASCII && $0.isNumber }) else { return }
        let pin = digits
        digits = ""
        error = nil
        focused = true
        do {
            if !model.isLocked && newPIN {
                guard let firstEntry else {
                    self.firstEntry = pin
                    return
                }
                guard pin == firstEntry else {
                    self.firstEntry = nil
                    error = "Those PINs didn’t match. Please start again."
                    return
                }
                try ChildLockPIN.save(pin)
            } else {
                let now = Date().timeIntervalSince1970
                guard now >= retryAfter else {
                    error = "Try again in \(Int(ceil(retryAfter - now))) seconds."
                    return
                }
                guard let saved = try ChildLockPIN.read() else { throw ChildLockPIN.StorageError.unavailable }
                guard Data(pin.utf8) == saved else {
                    attempts += 1
                    if attempts >= 5 {
                        attempts = 0
                        retryAfter = now + 30
                        error = "Too many attempts. Try again in 30 seconds."
                    } else {
                        error = "Incorrect PIN. Try again."
                    }
                    return
                }
            }
            attempts = 0
            retryAfter = 0
            model.setChildLock(!model.isLocked)
            dismiss()
        } catch {
            error = "Couldn’t access your PIN. Cancel and try again."
        }
    }
}
