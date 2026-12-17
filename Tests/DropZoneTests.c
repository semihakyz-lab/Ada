#include "../DropZone.h"
#include <assert.h>
int main(void){
 assert(!airDropTarget(342,424));
 assert(!airDropTarget(200,180));
 assert(!airDropTarget(500,390));
 assert(!airDropTarget(500,10));
 assert(airDropTarget(349,24));
 assert(airDropTarget(520,275));
 assert(!airDropTarget(664,140));
 assert(!airDropTarget(348,140));
}
