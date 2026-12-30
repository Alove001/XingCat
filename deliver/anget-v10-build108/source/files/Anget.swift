import ImageIO
import SwiftUI
import UIKit
import ActivityKit
import WidgetKit
import Network
import PhotosUI
import WebKit
import Darwin

@MainActor enum CatBridge {
    static func update(_ raw:String) {
        guard let state = CatState.decode(raw) else { return }
        UserDefaults.standard.set(raw,forKey:"cat.state")
        if let group = CatState.shared, group.string(forKey:"cat.state") != raw {
            group.set(raw,forKey:"cat.state")
            WidgetCenter.shared.reloadTimelines(ofKind:"AngetCompanion")
        }
        Task {
            for a in Activity<CatState>.activities {
                await a.update(ActivityContent(state:state,staleDate:Date().addingTimeInterval(3600)))
            }
        }
    }
}
struct CatAppearance: View {
    @AppStorage("cat.style") var style = 0
    @AppStorage("cat.alpha") var alpha = 0.42
    @AppStorage("cat.day") var day = "auto"
    @State private var notice = ""
    @State private var photo:PhotosPickerItem?
    @AppStorage("cat.icon") private var icon = Data()
    var body:some View {
        Form {
            Section("透明质感") {
                Picker("皮肤",selection:$style) {
                    Text("星雾紫").tag(0); Text("潮汐青").tag(1); Text("桃花绯").tag(2)
                }.pickerStyle(.segmented)
                Slider(value:$alpha,in:0.2...0.9) { Text("面板浓度") }
                Picker("明暗",selection:$day) {
                    Text("沿用应用设置").tag("auto"); Text("日间").tag("light"); Text("夜间").tag("dark")
                }
            }
            Section("照片图标") {
                PhotosPicker(selection:$photo,matching:.images){ Label("选择本机照片",systemImage:"photo") }
                if let image = UIImage(data:icon) {
                    Image(uiImage:image).resizable().scaledToFill().frame(width:88,height:88).clipShape(RoundedRectangle(cornerRadius:20))
                    ShareLink(item:Image(uiImage:image),preview:SharePreview("星弦 Pro",image:Image(uiImage:image))) { Text("导出图标") }
                    Button("恢复大肥猫"){icon=Data()}
                }
                Text("用于应用内标识。桌面自选照片可在快捷指令里添加「打开 App」并选择主屏幕照片。").font(.caption)
            }
            Section("陪伴小组件与灵动岛") {
                Text(CatState.shared == nil ? "共享容器不可用，请检查自签 App Group。" : "长按主屏幕添加「星弦 · 弥音」小组件。")
                Button("开始陪伴实时活动") {
                    guard ActivityAuthorizationInfo().areActivitiesEnabled else { notice="请在系统设置开启实时活动";return }
                    guard let state=CatState.decode(UserDefaults.standard.string(forKey:"cat.state")) else {notice="请先打开陪伴页";return}
                    guard Activity<CatState>.activities.isEmpty else {notice="已在运行";return}
                    do {
                        _ = try Activity.request(attributes:CatState(),content:ActivityContent(state:state,staleDate:Date().addingTimeInterval(3600)))
                        notice="已启动，显示位置由系统和机型决定"
                    } catch {notice=error.localizedDescription}
                }
                Button("结束陪伴实时活动"){ Task {
                    for a in Activity<CatState>.activities { await a.end(nil,dismissalPolicy:.immediate) }
                    notice="已结束"
                }}
                Text(notice).font(.footnote)
            }
        }.navigationTitle("皮肤与陪伴").safeAreaPadding(.bottom, 72)
        .task(id:photo) {
            guard let data=try? await photo?.loadTransferable(type:Data.self),let im=UIImage(data:data) else { return }
            let side:CGFloat=256
            let scale=side/min(im.size.width,im.size.height)
            let w=im.size.width*scale,h=im.size.height*scale
            let result=UIGraphicsImageRenderer(size:CGSize(width:side,height:side)).image { _ in
                im.draw(in:CGRect(x:(side-w)/2,y:(side-h)/2,width:w,height:h))
            }
            if !Task.isCancelled { icon=result.jpegData(compressionQuality:0.88) ?? Data() }
        }
    }
}
struct CatMonitor:View {
    @Environment(\.scenePhase) var phase
    @State private var battery="读取中"
    @State private var network="检测中"
    @State private var thermal="—"
    @State private var memory="—"
    @State private var disk="—"
    @State private var uptime="—"
    private func bytes(_ n:Int64)->String { ByteCountFormatter.string(fromByteCount:n,countStyle:.file) }
    private func sample(){
        let d=UIDevice.current,p=ProcessInfo.processInfo
        let charging=d.batteryState == .charging ? " · 充电中" : d.batteryState == .full ? " · 已充满" : ""
        battery=d.batteryLevel < 0 ? "系统未提供" : "\(Int((100*d.batteryLevel).rounded()))%"+charging
        switch p.thermalState {
        case .nominal:thermal="正常"
        case .fair:thermal="温热"
        case .serious:thermal="较热"
        case .critical:thermal="过热"
        @unknown default:thermal="未知"
        }
        var info=mach_task_basic_info()
        var count=mach_msg_type_number_t(MemoryLayout.size(ofValue:info)/MemoryLayout<integer_t>.size)
        let capacity=Int(count)
        let status=withUnsafeMutablePointer(to:&info){ ptr in
            ptr.withMemoryRebound(to:integer_t.self,capacity:capacity){
                task_info(mach_task_self_,task_flavor_t(MACH_TASK_BASIC_INFO),$0,&count)
            }
        }
        memory=status == KERN_SUCCESS ? bytes(Int64(info.resident_size)) : "不可用"
        if let v=try? URL.documentsDirectory.resourceValues(forKeys:[.volumeAvailableCapacityKey,.volumeTotalCapacityKey]),let a=v.volumeAvailableCapacity, let t=v.volumeTotalCapacity {
            disk=bytes(Int64(a))+" / "+bytes(Int64(t))
        }
        uptime="\(Int(p.systemUptime)/3600) 小时 \(Int(p.systemUptime)/60%60) 分"
    }
    var body:some View {
        List {
            Section("仅前台采样 · 每 2 秒刷新") {
                LabeledContent("电池",value:battery)
                LabeledContent("热状态",value:thermal)
                LabeledContent("网络路径",value:network)
                LabeledContent("本应用驻留内存",value:memory)
                LabeledContent("存储可用 / 总量",value:disk)
                LabeledContent("系统唤醒时长",value:uptime)
            }
            Section("设备") {
                LabeledContent("系统",value:UIDevice.current.systemName+" "+UIDevice.current.systemVersion)
                LabeledContent("物理内存",value:bytes(Int64(ProcessInfo.processInfo.physicalMemory)))
                LabeledContent("逻辑核心",value:String(ProcessInfo.processInfo.processorCount))
                LabeledContent("最高刷新率",value:"\(UIScreen.main.maximumFramesPerSecond) Hz")
                LabeledContent("低电量模式",value:ProcessInfo.processInfo.isLowPowerModeEnabled ? "开":"关")
            }
        }.navigationTitle("设备监测")
        .task(id:phase) { @MainActor in
            guard phase == .active else { return }
            let device=UIDevice.current,previous=device.isBatteryMonitoringEnabled
            device.isBatteryMonitoringEnabled=true
            let monitor=NWPathMonitor()
            monitor.pathUpdateHandler={ path in
                let label=path.status != .satisfied ? "未连接" : path.usesInterfaceType(.wifi) ? "Wi-Fi" : path.usesInterfaceType(.cellular) ? "蜂窝网络" : "其他"
                Task { @MainActor in network=label }
            }
            monitor.start(queue:DispatchQueue(label:"Anget.Monitor"))
            defer { monitor.cancel();device.isBatteryMonitoringEnabled=previous }
            while !Task.isCancelled { sample();try? await Task.sleep(for:.seconds(2)) }
        }
    }
}
private enum CatFrames {
    static let images:[UIImage] = {
        guard let url=Bundle.main.url(forResource:"AngetCat",withExtension:"gif"),
              let src=CGImageSourceCreateWithURL(url as CFURL,nil) else { return [] }
        return (0..<CGImageSourceGetCount(src)).compactMap { index in
            guard let cg=CGImageSourceCreateImageAtIndex(src,index,nil) else { return nil }
            return UIImage(cgImage:cg)
        }
    }()
    static let delays:[TimeInterval] = {
        guard let url=Bundle.main.url(forResource:"AngetCat",withExtension:"gif"),
              let src=CGImageSourceCreateWithURL(url as CFURL,nil) else { return [] }
        return (0..<CGImageSourceGetCount(src)).map { index in
            let props=CGImageSourceCopyPropertiesAtIndex(src,index,nil) as? [CFString:Any]
            let gif=props?[kCGImagePropertyGIFDictionary] as? [CFString:Any]
            let delay=(gif?[kCGImagePropertyGIFUnclampedDelayTime] as? Double)
                ?? (gif?[kCGImagePropertyGIFDelayTime] as? Double)
                ?? 0.1
            return max(delay,0.04)
        }
    }()
    static let cycle:TimeInterval = max(delays.reduce(0,+),0.04)
    static func image(at date:Date)->UIImage? {
        guard !images.isEmpty else { return nil }
        var t=date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy:cycle)
        for (index,delay) in delays.enumerated() where index<images.count {
            if t<delay { return images[index] }
            t-=delay
        }
        return images.last
    }
}
struct CatMark:View {
    @Environment(\.accessibilityReduceMotion) var still
    var body:some View {
        if still {
            Image(uiImage:CatFrames.images.first ?? UIImage()).resizable().scaledToFit()
        } else {
            TimelineView(.periodic(from:.now,by:0.05)) { context in
                Image(uiImage:CatFrames.image(at:context.date) ?? UIImage()).resizable().scaledToFit()
            }
        }
    }
}
struct CatGlass: ViewModifier {
    @AppStorage("cat.style") var style=0
    @AppStorage("cat.alpha") var alpha=0.42
    @Environment(\.accessibilityReduceTransparency) var solid
    func body(content:Content)->some View {
        let color:Color=style==1 ? .teal : style==2 ? .pink : .indigo
        content.scrollContentBackground(.hidden).background {
            ZStack {
                Color(uiColor:.systemGroupedBackground)
                if !solid {LinearGradient(colors:[color.opacity(alpha*0.50),.clear,color.opacity(0.10)],startPoint:.topLeading,endPoint:.bottomTrailing)}
            }.ignoresSafeArea()
        }.tint(color)
    }
}

