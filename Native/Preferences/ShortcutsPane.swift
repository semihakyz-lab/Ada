import SwiftUI

struct ShortcutsPane: View {
    @ObservedObject var keys:EjectKeyManager
    var body:some View {
        VStack(alignment:.leading,spacing:10){
            Text("Klavye kısayolları").font(.headline)
            Text("Değiştirmek için kısayola tıkla ve yeni tuşlara bas. Esc ile vazgeç.").font(.caption).foregroundColor(.secondary)
            if !keys.message.isEmpty {Text(keys.message).font(.caption).foregroundColor(.orange)}
            VStack(spacing:0){
                ForEach(1...5,id:\.self){row($0)}
                #if !APP_STORE
                row(0)
                #endif
            }.background(Color.white.opacity(0.065)).cornerRadius(14)
            Text("Pano açıkken ⌘1–9 ile kopyala. Esc ile menüyü kapat.").font(.caption).foregroundColor(.secondary)
        }
    }
    private func row(_ i:Int)->some View{
        let editing=keys.target==i
        return HStack(spacing:9){
            Image(systemName:ShortcutMap.icons[i]).frame(width:19).foregroundColor(.mint)
            Text(ShortcutMap.names[i])
            Spacer()
            if keys.unavailable.contains(i){
                Text("Çakışma").font(.caption).foregroundColor(.orange)
            }
            Button(action:{if editing{keys.cancel()}else{keys.record(i)}}){
                Text(editing ? "Tuşlara bas…" : keys.bindings[i].label)
                  .font(.system(size:13,weight:.medium)).frame(minWidth:88,minHeight:24)
            }.tint(editing ? .mint:nil).accessibilityLabel(ShortcutMap.names[i]+" kısayolunu değiştir")
            Menu {
                Button("Varsayılana dön"){keys.assign(ShortcutMap.defaults()[i],at:i)}
                Button("Devre dışı bırak"){keys.assign(.off,at:i)}
            } label:{Image(systemName:"ellipsis.circle")}.menuStyle(.borderlessButton).fixedSize().accessibilityLabel(ShortcutMap.names[i]+" seçenekleri")
        }.padding(.horizontal,12).frame(height:48).background(editing ? Color.mint.opacity(0.12):Color.clear)
    }
}
