// This is the visible destination itself, in the active AppKit Space.
// No WKWebView, overlay pinning, transparent proxy or focus change.
@interface AdaDropCard : DropSurface
@property(nonatomic) BOOL accepted;
@end

@implementation AdaDropCard
- (BOOL)isOpaque {return YES;}
- (void)label:(NSString *)title y:(CGFloat)y x:(CGFloat)x size:(CGFloat)size color:(NSColor *)color {
    NSDictionary *attributes=@{NSFontAttributeName:[NSFont systemFontOfSize:size weight:size>=16?NSFontWeightSemibold:NSFontWeightMedium],NSForegroundColorAttributeName:color};
    NSSize text=[title sizeWithAttributes:attributes];
    [title drawAtPoint:NSMakePoint(round(x-text.width/2),y) withAttributes:attributes];
}
- (void)drawRect:(NSRect)dirty {
    [[NSColor colorWithCalibratedWhite:0.045 alpha:1] setFill];NSRectFill(self.bounds);
    [self label:self.accepted?AL(@"Bırakmaya hazır"):AL(@"Dosyayı bir alana sürükle") y:370 x:342 size:18 color:NSColor.whiteColor];
    for(int i=0;i<2;i++){
        CGFloat x=i?349:20,mid=x+157.5;
        BOOL selected=self.accepted && self.air==(BOOL)i;
        NSColor *accent=i?[NSColor colorWithRed:0.38 green:0.71 blue:1 alpha:1]:[NSColor colorWithRed:0.36 green:0.93 blue:0.76 alpha:1];
        NSBezierPath *tile=[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(x,24,315,324) xRadius:24 yRadius:24];
        [[accent colorWithAlphaComponent:selected?0.17:0.045] setFill];[tile fill];
        [[accent colorWithAlphaComponent:selected?0.92:0.25] setStroke];tile.lineWidth=selected?2:1;[tile stroke];
        CGFloat radius=selected?42:36;
        [[accent colorWithAlphaComponent:selected?0.3:0.11] setFill];
        [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(mid-radius,220-radius,radius*2,radius*2)]fill];
        NSImage *symbol=[NSImage imageWithSystemSymbolName:i?@"airplayaudio":@"folder.fill" accessibilityDescription:nil];
        NSImageSymbolConfiguration *cfg=[NSImageSymbolConfiguration configurationWithHierarchicalColor:accent];
        NSImage *icon=[symbol imageWithSymbolConfiguration:cfg];
        CGFloat ratio=icon.size.width>0?icon.size.height/icon.size.width:1;
        [icon drawInRect:NSMakeRect(mid-21,220-21*ratio,42,42*ratio)];
        [self label:i?@"AirDrop":AL(@"Rafta tut") y:126 x:mid size:23 color:selected?accent:NSColor.whiteColor];
        [self label:i?AL(@"Alıcıyı macOS’te seç"):AL(@"Diğer masaüstlerinden eriş") y:99 x:mid size:13 color:NSColor.lightGrayColor];
        if(selected)[self label:AL(@"Buraya bırak") y:52 x:mid size:13 color:accent];
    }
}
@end
