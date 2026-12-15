import Foundation

struct VolcengineProvider: QuotaProvider {
    let kind: ProviderKind = .volcengine

    func fetch(credentials: Credentials) async throws -> QuotaSnapshot {
        guard
            !credentials.volcAccessKey.isEmpty,
            !credentials.volcSecretKey.isEmpty
        else {
            throw QuotaAPIError(message: "尚未填写火山引擎 AccessKey / SecretKey")
        }

        let request = try VolcSigner.signedGET(
            host: "billing.volcengineapi.com",
            query: [
                ("Action", "QueryBalanceAcct"),
                ("Version", "2022-01-01")
            ],
            service: "billing",
            region: "cn-beijing",
            accessKey: credentials.volcAccessKey,
            secretKey: credentials.volcSecretKey
        )

        let (data, http) = try await APIHelpers.send(request)

        guard http.statusCode == 200 else {
            if http.statusCode == 401 || http.statusCode == 403 {
                throw QuotaAPIError(message: "凭据无效或缺少费用中心查询权限。")
            }
            let message = APIHelpers.extractError(from: data) ?? "HTTP \(http.statusCode)"
            throw QuotaAPIError(message: message)
        }

        guard
            let object = try? JSONSerialization.jsonObject(with: data),
            let root = object as? [String: Any]
        else {
            throw QuotaAPIError(message: "无法解析火山引擎返回的数据。")
        }

        if
            let metadata = root["ResponseMetadata"] as? [String: Any],
            let error = metadata["Error"] as? [String: Any],
            let message = error["Message"] as? String
        {
            throw QuotaAPIError(message: message)
        }

        let result = (root["Result"] as? [String: Any]) ?? root

        guard
            let available = APIHelpers.double(result["AvailableBalance"])
                ?? APIHelpers.double(result["availableBalance"])
        else {
            throw QuotaAPIError(message: "响应中没有余额字段，请确认已开通费用中心 API。")
        }

        let cash = APIHelpers.double(result["CashBalance"]) ?? APIHelpers.double(result["cashBalance"])
        let credit = APIHelpers.double(result["CreditLimit"]) ?? APIHelpers.double(result["creditLimit"])
        let arrears = APIHelpers.double(result["ArrearsBalance"]) ?? APIHelpers.double(result["arrearsBalance"])

        var details: [QuotaDetail] = []
        if let cash {
            details.append(QuotaDetail(label: "现金余额", value: APIHelpers.money(cash, symbol: "¥")))
        }
        if let credit {
            details.append(QuotaDetail(label: "信控额度", value: APIHelpers.money(credit, symbol: "¥")))
        }
        if let arrears {
            details.append(QuotaDetail(label: "欠费金额", value: APIHelpers.money(arrears, symbol: "¥")))
        }
        details.append(QuotaDetail(label: "查询账号", value: "费用中心 · 资金账户"))

        return QuotaSnapshot(
            kind: .volcengine,
            headline: APIHelpers.money(available, symbol: "¥"),
            headlineLabel: "账户可用余额",
            details: details,
            note: (arrears ?? 0) > 0 ? "存在欠费，请及时充值" : "可用余额含现金与信控额度",
            fetchedAt: Date(),
            availableAmount: available,
            currencyCode: "CNY"
        )
    }
}
