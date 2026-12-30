import Foundation
@main struct Tests {
 static func main() throws {
    let valid:[(String,Route105)] = [
      ("https://youtube.com/@artist?si=123",.youtube),("https://youtu.be/video?t=1",.youtube),
      ("https://music.youtube.com/watch?v=x",.youtube),("https://example.org/a.MP3?q=1",.audio),
      ("https://example.org/a.mp4",.video),("https://example.org/a.m3u8",.video),("https://example.org/a.m3u",.playlist)]
    for (str,route) in valid {precondition(Route105.parse(URL(string:str)!)==route)}
    for str in ["https://youtube.com.evil.example/","https://user@example.org/a.mp4","http://example.org/a.mp3","file:///a.mp4"]{precondition(Route105.parse(URL(string:str)!)==nil)}
    let sg=try Endpoint105.host(" ws-demo ","ap-southeast-1",model:"qwen3.8-omni-flash-realtime")
    precondition(sg=="ws-demo.ap-southeast-1.maas.aliyuncs.com")
    for id in ["","evil.com","a/b","x@user"] {precondition((try? Endpoint105.host(id,"cn-beijing",model:"qwen3.8-omni-flash-realtime"))==nil)}
    let root="https://example.org/api"
    let link="https://music.163.com/#/playlist?id=100"
    precondition(CloudTrack105.link("分享 "+link)?.host=="music.163.com")
    precondition(CloudTrack105.link("https://music.163.com.example.org/song")==nil)
    precondition(CloudTrack105.request(root,link,true,30)?.path=="/api/playlist/track/all")
    precondition(CloudTrack105.request(root,"天气 & 海",false,0)?.path=="/api/cloudsearch")
    precondition(CloudTrack105.request("https://user:pass@example.org","test",false,0)==nil)
    for raw in [#"{"code":200,"songs":[{"id":1,"name":"样例","ar":[{"name":"示例"}]}]}"#,#"{"code":200,"result":{"songs":[{"id":1,"name":"样例","artists":[{"name":"示例"}]}]}}"#] {
        let tracks=try CloudTrack105.decode(Data(raw.utf8))
        precondition(tracks.first?.byline=="示例" && tracks.first?.url.host=="music.163.com")
    }
    precondition(Route105.find("看这个 https://youtu.be/abc?si=1。")?.absoluteString=="https://youtu.be/abc?si=1")
    precondition(Route105.find("m.youtube.com/watch?v=abc")?.host=="m.youtube.com")
    precondition(Route105.find("https://example.org/page")==nil)
    precondition(CloudTrack105.link("分享歌单(https://music.163.com/#/playlist?id=100)(@网易云音乐)")?.absoluteString==link)
    precondition(CloudTrack105.request(root,"分享 https://y.music.163.com/m/playlist?id=100(@网易云音乐)",true,0)?.query?.contains("id=100")==true)
    precondition(CloudTrack105.request(root,"a+b",false,0)?.absoluteString.contains("a%2Bb")==true)
    let partial=try CloudTrack105.decode(Data(#"{"code":200,"songs":[{"id":2,"name":"样例","ar":[{"name":null},{"name":"示例"}]}]}"#.utf8))
    precondition(partial.first?.byline=="示例")
    print("NetEase metadata and link routing PASS")
    print("Media route and Omni endpoint PASS")
 }
}
