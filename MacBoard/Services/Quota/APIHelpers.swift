import Foundation

enum APIHelpers {
    static func percentEncode(_ value: String) -> String {
        let allowed = CharacterSet(
            charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.~"
        )
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }

    static func sortedQuery(_ items: [(String, String)]) -> String {
        items
            .sorted { $0.0 < $1.0 }
            .map { "\(percentEncode($0.0))=\(percentEncode($0.1))" }
            .joined(separator: "&")
    }

    static func send(_ request: URLRequest, timeout: TimeInterval = 20) async throws -> (Data, HTTPURLResponse) {
        var request = request
        request.timeoutInterval = timeout
        request.setValue("MacBoard/1.0", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw QuotaAPIError(message: "服务器返回了无法识别的响应")
            }
            return (data, http)
        } catch let error as URLError {
            throw QuotaAPIError(message: Self.message(for: error))
        }
    }

    static func message(for error: URLError) -> String {
        switch error.code {
        case .timedOut:
            return "请求超时。请检查网络，或在系统设置中确认代理可用。"
        case .cannotFindHost, .dnsLookupFailed:
            return "无法解析服务器地址，请检查 DNS 或代理设置。"
        case .cannotConnectToHost, .networkConnectionLost:
            return "无法连接服务器，请检查网络或代理。"
        case .notConnectedToInternet:
            return "当前没有网络连接。"
        case .secureConnectionFailed, .serverCertificateUntrusted:
            return "HTTPS 连接失败，请检查代理证书。"
        case .cancelled:
            return "请求已取消。"
        default:
            return "网络错误：\(error.localizedDescription)"
        }
    }

    static func string(_ value: Any?) -> String? {
        if let value = value as? String { return value }
        if let value = value as? NSNumber { return value.stringValue }
        return nil
    }

    static func double(_ value: Any?) -> Double? {
        if let value = value as? NSNumber { return value.doubleValue }
        if let value = value as? String { return Double(value) }
        return nil
    }

    static func currencySymbol(_ code: String?) -> String {
        switch code?.uppercased() {
        case "USD": return "$"
        case "JPY": return "¥"
        default: return "¥"
        }
    }

    static func money(_ value: Double, symbol: String) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        let number = formatter.string(from: NSNumber(value: value)) ?? String(format: "%.2f", value)
        return "\(symbol) \(number)"
    }

    static func extractError(from data: Data, keys: [String] = ["Message", "message", "Error", "error"]) -> String? {
        guard
            let object = try? JSONSerialization.jsonObject(with: data),
            let dictionary = object as? [String: Any]
        else { return nil }

        for key in keys {
            if let message = dictionary[key] as? String, !message.isEmpty {
                return message
            }
            if
                let nested = dictionary[key] as? [String: Any],
                let message = (nested["Message"] ?? nested["message"]) as? String,
                !message.isEmpty
            {
                return message
            }
        }

        if
            let metadata = dictionary["ResponseMetadata"] as? [String: Any],
            let error = metadata["Error"] as? [String: Any],
            let message = error["Message"] as? String
        {
            return message
        }
        return nil
    }
}
