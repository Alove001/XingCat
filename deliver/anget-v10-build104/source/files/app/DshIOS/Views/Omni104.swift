import SwiftUI
import Combine
import AVFoundation
import CoreImage

struct OmniSettings: View {
    @AppStorage("omni.workspace") var workspace = ""
    @AppStorage("omni.model") var model = "qwen3-omni-flash-realtime"
    @AppStorage("omni.voice") var voice = "Cherry"
    @State private var key = ""
    @State private var status = ""
    @State private var remove = false
    var body: some View {
        Form {
            Section("弥音与 Bot 共用 · 北京地域") {
                SecureField("百炼 API Key",text:$key).textInputAutocapitalization(.never).autocorrectionDisabled()
                Button("保存到本机钥匙串") {
                    let clean=key.trimmingCharacters(in:.whitespacesAndNewlines)
                    guard (20...512).contains(clean.count),!clean.contains(where:{$0.isWhitespace}) else{status="密钥格式不正确";return}
                    do { try XXVault.change(clean); key=""; NotificationCenter.default.post(name:.xxKeyChanged,object:nil);status="已保存" }
                    catch { status="保存失败" }
                }.disabled(!key.trimmingCharacters(in:.whitespacesAndNewlines).hasPrefix("sk-"))
                Text(status).font(.footnote)
                Button("删除共用密钥",role:.destructive){remove=true}
            }
            Section("实时通话 · 自动保存") {
                TextField("业务空间 ID（旧版北京地址可留空）",text:$workspace)
                LabeledContent("模型"){TextField("模型",text:$model)}
                LabeledContent("音色"){TextField("音色",text:$voice)}
                Button("恢复通话默认值"){model="qwen3-omni-flash-realtime";voice="Cherry"}
            }.textInputAutocapitalization(.never).autocorrectionDisabled()
            Text("使用支持 Omni 实时模型的百炼密钥。与弥音文字、生图共用，更换前请保留旧密钥。通话向百炼传输音频，视频另发送约每秒一帧，按服务商计费。Bot 仅传名称和角色，不同步聊天历史。")
        }.navigationTitle("千问语音与视频")
        .onAppear{status=((try? XXVault.read()) ?? "").isEmpty ? "尚未配置":"已配置，密钥不回显"}
        .confirmationDialog("同时清除弥音密钥？",isPresented:$remove){
            Button("删除",role:.destructive){ do {try XXVault.change(nil);NotificationCenter.default.post(name:.xxKeyChanged,object:nil);status="已删除"}catch{status="删除失败"} }
        }
    }
}

private final class OmniFrames:NSObject,AVCaptureVideoDataOutputSampleBufferDelegate,@unchecked Sendable {
    let session=AVCaptureSession()
    let queue=DispatchQueue(label:"xingcat.frames")
    let context=CIContext()
    var last=Date.distantPast
    var send:((Data)->Void)?
    private let gate=NSLock()
    private var epoch=0
    func token()->Int { gate.lock(); defer { gate.unlock() }; return epoch }
    func halt(){
        gate.lock(); epoch+=1; gate.unlock()
        queue.async { [self] in
            send=nil
            if session.isRunning { session.stopRunning() }
        }
    }
    func begin(_ token:Int, send:@escaping (Data)->Void){
        queue.async { [self] in
            gate.lock(); let current=epoch; gate.unlock()
            guard current==token else { return }
            self.send=send
            if !session.isRunning { session.startRunning() }
        }
    }
    func setup(_ position:AVCaptureDevice.Position) throws {
        guard let device=AVCaptureDevice.default(.builtInWideAngleCamera,for:.video,position:position) else {throw URLError(.resourceUnavailable)}
        let input=try AVCaptureDeviceInput(device:device)
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        session.automaticallyConfiguresApplicationAudioSession=false
        session.sessionPreset = .vga640x480
        session.inputs.forEach{session.removeInput($0)}
        guard session.canAddInput(input) else {throw URLError(.resourceUnavailable)}
        session.addInput(input)
        if session.outputs.isEmpty {
            let out=AVCaptureVideoDataOutput()
            out.alwaysDiscardsLateVideoFrames=true
            out.setSampleBufferDelegate(self,queue:queue)
            guard session.canAddOutput(out) else {throw URLError(.cannotCreateFile)}
            session.addOutput(out)
        }
        if let c=session.outputs.first?.connection(with:.video),c.isVideoRotationAngleSupported(90){c.videoRotationAngle=90}
    }
    func captureOutput(_ output:AVCaptureOutput,didOutput sampleBuffer:CMSampleBuffer,from connection:AVCaptureConnection) {
        guard -last.timeIntervalSinceNow >= 1,let buffer=CMSampleBufferGetImageBuffer(sampleBuffer) else{return}
        last=Date()
        if let jpg=context.jpegRepresentation(of:CIImage(cvPixelBuffer:buffer),colorSpace:CGColorSpaceCreateDeviceRGB(),options:[:]),jpg.count<500000 {send?(jpg)}
    }
}
private final class OmniPreviewLayer:UIView {
    override class var layerClass:AnyClass { AVCaptureVideoPreviewLayer.self }
}
private struct OmniPreview:UIViewRepresentable {
    let session:AVCaptureSession
    func makeUIView(context:Context)->UIView {
        let view=OmniPreviewLayer()
        let layer=view.layer as! AVCaptureVideoPreviewLayer
        layer.session=session;layer.videoGravity = .resizeAspectFill
        return view
    }
    func updateUIView(_ view:UIView,context:Context){}
}

