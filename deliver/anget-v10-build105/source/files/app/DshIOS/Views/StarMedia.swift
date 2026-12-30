import SwiftUI
import AVFoundation
import MediaPlayer
import UniformTypeIdentifiers
import VLCKitSPM

enum StarLoop: String, CaseIterable, Identifiable {
    case off = "不循环", one = "单曲循环", all = "列表循环"
    var id: String { rawValue }
}

@MainActor final class StarPlayer: ObservableObject {
    @Published private(set) var sources: [StarSource] = []
    @Published private(set) var active: StarSource?
    @Published var status = "选择媒体开始播放"
    @Published var playing = false
    @Published var position: Float = 0
    @Published var issue: String?
    @Published var loop: StarLoop = .off
    @Published var sleepMinutes = 0
    private let vlc = VLCMediaPlayer()
    private var watch: Task<Void, Never>?
    private var sleepTask: Task<Void, Never>?
    private var unreadable = false
    private var queue: [UUID] = []
    private var file: URL { URL.applicationSupportDirectory.appending(path: "star-media-v9.json") }
    private var backup: URL { file.appendingPathExtension("bak") }
    private var folder: URL { URL.applicationSupportDirectory.appending(path: "StarMedia", directoryHint: .isDirectory) }
    private var observers: [NSObjectProtocol] = []

    init() {
        loadLibrary()
        observeAudio()
        installRemote()
    }

    private func loadLibrary() {
        let manager = FileManager.default
        guard manager.fileExists(atPath: file.path) || manager.fileExists(atPath: backup.path) else { return }
        if let data = try? Data(contentsOf: file), let list = try? JSONDecoder().decode([StarSource].self, from: data) {
            sources = list
            return
        }
        if let data = try? Data(contentsOf: backup), let list = try? JSONDecoder().decode([StarSource].self, from: data) {
            sources = list
            issue = "媒体库主文件损坏，已从备份恢复。"
            try? persist(list)
            return
        }
        unreadable = true
        issue = "媒体库读取失败，已阻止覆盖。请解锁设备并重启应用。"
    }

    private func persist(_ list: [StarSource]) throws {
        guard !unreadable else { throw CocoaError(.fileReadCorruptFile) }
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try AngetLibrary.save(list,to:file)
        sources = list
    }

    func add(_ list: [StarSource]) throws {
        let saved = Set(sources.map(\.url))
        let unique = list.filter { !saved.contains($0.url) }
        guard !unique.isEmpty else { throw StarSource.Issue.duplicate }
        try persist(unique + sources)
    }

    @Published private(set) var copying=false
    func addLocal(_ urls:[URL],kind:StarKind) async throws {
        guard !copying else { return }
        copying=true
        defer { copying=false }
        let dir=folder
        let staged=try await Task.detached(priority:.userInitiated) {
            try AngetLibrary.stage(urls,kind:kind,folder:dir)
        }.value
        do { try Task.checkCancellation();try add(staged) }
        catch {
            for item in staged { try? FileManager.default.removeItem(at:item.url) }
            throw error
        }
    }
    func rename(_ item:StarSource,to value:String) {
        let name=value.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        update(item){ $0.name=String(name.prefix(100)) }
        if active?.id==item.id, let updated=sources.first(where:{$0.id==item.id}) {
            active=updated
            publishNowPlaying()
        }
    }

