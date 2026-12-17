// One unmanaged space for Ada only. AppKit remains the fallback. SkyLight
// mutation calls have no dependable return value. Read back membership instead.
#import <dlfcn.h>
#import "SpacePolicy.h"
typedef struct {
    int32_t (*connection)(void);
    uint64_t (*create)(int32_t,int32_t,CFDictionaryRef);
    void (*level)(int32_t,uint64_t,int32_t);
    void (*show)(int32_t,CFArrayRef);
    void (*hide)(int32_t,CFArrayRef);
    void (*add)(int32_t,CFArrayRef,CFArrayRef);
    void (*remove)(int32_t,CFArrayRef,CFArrayRef);
    CFArrayRef (*spaces)(int32_t,uint32_t,CFArrayRef);
    void (*destroy)(int32_t,uint64_t);
} AdaSpaceAPI;

static AdaSpaceAPI api;
static uint64_t overlayID;
static int32_t ownerConnection;
static int32_t startupStatus;
static unsigned int suspended;
static BOOL overlayStarted;

static void displayOverlay(void) {
    if(!overlayID)return;
    CFArrayRef space=(__bridge CFArrayRef)@[@(overlayID)];
    if(suspended) {
        api.hide(ownerConnection,space);
        api.level(ownerConnection,overlayID,0);
    } else {
        api.level(ownerConnection,overlayID,400);
        api.show(ownerConnection,space);
    }
}

static void observePrivacy(NSNotificationCenter *center, NSString *off, NSString *on, unsigned int bit) {
    [center addObserverForName:off object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n){
        suspended|=bit;
        displayOverlay();
    }];
    [center addObserverForName:on object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n){
        suspended&=~bit;
        displayOverlay();
        if(!suspended) AdaCommand("recheck","");
    }];
}

static void startOverlay(void) {
    if(overlayStarted)return;
    overlayStarted=YES;
    if([NSUserDefaults.standardUserDefaults boolForKey:@"standardSpaces"] ||
       (NSEvent.modifierFlags & NSEventModifierFlagOption))return;
    startupStatus=-1;
    void *sky=dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight",RTLD_LAZY|RTLD_LOCAL);
    if(!sky)return;
    #define RESOLVE(field,suffix) api.field=dlsym(sky,"SLS" suffix) ?: dlsym(RTLD_DEFAULT,"CGS" suffix)
    RESOLVE(connection,"MainConnectionID");
    RESOLVE(create,"SpaceCreate");
    RESOLVE(level,"SpaceSetAbsoluteLevel");
    RESOLVE(show,"ShowSpaces");
    RESOLVE(hide,"HideSpaces");
    RESOLVE(add,"AddWindowsToSpaces");
    RESOLVE(remove,"RemoveWindowsFromSpaces");
    RESOLVE(spaces,"CopySpacesForWindows");
    RESOLVE(destroy,"SpaceDestroy");
    #undef RESOLVE
    if(!api.connection || !api.create || !api.level || !api.show || !api.hide ||
       !api.add || !api.remove || !api.destroy || !api.spaces)return;
    startupStatus=-2;
    ownerConnection=api.connection();
    if(!ownerConnection)return;
    overlayID=api.create(ownerConnection,1,NULL);
    if(!overlayID)return;
    NSNotificationCenter *dist=NSDistributedNotificationCenter.defaultCenter;
    observePrivacy(dist,@"com.apple.screenIsLocked",@"com.apple.screenIsUnlocked",1);
    observePrivacy(dist,@"com.apple.screensaver.didstart",@"com.apple.screensaver.didstop",2);
    observePrivacy(NSWorkspace.sharedWorkspace.notificationCenter,
        NSWorkspaceSessionDidResignActiveNotification,NSWorkspaceSessionDidBecomeActiveNotification,4);
    NSDictionary *session=CFBridgingRelease(CGSessionCopyCurrentDictionary());
    if([session[@"CGSSessionScreenIsLocked"] boolValue])suspended|=1;
    displayOverlay();
    [NSNotificationCenter.defaultCenter addObserverForName:NSApplicationWillTerminateNotification
        object:nil queue:nil usingBlock:^(NSNotification *n){
            if(overlayID) {
                api.hide(ownerConnection,(__bridge CFArrayRef)@[@(overlayID)]);
                api.destroy(ownerConnection,overlayID);
                overlayID=0;
            }
        }];
}

static NSArray *readSpaces(CFArrayRef windows, uint32_t mask) {
    return CFBridgingRelease(api.spaces(ownerConnection,mask,windows));
}

int32_t AdaPin(void *object) {
    NSPanel *window=(__bridge NSPanel *)object;
    if(!window.isVisible || window.windowNumber<=0)return 0;
    startOverlay();
    if(!overlayID)return startupStatus;
    if(suspended)return -5;
    NSWindowCollectionBehavior standard=window.collectionBehavior|NSWindowCollectionBehaviorCanJoinAllSpaces;
    NSWindowCollectionBehavior isolated=standard & ~NSWindowCollectionBehaviorCanJoinAllSpaces;
    if(@available(macOS 13.0,*)){
        standard|=NSWindowCollectionBehaviorCanJoinAllApplications;
        isolated&=~NSWindowCollectionBehaviorCanJoinAllApplications;
    }
    if(window.collectionBehavior!=isolated)window.collectionBehavior=isolated;
    NSArray *windows=@[@((CGWindowID)window.windowNumber)];
    CFArrayRef ids=(__bridge CFArrayRef)windows;
    NSNumber *target=@(overlayID);
    NSArray *all=readSpaces(ids,AdaAllSpaces);
    if(![all containsObject:target]){
        api.add(ownerConnection,ids,(__bridge CFArrayRef)@[target]);
        all=readSpaces(ids,AdaAllSpaces);
    }
    // Never remove a window's original membership on a failed or ambiguous add.
    if(![all containsObject:target]){
        window.collectionBehavior=standard;
        return -3;
    }
    NSMutableArray *managed=[readSpaces(ids,AdaManagedSpaces) mutableCopy];
    [managed removeObject:target];
    if(managed.count){
        api.remove(ownerConnection,ids,(__bridge CFArrayRef)managed);
        all=readSpaces(ids,AdaAllSpaces);
        managed=[readSpaces(ids,AdaManagedSpaces) mutableCopy];
        [managed removeObject:target];
    }
    return AdaMembership([all containsObject:target],managed!=nil,managed.count);
}
