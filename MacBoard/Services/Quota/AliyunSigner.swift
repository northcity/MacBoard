import CryptoKit
import Foundation

enum AliyunSigner {
    static func signedGET(
        host: String = "business.aliyuncs.com",
        action: String,
        version: String,
        region: String = "cn-hangzhou",
        accessKey: String,
        secretKey: String,
        date: Date = Date()
    ) throws -> URLRequest {
        let timestamp = Self.timestamp(date)
        let nonce = UUID().uuidString

        var parameters: [(String, String)] = [
            ("AccessKeyId", accessKey),
            ("Action", action),
            ("Format", "JSON"),
            ("RegionId", region),
            ("SignatureMethod", "HMAC-SHA1"),
            ("SignatureNonce", nonce),
            ("SignatureVersion", "1.0"),
            ("Timestamp", timestamp),
            ("Version", version)
        ]
        parameters.sort { $0.0 < $1.0 }

        let canonicalized = parameters
            .map { "\(APIHelpers.percentEncode($0.0))=\(APIHelpers.percentEncode($0.1))" }
            .joined(separator: "&")

        let stringToSign = [
            "GET",
            APIHelpers.percentEncode("/"),
            APIHelpers.percentEncode(canonicalized)
        ].joined(separator: "&")

        let key = SymmetricKey(data: Data("\(secretKey)&".utf8))
        let signatureData = HMAC<Insecure.SHA1>.authenticationCode(
            for: Data(stringToSign.utf8),
            using: key
        )
        let signature = Data(signatureData).base64EncodedString()

        guard var components = URLComponents(string: "https://\(host)/") else {
            throw QuotaAPIError(message: "无效的阿里云接口地址")
        }
        components.percentEncodedQuery = canonicalized + "&Signature=" + APIHelpers.percentEncode(signature)
        guard let url = components.url else {
            throw QuotaAPIError(message: "无效的阿里云请求")
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return request
    }

    private static func timestamp(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss'Z'"
        return formatter.string(from: date)
    }
}