    private func update(_ item: StarSource, _ apply: (inout StarSource) -> Void) {
        guard let i = sources.firstIndex(where: { $0.id == item.id }) else { return }
        var next = sources
        apply(&next[i])
        do { try persist(next) } catch { issue = "媒体库保存失败。" }
    }
    func like(_ item: StarSource) { update(item) { $0.liked.toggle() } }
    func clearHistory105(){
        var list=sources
        for index in list.indices { list[index].lastPlay=nil }
        do {try persist(list);Shelf105.shared.recent=[];Shelf105.shared.save()}
        catch {issue="历史清除失败"}
    }
    func remove(_ item: StarSource) {
        if active?.id == item.id { stop() }
        guard sources.contains(where: { $0.id==item.id }) else {return}
        do { try persist(sources.filter { $0.id != item.id }) }
        catch { issue = "未能保存更改，原文件已保留。";return }
        Shelf105.shared.recent.removeAll{$0.id==item.id};Shelf105.shared.save()
        queue.removeAll { $0==item.id }
        if item.local && item.url.standardizedFileURL.deletingLastPathComponent().path==folder.standardizedFileURL.path {
            do { try FileManager.default.removeItem(at:item.url) }
            catch { issue="已移除记录，原文件未能清理。" }
        }
    }
    func attach(_ view: UIView?) {
        if let view, let current = vlc.drawable as? UIView, current === view { return }
        vlc.drawable = view
    }
    func seek(_ value: Float) {
        guard vlc.isSeekable else { return }
        vlc.position = value
        position = value
        publishNowPlaying()
    }
    private func savePosition() {
        guard let active, active.kind == .music || active.kind == .video, position > 0 else { return }
        update(active) { $0.progress = position >= 0.98 ? 0 : position }
    }
    func stop() {
        watch?.cancel()
        savePosition()
        vlc.stop()
        active = nil
        playing = false
        position = 0
        status = "已停止"
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }
    func interruptForVoice() {
        guard active != nil else { return }
        if vlc.isPlaying && vlc.isSeekable {
            vlc.pause()
            savePosition()
            playing = false
            publishNowPlaying()
        } else if vlc.state != .paused {
            stop()
        }
    }
    func playSample() {
        guard let url = Bundle.main.url(forResource: "mio-home", withExtension: "mp4") else {
            issue = "随包视频缺失"
            return
        }
        play(StarSource(name: "弥音 · 湖畔", kind: .video, url: url))
    }
    func toggle() {
        guard let active else { return }
        if vlc.isPlaying { vlc.pause(); savePosition(); playing = false; publishNowPlaying() }
        else if vlc.state == .paused { vlc.play(); playing = true; publishNowPlaying() }
        else { play(sources.first { $0.id == active.id } ?? active) }
    }
    func next() { step(1) }
    func previous() { step(-1) }
    private func step(_ delta: Int) {
        let ids = queue.isEmpty ? sources.map(\.id) : queue
        guard let active, let index = ids.firstIndex(of: active.id), !ids.isEmpty else { return }
        let next = (index + delta + ids.count) % ids.count
        if let item = sources.first(where: { $0.id == ids[next] }) { play(item) }
    }
    func setSleep(_ minutes: Int) {
        sleepTask?.cancel()
        sleepMinutes = minutes
        guard minutes > 0 else { return }
        sleepTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(minutes * 60))
            guard !Task.isCancelled else { return }
            self?.stop()
            self?.sleepMinutes = 0
            self?.status = "定时关闭"
        }
    }
    func play(_ requested: StarSource) {
        stop()
        let item=sources.first(where:{$0.id==requested.id}) ?? requested
        NotificationCenter.default.post(name: .xxNativeAudio, object: nil)
        do {
            let audio = AVAudioSession.sharedInstance()
            try audio.setCategory(.playback, mode: .default)
            try audio.setActive(true)
        } catch { issue = "暂时无法使用音频输出。"; return }
        if queue.isEmpty || !queue.contains(item.id) {
            queue = sources.filter { $0.kind == item.kind }.map(\.id)
            if !queue.contains(item.id) { queue.insert(item.id, at: 0) }
        }
        active = item
        status = "连接中…"
        vlc.media = VLCMedia(url: item.url)
        vlc.play()
        publishNowPlaying()
        watch = Task { [weak self] in
            var began = false, waiting = 0
            while !Task.isCancelled {
                do { try await Task.sleep(for: .milliseconds(500)) } catch { return }
                guard let self, self.active?.id == item.id else { return }
                let nowPlaying = self.vlc.isPlaying
                if self.playing != nowPlaying { self.playing = nowPlaying }
                // VLCKit often leaves `state` at buffering or esAdded while audio is already playing.
                var state = self.vlc.state
                if nowPlaying && (state == .buffering || state == .esAdded || state == .opening) { state = .playing }
                switch state {
                case .playing:
                    if !began {
                        if item.progress > 0 { self.seek(item.progress) }
                        self.update(item) { $0.lastPlay = Date() }
                        var played=item;played.lastPlay=Date();Shelf105.shared.record(played)
                        began = true
                    }
                    waiting = 0
                    if self.status != "正在播放" { self.status = "正在播放" }
                    let next = max(0, min(1, self.vlc.position))
                    if abs(next - self.position) >= 0.005 { self.position = next }
                    self.publishNowPlaying()
                case .paused:
                    if self.status != "已暂停" { self.status = "已暂停" }
                case .ended:
                    self.update(item) { $0.progress = 0 }
                    self.position = 0
                    self.playing = false
                    if self.loop == .one { self.play(item) }
                    else if self.loop == .all { self.next() }
                    else { self.status = "播放结束" }
                    return
                case .error:
                    self.status = "播放失败，请检查地址和网络"; self.playing = false; return
                default:
                    waiting += 1
                    if self.status != "缓冲中…" { self.status = "缓冲中…" }
                    if waiting >= 40 {
                        self.vlc.stop(); self.playing = false; self.status = "连接超时，点播放重试"; return
                    }
                }
            }
        }
    }

    private func publishNowPlaying() {
        guard let active else { return }
        let lengthMs = vlc.media?.length.intValue ?? 0
        let duration = lengthMs > 0 ? Double(lengthMs) / 1000.0 : 0
        var info: [String: Any] = [:]
        info[MPMediaItemPropertyTitle] = active.name
        info[MPMediaItemPropertyArtist] = "星弦 Pro"
        info[MPNowPlayingInfoPropertyPlaybackRate] = playing ? 1.0 : 0.0
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = Double(position) * duration
        if duration > 0 { info[MPMediaItemPropertyPlaybackDuration] = duration }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    private func installRemote() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.toggle() }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.toggle() }
            return .success
        }
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.toggle() }
            return .success
        }
        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.next() }
            return .success
        }
        center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.previous() }
            return .success
        }
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let event = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            let time = event.positionTime
            Task { @MainActor in
                guard let self, let length = self.vlc.media?.length.intValue, length > 0 else { return }
                self.seek(Float(time / (Double(length) / 1000.0)))
            }
            return .success
        }
    }

    private func observeAudio() {
        let session = AVAudioSession.sharedInstance()
        observers.append(NotificationCenter.default.addObserver(forName: AVAudioSession.interruptionNotification, object: session, queue: .main) { [weak self] note in
            let type = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            Task { @MainActor in
                if type == AVAudioSession.InterruptionType.began.rawValue { self?.interruptForVoice() }
            }
        })
        observers.append(NotificationCenter.default.addObserver(forName: AVAudioSession.routeChangeNotification, object: session, queue: .main) { [weak self] note in
            let reason = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
            Task { @MainActor in
                if reason == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue { self?.interruptForVoice() }
            }
        })
    }
}

