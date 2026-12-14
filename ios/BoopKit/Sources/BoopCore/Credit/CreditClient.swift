import Foundation
import HTTPTypes

/// mezo-r36n9.458: `GET /api/credit/me` and `POST /api/credit/extras`, over the shared JSON caller.
public struct CreditClient: Sendable {
    let raw: RawJSONClient

    public init(raw: RawJSONClient) { self.raw = raw }

    public func overview() async throws(CreditError) -> CreditOverview {
        try await call(.get, "/api/credit/me", operationID: "getCreditOverview", body: nil)
    }

    /// mezo-r36n9.480: today's planned-day items, yesterday's earning and the week (Keretem's day card).
    public func day() async throws(CreditError) -> CreditDay {
        try await call(.get, "/api/credit/day", operationID: "getCreditDay", body: nil)
    }

    /// Buys one background extra (a council evening, a night search) for `date` (yyyy-MM-dd).
    public func buyExtra(_ feature: String, date: String) async throws(CreditError) -> CreditOverview {
        struct Body: Encodable { let feature: String; let date: String }
        let data: Data
        do { data = try PlanJSON.encoder.encode(Body(feature: feature, date: date)) } catch { throw .fetch(.server) }
        return try await call(.post, "/api/credit/extras", operationID: "buyCreditExtra", body: data)
    }

    /// Hands one StoreKit-verified transaction to the server (it verifies again and applies it once).
    public func postAppleTransaction(_ jws: String) async throws(CreditError) -> CreditOverview {
        struct Body: Encodable { let signedTransaction: String }
        let data: Data
        do { data = try PlanJSON.encoder.encode(Body(signedTransaction: jws)) } catch { throw .fetch(.server) }
        return try await call(.post, "/api/credit/apple/transactions", operationID: "postAppleTransaction", body: data)
    }

    private func call<T: Decodable>(_ method: HTTPRequestMethod, _ path: String, operationID: String,
                                    body: Data?) async throws(CreditError) -> T {
        let answer: (status: Int, body: Data)
        do {
            answer = try await raw.sendStatus(method.http, path, operationID: operationID, body: body)
        } catch {
            throw .fetch(error)
        }
        switch answer.status {
        case 200..<300:
            do { return try PlanJSON.decoder.decode(T.self, from: answer.body) } catch { throw .fetch(.server) }
        case 402:
            do { throw CreditError.denied(try PlanJSON.decoder.decode(CreditDenial.self, from: answer.body)) }
            catch let e as CreditError { throw e } catch { throw .fetch(.server) }
        case 401: throw .fetch(.unauthorized)
        case 404: throw .fetch(.notFound)
        case 400: throw .fetch(.rejected(RawJSONClient.messageCode(answer.body)))
        default: throw .fetch(.server)
        }
    }
}

/// The two methods the credit client uses, so the call sites read without HTTPTypes.
enum HTTPRequestMethod {
    case get, post
}

extension HTTPRequestMethod {
    var http: HTTPRequest.Method { self == .get ? .get : .post }
}
