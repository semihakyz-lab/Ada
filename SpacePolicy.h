#pragma once
#include <stdint.h>
#include <stdbool.h>
enum { AdaManagedSpaces=0x7, AdaAllSpaces=0xf };
static inline int32_t AdaMembership(bool inOverlay,bool checkedManaged,uint64_t remaining) {
    if(!inOverlay)return -3;
    if(!checkedManaged || remaining)return -4;
    return 1;
}
