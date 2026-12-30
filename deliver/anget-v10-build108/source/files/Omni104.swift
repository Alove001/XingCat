import SwiftUI
import Combine
import ActivityKit
import AVFoundation
import CoreImage

struct OmniSettings: View {
    @StateObject private var probe=OmniLine()
    @AppStorage("omni.region") var region="cn-beijing"
    @AppStorage("omni.workspace") var workspace = ""
    @AppStorage("omni.model") var model = "qwen3-omni-flash-realtime-2025-09-15"
    @AppStorage("omni.voice") var voice = "Cherry"
    @AppStorage("omni.cloudVAD") private var cloudVAD=false
    @State private var key = ""
    @State private var status = ""
    @State private var remove = false
    var body: some View {
        Form {
            Section("弥音与 Bot 共用") {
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
                Picker("百炼地域",selection:$region){
                    Text("北京").tag("cn-beijing")
                    Text("新加坡").tag("ap-southeast-1")
                }
                Menu("选择模型和推荐音色"){
                    Button("Qwen 3.8 Flash · Tina"){model="qwen3.8-omni-flash-realtime";voice="Tina"}
                    Button("Qwen 3.5 Flash · Tina"){model="qwen3.5-omni-flash-realtime";voice="Tina"}
                    Button("Qwen 3 Flash · Cherry"){model="qwen3-omni-flash-realtime-2025-09-15";voice="Cherry"}
                }
                TextField("业务空间 ID（使用旧地址可留空）",text:$workspace)
                LabeledContent("模型"){TextField("模型",text:$model)}
                LabeledContent("音色"){TextField("音色",text:$voice)}
                Toggle("由千问自动断句",isOn:$cloudVAD)
                Text(cloudVAD ? "云端判断说话结束，支持打断。若一直聆听，请关闭此项。" : "手机检测语音，停顿约 0.7 秒后自动发送。播放期间暂停收音上传，等回复结束再说下一句。").font(.footnote)
                Button("恢复通话默认值"){model="qwen3-omni-flash-realtime-2025-09-15";voice="Cherry"}
            }.textInputAutocapitalization(.never).autocorrectionDisabled()
            Section("验证已保存的配置"){
                Button(probe.busy ? "测试中…":"测试千问连接"){Task{await probe.begin(OmniTarget(name:"连接测试",video:false),probe:true)}}.disabled(probe.busy || !key.isEmpty)
                Text(probe.state=="准备通话" ? "仅建立模型会话，不打开相机或麦克风。修改密钥请先保存。" : probe.state).font(.footnote)
            }
            Text("使用支持 Omni 实时模型的百炼密钥。与弥音文字、生图共用，更换前请保留旧密钥。通话向百炼传输音频，视频另发送约每秒一帧，按服务商计费。Bot 仅传名称和角色，不同步聊天历史。")
        }.navigationTitle("千问语音与视频")
        .onDisappear{probe.finish()}
        .onAppear{if model=="qwen3-omni-flash-realtime"{model="qwen3-omni-flash-realtime-2025-09-15"};status=((try? XXVault.read()) ?? "").isEmpty ? "尚未配置":"已配置，密钥不回显"}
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
    @Published var state="准备通话" { didSet { syncIsland() } }
    @Published var connected:Date?
    @Published var closeRequested=false
    @Published var sentence=""
    @Published var notice=""
    @Published var islandNotice=""
    private var spoken=Spoken107()
    private var outgoing:OmniTarget?
    private var activity:Activity<CallActivityAttributes>?
    private var previous:CallActivityAttributes.ContentState?
    private var transition:Task<Void,Never>?
    private var dialing=Date()
    private var submitted=0
    func dispatch(_ text:String,via send:(String)->Bool)->Bool {
        let prompt=text.trimmingCharacters(in:.whitespacesAndNewlines)
        guard live,outgoing?.room?.botID != nil,!prompt.isEmpty else{return false}
        guard send(prompt) else{notice="会话已变更，未发送";return false}
        submitted+=1;notice="已提交给当前 Bot，请回对话查看执行进度"
        sentence=""
        return true
    }
    private func syncIsland(){
        guard let target=outgoing else{return}
        let phase:CallActivityAttributes.ContentState.Phase
        if !live {phase = .connecting}
        else if call.playing>0 {phase = .speaking}
        else if call.waiting || state.contains("思考") || state.contains("回复中") {phase = .thinking}
        else {phase = .listening}
        let value=CallActivityAttributes.ContentState(phase:phase,muted:muted,startedAt:connected ?? dialing)
        guard value != previous else{return}
        let first=previous==nil
        previous=value
        let content=ActivityContent(state:value,staleDate:nil)
        if first {
            guard ActivityAuthorizationInfo().areActivitiesEnabled else{islandNotice="系统实时活动未开启";return}
            for stale in Activity<CallActivityAttributes>.activities {Task{await stale.end(nil,dismissalPolicy:.immediate)}}
            let attributes=CallActivityAttributes(title:target.video ? "星弦 · 视频通话":"星弦 · 语音通话",avatar:nil)
            do {activity=try Activity.request(attributes:attributes,content:content)}
            catch {islandNotice="实时活动不可用，通话仍可继续"}
        } else if let activity {
            let pendingUpdate=transition
            transition=Task{await pendingUpdate?.value;await activity.update(content)}
        }
    }
    private func closeIsland(){
        CallActivityBridge.onToggleMute=nil
        CallActivityBridge.onHangUp=nil
        if let activity {
            let pendingUpdate=transition
            Task{await pendingUpdate?.value;await activity.end(nil,dismissalPolicy:.immediate)}
        }
        activity=nil;previous=nil;transition=nil
    }
    @Published var words=""
    @Published var muted=false
    @Published var live=false
    @Published var busy=false
    @Published var preview=false
    @Published var rehearsing=false
    @Published var frontCamera=false
    let frames=OmniFrames()
    private let engine=AVAudioEngine(), speaker=AVAudioPlayerNode()
    private static let network=URLSession(configuration:.ephemeral,delegate:XXNoRedirect(),delegateQueue:nil)
    private var socket:URLSessionWebSocketTask?
    private var generation=UUID()
    private var tap=false,active=false,front=false
    private var pending=0
    @Published var meter=0.0
    @Published var hint=""
    private var local=true
    private var call=OmniCall106()
    private var lastCapture=Date(),lastLoud=Date(),lastMeter=Date()
    private var deadline:Date?
    private var playEpoch=0,errors=0
    private var playbackDeadline:Date?
    private func publish(){muted=call.muted;words=call.words;state=call.state}
    func pauseInput(){
        guard live else{return}
        let clear=call.setMuted(!call.muted)
        meter=0;hint="";lastLoud=Date();publish()
        for event in clear {post(event)}
    }
    private func watchInput(_ id:UUID){
        lastCapture=Date();lastLoud=lastCapture
        Task { @MainActor [weak self] in
            while true {
                try? await Task.sleep(nanoseconds:1_000_000_000)
                guard let self,self.generation==id,self.live else{return}
                let now=Date()
                self.call.tick(at:now)
                if self.call.state != self.state {self.publish()}
                if let limit=self.deadline,now>limit {
                    self.finish(self.call.committing ? "音频未获千问确认，请重拨" : "千问未返回回复，请检查网络后重拨");return
                }
                if let limit=self.playbackDeadline,now>limit,self.call.playing>0 {
                    self.finish("播放设备没有响应，请检查音频输出后重拨");return
                }
                if self.call.muted || self.call.holding(at:now) {self.lastLoud=now;continue}
                if now.timeIntervalSince(self.lastCapture)>4 {
                    self.finish("未收到麦克风数据，请检查输入设备后重拨");return
                }
                if now.timeIntervalSince(self.lastLoud)>6 {
                    self.hint="输入音量低，请靠近麦克风或断开蓝牙耳机"
                }
            }
        }
    }
    private func apply(_ actions:[OmniCall106.Action]){
        for action in actions {
            switch action {
            case .send(let event): post(event)
            case .play(let data): play(data)
            case .stopPlayback:
                playEpoch+=1;playbackDeadline=nil;speaker.stop();speaker.play()
            case .close(let message): finish(message);return
            }
        }
        publish()
    }
    private func capture(_ data:Data?) {
        lastCapture=Date()
        guard let data else {
            errors+=1
            if errors>=8 {finish("麦克风音频转换失败，请切换输入设备后重拨")}
            return
        }
        errors=0
        let db=OmniTurn106.level(data)
        if db > -50 {lastLoud=lastCapture;hint=""}
        if lastCapture.timeIntervalSince(lastMeter)>0.09 {
            lastMeter=lastCapture;meter=min(1,max(0,(db+65)/55))
        }
        let before=call.committing
        apply(call.capture(data))
        if call.committing && !before {meter=0;deadline=Date().addingTimeInterval(10)}
    }
    private let output=AVAudioFormat(standardFormatWithSampleRate:24000,channels:1)!
    func finish(_ message:String="通话已结束"){
        if let target=outgoing {
            outgoing=nil
            closeIsland()
            CallNote107.save(target,connected:connected,tasks:submitted)
            if target.room == .companion {XXPages.calls107()}
        }
        connected=nil;muted=false;sentence="";rehearsing=false;frontCamera=false
        generation=UUID(); live=false;busy=false;state=message
        call.hangup();deadline=nil;playEpoch+=1
        playbackDeadline=nil;meter=0;hint="";errors=0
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
        frontCamera=front
        if rehearsing {return}
        do {try frames.setup(front ? .front : .back)} catch {finish("镜头切换失败，请重拨")}
    }
    /// Simulator-only rehearsal. No key, microphone, camera, socket, or call history.
    func rehearse(_ target:OmniTarget){
        guard !busy else{return}
        call=OmniCall106();call.local=true
        rehearsing=true;busy=true;live=true;preview=target.video
        connected=Date();muted=false;front=false;frontCamera=false
        cue("正在聆听","")
    }
    func cue(_ state:String,_ words:String){
        guard rehearsing,live else{return}
        call.rehearse(state:state,words:words)
        publish()
    }
    func begin(_ target:OmniTarget,probe:Bool=false) async {
        guard !busy else{return}
        guard probe || !CallCenter.shared.active else {state="请先结束已有语音通话";return}
        if !probe {
            guard CallActivityBridge.onHangUp == nil else{state="已有通话进行中";return}
            if let refusal=Wellbeing.shared.callRefusal(botId:target.room?.botID){state=refusal;return}
            outgoing=target;dialing=Date()
            CallActivityBridge.onToggleMute={ [weak self] in self?.pauseInput() }
            CallActivityBridge.onHangUp={ [weak self] in self?.finish();self?.closeRequested=true }
        }
        let id=UUID();generation=id;busy=true;state="正在连接千问…";words="";muted=false;front=false;pending=0
        call=OmniCall106()
        let defaults=UserDefaults.standard
        local = !defaults.bool(forKey:"omni.cloudVAD")
        call.local=local
        let ws=defaults.string(forKey:"omni.workspace") ?? ""
        var model=(defaults.string(forKey:"omni.model") ?? "qwen3-omni-flash-realtime-2025-09-15").trimmingCharacters(in:.whitespacesAndNewlines)
        if model=="qwen3-omni-flash-realtime"{model="qwen3-omni-flash-realtime-2025-09-15"}
        let voice=(defaults.string(forKey:"omni.voice") ?? "Cherry").trimmingCharacters(in:.whitespacesAndNewlines)
        guard let key=try? XXVault.read(),!key.isEmpty, !voice.isEmpty,
              model.range(of:"^qwen[a-zA-Z0-9.-]*omni[a-zA-Z0-9.-]*realtime[a-zA-Z0-9.-]*$",options:.regularExpression) != nil
        else {finish("请先保存百炼密钥，并检查实时模型和音色");return}
        guard !key.hasPrefix("sk-sp-") else{finish("请换用支持实时通话的百炼按量密钥");return}
        let host:String
        do {host=try Endpoint105.host(ws,defaults.string(forKey:"omni.region") ?? "cn-beijing",model:model)}
        catch {finish(error.localizedDescription);return}
        guard let url=URL(string:"wss://"+host+"/api-ws/v1/realtime?model="+model) else {finish("地址错误");return}
        if !probe {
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
        }
        var req=URLRequest(url:url,timeoutInterval:20)
        req.setValue("Bearer "+key,forHTTPHeaderField:"Authorization")
        let s=Self.network.webSocketTask(with:req)
        socket=s;state="正在连接 "+model;s.resume()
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
                    state="正在验证音色与会话配置"
                    post(OmniWire.config(model:model,voice:voice,target:target,local:local))
                case "session.updated" where !live:
                    if probe {finish("连接成功 · "+model+" · "+voice);return}
                    do {try activate(id,target.video)} catch {
                        let ns=error as NSError
                        finish("千问已连接，设备启动失败 · "+ns.domain+" "+String(ns.code));return
                    }
                    connected=Date();live=true;state="正在聆听";watchInput(id)
                case "conversation.item.input_audio_transcription.completed":
                    if live,target.room?.botID != nil,let text=spoken.accept(e) {sentence=text;notice=""}
                case "conversation.item.input_audio_transcription.failed":
                    notice="语音转写失败，可手动填写指令"
                default:
                    let before=call.waiting
                    apply(call.handle(e))
                    if call.closed {return}
                    if type=="input_audio_buffer.committed", before, !call.committing {deadline=Date().addingTimeInterval(24)}
                    if type=="response.done" {deadline=nil}
                    if call.playing>0 {deadline=Date().addingTimeInterval(24)}
                }
            }
        } catch {if id==generation {let code=(s.response as? HTTPURLResponse)?.statusCode ?? 0
            if code>101 {finish("HTTP "+String(code)+" · "+Endpoint105.reason(code))}
            else {finish("连接中断 · "+String((error as NSError).code)+" · 请检查网络、地域及业务空间 ID")}}}
    }
    private func post(_ obj:[String:Any]){
        guard let s=socket,let d=try? JSONSerialization.data(withJSONObject:obj) else{return}
        // A 16 second sentence produces far more than 48 append packets.
        if pending>480 {finish("网络过慢，请重新连接");return}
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
        try session.setCategory(.playAndRecord,mode:local ? .default : .videoChat,options:[.defaultToSpeaker,.allowBluetoothHFP])
        try session.setActive(true);active=true
        let input=engine.inputNode
        if speaker.engine==nil {engine.attach(speaker)}
        if !local {try input.setVoiceProcessingEnabled(true)}
        engine.connect(speaker,to:engine.mainMixerNode,format:output)
        engine.prepare()
        let capture=OmniCapture106()
        var rate=input.outputFormat(forBus:0).sampleRate
        if rate<=0 {rate=input.inputFormat(forBus:0).sampleRate}
        guard rate>0 else{throw URLError(.cannotDecodeRawData)}
        input.installTap(onBus:0,bufferSize:1024,format:nil){ [weak self] buf,_ in
            let chunk=capture.read(buf)
            Task { @MainActor in
                guard let self,self.generation==id,self.live,!self.call.muted else{return}
                self.capture(chunk)
            }
        }
        tap=true;try engine.start();speaker.play()
        if video {
            try frames.setup(.back)
            let token=frames.token()
            frames.begin(token){ [weak self] d in
                Task { @MainActor in
                    guard let self,self.generation==id,self.live,!self.call.muted else{return}
                    self.call.frame(d)
                }
            }
            preview=true
        }
    }
    private func play(_ d:Data){
        guard let buf=OmniWire.decode(d,format:output) else{finish("语音数据解码失败");return}
        guard engine.isRunning else{finish("音频设备已切换，请重新接通");return}
        let epoch=playEpoch
        if !speaker.isPlaying {speaker.play()}
        if local {deadline=Date().addingTimeInterval(24)}
        playbackDeadline=max(Date(),playbackDeadline ?? Date().addingTimeInterval(5)).addingTimeInterval(Double(buf.frameLength)/output.sampleRate)
        speaker.scheduleBuffer(buf,completionCallbackType:.dataPlayedBack){ [weak self] _ in
            Task { @MainActor in
                guard let self,self.playEpoch==epoch,self.live else{return}
                self.call.playedBack()
                if self.call.playing==0 {self.playbackDeadline=nil}
                self.publish()
            }
        }
    }
}

