import SwiftUI
import UniformTypeIdentifiers

private struct FavoriteIcon:View {
    let path:String
    @State private var icon:NSImage?
    var body:some View {
        Group {
            if let image=icon {Image(nsImage:image).resizable()}
            else {Image(systemName:"app")}
        }.frame(width:24,height:24).task(id:path){
            let location=path
            let image=await Task.detached(priority:.utility){NSWorkspace.shared.icon(forFile:location)}.value
            if !Task.isCancelled {icon=image}
        }
    }
}

struct FavoritesPane:View {
    @State var paths=UserDefaults.standard.stringArray(forKey:"wheelApps") ?? []
    var body:some View{
        VStack(alignment:.leading,spacing:9){
            HStack{
                Text(L("Çemberdeki uygulamalar")).bold()
                Spacer()
                Button(L("Ekle")){
                    let p=NSOpenPanel()
                    p.allowedContentTypes=[.applicationBundle]
                    p.allowsMultipleSelection=true;p.directoryURL=URL(fileURLWithPath:"/Applications")
                    if p.runModal() == .OK {
                        for url in p.urls where paths.count<8 && !paths.contains(url.path) && Bundle(url:url)?.bundleIdentifier != nil {paths.append(url.path)}
                    }
                }.disabled(paths.count>=8)
            }
            ForEach(paths,id:\.self){path in
                HStack{
                    FavoriteIcon(path:path)
                    Text(URL(fileURLWithPath:path).deletingPathExtension().lastPathComponent)
                    Spacer()
                    Button("↑"){if let i=paths.firstIndex(of:path),i>0 {paths.swapAt(i,i-1)}}
                    Button("↓"){if let i=paths.firstIndex(of:path),i+1<paths.count {paths.swapAt(i,i+1)}}
                    Button(L("Kaldır")){paths.removeAll{$0==path}}
                }
            }
        }.onChange(of:paths){UserDefaults.standard.set($0,forKey:"wheelApps")}
    }
}
