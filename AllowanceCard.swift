//
//  AllowanceCard.swift
//  CardDrop
//
//  Created by Rodney Smith on 7/17/26.
//

// AllowanceCard.swift
// Single-file data + networking layer for AllowancePass.
// Drop into any Xcode iOS 13+ project (uses async/await + URLSession).

import Foundation

// MARK: - Model

/// A virtual debit card issued for a child's allowance.
///
/// Wire format (incoming JSON from backend):
/// {
///     "card_token": "tok_3k29f8s2",
///     "pan":         "4242424242424242",
///     "cvv":         "123",
///     "exp_month":   9,
///     "exp_year":   27,
///     "memo":        "Liam — Weekly allowance",
///     "spend_limit": 2500        // cents (Int)
/// }
struct AllowanceCard: Codable, Identifiable {

    // MARK: Stored fields (exact names the user requested)

    let cardToken:  String
    let pan:        String
    let cvv:        String
    let expMonth:   Int
    let expYear:    Int
    let memo:       String
    let spendLimit: Int          // stored in cents to avoid float drift

    // MARK: Identifiable conformance

    /// `id` is the card token. Identifiable needs an `id`, but `cardToken`
    /// is the natural primary key from the backend, so we expose it as the id.
    var id: String { cardToken }

    // MARK: Coding keys
    //
    // Backend uses snake_case; Swift uses camelCase. We translate here so
    // the rest of the app stays idiomatic.
    enum CodingKeys: String, CodingKey {
        case cardToken  = "card_token"
        case pan        = "pan"
        case cvv        = "cvv"
        case expMonth   = "exp_month"
        case expYear    = "exp_year"
        case memo       = "memo"
        case spendLimit = "spend_limit"
    }

    // MARK: Convenience helpers

    /// Last 4 digits of the PAN, safe to render in the UI.
    var last4: String {
        String(pan.suffix(4))
    }

    /// `MM/YY` formatted expiry, matching the design system used by the dashboard.
    var expiry: String {
        String(format: "%02d/%02d", expMonth, expYear)
    }

    /// Spend limit as a dollars Double (for display only — do not store).
    var spendLimitDollars: Double {
        Double(spendLimit) / 100.0
    }
}

// MARK: - Networking

/// Errors thrown by `NetworkManager`.
enum NetworkError: Error, LocalizedError {
    case invalidURL
    case nonHTTPResponse
    case httpStatus(code: Int, body: String?)
    case decoding(Error)
    case transport(Error)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "The base URL is malformed."
        case .nonHTTPResponse:
            return "The server returned a non-HTTP response."
        case .httpStatus(let code, let body):
            if let body, !body.isEmpty {
                return "Server returned status \(code): \(body)"
            }
            return "Server returned status \(code)."
        case .decoding(let err):
            return "Failed to decode server response: \(err.localizedDescription)"
        case .transport(let err):
            return "Network transport failed: \(err.localizedDescription)"
        }
    }
}

/// Outgoing request body sent to `POST /cards`.
/// Kept as a separate struct so the encoder/decoder contracts are explicit
/// and easy to unit test.
private struct CreateCardRequest: Encodable {
    let childName: String
    let amount:    Int        // dollars (we convert to cents before sending)
    let category:  String

    enum CodingKeys: String, CodingKey {
        case childName = "child_name"
        case amount    = "amount_cents"
        case category  = "category"
    }
}

/// Async/await networking layer for AllowancePass.
///
/// `final class` is fine here because all mutable state is funnelled through
/// the `URLSession.shared` singleton, which is itself thread-safe. If you
/// later need to inject a custom session or add per-request auth tokens,
/// convert this to an `actor` and route everything through `await`.
final class NetworkManager {

    // MARK: Configuration

    /// Backend root. Override per build target (Staging, Prod) via
    /// `NetworkManager(baseURL: URL(string: "...")!)`.
    private let baseURL: URL

    private let session: URLSession

    private let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.keyEncodingStrategy = .convertToSnakeCase
        e.outputFormatting     = [.prettyPrinted, .sortedKeys]
        return e
    }()

    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        return d
    }()

    // MARK: Init

    init(baseURL: URL = URL(string: "https://mybackend.com")!,
         session: URLSession = .shared) {
        self.baseURL = baseURL
        self.session = session
    }

    // MARK: API

    /// Requests a brand-new virtual card for the given child.
    ///
    /// **Outgoing JSON payload (sent as the request body):**
    /// ```
    /// {
    ///     "child_name":  "Liam",
    ///     "amount_cents": 1500,
    ///     "category":     "Gaming Only"
    /// }
    /// ```
    /// Notes:
    /// - `amount` is converted from dollars → cents before being sent
    ///   so the backend never sees floating-point currency.
    /// - `category` is the merchant guardrail the parent selected in the
    ///   "Grant Allowance" sheet (e.g. `"Gaming Only"`, `"Fast Food Only"`).
    /// - All keys use snake_case to match the backend contract.
    ///
    /// **Incoming JSON (decoded into `AllowanceCard`):**
    /// ```
    /// {
    ///     "card_token":  "tok_3k29f8s2",
    ///     "pan":         "4242424242424242",
    ///     "cvv":         "123",
    ///     "exp_month":   9,
    ///     "exp_year":    27,
    ///     "memo":        "Liam — Weekly allowance",
    ///     "spend_limit": 1500
    /// }
    /// ```
    ///
    /// - Throws: `NetworkError` for URL, transport, HTTP-status, or
    ///           JSON-decoding failures.
    func requestNewCard(for childName: String,
                        amount: Int,
                        category: String) async throws -> AllowanceCard {

        // 1. Build the endpoint: https://mybackend.com/cards
        let components = URLComponents(
            url: baseURL.appendingPathComponent("cards"),
            resolvingAgainstBaseURL: false
        )
        guard let url = components?.url else {
            throw NetworkError.invalidURL
        }

        // 2. Encode the payload.
        let body = CreateCardRequest(
            childName: childName,
            amount:    amount * 100,   // dollars → cents
            category:  category
        )

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = try encoder.encode(body)

        // 3. Fire the request.
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw NetworkError.transport(error)
        }

        // 4. Guard the HTTP status code BEFORE attempting to decode —
        //    a 4xx/5xx body is almost certainly an error envelope, not an
        //    AllowanceCard, and would just produce a noisy decoding error.
        guard let http = response as? HTTPURLResponse else {
            throw NetworkError.nonHTTPResponse
        }
        guard (200..<300).contains(http.statusCode) else {
            let bodyString = String(data: data, encoding: .utf8)
            throw NetworkError.httpStatus(code: http.statusCode, body: bodyString)
        }

        // 5. Decode the response into AllowanceCard.
        do {
            return try decoder.decode(AllowanceCard.self, from: data)
        } catch {
            throw NetworkError.decoding(error)
        }
    }
}
