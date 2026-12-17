import AppKit

enum AskAda {
    static func send(_ prompt:String, completion:@escaping(String)->Void) {
        guard !prompt.isEmpty,prompt.count<=2000 else{completion("En fazla 2.000 karakter yaz.");return}
        let alert=NSAlert()
        alert.messageText="Google Gemini’ye gönderilsin mi?"
        alert.informativeText="Yalnızca bu metin ve girdiğin Gemini API anahtarı Google’a gönderilir. Google IP adresini görür. Planına göre ücret doğabilir. Anahtar kaydedilmez.\n\n"+prompt
        let field=NSSecureTextField(frame:NSRect(x:0,y:0,width:320,height:26))
        field.placeholderString="Kendi Gemini API anahtarın"
        alert.accessoryView=field
        alert.addButton(withTitle:"Vazgeç");alert.addButton(withTitle:"Gönder")
        NSApp.activate(ignoringOtherApps:true)
        guard alert.runModal() == .alertSecondButtonReturn,!field.stringValue.isEmpty else{completion("Gönderilmedi.");return}
        let url=URL(string:"https://generativelanguage.googleapis.com/v1beta/models/gemini-flash-latest:generateContent")!
        var request=URLRequest(url:url)
        request.httpMethod="POST"
        request.setValue(field.stringValue,forHTTPHeaderField:"x-goog-api-key")
        field.stringValue=""
        request.setValue("application/json",forHTTPHeaderField:"Content-Type")
        let body:[String:Any]=["contents":[["parts":[["text":prompt]]]],"generationConfig":["maxOutputTokens":2048]]
        request.httpBody=try? JSONSerialization.data(withJSONObject:body)
        DirectHTTPS.session.dataTask(with:request){data,response,_ in
            var result="Yanıt alınamadı. Bağlantını, anahtarını ve model erişimini kontrol et."
            if (response as? HTTPURLResponse)?.statusCode==200,let data=data,data.count<500000,
               let root=try? JSONSerialization.jsonObject(with:data) as? [String:Any],
               let rows=root["candidates"] as? [[String:Any]],let content=rows.first?["content"] as? [String:Any],
               let parts=content["parts"] as? [[String:Any]],let answer=parts.last?["text"] as? String {result=answer}
            let output=result
            DispatchQueue.main.async{completion(output)}
        }.resume()
    }
}