@MainActor private final class OmniLine:ObservableObject {
    @Published var state="准备通话"
    @Published var words=""
    @Published var muted=false
    @Published var live=false
    @Published var busy=false
    @Published var preview=false
    let frames=OmniFrames()
    private let engine=AVAudioEngine(), speaker=AVAudioPlayerNode()
    private var socket:URLSessionWebSocketTask?
    private var generation=UUID()
    private var tap=false,active=false,front=true
    private var heard=false,interrupted=false
    private var pending=0
    private let output=AVAudioFormat(standardFormatWithSampleRate:24000,channels:1)!
    func finish(_ message:String="通话已结束"){
        generation=UUID(); live=false;busy=false;state=message
        socket?.cancel(with:.goingAway,reason:nil);socket=nil
        if tap {engine.inputNode.removeTap(onBus:0);tap=false}
        if engine.isRunning {engine.stop()}
        if speaker.engine != nil {speaker.stop()}
        frames.halt()
        preview=false
        if active {try? AVAudioSession.sharedInstance().setActive(false,options:.notifyOthersOnDeactivation);active=false}
    }
    func flip(){
        guard live,preview else{return}
        front.toggle()
        do {try frames.setup(front ? .front : .back)} catch {finish("镜头切换失败，请重拨")}
    }
    func begin(_ target:OmniTarget) async {
        guard !busy else{return}
        guard !CallCenter.shared.active else {state="请先结束已有语音通话";return}
        let id=UUID();generation=id;busy=true;state="正在连接千问…";words="";heard=false;muted=false;front=true;interrupted=false;pending=0
        let defaults=UserDefaults.standard
        let ws=defaults.string(forKey:"omni.workspace") ?? ""
        let model=defaults.string(forKey:"omni.model") ?? "qwen3-omni-flash-realtime"
        let voice=defaults.string(forKey:"omni.voice") ?? "Cherry"
        guard let key=try? XXVault.read(),!key.isEmpty, !voice.isEmpty,
              ws.isEmpty || ws.range(of:"^[a-zA-Z0-9-]{1,63}$",options:.regularExpression) != nil,
              model.range(of:"^qwen[a-zA-Z0-9.-]*omni[a-zA-Z0-9.-]*realtime[a-zA-Z0-9.-]*$",options:.regularExpression) != nil
        else {finish("请检查千问密钥、业务空间和实时模型");return}
        let host=ws.isEmpty ? "dashscope.aliyuncs.com":ws+".cn-beijing.maas.aliyuncs.com"
        guard let url=URL(string:"wss://"+host+"/api-ws/v1/realtime?model="+model) else {finish("地址错误");return}
        let mic=await AVCaptureDevice.requestAccess(for:.audio)
        guard id==generation else{return}
        guard mic else {finish("请在系统设置中允许麦克风");return}
        if target.video {
            let ok=await AVCaptureDevice.requestAccess(for:.video)
            guard id==generation else{return}
            guard ok else {finish("请在系统设置中允许相机");return}
        }
        XXPages.pauseWebAudio()
        NotificationCenter.default.post(name:.xxWebAudio,object:nil)
        var req=URLRequest(url:url,timeoutInterval:20)
        req.setValue("Bearer "+key,forHTTPHeaderField:"Authorization")
        let s=URLSession.shared.webSocketTask(with:req)
        socket=s;s.resume()
        Task { [weak self] in
            try? await Task.sleep(for:.seconds(20))
            if let self,self.generation==id,!self.live {self.finish("连接超时，请检查网络及模型权限")}
        }
        do {
            while id==generation {
                let msg=try await s.receive()
                guard generation==id else{return}
                let data:Data
                switch msg {case .data(let d):data=d;case .string(let t):data=Data(t.utf8);@unknown default:continue}
                guard let e=try JSONSerialization.jsonObject(with:data) as? [String:Any],let type=e["type"] as? String else{continue}
                switch type {
                case "session.created":
                    post(OmniWire.config(model:model,voice:voice,target:target))
                case "session.updated" where !live:
                    try activate(id,target.video); live=true;state="正在聆听"
                case "input_audio_buffer.speech_started":
                    interrupted=true
                    if live {speaker.stop();speaker.play()}
                    state="正在聆听";words=""
                case "input_audio_buffer.speech_stopped": state="正在思考…"
                case "response.created": interrupted=false;words=""
                case "response.audio.delta","response.output_audio.delta":
                    if live,!interrupted,let str=e["delta"] as? String,let chunk=Data(base64Encoded:str){play(chunk)}
                case "response.audio_transcript.delta","response.output_audio_transcript.delta":
                    if !interrupted {words += e["delta"] as? String ?? ""}
                case "response.done":
                    if let r=e["response"] as? [String:Any],r["status"] as? String == "failed" {finish("回复失败，请检查模型权限和余额");return}
                    state="已连接 · 可随时说话"
                case "error":
                    let code=(e["error"] as? [String:Any])?["code"] as? String ?? ""
                    finish("千问返回错误 "+String(code.prefix(48))+"，请检查密钥、模型和音色");return
                default:break
                }
            }
        } catch {if id==generation {finish("连接或音视频启动失败，请检查权限、网络和百炼配置")}}
    }
    private func post(_ obj:[String:Any]){
        guard let s=socket,let d=try? JSONSerialization.data(withJSONObject:obj) else{return}
        if pending>48 {finish("网络过慢，请重新连接");return}
        pending+=1
        let id=generation
        s.send(.string(String(decoding:d,as:UTF8.self))){ [weak self] err in
            Task { @MainActor in
                guard let self,self.generation==id else{return}
                self.pending-=1
                if err != nil {self.finish("通话连接中断")}
            }
        }
    }
    private func activate(_ id:UUID,_ video:Bool)throws {
        let session=AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord,mode:.videoChat,options:[.defaultToSpeaker,.allowBluetoothHFP])
        try session.setActive(true);active=true
        let input=engine.inputNode
        if speaker.engine==nil {engine.attach(speaker)}
        try? input.setVoiceProcessingEnabled(true)
        engine.connect(speaker,to:engine.mainMixerNode,format:output)
        engine.prepare()
        var source=input.outputFormat(forBus:0)
        if source.sampleRate<=0 || source.channelCount==0 { source=input.inputFormat(forBus:0) }
        guard source.sampleRate>0,source.channelCount>0,let pcm=AVAudioFormat(commonFormat:.pcmFormatInt16,sampleRate:16000,channels:1,interleaved:false),let converter=AVAudioConverter(from:source,to:pcm) else {throw URLError(.cannotDecodeRawData)}
        input.installTap(onBus:0,bufferSize:2048,format:source){ [weak self] buf,_ in
            guard let out=AVAudioPCMBuffer(pcmFormat:pcm,frameCapacity:AVAudioFrameCount(Double(buf.frameLength)*16000/source.sampleRate)+64) else{return}
            var used=false
            let status=converter.convert(to:out,error:nil){_,flag in
                if used {flag.pointee = .noDataNow;return nil}
                used=true;flag.pointee = .haveData;return buf
            }
            guard status != .error,out.frameLength>0,let ptr=out.int16ChannelData else{return}
            let chunk=Data(bytes:ptr[0],count:Int(out.frameLength)*2)
            Task { @MainActor in
                guard let self,self.generation==id,self.live,!self.muted else{return}
                self.post(["type":"input_audio_buffer.append","audio":chunk.base64EncodedString()])
                self.heard=true
            }
        }
        tap=true;try engine.start();speaker.play()
        if video {
            try frames.setup(.front)
            let token=frames.token()
            frames.begin(token){ [weak self] d in
                Task { @MainActor in
                    guard let self,self.generation==id,self.live,self.heard,!self.muted else{return}
                    self.post(["type":"input_image_buffer.append","image":d.base64EncodedString()])
                }
            }
            preview=true
        }
    }
    private func play(_ d:Data){
        guard let buf=OmniWire.decode(d,format:output) else{return}
        speaker.scheduleBuffer(buf);state="正在回答"
    }
}
struct OmniScreen:View {
    let target:OmniTarget
    @StateObject private var line=OmniLine()
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @State private var settings=false
    var body:some View {
        ZStack {
            LinearGradient(colors:[Color.indigo.opacity(0.65),.black],startPoint:.topLeading,endPoint:.bottomTrailing).ignoresSafeArea()
            if line.preview {OmniPreview(session:line.frames.session).ignoresSafeArea()}
            VStack(spacing:18) {
                Text(target.name).font(.title2.bold())
                Text(line.muted ? "已暂停上传":line.state).multilineTextAlignment(.center)
                Spacer()
                if !line.preview {CatMark().frame(width:116,height:116).clipShape(Circle())}
                Spacer()
                if !line.words.isEmpty {Text(line.words).lineLimit(5).truncationMode(.head).padding().background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:22))}
                if !line.busy {
                    Text(target.video ? "接通后将音频和约每秒一帧的画面发送给千问，返回语音与字幕。":"接通后将麦克风音频发送给千问，返回语音与字幕。").font(.footnote)
                    Button("千问通话设置"){settings=true}
                    Button(target.video ? "接通视频":"接通语音"){Task{await line.begin(target)}}.buttonStyle(.borderedProminent).tint(.white).foregroundStyle(Color(red:0.22,green:0.16,blue:0.42))
                }
                HStack(spacing:24){
                    if line.live {
                        Button {line.muted.toggle()} label:{Image(systemName:line.muted ? "mic.slash.fill":"mic.fill").frame(width:52,height:52).background(.thinMaterial,in:Circle())}.accessibilityLabel(line.muted ? "恢复上传":"暂停上传")
                        if target.video {Button {line.flip()} label:{Image(systemName:"camera.rotate").frame(width:52,height:52).background(.thinMaterial,in:Circle())}.accessibilityLabel("切换镜头")}
                    }
                    Button {line.finish();dismiss()} label:{Image(systemName:"phone.down.fill").frame(width:64,height:64).background(.red,in:Circle())}.accessibilityLabel("挂断").accessibilityAddTraits(.isButton)
                }
            }.padding().shadow(radius:3)
        }.foregroundStyle(.white).preferredColorScheme(.dark)
        .sheet(isPresented:$settings){NavigationStack {OmniSettings().toolbar{Button("完成"){settings=false}}}}
        .onDisappear{line.finish()}
        .onChange(of:phase){_,p in if p == .background {line.finish("已转入后台，通话结束")}}
        .onReceive(NotificationCenter.default.publisher(for:AVAudioSession.interruptionNotification)){ note in
            guard line.busy else { return }
            let raw=note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            if raw==AVAudioSession.InterruptionType.began.rawValue { line.finish("通话被系统中断") }
        }
    }
}

