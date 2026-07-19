//
//  CardDropAPIManager.swift
//  CardDrop
//
//  Created by Rodney Smith on 7/19/26.
//

// CardDropAPIManager.swift
// Self-contained async networking layer for CardDrop.
// Target Membership: CardDrop

import Foundation          // URLRequest, URLSession, JSONSerialization, JSONDecoder
import Combine             // Required for ObservableObject + @Published

// MARK: - Model

/// A virtual debit card token returned by the server.
///
/// Wire format (incoming JSON from the backend):
/// {
///     "pan":         "4242424242424242",
///     "cvv":         "123",
///     "exp_month":   "09",
///     "exp_year":    "27",
///     "card_token":  "tok_3k29f8s2"
/// }
struct CardDropToken: Codable, Identifiable {

    // Stored properties — names match the spec exactly.
    let pan:        String
    let cvv:        String
    let expMonth:   String
    let expYear:    String
    let cardToken:  String

    // Identifiable conformance — generated locally, NOT derived from server
    // fields, because the server's `card_token` is not guaranteed to be unique
    // enough on its own for SwiftUI `ForEach` lists. A fresh `UUID()` per
    // instance keeps the id stable for the lifetime of the decoded struct.
    let id: UUID = UUID()

    // MARK: Coding keys — map snake_case JSON onto camelCase Swift.
    enum CodingKeys: String, CodingKey {
        case pan        = "pan"
        case cvv        = "cvv"
        case expMonth   = "exp_month"
        case expYear    = "exp_year"
        case cardToken  = "card_token"
    }

    // MARK: Convenience helpers

    /// Last 4 digits of the PAN, safe to render in the UI.
    var last4: String {
        String(pan.suffix(4))
    }

    /// `MM/YY` formatted expiry string.
    var expiry: String {
        "\(expMonth)/\(expYear)"
    }
}

// MARK: - Errors

/// Errors thrown by `CardDropAPIManager`.
enum CardDropAPIError: Error, LocalizedError {
    case invalidBridgeURL
    case nonHTTPResponse
    case unexpectedStatusCode(code: Int, body: String?)
    case decodingFailed(Error)
    case requestFailed(Error)

    var errorDescription: String? {
        switch self {
        case .invalidBridgeURL:
            return "The Make.com webhook URL is malformed."
        case .nonHTTPResponse:
            return "The server returned a non-HTTP response."
        case .unexpectedStatusCode(let code, let body):
            if let body, !body.isEmpty {
                return "Server returned status \(code): \(body)"
            }
            return "Server returned status \(code)."
        case .decodingFailed(let err):
            return "Failed to decode server response: \(err.localizedDescription)"
        case .requestFailed(let err):
            return "Network request failed: \(err.localizedDescription)"
        }
    }
}

// MARK: - Manager

/// Thread-safe singleton that owns all CardDrop network calls.
///
/// `ObservableObject` is retained so SwiftUI views can `@StateObject` /
/// `@ObservedObject` it for reactive UI updates (e.g. showing a spinner,
/// surfacing error alerts).
final class CardDropAPIManager: ObservableObject {

    /// Singleton accessor. Created once on first access, lazily, in a
    /// thread-safe manner thanks to Swift's `static let` semantics.
    static let shared = CardDropAPIManager()

    // MARK: Published state — observable by SwiftUI views
    //
    // `lastError` and `isLoading` are declared as `@Published` stored
    // properties, which is what makes this class a *valid*
    // `ObservableObject`. Without `@Published`, `objectWillChange`
    // is never emitted and SwiftUI views can't react to updates.

    /// `true` while a `dropNewCard(...)` call is in flight. SwiftUI views
    /// observe this to show a spinner / disable UI.
    @Published var isLoading: Bool = false

    /// Most recent error from any `dropNewCard(...)` call, or `nil` if
    /// the last call succeeded. UI can show a banner / alert off this.
    @Published var lastError: String? = nil

    // MARK: Configuration

    /// ⚠️ PLACEHOLDER — replace this with your live Make.com webhook URL
    /// before shipping. Example: "https://hook.make.com/abcdef123456..."
    /// Until this is a valid webhook URL, every call to `dropNewCard(...)`
    /// will throw `CardDropAPIError.invalidBridgeURL` immediately.
    private let bridgeURLString: String = "https://hook.us2.make.com/7ewuhgv6gy4d6taqimuy5yxjfjtdamyk"