struct CatCatalog:View {
    @Environment(\.dismiss) var dismiss
    let player: StarPlayer
    @State private var video=false
    @State private var query=""
    @State private var results:[StarSource]=[]
    @State private var message=""
    @State private var request=0
    private struct Radio:Decodable { let name:String;let url_resolved:String }
    private struct Videos:Decodable { let data:[Movie] }
    private struct Movie:Decodable { let name:String;let uuid:UUID }
    private struct Detail:Decodable {
        struct Playlist:Decodable { let playlistUrl:String }
        struct File:Decodable { let fileUrl:String }
        let streamingPlaylists:[Playlist]?
        let files:[File]?
    }
    private func fetch<T:Decodable>(_ endpoint:String,_ type:T.Type) async throws -> T {
        guard let url=URL(string:endpoint) else { throw URLError(.badURL) }
        var req=URLRequest(url:url,timeoutInterval:15)
        req.setValue("XingXianPro/10",forHTTPHeaderField:"User-Agent")
        let (data,response)=try await URLSession.shared.data(for:req)
        guard (response as? HTTPURLResponse)?.statusCode==200 else { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode(T.self,from:data)
    }
    var body:some View {
        List {
            Picker("平台",selection:$video) {
                Text("Radio Browser").tag(false);Text("PeerTube").tag(true)
            }.pickerStyle(.segmented).onChange(of:video){ _,_ in request=0;results=[];message="" }
            HStack {
                TextField(video ? "视频关键词":"电台名称",text:$query)
                Button("搜索"){ request+=1 }
            }
            if !message.isEmpty { Text(message).font(.footnote) }
            ForEach(results) { item in
                Button {
                    Task { @MainActor in
                        do {
                            var source=item
                            if item.kind == .video {
                                message="获取视频流…"
                                let detail=try await fetch(item.url.absoluteString,Detail.self)
                                guard let link=detail.streamingPlaylists?.first?.playlistUrl ?? detail.files?.first?.fileUrl,
                                      let actual=try StarSource.parse(link,name:item.name,kind:.video).first else {throw URLError(.unsupportedURL)}
                                source=actual
                            }
                            player.play(source);dismiss()
                        } catch { message="没有可用的 HTTPS 播放源，请换一项。" }
                    }
                } label:{Label(item.name,systemImage:"play.circle")}
            }
        }.modifier(CatGlass()).navigationTitle("在线发现")
        .task(id:request) {
            guard request>0 else {return}
            results=[];message="正在查询…"
            let q=query.addingPercentEncoding(withAllowedCharacters:.alphanumerics) ?? ""
            do {
                var list:[StarSource]=[]
                if video {
                    let url="https://framatube.org/api/v1/"+(q.isEmpty ? "videos?count=20":"search/videos?count=20&search="+q)
                    let response=try await fetch(url,Videos.self)
                    list=response.data.compactMap { m in
                        guard let u=URL(string:"https://framatube.org/api/v1/videos/"+m.uuid.uuidString.lowercased()) else {return nil}
                        return StarSource(name:m.name,kind:.video,url:u)
                    }
                } else {
                    var stations=[Radio]()
                    for mirror in ["de1","at1","nl1"] {
                        try Task.checkCancellation()
                        if let batch=try? await fetch("https://"+mirror+".api.radio-browser.info/json/stations/search?hidebroken=true&order=clickcount&reverse=true&limit=50&name="+q,[Radio].self) {
                            stations=batch;break
                        }
                    }
                    list=stations.compactMap { station in
                        try? StarSource.parse(station.url_resolved,name:station.name,kind:.radio).first
                    }
                }
                guard !Task.isCancelled else { return }
                results=list;message=list.isEmpty ? "没有结果，请换关键词。":"选择后在影音页播放，来源可用性由平台决定。"
            } catch { if !Task.isCancelled {message="平台暂时不可用，请稍后重试。"} }
        }
    }
}

struct CatAccounts:View {
    private let services=[("DeepSeek","https://chat.deepseek.com/"),("Google Gemini","https://gemini.google.com/"),("ChatGPT","https://chatgpt.com/"),("Grok","https://grok.com/"),("Claude","https://claude.ai/")]
    var body:some View {
        List {
            Section("生图 · 订阅授权") {
                ForEach(ImageGenProvider.offered(ImageGenProvider.subscriptions)) { item in
                    NavigationLink {ImageGenSubscriptionPage(provider:item)} label:{Label(item.listTitle,systemImage:"photo.on.rectangle")}
                }
            }
            Section("官方账号 · 在应用内登录") {
                ForEach(services.indices,id:\.self) { i in
                    NavigationLink(services[i].0) {
                        CatSite(url:URL(string:services[i].1)!).navigationTitle(services[i].0).navigationBarTitleDisplayMode(.inline)
                    }
                }
            }
            Text("网页会话保存在本机，请在对应网站退出。网页账号仅供官方页面使用。部分服务限制嵌入登录，无法登录时可在模型提供商中配置 API。星弦不提取网页凭证。").font(.footnote)
            Section("星弦模型接口"){
                NavigationLink("语音与视频 · 千问 Omni"){OmniSettings()}
                NavigationLink("图片生成与视觉服务"){ImageGenSettingsPage()}
                NavigationLink("文字与图片对话 · API Key"){ModelProvidersPage()}
            }

        }.modifier(CatGlass()).navigationTitle("模型服务")
    }
}
private struct CatSite:UIViewRepresentable {
    let url:URL
    func makeUIView(context:Context)->WKWebView {
        let config=WKWebViewConfiguration()
        config.websiteDataStore = .default()
        let web=WKWebView(frame:.zero,configuration:config)
        web.allowsBackForwardNavigationGestures=true
        web.load(URLRequest(url:url))
        return web
    }
    func updateUIView(_ web:WKWebView,context:Context){}
}

import UniformTypeIdentifiers
private struct DeskNote:FileDocument {
    static var readableContentTypes:[UTType] { [.json] }
    var data:Data
    init(target:String,text:String) {
        data=(try? JSONEncoder().encode(["app":target,"draft":text,"id":UUID().uuidString,"created":String(Int(Date().timeIntervalSince1970))])) ?? Data()
    }
    init(configuration:ReadConfiguration)throws { data=configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration:WriteConfiguration)throws->FileWrapper { FileWrapper(regularFileWithContents:data) }
}
struct CatDesk:View {
    @State private var target="Grok Build"
    @State private var text=""
    @State private var export=false
    @State private var status=""
    var body:some View {
        Form {
            Picker("桌面应用",selection:$target) {
                ForEach(["Grok Build","Codex","Antigravity","WorkBuddy"],id:\.self){ Text($0).tag($0) }
            }
            Section("任务草稿") {
                TextEditor(text:$text).frame(minHeight:140)
                Button("保存到 Mac 任务收件箱"){export=true}
                    .disabled(text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty || text.count>6000)
                Text(status)
            }
            Text("先在 Mac 运行 Anget Desk，选择你的私有 iCloud Drive 文件夹。保存到同一目录，Mac 确认后打开所选应用并复制草稿，由你粘贴发送。文件为明文，不要写入口令或密钥。")
        }.navigationTitle("桌面任务").fileExporter(isPresented:$export,document:DeskNote(target:target,text:text),contentType:.json,defaultFilename:"Anget-"+UUID().uuidString) { result in
            switch result {case .success:status="文件已保存，等待 Mac 端处理";case .failure(let e):status=e.localizedDescription}
        }
    }
}

extension View {
    @ViewBuilder func angetCapsule() -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular,in:Capsule())
        } else {
            self.background(.ultraThinMaterial,in:Capsule()).overlay(Capsule().stroke(.white.opacity(0.22)))
        }
    }
}
