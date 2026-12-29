import SwiftUI
import MessageUI
import UniformTypeIdentifiers
import AVFoundation

struct AngetActions:View {
    let available:Bool
    var initialInstruction:String=""
    @State private var didFill=false
    @Environment(\.scenePhase) private var phase
    @Environment(\.openURL) private var open
    @StateObject private var voice=AngetVoice()
    @State private var instruction=""
    @State private var prefix=""
    @State private var kind:AngetCommand = .agent
    @State private var preview=""
    @State private var showing=false
    @State private var message=false
    @State private var feedback=""
    @State private var reviewAgent=false
    @State private var agentDraft=""
    init(available:Bool,initialInstruction:String="") {
        self.available=available
        self.initialInstruction=initialInstruction
        _instruction=State(initialValue:initialInstruction)
    }

    private var clean:String {instruction.trimmingCharacters(in:.whitespacesAndNewlines)}
    var body:some View {
        Section("星弦 · 手机指令") {
            TextField("例如 在淘宝搜索蓝牙耳机",text:$instruction,axis:.vertical)
                .lineLimit(2...6).disabled(voice.active)
                .onChange(of:instruction){_,_ in showing=false;feedback=""}
            HStack {
                Button {
                    if voice.active {voice.stop()} else {
                        prefix=instruction.isEmpty ? "" : instruction+" "
                        voice.begin()
                    }
                } label:{Label(voice.active ? "停止听写":"语音输入",systemImage:voice.active ? "stop.circle.fill":"mic.fill")}
                Spacer()
                Button("预览指令"){
                    kind=AngetCommand.infer(clean);preview=kind.content(clean);showing=true
                }.disabled(clean.isEmpty || voice.active)
            }.buttonStyle(.borderless)
            if !voice.hint.isEmpty {Text(voice.hint).font(.caption)}
            if showing {
                Picker("目标",selection:$kind) {
                    ForEach(AngetCommand.allCases,id:\.self){Text($0.rawValue).tag($0)}
                }.pickerStyle(.segmented).onChange(of:kind){_,new in preview=new.content(clean)}
                TextField("核对并编辑内容",text:$preview,axis:.vertical).lineLimit(1...5)
                Group {
                    switch kind {
                    case .message:
                        Button("打开系统信息草稿"){
                            if MFMessageComposeViewController.canSendText(){message=true}
                            else { feedback="当前设备无法发送信息。" }
                        }
                    case .chat:
                        Button("复制正文并打开微信"){
                            UIPasteboard.general.setItems([[UTType.utf8PlainText.identifier:preview]],options:[.localOnly:true,.expirationDate:Date().addingTimeInterval(120)])
                            open(URL(string:"weixin://")!) { ok in feedback=ok ? "请在微信中选联系人并粘贴":"未能打开微信，已复制正文。"}
                        }
                        Text("复制内容仅本机保留 2 分钟。请自己选择收件人并发送。").font(.caption)
                    case .shop:
                        Button("打开淘宝搜索结果"){
                            if let url=AngetCommand.shoppingURL(preview){open(url){ok in feedback=ok ? "请自行核对商品及价格":"无法打开淘宝搜索"}}
                        }
                    case .agent:Text("其他应用可交给下方的智能体。").font(.caption)
                    }
                }.disabled(preview.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                Button("交给智能体 · 核对任务"){agentDraft=preview==kind.content(clean) ? clean : preview;reviewAgent=true}.disabled(!available || preview.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                if !available {Text("自动操作需先安装并启动 iCTRL。信息草稿、微信和淘宝入口可独立使用。").font(.footnote)}
            }
            if !feedback.isEmpty {Text(feedback).font(.footnote)}
        }
        .onAppear { if !didFill { didFill=true; if instruction.isEmpty { instruction=initialInstruction } } }
        .onChange(of:initialInstruction){_,value in if instruction.isEmpty && !value.isEmpty { didFill=true; instruction=value } }
        .onChange(of:voice.transcript){_,words in if !words.isEmpty {instruction=prefix+words}}
        .onChange(of:phase){_,v in if v == .background {voice.stop()} }
        .onReceive(NotificationCenter.default.publisher(for:AVAudioSession.interruptionNotification)){_ in voice.stop("音频中断，请核对文字")}
        .onDisappear {voice.stop()}
        .sheet(isPresented:$message){AngetMessage(text:preview){ feedback=$0;message=false }}
        .alert("转为智能体草稿？",isPresented:$reviewAgent) {
            Button("取消",role:.cancel){}
            Button("打开草稿"){
                LinkInbox.shared.request=LinkRequest(link:.new(draft:kind.prompt(agentDraft)))
            }
        } message:{Text("任务仅包含下方内容，请写明目标。运行时屏幕截图可能发送给所选模型。\n"+agentDraft)}
    }
}

private struct AngetMessage:UIViewControllerRepresentable {
    let text:String
    let finish:(String)->Void
    class Delegate:NSObject,MFMessageComposeViewControllerDelegate {
        let finish:(String)->Void
        init(_ finish:@escaping(String)->Void){self.finish=finish}
        func messageComposeViewController(_ controller:MFMessageComposeViewController,didFinishWith result:MessageComposeResult){
            finish(result == .sent ? "已交给系统发送" : result == .cancelled ? "已取消" : "未能发送")
        }
    }
    func makeCoordinator()->Delegate {Delegate(finish)}
    func makeUIViewController(context:Context)->MFMessageComposeViewController {
        let c=MFMessageComposeViewController();c.body=text;c.messageComposeDelegate=context.coordinator;return c
    }
    func updateUIViewController(_ controller:MFMessageComposeViewController,context:Context){}
}
