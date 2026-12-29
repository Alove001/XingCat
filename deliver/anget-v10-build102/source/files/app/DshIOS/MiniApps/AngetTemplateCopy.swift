import Foundation

enum AngetTemplateCopy {
    static func make(source:URL,root:URL,title:String) throws {
        let fm=FileManager.default
        let id="anget-"+UUID().uuidString.lowercased()
        let staging=root.appending(path:"."+id)
        try fm.createDirectory(at:root,withIntermediateDirectories:true)
        defer {try? fm.removeItem(at:staging)}
        try fm.copyItem(at:source,to:staging)
        let manifest=staging.appending(path:"app.json")
        guard var json=try JSONSerialization.jsonObject(with:Data(contentsOf:manifest)) as? [String:Any],
              var widgets=json["widgets"] as? [String:Any], var summary=widgets["summary"] as? [String:Any]
        else { throw CocoaError(.fileReadCorruptFile) }
        json["name"]=title
        summary["name"]=title+"摘要"
        widgets["summary"]=summary
        json["widgets"]=widgets
        try JSONSerialization.data(withJSONObject:json).write(to:manifest,options:.atomic)
        let model=staging.appending(path:"model.js")
        let raw=try String(contentsOf:model,encoding:.utf8)
        guard let start=raw.range(of:"title=") else { throw CocoaError(.fileReadCorruptFile) }
        let end=raw[start.upperBound...].firstIndex(of:"\n") ?? raw.endIndex
        guard start.upperBound<=end else { throw CocoaError(.fileReadCorruptFile) }
        let safe=String(decoding:try JSONEncoder().encode(title),as:UTF8.self)
        try (String(raw[..<start.upperBound])+safe+String(raw[end...])).write(to:model,atomically:true,encoding:.utf8)
        try fm.moveItem(at:staging,to:root.appending(path:id))
    }
}
