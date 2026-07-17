import Foundation

enum TranslationError: Error, LocalizedError {
    case missingAPIKey
    case httpError(Int, String)
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "No API key set. Add one in Settings."
        case .httpError(let code, let body):
            return "Translation API error \(code): \(body)"
        case .invalidResponse:
            return "Unexpected response from translation API."
        }
    }
}

protocol TranslationProvider {
    /// - Parameters:
    ///   - sourceLanguage: provider language code, e.g. "JA"; empty = let API detect.
    ///   - targetLanguage: provider language code, e.g. "EN".
    func translate(_ text: String,
                   sourceLanguage: String,
                   targetLanguage: String) async throws -> String
}

/// Wraps a provider with an in-memory cache so reselecting the same text
/// doesn't trigger a redundant API call.
final class TranslationService {
    private var provider: TranslationProvider
    private var cache: [String: String] = [:]

    init(provider: TranslationProvider) {
        self.provider = provider
    }

    func translate(_ text: String,
                   sourceLanguage: String,
                   targetLanguage: String) async throws -> String {
        let key = "\(sourceLanguage)|\(targetLanguage)|\(text)"
        if let cached = cache[key] {
            return cached
        }
        let result = try await provider.translate(text,
                                                  sourceLanguage: sourceLanguage,
                                                  targetLanguage: targetLanguage)
        cache[key] = result
        return result
    }
}