private struct StarSurface: UIViewRepresentable {
    let player: StarPlayer
    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .black
        player.attach(view)
        return view
    }
    func updateUIView(_ view: UIView, context: Context) { if view.window != nil { player.attach(view) } }
}

struct StarMedia: View {
    @ObservedObject var player: StarPlayer
    @State private var kind: StarKind = .music
    @State private var adding = false
    @State private var editing:StarSource?
    @State private var editedName=""
    @State private var importing = false
    @State private var favorites = false
    @State private var query = ""
    @State private var remove: StarSource?
    @State private var dragging: Float?
    @State private var canvasID = UUID()
    var managing = false

    private var items: [StarSource] {
        player.sources.filter {
            $0.kind == kind && (!favorites || $0.liked) && (query.isEmpty || $0.name.localizedCaseInsensitiveContains(query))
        }.sorted { ($0.lastPlay ?? .distantPast) > ($1.lastPlay ?? .distantPast) }
    }
    var body: some View {
        List {
            Section {
                Picker("分类",selection:$kind) {
                    ForEach(StarKind.allCases) { type in Text(type.rawValue).tag(type) }
                }.pickerStyle(.segmented).frame(minHeight:44)
                if !managing {
                    NavigationLink {CloudMusic105(player:player)} label:{Label("网易云音乐",systemImage:"music.note").foregroundStyle(.pink)}
                    NavigationLink { MusicPortal104(player:player) } label: { Label("音乐平台 · YouTube Music 与歌单",systemImage:"music.note.list") }
                    NavigationLink { CatCatalog(player:player) } label: { Label("在线发现 · 电台与视频",systemImage:"globe") }
                }
                if !managing && player.active == nil {
                    Button { kind = .video; player.playSample() } label: {
                        Label("试播随包视频 · 弥音", systemImage: "play.circle.fill").frame(minHeight: 44)
                    }
                }
                if !managing, let item = player.active {
                    VStack(spacing:12) {
                        if item.kind.visual {
                            StarSurface(player: player).id(canvasID).aspectRatio(16/9,contentMode:.fit).clipShape(RoundedRectangle(cornerRadius:16))
                        }
                        HStack(spacing:12) {
                            Image(systemName:item.kind.symbol).font(.title2)
                            VStack(alignment:.leading,spacing:4) {
                                Text(verbatim:item.name).font(.headline).lineLimit(2)
                                Text(player.status).font(.footnote)
                            }
                            Spacer()
                            Button { player.previous() } label: { Image(systemName:"backward.fill").frame(width:44,height:44) }.accessibilityLabel("上一首")
                            Button { player.toggle() } label: { Image(systemName:player.playing ? "pause.fill":"play.fill").frame(width:44,height:44) }
                                .accessibilityLabel(player.playing ? "暂停":"播放")
                            Button { player.next() } label: { Image(systemName:"forward.fill").frame(width:44,height:44) }.accessibilityLabel("下一首")
                            Button { player.stop() } label: { Image(systemName:"stop.fill").frame(width:44,height:44) }.accessibilityLabel("停止")
                        }.buttonStyle(.plain)
                        if item.kind == .music || item.kind == .video {
                            Slider(value:Binding(get:{ dragging ?? player.position },set:{ dragging = $0 }),in:0...1) { moving in
                                if !moving, let target = dragging { player.seek(target); dragging = nil }
                            }.accessibilityLabel("播放进度")
                        }
                        Picker("循环", selection: $player.loop) {
                            ForEach(StarLoop.allCases) { mode in Text(mode.rawValue).tag(mode) }
                        }.pickerStyle(.segmented)
                        Picker("定时关闭", selection: Binding(get: { player.sleepMinutes }, set: { player.setSleep($0) })) {
                            Text("关闭").tag(0)
                            Text("15 分钟").tag(15)
                            Text("30 分钟").tag(30)
                            Text("60 分钟").tag(60)
                        }
                    }
                    .padding(16).foregroundStyle(.white).tint(.white)
                    .background(LinearGradient(colors:[Color(red:0.16,green:0.13,blue:0.32),Color(red:0.46,green:0.20,blue:0.35)],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:24))
                    .id(item.id)
                }
                HStack(spacing:8) {
                    Button { adding = true } label: { Label("添加媒体源",systemImage:"plus.circle.fill").frame(minHeight:44) }
                    Button { importing = true } label: { Label(player.copying ? "导入中…" : "本地文件",systemImage:"folder").frame(minHeight:44) }.disabled(player.copying)
                    Spacer()
                    Button { favorites.toggle() } label: { Label("收藏",systemImage:favorites ? "heart.fill":"heart").frame(minHeight:44) }
                        .accessibilityValue(favorites ? "仅看收藏":"全部")
                }.buttonStyle(.borderless)
            }
            if !managing { MediaShelf105(player:player) }
            Section(favorites ? "我的收藏":"媒体库") {
                if items.isEmpty {
                    ContentUnavailableView("暂无匹配内容",systemImage:kind.symbol,description:Text("可导入本机音视频，或添加自己的 HTTPS 直链。"))
                }
                ForEach(items) { item in
                    HStack(spacing:8) {
                        Button { if managing { editedName=item.name;editing=item } else { player.play(item) } } label: {
                            HStack(spacing:12) {
                                Image(systemName:managing ? "pencil" : (player.active?.id == item.id ? "waveform":item.kind.symbol))
                                VStack(alignment:.leading,spacing:4) {
                                    Text(verbatim:item.name).foregroundStyle(.primary).lineLimit(2)
                                    Text(verbatim:item.local ? "本机文件" : (item.url.host ?? "")).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                            }.frame(minHeight:44).contentShape(Rectangle())
                        }
                        Button { player.like(item) } label: {
                            Image(systemName:item.liked ? "heart.fill":"heart").frame(width:44,height:44)
                        }.accessibilityLabel(item.liked ? "取消收藏":"收藏")
                    }.buttonStyle(.borderless)
                    .swipeActions(edge:.leading,allowsFullSwipe:false) { Button("改名"){ editedName=item.name;editing=item } }
                    .swipeActions { Button("删除",role:.destructive) { remove = item } }
                }
            }
            if let issue = player.issue { Text(issue).foregroundStyle(.red) }
        }
        .modifier(ShelfHost105(player:player,enabled:!managing))
        .modifier(CatGlass()).navigationTitle(managing ? "媒体源":"影音")
        .searchable(text:$query,prompt:"搜索已添加的媒体")
        .onChange(of: adding) { _, open in if !open { favorites = false; query = "" } }
        .sheet(isPresented:$adding) { StarImport(player:player,kind:$kind) }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.audio, .movie, .mpeg4Movie], allowsMultipleSelection: true) { result in
            switch result {
            case .success(let urls):
                let category=kind
                Task {
                    do { try await player.addLocal(urls,kind:category) }
                    catch { player.issue=error.localizedDescription }
                }
            case .failure(let error):
                player.issue = error.localizedDescription
            }
        }
        .alert("修改媒体名称",isPresented:Binding(get:{editing != nil},set:{if !$0 {editing=nil}}),presenting:editing) { item in
            TextField("名称",text:$editedName)
            Button("保存"){player.rename(item,to:editedName)}.disabled(editedName.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
            Button("取消",role:.cancel){}
        }
        .confirmationDialog("从本机移除此媒体源？",isPresented:Binding(get:{remove != nil},set:{if !$0 {remove=nil}}),presenting:remove) { item in
            Button("确认删除",role:.destructive) { player.remove(item) }
        }
        .onAppear { if !managing { canvasID = UUID(); if let item = player.active { kind = item.kind } } }
        .onDisappear { if !managing { player.attach(nil) } }
    }
}

