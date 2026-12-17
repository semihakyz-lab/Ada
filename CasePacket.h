#pragma once
#include <stdint.h>
#include <stddef.h>
// Apple Proximity Pairing manufacturer data, including the two-byte company ID.
// Only accept the fixed 0x19 layout. No address, pairing material or name is used.
static inline int casePercent(const uint8_t *b,size_t n,int rssi) {
    if (!b || n<29 || rssi < -60 || rssi>=0) return -1;
    if(b[0]!=0x4c || b[1]!=0 || b[2]!=7 || b[3]!=25 || b[4]!=1 || b[6]!=0x20) return -1;
    switch(b[5]) {
        case 0x02: case 0x0f: case 0x0e: case 0x13: case 0x14: case 0x24:
        case 0x19: case 0x1b: case 0x20: case 0x21: break;
        default:return -1;
    }
    int level=b[9]&15;
    return level<=10 ? level*10 : -1;
}
