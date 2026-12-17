import Foundation

enum StartupPolicy {
    // A version-independent migration. Never re-register after the user changes
    // the login item in Ada or in System Settings.
    static let evaluated = "login.initialSetupCompleted"
    static func shouldRegister(_ store:UserDefaults,enabled:Bool,approval:Bool)->Bool {
        guard !store.bool(forKey:evaluated) else{return false}
        store.set(true,forKey:evaluated)
        return !enabled && !approval
    }
}
