import SwiftUI
import UniformTypeIdentifiers

private actor ElyraFiles {
    func transfer(_ folder:URL,packet:ElyraPacket?) throws -> [ElyraPacket] {
        guard folder.lastPathComponent=="Anget-Elyra" else { throw CocoaError(.fileReadInvalidFileName) }
        let scoped=folder.startAccessingSecurityScopedResource()
        defer {if scoped {folder.stopAccessingSecurityScopedResource()} }
        if let packet {
            if packet.kind=="ack" {
                let incoming=try ElyraPacket.read(folder.appending(path:"phone-"+packet.id+".json"))
                guard !incoming.expired else {throw CocoaError(.fileReadCorruptFile)}
            }
            try packet.write(to:folder)
        }
        return try ElyraPacket.list(folder)
    }
}
private struct PhonePreview:Identifiable {
    let id:String
    let text:String
}
struct ElyraView:View {
    @Environment(\.scenePhase) private var phase
    @AppStorage("anget.elyra.folder") private var bookmark=Data()
    @State private var dir:URL?
    @State private var choosing=false
    @State private var sending=false
    @State private var note=false
    @State private var text=""
    @State private var notice=""
    @State private var rows=[ElyraPacket]()
    @State private var phonePreview:PhonePreview?
    @State private var files=ElyraFiles()
    @StateObject private var voice=AngetVoice()
    private var content:String { text.trimmingCharacters(in:.whitespacesAndNewlines) }
    private func sync(_ packet:ElyraPacket?=nil) async {
        guard let folder=dir,!sending else {return}
        sending=true
        defer {sending=false}
        do {
            let result=try await files.transfer(folder,packet:packet)
            guard dir==folder else {return}
            rows=result
            if let packet {
                if packet.kind=="mac" {
                    text=""
                    notice="已写入共享目录，等待 Mac 确认"
                } else { notice="已回传读取状态，手机指令尚未执行" }
            }
        } catch {notice="无法同步，请检查文件夹权限、iCloud 或任务有效期。"}
    }
    private func select(_ url:URL) {
        guard url.lastPathComponent=="Anget-Elyra" else { notice="请选择 iCloud Drive 里的 Anget-Elyra 文件夹";return }
        let scoped=url.startAccessingSecurityScopedResource()
        defer {if scoped {url.stopAccessingSecurityScopedResource()} }
        do {
            bookmark=try url.bookmarkData(options:.minimalBookmark,includingResourceValuesForKeys:nil,relativeTo:nil)
            dir=url;notice="目录已选择。发送连接测试并在 Mac 回复，才能确认互通。"
        } catch { notice="无法记住该目录，请重新授权";dir=url }
    }
    private func restore(){
        guard dir==nil,!bookmark.isEmpty else {return}
        var stale=false
        if let folder=try? URL(resolvingBookmarkData:bookmark,options:.withoutUI,relativeTo:nil,bookmarkDataIsStale:&stale),!stale { dir=folder }
        else { bookmark=Data();notice="目录授权过期，请重新选择" }
    }
    var body:some View {
        List {
            Section {
                if dir==nil {
                    Text("在 Mac 星弦 Elyra 点「手机互联」，连接私人 iCloud 目录。手机选择同一 Apple 账号下的 Anget-Elyra。")
                    Button("选择共享目录"){choosing=true}
                } else {
                    Label("Anget-Elyra",systemImage:"folder")
                    HStack {
                        Button("连接测试"){ Task { await sync(ElyraPacket("mac",text:"连接测试")) } }
                        Spacer()
                        Button("刷新"){Task{await sync()}}
                        Spacer()
                        Button("断开",role:.destructive){voice.stop();bookmark=Data();dir=nil;rows=[];notice=""}
                    }.buttonStyle(.borderless).disabled(sending)
                }
                if !notice.isEmpty {Text(notice).font(.footnote)}
            } footer:{Text("文件明文保存，断开不会删除。请勿填写口令或密钥。列表显示最近一天，任务有效期一小时。")}
            if dir != nil {
                Section("发给 Mac") {
                    Picker("方式",selection:$note){Text("本机任务").tag(false);Text("新建文稿").tag(true)}.pickerStyle(.segmented)
                    TextField(note ? "文稿正文" : "例如 打开计算器",text:$text,axis:.vertical).lineLimit(2...7).disabled(voice.active || sending)
                    HStack {
                        Button(voice.active ? "停止听写":"语音输入"){
                            if voice.active {voice.stop()} else {voice.begin()}
                        }.disabled(!voice.active && !text.isEmpty)
                        Spacer()
                        Button("发送至 Elyra"){
                            let value=(note ? "文稿正文\n" : "")+content
                            Task {await sync(ElyraPacket("mac",text:value))}
                        }.disabled(content.isEmpty || content.unicodeScalars.count>1400 || voice.active)
                    }.buttonStyle(.borderless).disabled(sending)
                    if !voice.hint.isEmpty {Text(voice.hint).font(.caption)}
                    if !note {Text("支持打开计算器、打开日历、统计检测样例等内置任务。执行前 Mac 会显示计划。").font(.footnote)}
                }
                Section("任务与回执") {
                    if rows.isEmpty {Text("还没有同步记录").foregroundStyle(.secondary)}
                    ForEach(Array(rows.filter{$0.kind=="phone" || $0.kind=="mac"}.prefix(60)),id:\.file){ item in
                        VStack(alignment:.leading,spacing:6){
                            Text(item.kind=="phone" ? "来自 Mac" : "发往 Mac").font(.caption).foregroundStyle(.secondary)
                            Text(verbatim:item.text).lineLimit(5)
                            let reply=rows.first{$0.id==item.id && $0.kind==(item.kind=="mac" ? "result":"ack")}
                            if let reply {Text(verbatim:reply.text).font(.footnote)}
                            if item.expired {Text("任务已过期").font(.caption)}
                            else if item.kind=="phone" {
                                Button("在手机操控中预览"){
                                    phonePreview=PhonePreview(id:item.id,text:item.text)
                                    Task {await sync(ElyraPacket("ack",text:"手机已打开草稿，未确认执行",id:item.id))}
                                }.disabled(sending)
                            } else if reply==nil {Text("等待 Mac 回执").font(.caption)}
                        }
                    }
                }
            }
        }.modifier(CatGlass()).navigationTitle("Elyra 互联")
        .fileImporter(isPresented:$choosing,allowedContentTypes:[.folder]){r in if case .success(let url)=r {select(url)}}
        .onAppear{restore()}
        .task(id:dir){while dir != nil && !Task.isCancelled {
            if phase == .active {await sync()}
            do {try await Task.sleep(for:.seconds(8))}catch{return}
        }}
        .onChange(of:voice.transcript){_,value in if !value.isEmpty {text=value}}
        .onChange(of:phase){_,p in if p == .background {voice.stop()} else if p == .active {Task{await sync()}}}
        .onDisappear{voice.stop()}
        .sheet(item:$phonePreview){ preview in NavigationStack {PhoneControlView(initialInstruction:preview.text)
            .toolbar {ToolbarItem(placement:.cancellationAction){Button("关闭"){phonePreview=nil}}}
        }}
    }
}
