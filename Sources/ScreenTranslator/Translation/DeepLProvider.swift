import Foundation

/// DeepL API provider. Free-tier keys (ending in ":fx") use api-free.deepl.com;
/// paid keys use api.deepl.com. The key is read from the Keychain at call time —
/// it is never stored in a file.
struct DeepLProvider: TranslationProvider {

    private struct Response: Decodable {
        struct Translation: Decodable {
            let text: String
            let detected_source_language: String?
        }
        let translations: [Translation]
    }

    func translate(_ text: String,
                   sourceLanguage: String,
                   targetLanguage: String) async throws -> String {
        guard let apiKey = KeychainHelper.loadAPIKey(), !apiKey.isEmpty else {
            throw TranslationError.missingAPIKey
        }

        let host = apiKey.hasSuffix(":fx") ? "api-free.deepl.com" : "api.deepl.com"
        var request = URLRequest(url: URL(string: "https://\(host)/v2/translate")!)
        request.httpMethod = "POST"
        request.setValue("DeepL-Auth-Key \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/x-www-form-urlencoded; charset=utf-8",
                         forHTTPHeaderField: "Content-Type")

        var params = [
            "text=\(Self.formEncode(text))",
            "target_lang=\(Self.formEncode(targetLanguage))"
        ]
        if !sourceLanguage.isEmpty {
            params.append("source_lang=\(Self.formEncode(sourceLanguage))")
        }
        request.httpBody = params.joined(separator: "&").data(using: .utf8)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw TranslationError.invalidResponse
        }
        guard (200..<300).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? ""
            throw TranslationError.httpError(http.statusCode, body)
        }

        let decoded = try JSONDecoder().decode(Response.self, from: data)
        guard let first = decoded.translations.first else {
            throw TranslationError.invalidResponse
        }
        return first.text
    }

    private static func formEncode(_ value: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._*")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }
}