private struct StarImport: View {
    @Environment(\.dismiss) private var dismiss
    let player: StarPlayer
    @Binding var kind: StarKind
    @State private var title = ""
    @State private var text = ""
    @State private var problem = ""
    @State private var chooseList=false
    @State private var reading=false
    var body: some View {
        NavigationStack {
            Form {
                Picker("类型",selection:$kind) { ForEach(StarKind.allCases) { item in Text(item.rawValue).tag(item) } }
                Button { chooseList=true } label: {
                    Label(reading ? "读取中…" : "从管理台导入 M3U", systemImage:"doc.badge.plus")
                }.disabled(reading)
                Section("名称（选填）") { TextField("默认使用文件名",text:$title) }
                Section {
                    TextEditor(text:$text).frame(minHeight:128).autocorrectionDisabled().textInputAutocapitalization(.never)
                    if !problem.isEmpty { Text(problem).foregroundStyle(problem.hasPrefix("已读取") ? Color.secondary : Color.red) }
                } header: { Text("HTTPS 播放地址或 M3U 文本") } footer: {
                    Text("每行一条地址，HLS 请填写 .m3u8 直链。仅添加你有权播放的内容。地址保存在本机，请勿填写密钥。")
                }
            }
            .fileImporter(isPresented:$chooseList,allowedContentTypes:[UTType(filenameExtension:"m3u") ?? .data,.plainText]) { result in
                switch result {
                case .failure(let e):problem=e.localizedDescription
                case .success(let url):
                    reading=true
                    Task { @MainActor in
                        defer {reading=false}
                        do {
                            let loaded=try await Task.detached(priority:.userInitiated){
                                let scoped=url.startAccessingSecurityScopedResource()
                                defer {if scoped {url.stopAccessingSecurityScopedResource()}}
                                return try AngetLibrary.playlist(url)
                            }.value
                            if let type=StarKind.allCases.first(where:{url.deletingPathExtension().lastPathComponent=="Anget-"+$0.rawValue}) {kind=type}
                            let rows=try StarSource.parse(loaded,name:"",kind:kind)
                            text=loaded
                            problem="已读取 \(rows.count) 条，请确认分类后保存。相同地址将跳过。"
                        } catch {problem=error.localizedDescription}
                    }
                }
            }
            .navigationTitle("添加媒体源").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement:.confirmationAction) {
                    Button("保存") {
                        do { try player.add(StarSource.parse(text,name:title,kind:kind)); dismiss() }
                        catch { problem = error.localizedDescription }
                    }.disabled(reading)
                }
            }
        }
    }
}

