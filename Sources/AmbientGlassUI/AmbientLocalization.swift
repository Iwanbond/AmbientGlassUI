import Foundation

/// Internal localization helper backed strictly by `Bundle.module`.
enum AmbientStrings {
    @TaskLocal static var localeOverride: Locale?

    static func localized(_ key: String) -> String {
        if let override = localeOverride,
           let lang = override.language.languageCode?.identifier,
           let path = Bundle.module.path(forResource: lang, ofType: "lproj"),
           let bundle = Bundle(path: path) {
            return bundle.localizedString(forKey: key, value: key, table: nil)
        }
        return Bundle.module.localizedString(forKey: key, value: key, table: nil)
    }
}
