import AppKit
import ServiceManagement
import CoreServices

/// Always show the system's current registration, including changes in System Settings.
final class LoginItem: ObservableObject {
    @Published private(set) var enabled = false
    @Published private(set) var needsApproval = false
    @Published private(set) var error = ""
    var onChange: () -> Void = {}

    func refresh() {
        let next: (Bool,Bool)
        if #available(macOS 13.0, *) {
            let status = SMAppService.mainApp.status
            next=(status == .enabled,status == .requiresApproval)
        } else {
            next=(legacy(nil) == true,false)
        }
        guard next != (enabled, needsApproval) else{return}
        if enabled != next.0 {enabled=next.0}
        if needsApproval != next.1 {needsApproval=next.1}
        onChange()
    }

    func configureAtLaunch(){
        refresh()
        #if !APP_STORE
        guard StartupPolicy.shouldRegister(.standard,enabled:enabled,approval:needsApproval) else{return}
        set(true,interactive:false)
        #endif
    }

    func set(_ desired: Bool,interactive:Bool=true) {
        UserDefaults.standard.set(true,forKey:StartupPolicy.evaluated)
        error = ""
        defer { refresh(); onChange() }
        if #available(macOS 13.0, *) {
            do {
                let service = SMAppService.mainApp
                if desired {
                    if service.status == .notRegistered || service.status == .notFound { try service.register() }
                    if interactive && service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
                } else if service.status == .enabled || service.status == .requiresApproval {
                    try service.unregister()
                }
            } catch {
                if SMAppService.mainApp.status == .requiresApproval {
                    if interactive {SMAppService.openSystemSettingsLoginItems()}
                } else {
                    self.error = L("Giriş öğesi değiştirilemedi. Ada’yı Uygulamalar klasöründen açmayı dene.")
                }
            }
        } else if legacy(desired) != desired {
            error = L("Giriş öğesi değiştirilemedi. Kullanıcılar ve Gruplar ayarlarını kontrol et.")
        }
    }

    // Monterey has no SMAppService. Touch only the login item for this exact app URL.
    @available(macOS, introduced: 12, obsoleted: 13)
    private func legacy(_ requested: Bool?) -> Bool? {
        guard let list = LSSharedFileListCreate(nil, kLSSharedFileListSessionLoginItems.takeUnretainedValue(), nil)?.takeRetainedValue(),
              let snapshot = LSSharedFileListCopySnapshot(list, nil)?.takeRetainedValue() as? [LSSharedFileListItem] else { return nil }
        let app = Bundle.main.bundleURL.standardizedFileURL
        let matches = snapshot.filter { item in
            guard let url = LSSharedFileListItemCopyResolvedURL(item, 3, nil)?.takeRetainedValue() else { return false }
            return (url as URL).standardizedFileURL == app
        }
        guard let requested = requested else { return !matches.isEmpty }
        if requested && matches.isEmpty {
            guard let _ = LSSharedFileListInsertItemURL(list, kLSSharedFileListItemLast.takeUnretainedValue(), nil, nil, app as CFURL, nil, nil) else {return nil}
        } else if !requested {
            for item in matches where LSSharedFileListItemRemove(list, item) != noErr { return nil }
        }
        return requested
    }
}
