#include "../CasePacket.h"
#include <assert.h>
int main(void){
    uint8_t packet[29]={0x4c,0,7,25,1,0x14,0x20,0x55,0x89,0xb7};
    for(int i=0;i<29;i++)assert(casePercent(packet,i,-50)==-1);
    assert(casePercent(packet,29,-90)==-1);
    assert(casePercent(packet,29,127)==-1);
    for(int i=0;i<16;i++){
        packet[9]=0xb0+i;
        assert(casePercent(packet,29,-42)==(i<=10?10*i:-1));
    }
    packet[9]=0x8a;packet[5]=0x77;
    assert(casePercent(packet,29,-42)==-1);
    packet[5]=0x14;packet[0]=1;
    assert(casePercent(packet,29,-42)==-1);
}
