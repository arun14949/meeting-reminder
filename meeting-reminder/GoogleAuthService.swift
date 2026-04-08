import Foundation
import AuthenticationServices

@Observable
final class GoogleAuthService: NSObject {
    var isSignedIn: Bool = false
    private(set) var accessToken: String?

    private let clientID: String
    private let clientSecret: String
    private let redirectURI = "http://127.0.0.1"
    private let tokenEndpoint = "https://oauth2.googleapis.com/token"
    private let authEndpoint = "https://accounts.google.com/o/oauth2/v2/auth"
    private let scope = "https://www.googleapis.com/auth/calendar.readonly"

    private let keychainRefreshTokenKey = "google_refresh_token"
    private let keychainAccessTokenKey = "google_access_token"
    private let keychainExpiryKey = "google_token_expiry"

    private var hasRestoredSession = false
    private var authSession: ASWebAuthenticationSession?

    override init() {
        guard let url = Bundle.main.url(forResource: "Config", withExtension: "plist"),
              let data = try? Data(contentsOf: url),
              let config = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: String],
              let id = config["GOOGLE_CLIENT_ID"],
              let secret = config["GOOGLE_CLIENT_SECRET"] else {
            fatalError("Missing Config.plist — copy Config.example.plist to Config.plist and add your Google OAuth credentials.")
        }
        self.clientID = id
        self.clientSecret = secret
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
            callbackURLScheme: "http"
        ) { [weak self] callbackURL, error in
            guard let self, let callbackURL, error == nil else { return }
            guard let code = URLComponents(url: callbackURL, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "code" })?.value else { return }
            Task { await self.exchangeCodeForTokens(code: code) }
        }
        session.presentationContextProvider = self
        session.prefersEphemeralWebBrowserSession = false
        self.authSession = session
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