import WebKit
struct MusicPortal104: View {
    @ObservedObject var player:StarPlayer
    @AppStorage("music104.feeds") private var feeds=""
    @State private var draft=""
    @State private var query=""
    @State private var current=""
    @State private var items=[StarSource]()
    @State private var info=""
    @State private var website=false
    var body:some View {
        List {
            Button {player.interruptForVoice();website=true} label: {Label("YouTube Music · 官方网页",systemImage:"play.rectangle")}
            Section("订阅自己的 HTTPS M3U 歌单") {
                TextField("https://…/list.m3u",text:$draft).textInputAutocapitalization(.never).keyboardType(.URL)
                Button("订阅并读取"){
                    let input=draft.trimmingCharacters(in:.whitespacesAndNewlines)
                    guard let u=URL(string:input),u.scheme=="https",u.host != nil,u.password==nil,u.user==nil,u.query==nil,u.fragment==nil,!input.contains("\n") else{info="请使用不带凭据的 HTTPS 地址";return}
                    var list=feeds.components(separatedBy:"\n").filter{!$0.isEmpty && $0 != input}
                    list.insert(input,at:0);feeds=list.prefix(20).joined(separator:"\n")
                    current=input;draft=""
                }
                ForEach(feeds.components(separatedBy:"\n").filter{!$0.isEmpty},id:\.self){ link in
                    Button(link){current=link}.lineLimit(1).swipeActions {
                        Button("退订",role:.destructive){
                            feeds=feeds.components(separatedBy:"\n").filter{$0 != link}.joined(separator:"\n")
                            if current==link {current="";items=[];info=""}
                        }
                    }
                }
            }
            Text(info).font(.footnote)
            if !items.isEmpty {
                TextField("在歌单中搜索",text:$query)
                Button("加入媒体库"){do{try player.add(items); info="已导入"}catch{info="未导入，请检查重复项或存储"}}
                ForEach(items.filter{query.isEmpty || $0.name.localizedCaseInsensitiveContains(query)}){ song in
                    Button {player.play(song)} label:{Label(song.name,systemImage:"play.circle")}
                }
            }
        }.navigationTitle("音乐平台").sheet(isPresented:$website){
            NavigationStack { MusicWeb104().navigationTitle("YouTube Music").navigationBarTitleDisplayMode(.inline).toolbar{Button("关闭"){website=false}} }
        }.task(id:current){
            guard let url=URL(string:current),!current.isEmpty else{return}
            items=[]; info="读取歌单…"
            do {
                let (bytes,res)=try await URLSession.shared.bytes(from:url)
                guard res.url?.scheme=="https",(res as? HTTPURLResponse)?.statusCode==200 else{throw URLError(.badServerResponse)}
                var data=Data()
                var chunk=Data()
                chunk.reserveCapacity(16384)
                for try await byte in bytes {
                    chunk.append(byte)
                    if chunk.count==16384 {
                        data.append(chunk)
                        chunk.removeAll(keepingCapacity:true)
                        guard data.count<=262144 else {throw URLError(.dataLengthExceedsMaximum)}
                    }
                }
                data.append(chunk)
                guard data.count<=262144 else {throw URLError(.dataLengthExceedsMaximum)}
                try Task.checkCancellation()
                items=try StarSource.parse(String(decoding:data,as:UTF8.self),name:"",kind:.music)
                info="共 \(items.count) 首"
            } catch {if !Task.isCancelled {info="读取失败，请提供 256 KB 以内含 HTTPS 直链的 M3U 歌单"}}
        }
    }
}
private struct MusicWeb104:UIViewRepresentable {
    class Delegate:NSObject,WKNavigationDelegate {
        func webView(_ webView:WKWebView,decidePolicyFor action:WKNavigationAction,decisionHandler:@escaping(WKNavigationActionPolicy)->Void){
            guard let url=action.request.url,url.scheme=="https",let host=url.host,
                  host=="youtube.com" || host.hasSuffix(".youtube.com") || host=="accounts.google.com" || host=="consent.google.com" else {decisionHandler(.cancel);return}
            decisionHandler(.allow)
        }
    }
    func makeCoordinator()->Delegate {Delegate()}
    func makeUIView(context:Context)->WKWebView {
        let config=WKWebViewConfiguration();config.allowsInlineMediaPlayback=true
        config.websiteDataStore = .nonPersistent()
        let web=WKWebView(frame:.zero,configuration:config)
        web.navigationDelegate=context.coordinator;web.allowsBackForwardNavigationGestures=true
        web.load(URLRequest(url:URL(string:"https://music.youtube.com/")!));return web
    }
    func updateUIView(_ view:WKWebView,context:Context){}
}
