import Foundation

struct Issue105:LocalizedError {
    let message:String
    init(_ text:String){message=text}
    var errorDescription:String?{message}
}
enum Endpoint105 {
    static func host(_ workspace:String,_ region:String,model:String) throws -> String {
        let id=workspace.trimmingCharacters(in:.whitespacesAndNewlines)
        guard ["cn-beijing","ap-southeast-1"].contains(region) else{throw Issue105("请重新选择地域")}
        if id.isEmpty {
            guard !model.hasPrefix("qwen3.8") else{throw Issue105("此模型必须填写百炼业务空间 ID")}
            return region=="cn-beijing" ? "dashscope.aliyuncs.com":"dashscope-intl.aliyuncs.com"
        }
        guard id.range(of:"^[A-Za-z0-9-]{1,63}$",options:.regularExpression) != nil else{throw Issue105("只填业务空间 ID，请勿粘贴完整网址")}
        return id+"."+region+".maas.aliyuncs.com"
    }
    static func reason(_ status:Int)->String {
        switch status {
        case 401,403:return "密钥或模型权限被拒绝，请核对密钥所属地域和业务空间"
        case 400,404:return "请检查该地域的模型名称、接口及业务空间"
        case 429:return "请求受限，请检查配额和余额"
        default:return "服务连接异常，请检查网络及地域"
        }
    }
}
enum Route105:Equatable {
    case netease,youtube,audio,video,playlist
    static func parse(_ url:URL)->Self? {
        guard url.scheme=="https",url.user==nil,url.password==nil,let host=url.host?.lowercased(),url.absoluteString.utf8.count<4096 else{return nil}
        if host=="music.163.com" || host.hasSuffix(".music.163.com") || host=="163cn.tv" {return .netease}
        if host=="youtu.be" || host=="youtube.com" || host.hasSuffix(".youtube.com"){return .youtube}
        switch url.pathExtension.lowercased(){
        case "mp3","flac","aac","ogg","wav","m4a","opus":return .audio
        case "mp4","webm","mov","mkv","m3u8","m4v":return .video
        case "m3u":return .playlist
        default:return nil
        }
    }
    /// Every HTTPS link inside pasted share text, without the punctuation around it.
    static func links(_ text:String)->[URL]{
        let stops=CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn:"()<>\"（）【】《》「」，。；！？、"))
        var found=[URL]()
        var rest=Substring(text)
        while let start=rest.range(of:"https://") {
            let tail=rest[start.lowerBound...]
            let end=tail.unicodeScalars.firstIndex{stops.contains($0)} ?? tail.endIndex
            let raw=String(tail[..<end]).trimmingCharacters(in:CharacterSet(charactersIn:".,;!"))
            if let url=URL(string:raw) {found.append(url)}
            rest=tail[end...]
        }
        return found
    }
    static func find(_ text:String)->URL?{
        let s=text.trimmingCharacters(in:.whitespacesAndNewlines)
        let bare=["youtube.com/","youtu.be/","www.youtube.com/","m.youtube.com/","music.youtube.com/","music.163.com/","y.music.163.com/"]
        let input=bare.contains{s.hasPrefix($0)} ? "https://"+s:s
        if !input.contains(where:{$0.isWhitespace}),let url=URL(string:input),parse(url) != nil {return url}
        return links(input).first{parse($0) != nil}
    }
}

struct CloudTrack105:Decodable,Identifiable {
    struct Artist:Decodable {let name:String?}
    let id:Int64
    let name:String
    let ar:[Artist]?
    let artists:[Artist]?
    var byline:String {(ar ?? artists ?? []).compactMap(\.name).filter{!$0.isEmpty}.joined(separator:" · ")}
    var url:URL {URL(string:"https://music.163.com/#/song?id="+String(id))!}
    private struct Envelope:Decodable {
        struct Result:Decodable {let songs:[CloudTrack105]?}
        let code:Int
        let result:Result?
        let songs:[CloudTrack105]?
    }
    static func decode(_ data:Data)throws->[Self]{
        let envelope=try JSONDecoder().decode(Envelope.self,from:data)
        guard envelope.code==200 else{throw URLError(.badServerResponse)}
        var seen=Set<Int64>()
        return Array((envelope.result?.songs ?? envelope.songs ?? []).filter{$0.id>0 && seen.insert($0.id).inserted}.prefix(30))
    }
    static func base(_ value:String)->URL?{
        guard let u=URL(string:value),u.scheme=="https",let host=u.host,!host.isEmpty,u.user==nil,u.password==nil,u.query==nil,u.fragment==nil else{return nil}
        return u
    }
    static func link(_ text:String)->URL?{
        Route105.links(text).first{Route105.parse($0) == .netease}
    }
    static func request(_ endpoint:String,_ input:String,_ playlist:Bool,_ offset:Int)->URL?{
        guard let root=base(endpoint),!input.isEmpty,offset>=0 else{return nil}
        var parts=URLComponents(url:root.appendingPathComponent(playlist ? "playlist/track/all":"cloudsearch"),resolvingAgainstBaseURL:false)
        var items=[URLQueryItem(name:"limit",value:"30"),URLQueryItem(name:"offset",value:String(offset))]
        if playlist {
            var id=input
            if let u=link(input),u.absoluteString.contains("playlist"),
               let query=u.absoluteString.split(separator:"?",maxSplits:1).last,
               let val=URLComponents(string:"https://music.163.com/?"+query)?.queryItems?.first(where:{$0.name=="id"})?.value {id=val}
            guard let number=Int64(id),number>0 else{return nil}
            items.append(URLQueryItem(name:"id",value:String(number)))
        } else {
            items.append(URLQueryItem(name:"keywords",value:String(input.prefix(128))))
            items.append(URLQueryItem(name:"type",value:"1"))
        }
        parts?.queryItems=items
        // URLComponents leaves "+" as is, which servers read as a space.
        let encoded=parts?.percentEncodedQuery?.replacingOccurrences(of:"+",with:"%2B")
        parts?.percentEncodedQuery=encoded
        return parts?.url
    }
}