struct StarProfile: View {
    let player: StarPlayer
    @Environment(\.starOpen) private var open
    var body: some View {
        NavigationStack {
            List {
                Section("Anget") {
                    NavigationLink { OmniSettings() } label:{Label("千问语音与视频",systemImage:"video.fill")}
                    NavigationLink { CatAppearance() } label: {
                        HStack {
                            if let data=UserDefaults.standard.data(forKey:"cat.icon"),let image=UIImage(data:data) {
                                Image(uiImage:image).resizable().scaledToFill().frame(width:38,height:38).clipShape(Circle())
                            } else { CatMark().frame(width:38,height:38).clipShape(Circle()) }
                            Text("皮肤、图标与灵动岛")
                        }
                    }
                }
                Section("连接与内容") {
                    NavigationLink { StarModels() } label: { Label("模型与 API Key",systemImage:"key.fill") }
                    NavigationLink { StarMedia(player:player,managing:true) } label: { Label("媒体源",systemImage:"antenna.radiowaves.left.and.right") }
                }
                Section("个性化") {
                    Button { open(.set) } label: { Label("弥音形象、声线与千问密钥",systemImage:"heart") }
                    Button { open(.music) } label: { Label("本地音乐与 LRC 歌词",systemImage:"music.note.list") }
                    NavigationLink { SettingsView() } label: { Label("外观、语言与应用设置",systemImage:"gearshape") }
                }
                Section("关于") {
                    Text("星弦 Pro")
                    Link("基于 Fish Pocket 开发 · 上游许可", destination:URL(string:"https://github.com/imsai-sh/fish-pocket")!)
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }.modifier(CatGlass()).navigationTitle("我的")
        }.settingsStyle()
    }
}

struct StarMiniPlayer: View {
    @ObservedObject var player: StarPlayer
    let show: () -> Void
    var body: some View {
        if let item = player.active {
            HStack(spacing:8) {
                Button(action:show) {
                    Label(item.name,systemImage:item.kind.symbol).lineLimit(1)
                        .frame(maxWidth:.infinity,minHeight:44,alignment:.leading)
                }
                Button { player.previous() } label: { Image(systemName:"backward.fill").frame(width:36,height:44) }.accessibilityLabel("上一首")
                Button { player.toggle() } label: { Image(systemName:player.playing ? "pause.fill":"play.fill").frame(width:44,height:44) }
                    .accessibilityLabel(player.playing ? "暂停":"播放")
                Button { player.next() } label: { Image(systemName:"forward.fill").frame(width:36,height:44) }.accessibilityLabel("下一首")
                Button { player.stop() } label: { Image(systemName:"xmark").frame(width:44,height:44) }.accessibilityLabel("关闭播放")
            }
            .buttonStyle(.plain).padding(.horizontal,16).background(.regularMaterial)
        }
    }
}
