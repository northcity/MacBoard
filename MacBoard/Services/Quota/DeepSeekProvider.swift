import Foundation

struct DeepSeekProvider: QuotaProvider {
    let kind: ProviderKind = .deepseek

    func fetch(credentials: Credentials) async throws -> QuotaSnapshot {
        guard !credentials.deepSeekAPIKey.isEmpty else {
            throw QuotaAPIError(message: "尚未填写 DeepSeek API Key")
        }

        var request = URLRequest(url: URL(string: "https://api.deepseek.com/user/balance")!)
        request.httpMethod = "GET"
        request.setValue("Bearer \(credentials.deepSeekAPIKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, http) = try await APIHelpers.send(request)

        guard http.statusCode == 200 else {
            if http.statusCode == 401 {
                throw QuotaAPIError(message: "API Key 无效或已过期，请重新生成。")
            }
            if http.statusCode == 403 {
                throw QuotaAPIError(message: "该 API Key 没有余额查询权限。")
            }
            let message = APIHelpers.extractError(from: data) ?? "HTTP \(http.statusCode)"
            throw QuotaAPIError(message: message)
        }

        guard
            let object = try? JSONSerialization.jsonObject(with: data),
            let dictionary = object as? [String: Any]
        else {
            throw QuotaAPIError(message: "无法解析 DeepSeek 返回的数据。")
        }

        let available = dictionary["is_available"] as? Bool ?? false
        let infos = dictionary["balance_infos"] as? [[String: Any]] ?? []

        guard let info = infos.first(where: { ($0["currency"] as? String) == "CNY" }) ?? infos.first else {
            throw QuotaAPIError(message: "该账号暂未返回余额信息。")
        }

        let currency = info["currency"] as? String ?? "CNY"
        let symbol = APIHelpers.currencySymbol(currency)
        let total = APIHelpers.double(info["total_balance"]) ?? 0
        let granted = APIHelpers.double(info["granted_balance"]) ?? 0
        let topped = APIHelpers.double(info["topped_up_balance"]) ?? 0

        var details = [
            QuotaDetail(label: "赠送余额", value: APIHelpers.money(granted, symbol: symbol)),
            QuotaDetail(label: "充值余额", value: APIHelpers.money(topped, symbol: symbol))
        ]

        if infos.count > 1 {
            for extra in infos.dropFirst() {
                let code = extra["currency"] as? String ?? "CNY"
                let amount = APIHelpers.double(extra["total_balance"]) ?? 0
                details.append(
                    QuotaDetail(
                        label: "\(code) 余额",
                        value: APIHelpers.money(amount, symbol: APIHelpers.currencySymbol(code))
                    )
                )
            }
        }

        return QuotaSnapshot(
            kind: .deepseek,
            headline: APIHelpers.money(total, symbol: symbol),
            headlineLabel: "账户总余额",
            details: details,
            note: available ? "账户可正常调用" : "账户当前不可用",
            fetchedAt: Date(),
            availableAmount: total,
            currencyCode: currency
        )
    }
}
