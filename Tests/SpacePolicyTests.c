#include "../SpacePolicy.h"
#include <assert.h>
#include <stdio.h>

int main(void) {
    assert((AdaAllSpaces & AdaManagedSpaces) == AdaManagedSpaces);
    assert(AdaAllSpaces != AdaManagedSpaces);
    assert(AdaMembership(false,true,0) == -3);
    assert(AdaMembership(false,true,1) == -3);
    assert(AdaMembership(true,false,0) == -4);
    assert(AdaMembership(true,true,1) == -4);
    assert(AdaMembership(true,true,2) == -4);
    assert(AdaMembership(true,true,0) == 1);
    puts("Space membership checks passed");
}
