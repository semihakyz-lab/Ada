#if !APP_STORE
import SwiftUI

private struct LayoutTile:View {
    let boxes:[CGRect]
    @State private var over=false
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body:some View {
        GeometryReader { proxy in
            ZStack(alignment:.topLeading){
                ForEach(boxes.indices,id:\.self){i in
                    let b=boxes[i],size=proxy.size
                    RoundedRectangle(cornerRadius:3).fill(Color.accentColor.opacity(i==0 ? 0.95:over ? 0.68:0.34))
                        .frame(width:max(1,b.width*size.width-3),height:max(1,b.height*size.height-3))
                        .offset(x:b.minX*size.width+1.5,y:b.minY*size.height+1.5)
                }
            }.frame(width:proxy.size.width,height:proxy.size.height,alignment:.topLeading)
        }.frame(height:63).padding(7).background(.quaternary,in:RoundedRectangle(cornerRadius:10))
        .scaleEffect(over && !reduced ? 1.045:1).animation(reduced ? nil:.spring(response:0.25,dampingFraction:0.8),value:over)
        .onHover{over=$0}
    }
}

struct MosaicPicker:View {
    @ObservedObject var manager:WindowTilingManager
    let available:Int
    private func label(_ index:Int)->String {
        "\(L("Pencere sayısı")) · \(count), \(L("Düzen")) \(index+1)"
    }
    @State private var count=2
    @State private var patterns=Mosaic.patterns(2)
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body:some View {
        VStack(alignment:.leading,spacing:14){
            Picker(L("Pencere sayısı"),selection:$count){
                ForEach(1...max(1,available),id:\.self){Text(String($0)).tag($0)}
            }.pickerStyle(.segmented)
            HStack{
                Text(L("Düzenler")+" · "+String(patterns.count)).font(.headline)
                Spacer()
                Text(L("Önizle · Sürükle · Esc ile iptal et")).foregroundColor(.secondary)
            }
            let layouts:[[CGRect]]=available==0 ? []:patterns
            ScrollView{
                LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:10),count:4),spacing:10){
                    ForEach(layouts.indices,id:\.self){i in
                        let boxes=layouts[i]
                        Button{manager.tile(boxes)}label:{LayoutTile(boxes:boxes)}
                            .buttonStyle(.plain).accessibilityLabel(Text(label(i)))
                    }
                }.padding(5)
            }.id(count).transition(.opacity.combined(with:.scale(scale:0.97)))
            Text(manager.status).font(.callout).foregroundColor(.secondary)
        }.padding(20).frame(width:556,height:408)
        .onAppear{count=max(1,available)}
        .onChange(of:count){n in
            let next=Mosaic.patterns(n)
            withAnimation(reduced ? nil:.easeOut(duration:0.18)){patterns=next}
        }
    }
}
#endif
