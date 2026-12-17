import Foundation
@main enum StartupTests {
    static func main(){
        for (enabled,pending) in [(false,false),(true,false),(false,true)] {
            let suite="AdaLoginTest."+UUID().uuidString
            let first=UserDefaults(suiteName:suite)!
            defer{first.removePersistentDomain(forName:suite)}
            let register=StartupPolicy.shouldRegister(first,enabled:enabled,approval:pending)
            assert(register == (!enabled && !pending))
            let next=UserDefaults(suiteName:suite)!
            // A later .notRegistered may result from a manual opt-out.
            assert(!StartupPolicy.shouldRegister(next,enabled:false,approval:false))
            assert(!StartupPolicy.shouldRegister(next,enabled:true,approval:false))
        }
        print("First launch, pending approval, existing login item and subsequent opt-out passed")
    }
}