struct OmniScreen:View {
    let target:OmniTarget
    var submit:((String)->Bool)? = nil
    @State private var started=false
    @State private var editing=false
    @State private var draft=""
    @StateObject private var line=OmniLine()
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @State private var settings=false
    @State private var immersive=false
    @Environment(\.verticalSizeClass) private var vertical
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var hiddenChrome:Bool { target.video && line.live && immersive }
    private var shortVideo:Bool {target.video && vertical == .compact}
    private func toggleChrome(){
        guard target.video,line.live else{return}
        withAnimation(reduceMotion ? nil : .easeInOut(duration:0.2)){immersive.toggle()}
    }
    var body:some View {
        ZStack {
            LinearGradient(colors:[Color.indigo.opacity(0.65),.black],startPoint:.topLeading,endPoint:.bottomTrailing).ignoresSafeArea()
            if line.preview {
                Group {
                    if line.rehearsing { SimulatedVideo108(front:line.frontCamera) }
                    else { OmniPreview(session:line.frames.session) }
                }.ignoresSafeArea()
                    .onTapGesture{toggleChrome()}
                LinearGradient(colors:[.black.opacity(0.58),.clear,.clear,.black.opacity(0.68)],startPoint:.top,endPoint:.bottom)
                    .ignoresSafeArea().allowsHitTesting(false)
            }
            VStack(spacing:shortVideo ? 5 : 14) {
                if !hiddenChrome {
                HStack(spacing:12) {
                    VStack(alignment:target.video ? .leading : .center,spacing:6) {
                        HStack {
                            Image(systemName:target.video ? "video.fill":"phone.fill")
                            Text(target.name).font(.title2.bold()).lineLimit(1)
                            if let start=line.connected {Text(timerInterval:start...Date.distantFuture,countsDown:false).monospacedDigit().frame(width:80)}
                        }
                        if !line.islandNotice.isEmpty {Text(line.islandNotice).font(.caption)}
                        Text(line.muted ? "已暂停上传":line.state).multilineTextAlignment(target.video ? .leading : .center)
                        if target.video && line.live {Text(line.frontCamera ? "前置镜头":"后置镜头").font(.caption)}
                    }
                    if target.video {
                        Spacer(minLength:0)
                        if line.live {
                            Button(action:toggleChrome){Image(systemName:"arrow.up.left.and.arrow.down.right").frame(width:44,height:44).background(.thinMaterial,in:Circle())}
                                .accessibilityLabel("收起通话界面")
                        }
                    }
                }
                }
                if target.video {
                    FloatingVideoPet108(mood:.choose(live:line.live,busy:line.busy,muted:line.muted,state:line.state,words:line.words),toggle:toggleChrome)
                        .frame(minHeight:66)
                } else {
                    Spacer()
                    CatMark().frame(width:116,height:116).clipShape(Circle())
                    Spacer()
                }
                if !hiddenChrome {
                if line.live {
                    ProgressView(value:line.meter).tint(.mint).frame(width:148).accessibilityLabel("麦克风音量")
                    if !line.hint.isEmpty {Text(line.hint).font(.footnote).multilineTextAlignment(.center)}
                }
                if !line.words.isEmpty && !(shortVideo && submit != nil) {Text(line.words).lineLimit(shortVideo ? 1 : (target.video ? 3 : 5)).truncationMode(.head).padding().background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:22))}
                if line.live,submit != nil {
                    VStack(spacing:6) {
                        if !line.notice.isEmpty {Text(line.notice).font(.caption)}
                        Button {draft=line.sentence;editing=true} label:{
                            HStack {
                                Image(systemName:"checklist")
                                Text(line.sentence.isEmpty ? "下达任务或创建子 Bot":line.sentence).lineLimit(2)
                                Spacer()
                                Image(systemName:"chevron.right")
                            }.padding(14).background(.thinMaterial,in:RoundedRectangle(cornerRadius:20))
                        }
                    }
                }
                if !line.busy {Button("千问通话设置"){settings=true}}
                else if !shortVideo {Text(target.video ? "千问接收麦克风和约每秒一帧画面":"千问接收麦克风音频").font(.caption)}
                if line.rehearsing {
                    ScrollView(.horizontal,showsIndicators:false) {
                        HStack {
                            Button("模拟聆听"){line.cue("正在聆听","")}
                            Button("模拟思考"){line.cue("千问正在思考","")}
                            Button("模拟开心"){line.cue("正在回答","哈哈，太好了")}
                            Button("模拟安慰"){line.cue("正在回答","别难过，抱抱")}
                            Button("模拟害羞"){line.cue("正在回答","有点害羞")}
                            Button("模拟惊喜"){line.cue("正在回答","哇，没想到")}
                        }.font(.caption)
                    }.accessibilityLabel("模拟字幕")
                }
                }
                HStack(spacing:24){
                    if hiddenChrome {
                        Button(action:toggleChrome){Image(systemName:"arrow.down.right.and.arrow.up.left").frame(width:48,height:48).background(.thinMaterial,in:Circle())}
                            .accessibilityLabel("恢复通话界面")
                    }
                    if line.live {
                        Button {line.pauseInput()} label:{Image(systemName:line.muted ? "mic.slash.fill":"mic.fill").frame(width:52,height:52).background(.thinMaterial,in:Circle())}.accessibilityLabel(line.muted ? "恢复上传":"暂停上传")
                        if target.video && !hiddenChrome {Button {line.flip()} label:{Image(systemName:"camera.rotate").frame(width:52,height:52).background(.thinMaterial,in:Circle())}.accessibilityLabel("切换镜头")}
                    }
                    Button {line.finish();dismiss()} label:{
                        VStack(spacing:5){
                            Image(systemName:"phone.down.fill").font(.title2).frame(width:64,height:64).background(line.live ? Color.green:Color.red,in:Circle())
                            Text(line.live ? "已接通 · 挂断":"未接通 · 关闭").font(.caption.bold())
                        }
                    }.accessibilityLabel(line.live ? "已接通，挂断":"未接通，取消并关闭")
                }
            }.padding(.horizontal,16).padding(.vertical,shortVideo ? 2 : 14).shadow(radius:3)
        }.foregroundStyle(.white).preferredColorScheme(.dark)
        .sheet(isPresented:$settings){NavigationStack {OmniSettings().toolbar{Button("完成"){settings=false}}}}
        .task {
            guard !started,!Task.isCancelled else{return}
            started=true
            #if targetEnvironment(simulator)
            if ProcessInfo.processInfo.arguments.contains("-xxVideoRehearsal108"), target.video {
                line.rehearse(target)
                return
            }
            #endif
            await line.begin(target)
        }
        .sheet(isPresented:$editing){
            NavigationStack{
                Form {
                    Section("发给"+target.name) {
                        TextField("输入任务或修改转写",text:$draft,axis:.vertical).lineLimit(2...6)
                        Button("创建子 Bot"){draft="请创建一个子 Bot，职责如下："+draft}
                    }
                    Section {
                        Button("确认发送给当前 Bot"){
                            if let submit,line.dispatch(draft,via:submit){editing=false;draft=""}
                        }.disabled(!line.live || draft.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                    } footer:{Text("只发送上面的文字。任务进度和授权请求会显示在原对话里。")}
                }.navigationTitle("确认指令").toolbar{Button("取消"){editing=false}}
            }.presentationDetents([.medium,.large])
        }
        .onChange(of:line.live){_,live in if !live {editing=false}}
        .onChange(of:line.closeRequested){_,close in if close {editing=false;dismiss()}}
        .onDisappear{line.finish()}
        .onChange(of:phase){_,p in if p == .background && (target.video || !line.live) {line.finish("已转入后台，通话结束")}}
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
    var initial=""
    @AppStorage("music104.feeds") private var feeds=""
    @State private var draft=""
    @State private var query=""
    @State private var current=""
    @State private var items=[StarSource]()
    @State private var info=""
    @State private var website=false
    @State private var webURL=URL(string:"https://music.youtube.com/")!
    var body:some View {
        List {
            NavigationLink {CloudMusic105(player:player)} label:{Label("网易云音乐",systemImage:"music.note")}
            Button {player.interruptForVoice();webURL=URL(string:"https://music.youtube.com/")!;website=true} label: {Label("YouTube Music · 官方网页",systemImage:"play.rectangle")}
            Section("YouTube 链接或 HTTPS M3U 歌单") {
                TextField("https://…/list.m3u",text:$draft).textInputAutocapitalization(.never).keyboardType(.URL)
                Button("打开链接或订阅歌单"){
                    let input=draft.trimmingCharacters(in:.whitespacesAndNewlines)
                    if let link=CloudTrack105.link(input){player.interruptForVoice();webURL=link;website=true;return}
                    if let link=Route105.find(input),Route105.parse(link) == .youtube {
                        player.interruptForVoice();webURL=link;website=true;return
                    }
                    if let link=URL(string:input),let kind=Route105.parse(link),kind == .audio || kind == .video {
                        Shelf105.shared.open(Pick105(link,origin:"音乐平台"),player:player);info="已交给播放器，返回影音页查看";return
                    }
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
        }.navigationTitle("音乐平台").onAppear{if draft.isEmpty {draft=initial}}.sheet(isPresented:$website){
            NavigationStack { Group {if Route105.parse(webURL) == .netease {CloudWeb105(address:webURL)} else {MusicWeb104(address:webURL)}}.navigationTitle(Route105.parse(webURL) == .netease ? "网易云音乐":(webURL.host=="music.youtube.com" ? "YouTube Music":"YouTube")).navigationBarTitleDisplayMode(.inline).toolbar{Button("关闭"){website=false}} }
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
struct MusicWeb104:UIViewRepresentable {
    let address:URL
    class Delegate:NSObject,WKNavigationDelegate {
        func webView(_ webView:WKWebView,decidePolicyFor action:WKNavigationAction,decisionHandler:@escaping(WKNavigationActionPolicy)->Void){
            if action.request.url?.absoluteString=="about:blank" {decisionHandler(.allow);return}
            if action.targetFrame?.isMainFrame==false,["https","about","blob","data"].contains(action.request.url?.scheme ?? "") {decisionHandler(.allow);return}
            guard let url=action.request.url,url.scheme=="https",let host=url.host?.lowercased(),
                  host=="youtu.be" || host=="youtube.com" || host.hasSuffix(".youtube.com") || host=="accounts.google.com" || host=="consent.google.com"
                  || (host=="www.google.com" && url.path.hasPrefix("/sorry")) else {decisionHandler(.cancel);return}
            if action.targetFrame==nil {decisionHandler(.cancel);webView.load(action.request);return}
            decisionHandler(.allow)
        }
        func webView(_ webView:WKWebView,didFailProvisionalNavigation navigation:WKNavigation!,withError error:Error){
            let failure=error as NSError
            guard failure.code != NSURLErrorCancelled else{return}
            // A blocked redirect away from a page that is already showing leaves that page in place.
            if failure.domain=="WebKitErrorDomain",failure.code==102,webView.backForwardList.currentItem != nil {return}
            webView.loadHTMLString("<meta name=viewport content='width=device-width'><p>无法加载 YouTube，请检查网络和地区可用性。</p>",baseURL:nil)
        }
    }
    func makeCoordinator()->Delegate {Delegate()}
    func makeUIView(context:Context)->WKWebView {
        let config=WKWebViewConfiguration();config.allowsInlineMediaPlayback=true
        config.websiteDataStore = .default()
        let web=WKWebView(frame:.zero,configuration:config)
        web.navigationDelegate=context.coordinator;web.allowsBackForwardNavigationGestures=true
        web.load(URLRequest(url:address));return web
    }
    func updateUIView(_ view:WKWebView,context:Context){}
    static func dismantleUIView(_ web:WKWebView,coordinator:Delegate){web.stopLoading();web.pauseAllMediaPlayback(completionHandler:nil)}
}

enum Qwen105 {
    static func recognize(_ wav:Data) async throws ->String {
        let defaults=UserDefaults.standard
        let host=try Endpoint105.host(defaults.string(forKey:"omni.workspace") ?? "",defaults.string(forKey:"omni.region") ?? "cn-beijing",model:"qwen3-asr-flash")
        let key=try XXVault.read()
        guard !key.isEmpty,!key.hasPrefix("sk-sp-") else{throw Issue105("请配置百炼按量密钥")}
        guard wav.count<=7400000 else{throw Issue105("录音太长，请分段说话")}
        var request=URLRequest(url:URL(string:"https://"+host+"/compatible-mode/v1/chat/completions")!,timeoutInterval:45)
        request.httpMethod="POST"
        request.setValue("Bearer "+key,forHTTPHeaderField:"Authorization")
        request.setValue("application/json",forHTTPHeaderField:"Content-Type")
        let audio:[String:Any]=["type":"input_audio","input_audio":["data":"data:audio/wav;base64,"+wav.base64EncodedString()]]
        let msg:[String:Any]=["role":"user","content":[audio]]
        request.httpBody=try JSONSerialization.data(withJSONObject:["model":"qwen3-asr-flash","messages":[msg]] as [String:Any])
        let network=URLSession(configuration:.ephemeral,delegate:XXNoRedirect(),delegateQueue:nil)
        defer{network.finishTasksAndInvalidate()}
        let (data,response)=try await network.data(for:request)
        let code=(response as? HTTPURLResponse)?.statusCode ?? 0
        guard code==200 else{throw Issue105("千问识别 HTTP "+String(code)+" · "+Endpoint105.reason(code))}
        guard let root=try JSONSerialization.jsonObject(with:data) as? [String:Any],
              let choices=root["choices"] as? [[String:Any]],let reply=choices.first?["message"] as? [String:Any],
              let text=reply["content"] as? String,!text.isEmpty else{throw Issue105("未识别到语音")}
        return text
    }
}

struct BotCalls107: View {
    let room:CallRoom107
    @AppStorage private var data:Data
    @State private var show=false
    init(room:CallRoom107) {
        self.room=room
        _data=AppStorage(wrappedValue:Data(),room.key)
    }
    var body:some View {
        let rows=(try? JSONDecoder().decode([CallNote107].self,from:data)) ?? []
        if let latest=rows.first {
            Button {show=true} label:{
                HStack {
                    Image(systemName:latest.video ? "video.fill":"phone.fill")
                    Text(latest.label).lineLimit(1)
                    Spacer()
                    Text(latest.ended,style:.time)
                    Image(systemName:"chevron.right")
                }.font(.caption).padding(.horizontal,12).frame(minHeight:36)
            }.sheet(isPresented:$show){
                NavigationStack {
                    List(rows){ note in
                        VStack(alignment:.leading) {
                            Text(note.label)
                            Text(note.ended.formatted()).foregroundStyle(.secondary).font(.caption)
                        }
                    }.navigationTitle("本会话通话记录")
                    .toolbar {
                        ToolbarItem(placement:.cancellationAction){Button("完成"){show=false}}
                        ToolbarItem(placement:.destructiveAction){Button("清空",role:.destructive){show=false;data=Data()}}
                    }
                }.presentationDetents([.medium,.large])
            }
        }
    }
}

private struct SimulatedVideo108:View {
    let front:Bool
    var body:some View {
        ZStack {
            LinearGradient(colors:front ? [.purple,.black] : [.teal,.black],startPoint:.top,endPoint:.bottom)
            VStack(spacing:8) {
                Text("模拟画面").font(.title.bold())
                Text(front ? "前置镜头":"后置镜头").font(.headline)
                Text("未使用摄像头").font(.caption)
            }.foregroundStyle(.white)
        }
    }
}

private struct VideoCat108:View {
    let mood:VideoMood108
    var suppressTap:Bool=false
    @State private var small=false
    @Environment(\.verticalSizeClass) private var heightClass
    @Environment(\.accessibilityReduceMotion) private var still
    private var tint:Color {
        switch mood {
        case .caring,.shy: return .pink
        case .happy,.surprised: return .orange
        case .thinking,.dialing: return .cyan
        case .offline,.paused: return .gray
        default:return .mint
        }
    }
    var body:some View {
        let size:CGFloat=small ? 38 : (heightClass == .compact ? 46 : 72)
        CatMark()
            .allowsHitTesting(false)
            .frame(width:size,height:size)
            .clipShape(Circle())
            .overlay(Circle().stroke(tint,lineWidth:2))
            .padding(4)
            .background(.ultraThinMaterial,in:Circle())
            .overlay(alignment:.bottomTrailing) {
                Text(verbatim:mood.face.emoji)
                    .font(.system(size:small ? 15 : 21))
                    .padding(4).background(.black.opacity(0.78),in:Circle())
                    .id(mood.face.title)
                    .transition(.scale.combined(with:.opacity))
                    .offset(x:4,y:2)
            }
            .animation(still ? nil : .easeOut(duration:0.22),value:mood)
            .animation(still ? nil : .easeOut(duration:0.2),value:small)
            .contentShape(Circle())
            .onTapGesture { if !suppressTap { small.toggle() } }
        .accessibilityLabel(Text("大肥猫，"+mood.face.title))
        .accessibilityHint(small ? "轻点放大":"轻点缩小")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { small.toggle() }
    }
}

private struct FloatingVideoPet108:View {
    let mood:VideoMood108
    let toggle:()->Void
    @State private var dock=PetDock108()
    @GestureState private var shift=CGSize.zero
    @State private var suppressTap=false
    @Environment(\.accessibilityReduceMotion) private var still
    var body:some View {
        GeometryReader { proxy in
            let bounds=proxy.size
            let side:CGFloat=bounds.height<116 ? 54 : 80
            let spot=dock.point(in:bounds,side:side,shift:shift)
            ZStack(alignment:.topLeading){
                Color.clear.contentShape(Rectangle()).onTapGesture(perform:toggle).accessibilityHidden(true)
                VideoCat108(mood:mood,suppressTap:suppressTap)
                    .frame(width:side,height:side)
                    .contentShape(Rectangle())
                    .offset(x:spot.x-side/2,y:spot.y-side/2)
                    .gesture(DragGesture(minimumDistance:8,coordinateSpace:.named("pet108"))
                        .updating($shift){value,position,_ in position=value.translation}
                        .onChanged{ _ in suppressTap=true }
                        .onEnded{value in
                            withAnimation(still ? nil : .spring(response:0.32,dampingFraction:0.82)){
                                dock.settle(in:bounds,side:side,shift:value.translation)
                            }
                            DispatchQueue.main.async { suppressTap=false }
                        })
                    .accessibilityAction(named:Text("移动到另一侧")){dock.right.toggle()}
            }
            .coordinateSpace(name:"pet108")
        }
    }
}
