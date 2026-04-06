import Foundation
import AuthenticationServices

@Observable
final class GoogleAuthService: NSObject {
    var isSignedIn: Bool = false
    private(set) var accessToken: String?

    private let clientID = "YOUR_CLIENT_ID" // User must replace with their Google Cloud OAuth client ID
    private let clientSecret = "YOUR_CLIENT_SECRET" // User must replace
    private let redirectURI = "com.inspiredmonster.meeting-reminder:/oauth2callback"
    private let tokenEndpoint = "https://oauth2.googleapis.com/token"
    private let authEndpoint = "https://accounts.google.com/o/oauth2/v2/auth"
    private let scope = "https://www.googleapis.com/auth/calendar.readonly"

    private let keychainRefreshTokenKey = "google_refresh_token"
    private let keychainAccessTokenKey = "google_access_token"
    private let keychainExpiryKey = "google_token_expiry"

    private var hasRestoredSession = false

    override init() {
        super.init()
    }

    func restoreSessionIfNeeded() {
        guard !hasRestoredSession else { return }
        hasRestoredSession = true
        if let refreshToken = KeychainHelper.loadString(key: keychainRefreshTokenKey) {
            isSignedIn = true
            if let accessToken = KeychainHelper.loadString(key: keychainAccessTokenKey),
               let expiryString = KeychainHelper.loadString(key: keychainExpiryKey),
               let expiry = Double(expiryString),
               Date().timeIntervalSince1970 < expiry {
                self.accessToken = accessToken
            } else {
                Task { await refreshAccessToken(refreshToken: refreshToken) }
            }
        }
    }

    func signIn() {
        var components = URLComponents(string: authEndpoint)!
        components.queryItems = [
            URLQueryItem(name: "client_id", value: clientID),
            URLQueryItem(name: "redirect_uri", value: redirectURI),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "scope", value: scope),
            URLQueryItem(name: "access_type", value: "offline"),
            URLQueryItem(name: "prompt", value: "consent")
        ]

        let session = ASWebAuthenticationSession(
            url: components.url!,
            callbackURLScheme: "com.inspiredmonster.meeting-reminder"
        ) { [weak self] callbackURL, error in
            guard let self, let callbackURL, error == nil else { return }
            guard let code = URLComponents(url: callbackURL, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "code" })?.value else { return }
            Task { await self.exchangeCodeForTokens(code: code) }
        }
        session.presentationContextProvider = self
        session.prefersEphemeralWebBrowserSession = false
        session.start()
    }

    func signOut() {
        KeychainHelper.delete(key: keychainRefreshTokenKey)
        KeychainHelper.delete(key: keychainAccessTokenKey)
        KeychainHelper.delete(key: keychainExpiryKey)
        accessToken = nil
        isSignedIn = false
    }

    func getValidAccessToken() async -> String? {
        if let accessToken,
           let expiryString = KeychainHelper.loadString(key: keychainExpiryKey),
           let expiry = Double(expiryString),
           Date().timeIntervalSince1970 < expiry {
            return accessToken
        }
        guard let refreshToken = KeychainHelper.loadString(key: keychainRefreshTokenKey) else {
            return nil
        }
        await refreshAccessToken(refreshToken: refreshToken)
        return accessToken
    }

    private func exchangeCodeForTokens(code: String) async {
        let params = [
            "code": code,
            "client_id": clientID,
            "client_secret": clientSecret,
            "redirect_uri": redirectURI,
            "grant_type": "authorization_code"
        ]
        await performTokenRequest(params: params, saveRefreshToken: true)
    }

    private func refreshAccessToken(refreshToken: String) async {
        let params = [
            "refresh_token": refreshToken,
            "client_id": clientID,
            "client_secret": clientSecret,
            "grant_type": "refresh_token"
        ]
        await performTokenRequest(params: params, saveRefreshToken: false)
    }

    private func performTokenRequest(params: [String: String], saveRefreshToken: Bool) async {
        var request = URLRequest(url: URL(string: tokenEndpoint)!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = params.map { "\($0.key)=\($0.value)" }
            .joined(separator: "&")
            .data(using: .utf8)

        guard let (data, _) = try? await URLSession.shared.data(for: request),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let newAccessToken = json["access_token"] as? String,
              let expiresIn = json["expires_in"] as? Double else {
            return
        }

        accessToken = newAccessToken
        let expiry = Date().timeIntervalSince1970 + expiresIn - 60
        _ = KeychainHelper.saveString(key: keychainAccessTokenKey, value: newAccessToken)
        _ = KeychainHelper.saveString(key: keychainExpiryKey, value: String(expiry))

        if saveRefreshToken, let refreshToken = json["refresh_token"] as? String {
            _ = KeychainHelper.saveString(key: keychainRefreshTokenKey, value: refreshToken)
        }
        isSignedIn = true
    }
}

extension GoogleAuthService: ASWebAuthenticationPresentationContextProviding {
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        NSApplication.shared.keyWindow ?? ASPresentationAnchor()
    }
}
