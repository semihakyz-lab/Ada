#import <AVFoundation/AVFoundation.h>
#import <Vision/Vision.h>
#import <EventKit/EventKit.h>
#import <QuartzCore/QuartzCore.h>
#import <AudioToolbox/AudioToolbox.h>

static BOOL draggingOut=NO;
@interface FileHandleView:NSView<NSDraggingSource>
@property(nonatomic,strong) NSURL *url;
@end
@implementation FileHandleView
- (BOOL)acceptsFirstMouse:(NSEvent *)e{return YES;}
- (void)mouseDown:(NSEvent *)event{
    if(!self.url)return;
    NSDraggingItem *item=[[NSDraggingItem alloc]initWithPasteboardWriter:self.url];
    NSImage *icon=self.url.fileURL?[NSWorkspace.sharedWorkspace iconForFile:self.url.path]:[NSImage imageNamed:NSImageNameNetwork];
    NSPoint p=[self convertPoint:event.locationInWindow fromView:nil];
    [item setDraggingFrame:NSMakeRect(p.x-20,p.y-20,40,40) contents:icon];
    draggingOut=YES;
    [self beginDraggingSessionWithItems:@[item] event:event source:self];
}
- (void)draggingSession:(NSDraggingSession *)s endedAtPoint:(NSPoint)pt operation:(NSDragOperation)op{draggingOut=NO;}
- (NSDragOperation)draggingSession:(NSDraggingSession *)s sourceOperationMaskForDraggingContext:(NSDraggingContext)c{return NSDragOperationCopy;}
@end
#include "DropZone.h"
@interface DropSurface:NSView<NSDraggingDestination>
@property(copy) void (^receive)(NSArray *,BOOL,BOOL);
@property(copy) void (^highlight)(BOOL);
@property(strong) NSURL *destination;
@property BOOL air,armed,trackingDrop;
+ (NSArray *)dragTypes;
@property(copy) BOOL (^begin)(void);
@property(copy) void (^finish)(void);
+ (BOOL)accepts:(NSPasteboard *)pb;
@end
@implementation DropSurface
+ (NSArray *)dragTypes {
    return [NSFilePromiseReceiver.readableDraggedTypes arrayByAddingObjectsFromArray:@[NSPasteboardTypeFileURL,NSPasteboardTypeURL,@"NSFilenamesPboardType"]];
}
+ (BOOL)accepts:(NSPasteboard *)pb {
    if([pb availableTypeFromArray:[self dragTypes]])return YES;
    return [pb canReadObjectForClasses:@[NSURL.class,NSFilePromiseReceiver.class] options:@{}];
}
- (NSView *)hitTest:(NSPoint)p {
    if(draggingOut || !NSPointInRect(p,self.frame))return nil;
    if(self.armed || self.trackingDrop)return self;
    return nil;
}
- (NSDragOperation)operationFor:(id<NSDraggingInfo>)sender {
    NSDragOperation mask=sender.draggingSourceOperationMask;
    if(mask & NSDragOperationCopy)return NSDragOperationCopy;
    if(mask & NSDragOperationLink)return NSDragOperationLink;
    if(mask & NSDragOperationGeneric)return NSDragOperationGeneric;
    return NSDragOperationNone;
}
- (BOOL)overAir:(id<NSDraggingInfo>)sender{
    NSPoint p=[self convertPoint:sender.draggingLocation fromView:nil];
    return airDropTarget(p.x,p.y);
}
- (NSDragOperation)draggingEntered:(id<NSDraggingInfo>)sender{
    NSDragOperation op=[self operationFor:sender];
    if(!op || draggingOut || ![DropSurface accepts:sender.draggingPasteboard] || !self.begin())return NSDragOperationNone;
    self.trackingDrop=YES;
    self.air=[self overAir:sender];self.highlight(self.air);return op;
}
- (NSDragOperation)draggingUpdated:(id<NSDraggingInfo>)sender{
    if(![self operationFor:sender] || draggingOut){
        [self draggingExited:sender];return NSDragOperationNone;
    }
    if(!self.trackingDrop)return [self draggingEntered:sender];
    BOOL air=[self overAir:sender];
    if(self.air!=air){self.air=air;self.highlight(air);}
    return [self operationFor:sender];
}
- (void)draggingExited:(id<NSDraggingInfo>)sender{self.trackingDrop=NO;self.air=NO;if(self.armed)self.highlight(NO);}
- (BOOL)prepareForDragOperation:(id<NSDraggingInfo>)sender {
    return self.armed && !draggingOut && [self operationFor:sender]!=NSDragOperationNone && [DropSurface accepts:sender.draggingPasteboard];
}
- (void)draggingEnded:(id<NSDraggingInfo>)sender{self.finish();}
- (BOOL)performDragOperation:(id<NSDraggingInfo>)sender{
    if(!self.armed || ![self prepareForDragOperation:sender])return NO;
    BOOL air=[self overAir:sender];
    NSPasteboard *pb=sender.draggingPasteboard;
    NSArray *urls=[pb readObjectsForClasses:@[NSURL.class] options:@{NSPasteboardURLReadingFileURLsOnlyKey:@YES}];
    if(!urls.count && [pb.types containsObject:@"NSFilenamesPboardType"]){
        id paths=[pb propertyListForType:@"NSFilenamesPboardType"];
        NSMutableArray *legacy=[NSMutableArray array];
        if([paths isKindOfClass:NSArray.class])for(id path in paths)
            if([path isKindOfClass:NSString.class] && [path isAbsolutePath])[legacy addObject:[NSURL fileURLWithPath:path]];
        urls=legacy;
    }
    if(!urls.count){
        NSArray *promises=[pb readObjectsForClasses:@[NSFilePromiseReceiver.class] options:@{}];
        if(promises.count){
            // Keep this drop together even if the browser finishes files out of order.
            NSMutableArray *received=[NSMutableArray array];
            __block BOOL failed=NO;
            __block NSUInteger pending=0;
            NSURL *folder=[self.destination URLByAppendingPathComponent:NSUUID.UUID.UUIDString isDirectory:YES];
            if(![NSFileManager.defaultManager createDirectoryAtURL:folder withIntermediateDirectories:YES attributes:nil error:nil]){self.finish();self.receive(@[],NO,YES);return NO;}
            void (^finish)(NSURL *,NSError *)=^(NSURL *file,NSError *error){
                if(!pending)return;
                if(!error && file)[received addObject:file];else failed=YES;
                if(--pending==0)self.receive(received,air,failed);
            };
            for(NSFilePromiseReceiver *promise in promises){
                [promise receivePromisedFilesAtDestination:folder options:@{} operationQueue:NSOperationQueue.mainQueue reader:finish];
                pending+=MAX(1,promise.fileNames.count);
            }
            self.finish();
            return YES;
        }
        urls=[pb readObjectsForClasses:@[NSURL.class] options:@{}];
    }
    if(!urls.count){self.finish();self.receive(@[],NO,YES);return NO;}
    self.finish();
    self.receive(urls,air,NO);
    return YES;
}
@end
