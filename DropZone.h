#pragma once
// Coordinates relative to the bottom left of the 684 x 424 WebKit view.
// The area above the cards always defaults to the file shelf.
static inline int airDropTarget(double x,double y){
    return x>=349 && x<664 && y>=24 && y<348;
}
