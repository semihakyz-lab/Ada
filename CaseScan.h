#if !APP_STORE
#import <CoreBluetooth/CoreBluetooth.h>
#include "CasePacket.h"
@interface CaseScan : NSObject<CBCentralManagerDelegate> {
    CBCentralManager *manager;
    dispatch_queue_t queue;
    NSTimeInterval lastSeen;
    int lastLevel;
    BOOL stopped;
    void (^callback)(int);
}
- (instancetype)initWithCallback:(void(^)(int))handler;
- (void)stop;
@end
@implementation CaseScan
- (instancetype)initWithCallback:(void(^)(int))handler {
    if((self=[super init])){
        queue=dispatch_queue_create("local.ada.nearby",dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL,QOS_CLASS_UTILITY,0));
        callback=[handler copy];lastLevel=-1;
        manager=[[CBCentralManager alloc]initWithDelegate:self queue:queue options:@{CBCentralManagerOptionShowPowerAlertKey:@NO}];
    }
    return self;
}
- (void)centralManagerDidUpdateState:(CBCentralManager *)central {
    [NSNotificationCenter.defaultCenter postNotificationName:@"AdaPermissionChanged" object:nil];
    if(stopped)return;
    lastLevel=-1;
    if(central.state==CBManagerStatePoweredOn){
        [central scanForPeripheralsWithServices:nil options:@{CBCentralManagerScanOptionAllowDuplicatesKey:@YES}];
    }
    int status=central.state==CBManagerStatePoweredOn?-2:-3;
    dispatch_async(dispatch_get_main_queue(),^{self->callback(status);});
}
- (void)centralManager:(CBCentralManager *)central didDiscoverPeripheral:(CBPeripheral *)device advertisementData:(NSDictionary *)data RSSI:(NSNumber *)strength {
    if(stopped)return;
    NSData *bytes=data[CBAdvertisementDataManufacturerDataKey];
    int value=casePercent(bytes.bytes,bytes.length,strength.intValue);
    if(value<0)return;
    NSTimeInterval now=NSProcessInfo.processInfo.systemUptime;
    BOOL announce=now-lastSeen>6 || lastLevel!=value;
    lastSeen=now;lastLevel=value;
    if(announce)dispatch_async(dispatch_get_main_queue(),^{self->callback(value);});
}
- (void)stop {
    dispatch_async(queue,^{
        self->stopped=YES;
        if(self->manager.isScanning)[self->manager stopScan];
        self->manager.delegate=nil;
    });
}
@end
#endif
