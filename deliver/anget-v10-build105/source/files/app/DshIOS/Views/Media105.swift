import SwiftUI
import Combine

struct Pick105:Identifiable,Codable {
    let url:URL
    let origin:String
    let name:String
    let date:Date
    var id:String {url.absoluteString}
    init(_ url:URL,origin:String,name:String?=nil){
        self.url=url;self.origin=origin;date=Date()
        let tail=url.lastPathComponent.removingPercentEncoding ?? url.lastPathComponent
        var shown=tail.isEmpty || tail=="/" ? (url.host ?? "影音"):tail
        if Route105.parse(url) == .youtube,tail=="watch",let v=URLComponents(url:url,resolvingAgainstBaseURL:false)?.queryItems?.first(where:{$0.name=="v"})?.value,!v.isEmpty {shown="YouTube · "+v}
        self.name=name ?? shown
    }
}
@MainActor final class Shelf105:ObservableObject {
    static let shared=Shelf105()
    static let arrival=Notification.Name("XingCat.Media105")
    @Published var picks=[Pick105]()
    @Published var recent:[StarSource]=(try? JSONDecoder().decode([StarSource].self,from:UserDefaults.standard.data(forKey:"recent105") ?? Data())) ?? []
    @Published var sites=[Pick105]()
    @Published var page=0
    @Published var sheet:Pick105?
    @Published var reveal=false
    func record(_ source:StarSource){
        recent.removeAll{$0.id==source.id || $0.url==source.url}
        recent.insert(source,at:0);recent=Array(recent.prefix(60));save()
    }
    func save(){
        let safe=recent.filter{!$0.local && $0.url.query==nil && $0.url.fragment==nil}
        UserDefaults.standard.set(try? JSONEncoder().encode(safe),forKey:"recent105")
    }
    func suggest(_ url:URL,source:String){
        guard Route105.parse(url) != nil else{return}
        picks.removeAll{$0.url==url};picks.insert(Pick105(url,origin:source),at:0)
        picks=Array(picks.prefix(40));page=0;sheet=nil;reveal=true
        NotificationCenter.default.post(name:Self.arrival,object:nil)
    }
    func visit(_ pick:Pick105){
        sites.removeAll{$0.url==pick.url};sites.insert(pick,at:0);sites=Array(sites.prefix(30))
    }
    func open(_ pick:Pick105,player:StarPlayer){
        guard let route=Route105.parse(pick.url) else{return}
        if route == .youtube || route == .netease || route == .playlist {
            if route == .youtube || route == .netease {
                player.interruptForVoice()
                visit(pick)
            }
            sheet=pick
        } else {
            player.play(player.sources.first{$0.url==pick.url} ?? StarSource(name:pick.name,kind:route == .audio ? .music:.video,url:pick.url))
        }
    }
}
struct MediaShelf105:View {
    @ObservedObject var player:StarPlayer
    @ObservedObject private var shelf=Shelf105.shared
    @State private var draft=""
    @State private var warning=""
    @FocusState private var typing:Bool
    private var history:[StarSource] {
        var seen=Set<URL>()
        return (shelf.recent+player.sources.filter{$0.lastPlay != nil}).map{ old in
            player.sources.first{$0.id==old.id} ?? old
        }.sorted{($0.lastPlay ?? .distantPast)>($1.lastPlay ?? .distantPast)}.filter{seen.insert($0.url).inserted}
    }
    var body:some View {
        Section {
            VStack(alignment:.leading,spacing:12){
                Label("一起看 · 一起听",systemImage:"play.rectangle.on.rectangle.fill").font(.headline)
                HStack {
                    TextField("网易云、YouTube 或媒体链接",text:$draft)
                        .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                        .focused($typing).submitLabel(.go).onSubmit{route()}
                    Button {route()} label:{Image(systemName:"arrow.right.circle.fill").font(.title).frame(width:44,height:44)}.buttonStyle(.borderless).accessibilityLabel("打开链接")
                }.padding(.leading,12).background(.thinMaterial,in:Capsule())
                if !warning.isEmpty {Text(warning).font(.footnote)}
            }.padding(14).background(LinearGradient(colors:[.indigo.opacity(0.25),.pink.opacity(0.13)],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:22)).id(ShelfHost105.anchor)
            Picker("内容",selection:$shelf.page){
                Text("推荐").tag(0);Text("播放历史").tag(1);Text("网页").tag(2)
            }.pickerStyle(.segmented)
            if shelf.page==1 {
                if history.isEmpty {Text("开始播放后，这里会显示最近记录。").foregroundStyle(.secondary)}
                ForEach(history,id:\.url){item in
                    Button {player.play(item)} label:{
                        HStack {
                            Image(systemName:item.kind.symbol)
                            VStack(alignment:.leading){Text(verbatim:item.name).lineLimit(1)
                                if let when=item.lastPlay {Text(when,style:.relative).font(.caption).foregroundStyle(.secondary)}
                            }
                            Spacer()
                            Image(systemName:"play.circle.fill")
                        }.frame(minHeight:44)
                    }
                }
                if !history.isEmpty {Button("清除播放历史",role:.destructive){player.clearHistory105()}}
            } else {
                let rows=shelf.page==0 ? shelf.picks:shelf.sites
                if rows.isEmpty {Text(shelf.page==0 ? "在 Bot、AI 会话或小应用里点开媒体链接，推荐会出现在这里。" : "这里仅记录本次使用中打开的平台网页。").font(.subheadline).foregroundStyle(.secondary)}
                ForEach(rows){pick in
                    Button {shelf.open(pick,player:player)} label:{
                        HStack(spacing:12){
                            Image(systemName:Route105.parse(pick.url) == .youtube ? "play.rectangle.fill":"waveform.circle.fill").font(.title2)
                            VStack(alignment:.leading){
                                Text(verbatim:pick.name).lineLimit(2)
                                Text(verbatim:pick.origin+" · "+(pick.url.host ?? "")).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer();Image(systemName:"chevron.right").font(.caption)
                        }.frame(minHeight:48)
                    }.swipeActions{Button("移除",role:.destructive){
                        if shelf.page==0 {shelf.picks.removeAll{$0.id==pick.id}} else {shelf.sites.removeAll{$0.id==pick.id}}
                    }}
                }
            }
        }
    }
    private func route(){
        guard let url=Route105.find(draft) else {warning="请提供 HTTPS 音视频文件、M3U、HLS 或网易云、YouTube 链接";return}
        typing=false;warning="";draft="";shelf.open(Pick105(url,origin:"手动打开"),player:player)
    }
}
/// Hosts the shelf's sheet on the list itself: a sheet attached to a Section is copied onto
/// every row and is dropped when the rows change.
struct ShelfHost105:ViewModifier {
    static let anchor="shelf105"
    let player:StarPlayer
    let enabled:Bool
    @ObservedObject private var shelf=Shelf105.shared
    func body(content:Content)->some View {
        if enabled {
            ScrollViewReader { proxy in
                content.task(id:shelf.reveal){
                    guard shelf.reveal else{return}
                    try? await Task.sleep(for:.milliseconds(350))
                    guard !Task.isCancelled else{return}
                    withAnimation{proxy.scrollTo(Self.anchor,anchor:.top)}
                    shelf.reveal=false
                }
            }.sheet(item:$shelf.sheet){ item in
                NavigationStack {
                    Group {
                        switch Route105.parse(item.url) {
                        case .netease: CloudWeb105(address:item.url).navigationTitle("网易云音乐").navigationBarTitleDisplayMode(.inline)
                        case .youtube: MusicWeb104(address:item.url).navigationTitle("YouTube").navigationBarTitleDisplayMode(.inline)
                        default: MusicPortal104(player:player,initial:item.url.absoluteString)
                        }
                    }.toolbar{Button("关闭"){shelf.sheet=nil}}
                }
            }
        } else {content}
    }
}
