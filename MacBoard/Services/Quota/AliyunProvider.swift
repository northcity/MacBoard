import Foundation

struct AliyunProvider: QuotaProvider {
    let kind: ProviderKind = .aliyun

    func fetch(credentials: Credentials) async throws -> QuotaSnapshot {
        guard
            !credentials.aliyunAccessKey.isEmpty,
            !credentials.aliyunSecretKey.isEmpty
        else {
            throw QuotaAPIError(message: "尚未填写阿里云 AccessKey / SecretKey")
        }

        let request = try AliyunSigner.signedGET(
            action: "QueryAccountBalance",
            version: "2017-12-14",
            accessKey: credentials.aliyunAccessKey,
            secretKey: credentials.aliyunSecretKey
        )

        let (data, http) = try await APIHelpers.send(request)

        guard
            let object = try? JSONSerialization.jsonObject(with: data),
            let root = object as? [String: Any]
        else {
            let message = APIHelpers.extractError(from: data) ?? "HTTP \(http.statusCode)"
            throw QuotaAPIError(message: message)
        }

        if let success = root["Success"] as? Bool, success == false {
            let message = APIHelpers.string(root["Message"]) ?? "阿里云接口返回失败"
            throw QuotaAPIError(message: message)
        }

        guard http.statusCode == 200 else {
            if http.statusCode == 401 || http.statusCode == 403 {
                throw QuotaAPIError(message: "凭据无效或缺少 BSS 余额查询权限。")
            }
            let message = APIHelpers.extractError(from: data) ?? "HTTP \(http.statusCode)"
            throw QuotaAPIError(message: message)
        }

        guard let dataObject = root["Data"] as? [String: Any] else {
            throw QuotaAPIError(message: "响应中没有 Data 字段。")
        }

        guard let available = APIHelpers.double(dataObject["AvailableAmount"]) else {
            throw QuotaAPIError(message: "响应中没有可用额度字段。")
        }

        let currency = APIHelpers.string(dataObject["Currency"]) ?? "CNY"
        let symbol = APIHelpers.currencySymbol(currency)
        let cash = APIHelpers.double(dataObject["AvailableCashAmount"])
        let credit = APIHelpers.double(dataObject["CreditAmount"])
        let mybank = APIHelpers.double(dataObject["MybankCreditAmount"])

        var details: [QuotaDetail] = []
        if let cash {
            details.append(QuotaDetail(label: "现金余额", value: APIHelpers.money(cash, symbol: symbol)))
        }
        if let credit {
            details.append(QuotaDetail(label: "信控额度", value: APIHelpers.money(credit, symbol: symbol)))
        }
        if let mybank, mybank > 0 {
            details.append(QuotaDetail(label: "网商信用额度", value: APIHelpers.money(mybank, symbol: symbol)))
        }
        details.append(QuotaDetail(label: "币种", value: currency))

        return QuotaSnapshot(
            kind: .aliyun,
            headline: APIHelpers.money(available, symbol: symbol),
            headlineLabel: "账户可用额度",
            details: details,
            note: "百炼按量调用从阿里云账户余额扣减",
            fetchedAt: Date(),
            availableAmount: available,
            currencyCode: currency
        )
    }
}