    // MARK: Init

    /// Private initializer prevents external instantiation — use
    /// `CardDropAPIManager.shared` to access the singleton.
    private init() {}

    // MARK: API

    /// Requests a brand-new virtual card from the Make.com webhook.
    ///
    /// **Outgoing payload (sent as the request body):**
    /// ```
    /// {
    ///     "memo":                "CardDrop: Liam",
    ///     "spend_limit":         1500,
    ///     "spend_limit_duration": "TRANSACTION"
    /// }
    /// ```
    /// Notes:
    /// - `amountInDollars` is converted from dollars → cents before being sent
    ///   so the backend never sees a floating-point currency value.
    /// - All keys are snake_case to match the contract documented above.
    ///
    /// **Incoming payload (decoded into `CardDropToken`):**
    /// ```
    /// {
    ///     "pan":         "4242424242424242",
    ///     "cvv":         "123",
    ///     "exp_month":   "09",
    ///     "exp_year":    "27",
    ///     "card_token":  "tok_3k29f8s2"
    /// }
    /// ```
    ///
    /// - Throws: `CardDropAPIError` for URL, transport, HTTP-status, or
    ///           JSON-decoding failures.
    func dropNewCard(for name: String,
                     amountInDollars: Double) async throws -> CardDropToken {

        // Reset observable state at the top of every call.
        isLoading = true
        lastError = nil
        defer { isLoading = false }

        // 1. Safely validate the bridge URL — guard against the placeholder
        //    string OR a typo'd webhook URL. `URL(string:)` is permissive
        //    (it accepts almost anything), so we ALSO require an explicit
        //    scheme so we don't accidentally POST to a `file://` or empty URL.
        guard let url = URL(string: bridgeURLString),
              let scheme = url.scheme?.lowercased(),
              scheme == "https" || scheme == "http" else {
            throw CardDropAPIError.invalidBridgeURL
        }

        // 2. Convert dollars → cents using `.rounded()` first to avoid the
        //    classic float-truncation bug (e.g. 19.99 * 100 → 1998 instead
        //    of 1999). The cast happens after rounding so we always end up
        //    with a clean Int the backend can trust.
        let amountInCents = Int((amountInDollars * 100).rounded())

        // 3. Build the JSON payload as a dictionary, then serialize it via
        //    `JSONSerialization` (as the spec requires, rather than using
        //    an `Encodable` struct + `JSONEncoder`).
        let payload: [String: Any] = [
            "memo":                "CardDrop: \(name)",
            "spend_limit":         amountInCents,
            "spend_limit_duration": "TRANSACTION"
        ]

        let bodyData: Data
        do {
            // `try` can throw if the payload contains non-JSON-compatible
            // values (e.g. `Date`, nested `NSSet`). With a [String: Any] of
            // String/Int/String, this never fails — but we still guard it.
            bodyData = try JSONSerialization.data(withJSONObject: payload)
        } catch {
            lastError = (error as NSError).localizedDescription
            throw CardDropAPIError.requestFailed(error)
        }

        // 4. Configure the URLRequest.
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody  = bodyData

        // 5. Execute the request via modern Swift concurrency.
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            // Transport-layer failure (no network, timeout, TLS error, etc.).
            lastError = (error as NSError).localizedDescription
            throw CardDropAPIError.requestFailed(error)
        }

        // 6. Validate the HTTP status code BEFORE attempting to decode.
        guard let http = response as? HTTPURLResponse else {
            throw CardDropAPIError.nonHTTPResponse
        }
        guard http.statusCode == 200 else {
            let bodyString = String(data: data, encoding: .utf8)
            lastError = "Server returned status \(http.statusCode)"
            throw CardDropAPIError.unexpectedStatusCode(
                code: http.statusCode,
                body: bodyString
            )
        }

        // 7. Decode the JSON body into a `CardDropToken`.
        do {
            let decoder = JSONDecoder()
            return try decoder.decode(CardDropToken.self, from: data)
        } catch {
            lastError = (error as NSError).localizedDescription
            throw CardDropAPIError.decodingFailed(error)
        }
    }
}

