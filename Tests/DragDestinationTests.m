#import <Cocoa/Cocoa.h>
#import "../Views.h"
static NSString *AL(NSString *key){return key;}
#import "../DropPanel.h"
#import <assert.h>
@interface TestDrag:NSObject
@property(strong) NSPasteboard *draggingPasteboard;
@property NSPoint draggingLocation;
@property NSDragOperation draggingSourceOperationMask;
@end
@implementation TestDrag
@end
int main(void){
 @autoreleasepool {
    [NSApplication sharedApplication];
    NSPanel *panel=[[NSPanel alloc] initWithContentRect:NSMakeRect(10,10,684,424) styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
    AdaDropCard *v=[[AdaDropCard alloc]initWithFrame:panel.contentView.bounds];
    panel.contentView=v;
    [v registerForDraggedTypes:DropSurface.dragTypes];
    assert([v.registeredDraggedTypes containsObject:NSPasteboardTypeFileURL]);
    TestDrag *drag=[TestDrag new];
    drag.draggingPasteboard=[NSPasteboard pasteboardWithUniqueName];
    NSURL *file=[NSURL fileURLWithPath:@"/System/Library"];
    [drag.draggingPasteboard writeObjects:@[file]];
    drag.draggingSourceOperationMask=NSDragOperationCopy;
    __block BOOL air=NO;
    __block NSUInteger delivered=0;
    v.highlight=^(BOOL target){air=target;};v.begin=^BOOL{return YES;};v.finish=^{};
    v.receive=^(NSArray *urls,BOOL target,BOOL failed){
        assert(!failed && urls.count==1 && [urls.firstObject isFileURL]);air=target;delivered++;
    };
    assert([v hitTest:NSMakePoint(80,80)]==nil);
    v.armed=YES;
    assert([v hitTest:NSMakePoint(80,80)]==v);
    id<NSDraggingInfo> info=(id)drag;
    for(int n=0;n<2;n++){
        drag.draggingLocation=NSMakePoint(340,399);
        assert([v draggingEntered:info]==NSDragOperationCopy);
        drag.draggingLocation=NSMakePoint(530,132);
        assert([v draggingUpdated:info]==NSDragOperationCopy && air);
        if(n==0)drag.draggingLocation=NSMakePoint(150,130);
        assert([v prepareForDragOperation:info] && [v performDragOperation:info]);
        assert(delivered==n+1 && air==(n==1));
    }
    [v draggingExited:info];
    assert(!v.trackingDrop && delivered==2);
    [drag.draggingPasteboard clearContents];
    [drag.draggingPasteboard setPropertyList:@[@"/System/Library"] forType:@"NSFilenamesPboardType"];
    assert([v draggingEntered:info]==NSDragOperationCopy);
    assert([v performDragOperation:info] && delivered==3);
    [drag.draggingPasteboard clearContents];
    [drag.draggingPasteboard setString:@"plain text" forType:NSPasteboardTypeString];
    assert(![v prepareForDragOperation:info]);
    [drag.draggingPasteboard clearContents];[drag.draggingPasteboard writeObjects:@[file]];
    drag.draggingSourceOperationMask=NSDragOperationMove;
    assert(![v prepareForDragOperation:info]);
    draggingOut=YES;
    assert([v hitTest:NSMakePoint(80,80)]==nil);
    [drag.draggingPasteboard releaseGlobally];
 }
 return 0;
}
