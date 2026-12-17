import Foundation

/// Updates are explicit. The user's expression never leaves the device.
final class Exchange: NSObject, XMLParserDelegate {
    private var entries:[String:Double]=["EUR":1]
    private var day=""
    private var busy=false
    func refresh(_ done:@escaping ([String:Any]?)->Void) {
        guard !busy,let url=URL(string:"https://www.ecb.europa.eu/stats/eurofxref/eurofxref-daily.xml") else{return}
        guard Consent.ask("Avrupa Merkez Bankası’na bağlanılsın mı?",Consent.rates) else{done(nil);return}
        busy=true
        DirectHTTPS.session.dataTask(with:url){ data,response,_ in
            var out:[String:Any]?
            if (response as? HTTPURLResponse)?.statusCode==200,let data=data,data.count<200000 {
                let reader=Exchange(),xml=XMLParser(data:data)
                xml.shouldResolveExternalEntities=false
                xml.delegate=reader
                if xml.parse(),reader.entries["TRY"] != nil,reader.entries["USD"] != nil,!reader.day.isEmpty {
                    out=["day":reader.day,"values":reader.entries]
                }
            }
            DispatchQueue.main.async {
                self.busy=false
                if let out=out {UserDefaults.standard.set(out,forKey:"currency")}
                done(out)
            }
        }.resume()
    }
    func parser(_ parser:XMLParser,didStartElement name:String, namespaceURI:String?,
                qualifiedName:String?,attributes attrs:[String:String]){
        if let d=attrs["time"] {day=d}
        if let currency=attrs["currency"],let s=attrs["rate"],let value=Double(s),value.isFinite,value>0 {
            entries[currency]=value
        }
    }
}
