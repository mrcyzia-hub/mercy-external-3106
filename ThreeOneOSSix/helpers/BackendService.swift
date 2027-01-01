import Foundation
import SwiftUI
import UIKit
import Combine

/// Resolves the MRCY External backend base URL.
/// Order: Info.plist "MercyBackendURL" -> remote lookup file (backend-url.json in
/// the GitHub repo, updated when the server tunnel URL changes) -> last working
/// URL -> local default.
enum BackendConfig {
    static let lookupURL = URL(string: "https://raw.githubusercontent.com/mrcyzia-hub/3105-patches/main/backend-url.json")!
    static let localDefault = URL(string: "http://127.0.0.1:8787")!
    private static let lastURLKey = "mrcy.backend.lastURL"

    static func resolveBaseURL() async -> URL {
        if let raw = Bundle.main.object(forInfoDictionaryKey: "MercyBackendURL") as? String {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty, let url = normalizedURL(trimmed) {
                return url
            }
        }
        if let remote = await fetchLookupURL() {
            UserDefaults.standard.set(remote.absoluteString, forKey: lastURLKey)
            return remote
        }
        if let saved = UserDefaults.standard.string(forKey: lastURLKey), let url = normalizedURL(saved) {
            return url
        }
        return localDefault
    }

    private static func normalizedURL(_ raw: String) -> URL? {
        var value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if !value.lowercased().hasPrefix("http://") && !value.lowercased().hasPrefix("https://") {
            value = "https://" + value
        }
        guard let url = URL(string: value), let host = url.host, !host.isEmpty else { return nil }
        return url
    }

    private static func fetchLookupURL() async -> URL? {
        var request = URLRequest(url: lookupURL)
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        request.timeoutInterval = 4
        request.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let raw = object["url"] as? String else { return nil }
        return normalizedURL(raw)
    }
}

/// License Key System client — talks to the MRCY backend.
@MainActor
final class LicenseManager: ObservableObject {
    enum State: Equatable {
        case checking
        case locked
        case active
    }

    @Published private(set) var state: State = .checking
    @Published var isBusy = false
    @Published var errorMessage: String?
    @Published var expiresAt: String?
    @Published var activatedAt: String? = UserDefaults.standard.string(forKey: "mrcy.license.activatedAt")
    @Published var durationSeconds: Double? = UserDefaults.standard.object(forKey: "mrcy.license.durationSeconds") as? Double
    @Published var key: String? = UserDefaults.standard.string(forKey: "mrcy.license.key")

    private let tokenKey = "mrcy.license.token"
    private let keyKey = "mrcy.license.key"
    private let expiryKey = "mrcy.license.expiresAt"
    private let activatedAtKey = "mrcy.license.activatedAt"
    private let durationKey = "mrcy.license.durationSeconds"

    var expiryDate: Date? { Self.parseDate(expiresAt) }

    /// Partially hidden key: only the first 3 characters stay visible.
    var maskedKey: String {
        guard let key, !key.isEmpty else { return "—" }
        let prefix = String(key.prefix(3))
        let hidden = String(repeating: "•", count: max(6, min(18, key.count - prefix.count)))
        return prefix + hidden
    }

    static func parseDate(_ raw: String?) -> Date? {
        guard let raw, !raw.isEmpty else { return nil }
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = iso.date(from: raw) { return date }
        iso.formatOptions = [.withInternetDateTime]
        return iso.date(from: raw)
    }

    private func recordSubscription(_ response: [String: Any]) {
        if let activated = response["activatedAt"] as? String, !activated.isEmpty {
            activatedAt = activated
            UserDefaults.standard.set(activated, forKey: activatedAtKey)
        }
        if let seconds = response["durationSeconds"] as? NSNumber {
            durationSeconds = seconds.doubleValue
            UserDefaults.standard.set(seconds.doubleValue, forKey: durationKey)
        } else if let days = response["durationDays"] as? NSNumber {
            durationSeconds = days.doubleValue * 86400
            UserDefaults.standard.set(days.doubleValue * 86400, forKey: durationKey)
        }
    }

    private var deviceID: String {
        UIDevice.current.identifierForVendor?.uuidString ?? "mrcy-unknown-device"
    }

    func verifySaved() async {
        let token = UserDefaults.standard.string(forKey: tokenKey) ?? ""
        guard !token.isEmpty else {
            state = .locked
            return
        }
        state = .checking
        do {
            let response = try await post(
                path: "api/v1/licenses/verify",
                body: ["token": token, "deviceId": deviceID]
            )
            UserDefaults.standard.set(response["expiresAt"] as? String ?? "", forKey: expiryKey)
            expiresAt = response["expiresAt"] as? String
            recordSubscription(response)
            errorMessage = nil
            state = .active
        } catch {
            let failure = error as NSError
            clearSession()
            // Keep the server message for maintenance (HTTP 503) so users see why access paused.
            errorMessage = (failure.domain == "MRCY" && failure.code == 503) ? failure.localizedDescription : nil
            state = .locked
        }
    }

