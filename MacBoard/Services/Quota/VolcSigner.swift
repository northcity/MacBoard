import CryptoKit
import Foundation

enum VolcSigner {
    static func signedGET(
        host: String,
        path: String = "/",
        query: [(String, String)],
        service: String,
        region: String,
        accessKey: String,
        secretKey: String,
        date: Date = Date()
    ) throws -> URLRequest {
        let xDate = Self.timestamp(date)
        let shortDate = String(xDate.prefix(8))
        let queryString = APIHelpers.sortedQuery(query)
        let payloadHash = Self.sha256Hex(Data())

        let canonicalHeaders = "host:\(host)\nx-date:\(xDate)\n"
        let signedHeaders = "host;x-date"
        let canonicalRequest = [
            "GET",
            path,
            queryString,
            canonicalHeaders,
            signedHeaders,
            payloadHash
        ].joined(separator: "\n")

        let scope = "\(shortDate)/\(region)/\(service)/request"
        let stringToSign = [
            "HMAC-SHA256",
            xDate,
            scope,
            Self.sha256Hex(Data(canonicalRequest.utf8))
        ].joined(separator: "\n")

        let signingKey = deriveKey(secretKey: secretKey, date: shortDate, region: region, service: service)
        let signature = Self.hmacHex(key: signingKey, string: stringToSign)

        guard var components = URLComponents(string: "https://\(host)\(path)") else {
            throw QuotaAPIError(message: "无效的火山引擎接口地址")
        }
        components.percentEncodedQuery = queryString
        guard let url = components.url else {
            throw QuotaAPIError(message: "无效的火山引擎请求")
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue(xDate, forHTTPHeaderField: "X-Date")
        request.setValue(
            "HMAC-SHA256 Credential=\(accessKey)/\(scope), SignedHeaders=\(signedHeaders), Signature=\(signature)",
            forHTTPHeaderField: "Authorization"
        )
        return request
    }

    private static func timestamp(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyyMMdd'T'HHmmss'Z'"
        return formatter.string(from: date)
    }

    private static func deriveKey(secretKey: String, date: String, region: String, service: String) -> Data {
        let kDate = hmac(key: Data(secretKey.utf8), string: date)
        let kRegion = hmac(key: kDate, string: region)
        let kService = hmac(key: kRegion, string: service)
        return hmac(key: kService, string: "request")
    }

    private static func hmac(key: Data, string: String) -> Data {
        let signature = HMAC<SHA256>.authenticationCode(for: Data(string.utf8), using: SymmetricKey(data: key))
        return Data(signature)
    }

    private static func hmacHex(key: Data, string: String) -> String {
        hmac(key: key, string: string).map { String(format: "%02x", $0) }.joined()
    }

    private static func sha256Hex(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}