    func activate(key rawKey: String) async {
        let key = rawKey.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !key.isEmpty, !isBusy else { return }
        isBusy = true
        errorMessage = nil
        defer { isBusy = false }
        do {
            let response = try await post(
                path: "api/v1/licenses/activate",
                body: ["key": key, "deviceId": deviceID]
            )
            guard let token = response["token"] as? String, !token.isEmpty else {
                errorMessage = "Invalid server response. Please try again."
                return
            }
            UserDefaults.standard.set(token, forKey: tokenKey)
            UserDefaults.standard.set(key, forKey: keyKey)
            self.key = key
            UserDefaults.standard.set(response["expiresAt"] as? String ?? "", forKey: expiryKey)
            expiresAt = response["expiresAt"] as? String
            recordSubscription(response)
            errorMessage = nil
            state = .active
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func signOut() {
        clearSession()
        state = .locked
        errorMessage = nil
    }

    /// Logs out the current key: ends the server session, clears the local
    /// key/session, and returns the app to the key activation screen.
    func logout() async {
        let token = UserDefaults.standard.string(forKey: tokenKey) ?? ""
        if !token.isEmpty {
            _ = try? await post(path: "api/v1/licenses/logout", body: ["token": token, "deviceId": deviceID])
        }
        clearSession()
        errorMessage = nil
        state = .locked
    }

    private func clearSession() {
        UserDefaults.standard.removeObject(forKey: tokenKey)
        UserDefaults.standard.removeObject(forKey: keyKey)
        UserDefaults.standard.removeObject(forKey: expiryKey)
        UserDefaults.standard.removeObject(forKey: activatedAtKey)
        UserDefaults.standard.removeObject(forKey: durationKey)
        expiresAt = nil
        activatedAt = nil
        durationSeconds = nil
        key = nil
    }

    private func post(path: String, body: [String: Any]) async throws -> [String: Any] {
        let base = await BackendConfig.resolveBaseURL()
        guard let url = URL(string: path, relativeTo: base.appendingPathComponent("/")) else {
            throw NSError(domain: "MRCY", code: 1, userInfo: [NSLocalizedDescriptionKey: "Invalid server URL."])
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 20
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw NSError(domain: "MRCY", code: 2, userInfo: [NSLocalizedDescriptionKey: "No response from license server."])
        }
        let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        guard (200..<300).contains(http.statusCode) else {
            let message = object["error"] as? String
                ?? (http.statusCode == 404 ? "Invalid license key." : "License check failed (HTTP \(http.statusCode)).")
            throw NSError(domain: "MRCY", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: message])
        }
        return object
    }
}

/// License key activation screen. The app stays locked until a valid key is verified.
struct KeyGateView: View {
    @EnvironmentObject private var license: LicenseManager
    @State private var keyText = ""

    var body: some View {
        ZStack {
            AppBackground()

            ScrollView {
                VStack(spacing: 18) {
                    VStack(spacing: 4) {
                        Text("ZYVEX")
                            .font(.system(size: 54, weight: .black, design: .rounded))
                            .italic()
                            .kerning(2)
                            .foregroundStyle(AppTheme.metalGradient)
                            .shadow(color: AppTheme.accent.opacity(0.6), radius: 14)
                        Text("EXTERNAL")
                            .font(.system(size: 31, weight: .black, design: .rounded))
                            .italic()
                            .kerning(6)
                            .foregroundStyle(AppTheme.brandGradient)
                            .shadow(color: AppTheme.accent.opacity(0.75), radius: 12)
                    }
                    .padding(.top, 46)

                    VStack(spacing: 14) {
                        HStack(spacing: 8) {
                            Image(systemName: "key.fill")
                                .foregroundStyle(AppTheme.accent)
                            Text("LICENSE ACTIVATION")
                                .font(.system(size: 14, weight: .heavy, design: .rounded))
                                .kerning(1.4)
                                .foregroundStyle(.white)
                        }

                        Text("Enter your license key to unlock ZYVEX EXTERNAL.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)

                        TextField("XXXX-XXXX-XXXX-XXXX", text: $keyText)
                            .font(.system(size: 16, weight: .bold, design: .monospaced))
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                            .multilineTextAlignment(.center)
                            .padding(.vertical, 13)
                            .padding(.horizontal, 12)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(Color.black.opacity(0.45))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(AppTheme.accent.opacity(0.55), lineWidth: 1)
                            )
                            .onChange(of: keyText) { newValue in
                                let filtered = newValue.uppercased().filter { $0.isLetter || $0.isNumber || $0 == "-" }
                                if filtered != newValue { keyText = String(filtered.prefix(24)) }
                            }
                            .onSubmit { activate() }

                        if let message = license.errorMessage {
                            Text(message)
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Color(red: 1.0, green: 0.45, blue: 0.45))
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        Button(action: activate) {
                            ZStack {
                                if license.isBusy {
                                    ProgressView().tint(.white)
                                } else {
                                    Text("ACTIVATE")
                                        .font(.system(size: 15, weight: .heavy, design: .rounded))
                                        .kerning(1.6)
                                }
                            }
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(
                                RoundedRectangle(cornerRadius: 15, style: .continuous)
                                    .fill(AppTheme.pillGradient)
                            )
                            .shadow(color: AppTheme.accent.opacity(0.55), radius: 12, x: 0, y: 4)
                        }
                        .buttonStyle(.plain)
                        .disabled(license.isBusy || keyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .opacity(keyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.55 : 1)
                    }
                    .appCard(padding: 18)
                    .padding(.horizontal, 20)

                    Text("ZYVEX EXTERNAL • DUAL PURPOSE")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .kerning(1.6)
                        .foregroundStyle(.white.opacity(0.35))
                        .padding(.top, 6)
                }
                .padding(.bottom, 30)
            }
            .compatScrollDismissesKeyboard()
        }
    }

    private func activate() {
        Task { await license.activate(key: keyText) }
    }
}
