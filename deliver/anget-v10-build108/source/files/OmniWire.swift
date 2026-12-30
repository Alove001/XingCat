import Foundation
import AVFoundation

enum OmniWire {
    static func config(model:String,voice:String,target:OmniTarget,local:Bool=false)->[String:Any] {
        var cfg:[String:Any]=["modalities":["text","audio"],"voice":voice,"turn_detection":["type":"server_vad","silence_duration_ms":650] as [String:Any],"instructions":"你是"+target.name+"。"+String(target.role.prefix(500))+"。请自然简短地用中文语音回答。只在收到图像时描述画面。"]
        if model.hasPrefix("qwen3.8") || model.hasPrefix("qwen3.5") {
            cfg.removeValue(forKey:"voice")
            cfg["audio"]=["input":["format":["type":"pcm","sample_rate":16000,"sample_format":"s16le","channels":1,"packing":"interleaved","channel_layout":"mono"]],"output":["voice":voice,"format":["type":"pcm","sample_rate":24000]]] as [String:Any]
        }
        if target.room?.botID != nil {
            cfg["input_audio_transcription"]=["model":"qwen3-asr-flash-realtime"]
            cfg["instructions"]=(cfg["instructions"] as? String ?? "")+"用户需要执行任务或创建子 Bot 时，提醒用户在通话中确认指令交给当前 Bot。不要声称自己已经执行。"
        }
        if local {cfg["turn_detection"]=NSNull()}
        return ["type":"session.update","session":cfg]
    }
    static func decode(_ d:Data,format output:AVAudioFormat)->AVAudioPCMBuffer? {
        guard d.count.isMultiple(of:2) else{return nil}
        let n=d.count/2
        guard n>0,let buf=AVAudioPCMBuffer(pcmFormat:output,frameCapacity:AVAudioFrameCount(n)),let dest=buf.floatChannelData?[0] else{return nil}
        buf.frameLength=AVAudioFrameCount(n)
        d.withUnsafeBytes { (raw:UnsafeRawBufferPointer) in
            for i in 0..<n { dest[i]=Float(Int16(littleEndian:raw.loadUnaligned(fromByteOffset:i*2,as:Int16.self)))/32768 }
        }
        return buf
    }
}

struct OmniTarget: Identifiable {
    let id = UUID()
    let name: String
    let video: Bool
    var role = ""
    var room:CallRoom107? = nil
}

// One converter per input tap. The hardware format can change after a route change.
final class OmniCapture106: @unchecked Sendable {
    private var converter: AVAudioConverter?
    private let pcm = AVAudioFormat(commonFormat:.pcmFormatInt16,sampleRate:16000,channels:1,interleaved:false)!
    func read(_ buffer:AVAudioPCMBuffer)->Data? {
        let source = buffer.format
        guard source.sampleRate > 0,source.channelCount > 0,buffer.frameLength > 0 else{return nil}
        if converter?.inputFormat != source {
            converter = AVAudioConverter(from:source,to:pcm)
            if source.channelCount > 1 { converter?.downmix = true }
        }
        guard let converter,let out=AVAudioPCMBuffer(pcmFormat:pcm,frameCapacity:AVAudioFrameCount(Double(buffer.frameLength)*16000/source.sampleRate)+256) else{return nil}
        var used=false
        let status=converter.convert(to:out,error:nil){_,flag in
            if used {flag.pointee = .noDataNow;return nil}
            used=true;flag.pointee = .haveData;return buffer
        }
        guard status != .error,out.frameLength>0,let ptr=out.int16ChannelData else{return nil}
        return Data(bytes:ptr[0],count:Int(out.frameLength)*2)
    }
}

// A short rolling prefix keeps initial syllables. Timings are in samples, not tap callbacks.
struct OmniTurn106 {
    private var prefix=Data()
    private var voiced=0, quiet=0, duration=0
    private var floor = -65.0
    private(set) var speaking=false
    static func level(_ data:Data)->Double {
        guard data.count>=2 else{return -100}
        let power=data.withUnsafeBytes { raw -> Double in
            var sum=0.0
            for i in stride(from:0,to:raw.count-1,by:2) {
                let x=Double(raw.loadUnaligned(fromByteOffset:i,as:Int16.self))/32768
                sum+=x*x
            }
            return sum / Double(raw.count/2)
        }
        return 10*log10(max(1e-10,power))
    }
    mutating func ingest(_ data:Data,db:Double)->(audio:Data?,commit:Bool) {
        let samples=data.count/2
        let threshold=max(-50.0,min(-30.0,floor+10))
        if !speaking {
            prefix.append(data)
            if prefix.count>12800 {prefix.removeFirst(prefix.count-12800)}
            if db>=threshold {voiced+=samples}
            else {voiced=0;floor=0.94*floor+0.06*db}
            guard voiced>=1600 else{return(nil,false)}
            speaking=true;duration=prefix.count/2
            let start=prefix;prefix=Data()
            return(start,false)
        }
        duration+=samples
        quiet = db < threshold-3 ? quiet+samples : 0
        if quiet>=11200 || duration>=16*16000 {
            self=Self()
            return(data,true)
        }
        return(data,false)
    }
}

enum CallRoom107: Codable, Equatable {
    case companion
    case bot(String, String)
    var key: String {
        switch self {
        case .companion: return "xx.calls107.companion"
        case let .bot(id,session): return "xx.calls107.bot."+Data(id.utf8).base64EncodedString()+"."+Data(session.utf8).base64EncodedString()
        }
    }
    var botID: String? { if case let .bot(id,_) = self {return id};return nil }
}

struct CallNote107: Codable, Identifiable {
    let id:UUID
    let video:Bool
    let ended:Date
    let seconds:Int?
    let tasks:Int
    var label:String {
        let length=seconds.map{String(format:"%02d:%02d",$0/60,$0%60)} ?? "未接通"
        return (video ? "视频通话":"语音通话")+" · "+length+(tasks>0 ? " · 已提交 \(tasks) 条指令":"")
    }
    static func read(_ room:CallRoom107, defaults:UserDefaults = .standard)->[Self] {
        guard let data=defaults.data(forKey:room.key) else{return []}
        return (try? JSONDecoder().decode([Self].self,from:data)) ?? []
    }
    static func save(_ target:OmniTarget, connected:Date?, tasks:Int, now:Date=Date(), defaults:UserDefaults = .standard) {
        guard let room=target.room else{return}
        var list=read(room,defaults:defaults)
        guard !list.contains(where:{$0.id==target.id}) else{return}
        list.insert(Self(id:target.id,video:target.video,ended:now,seconds:connected.map{max(0,Int(now.timeIntervalSince($0)))},tasks:tasks),at:0)
        if let data=try? JSONEncoder().encode(Array(list.prefix(50))) {defaults.set(data,forKey:room.key)}
    }
}

struct Spoken107 {
    private var ids=Set<String>()
    mutating func accept(_ event:[String:Any])->String? {
        guard event["type"] as? String == "conversation.item.input_audio_transcription.completed",
              let raw=event["transcript"] as? String else{return nil}
        let text=raw.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !text.isEmpty else{return nil}
        if let id=event["item_id"] as? String ?? event["event_id"] as? String,!ids.insert(id).inserted{return nil}
        return String(text.prefix(4000))
    }
}

// Call rules shared by the phone and the offline regression. Local mode lets the
// phone end a sentence, then waits for input_audio_buffer.committed before
// response.create. Upload stays paused until the reply has finished playing.
struct OmniCall106 {
    enum Action {
        case send([String: Any])
        case play(Data)
        case stopPlayback
        case close(String)
    }
    var local = true
    private(set) var state = "正在聆听"
    private(set) var words = ""
    private(set) var heard = false
    private(set) var waiting = false
    private(set) var committing = false
    private(set) var playing = 0
    private(set) var closed = false
    private(set) var muted = false
    private var turn = OmniTurn106()
    private var pendingFrame: Data?
    private var audioSent = false
    private var interrupted = false
    private var receivedAudio = false
    private var replied = false
    private var holdUntil: Date?
    private let cooldown: TimeInterval = 0.45

    func holding(at now: Date = Date()) -> Bool {
        waiting || playing > 0 || (holdUntil.map { now < $0 } ?? false)
    }

    mutating func resetTurn() {
        turn = OmniTurn106()
        pendingFrame = nil
        heard = false
    }

    mutating func hangup() {
        closed = true
        resetTurn()
        waiting = false
        committing = false
        playing = 0
        holdUntil = nil
        pendingFrame = nil
    }

    mutating func setMuted(_ value: Bool) -> [[String: Any]] {
        muted = value
        guard value else { return [] }
        let clear = heard && !waiting
        resetTurn()
        return clear ? [["type": "input_audio_buffer.clear"]] : []
    }

    mutating func rehearse(state: String, words: String) {
        self.state = state
        self.words = words
    }

    mutating func capture(_ data: Data, at now: Date = Date()) -> [Action] {
        guard !closed, !muted else { return [] }
        if local && holding(at: now) { return [] }
        let db = OmniTurn106.level(data)
        let chunk: Data
        var commit = false
        if local {
            let result = turn.ingest(data, db: db)
            guard let audio = result.audio else { return [] }
            if !heard { state = "听到你了"; words = "" }
            chunk = audio
            commit = result.commit
        } else {
            chunk = data
        }
        var actions: [Action] = [.send(["type": "input_audio_buffer.append", "audio": chunk.base64EncodedString()])]
        heard = true
        audioSent = true
        if let frame = pendingFrame {
            pendingFrame = nil
            actions.append(.send(["type": "input_image_buffer.append", "image": frame.base64EncodedString()]))
        }
        if commit {
            resetTurn()
            waiting = true
            committing = true
            replied = false
            receivedAudio = false
            state = "语音已发送"
            actions.append(.send(["type": "input_audio_buffer.commit"]))
        }
        return actions
    }

    /// Keeps the newest JPEG. It is sent only with a later audio packet, and never
    /// before this call has uploaded audio.
    mutating func frame(_ jpeg: Data, at now: Date = Date()) {
        guard !closed, !muted else { return }
        if !local || !holding(at: now) { pendingFrame = jpeg }
    }

    mutating func handle(_ event: [String: Any], at now: Date = Date()) -> [Action] {
        guard !closed, let type = event["type"] as? String else { return [] }
        switch type {
        case "input_audio_buffer.committed":
            heard = false
            guard local, committing else { return [] }
            committing = false
            state = "千问正在思考"
            return [.send(["type": "response.create"])]
        case "input_audio_buffer.speech_started":
            // Manual mode owns the turn. A server speech event must not cancel the reply
            // or put the call back into listening.
            guard !local else { return [] }
            interrupted = true
            playing = 0
            state = "正在聆听"
            words = ""
            return [.stopPlayback]
        case "input_audio_buffer.speech_stopped":
            guard !local else { return [] }
            state = "正在思考…"
            return []
        case "response.created":
            interrupted = false
            words = ""
            state = "千问正在回复"
            return []
        case "response.audio.delta", "response.output_audio.delta":
            guard let text = event["delta"] as? String else { return [] }
            guard let chunk = Data(base64Encoded: text, options: .ignoreUnknownCharacters) else {
                closed = true
                return [.close("回复编码异常")]
            }
            guard !chunk.isEmpty else { return [] }
            if interrupted && !local { return [] }
            interrupted = false
            receivedAudio = true
            replied = true
            playing += 1
            holdUntil = nil
            state = "正在回答"
            return [.play(chunk)]
        case "response.audio_transcript.delta", "response.output_audio_transcript.delta":
            if !interrupted || local { words += event["delta"] as? String ?? "" }
            return []
        case "response.done":
            if let response = event["response"] as? [String: Any], response["status"] as? String == "failed" {
                closed = true
                return [.close("回复失败，请检查模型权限和余额")]
            }
            committing = false
            if receivedAudio {
                waiting = false
                if playing == 0 { settle(at: now) }
            } else if replied || waiting {
                // Audio can still arrive after response.done. Keep the microphone paused
                // briefly so a late packet is not mixed into the next sentence.
                holdUntil = now.addingTimeInterval(1.2)
                state = "千问正在回复"
            } else {
                waiting = false
            }
            return []
        case "error":
            let code = (event["error"] as? [String: Any])?["code"] as? String ?? ""
            closed = true
            return [.close("千问返回错误 " + String(code.prefix(48)) + "，请检查密钥、模型和音色")]
        default:
            return []
        }
    }

    mutating func playedBack(at now: Date = Date()) {
        playing = max(0, playing - 1)
        if playing == 0 { settle(at: now) }
    }

    /// Called once a second. Ends the short grace period after a reply with no audio yet.
    mutating func tick(at now: Date = Date()) {
        guard !closed, waiting, !committing, !receivedAudio, playing == 0 else { return }
        guard let until = holdUntil, now >= until else { return }
        waiting = false
        holdUntil = now.addingTimeInterval(cooldown)
        state = "本轮未返回语音，请再说一次"
    }

    private mutating func settle(at now: Date) {
        guard playing == 0 else { return }
        if receivedAudio {
            waiting = false
            receivedAudio = false
            holdUntil = now.addingTimeInterval(cooldown)
            state = "正在聆听"
        } else if !waiting {
            state = "正在聆听"
        }
    }
}

// Cosmetic reactions only. No frames, microphone samples or extra model requests.
enum VideoMood108: Equatable {
    case dialing, offline, paused, listening, thinking, talking, happy, caring, surprised, shy

    static func choose(live:Bool,busy:Bool,muted:Bool,state:String,words:String)->Self {
        guard live else{return busy ? .dialing : .offline}
        if muted {return .paused}
        if state=="正在回答" {
            let reply=String(words.suffix(80))
            func has(_ patterns:[String])->Bool {patterns.contains{reply.contains($0)}}
            if has(["别难过","抱抱","别担心","陪着你","辛苦了","不开心","没关系","安慰","🫂"]) {return .caring}
            if has(["害羞","脸红","不好意思","☺️","😳"]) {return .shy}
            if has(["哇","竟然","没想到","惊喜","😮"]) {return .surprised}
            if has(["哈哈","真棒","太棒","开心","恭喜","太好了","好耶","😄","🎉"]) {return .happy}
            return .talking
        }
        if ["语音已发送","千问正在思考","正在思考…","千问正在回复"].contains(state) {return .thinking}
        return .listening
    }

    var face:(emoji:String,title:String) {
        switch self {
        case .dialing: return ("👋","连接中")
        case .offline: return ("🌙","未接通")
        case .paused: return ("🤫","已暂停")
        case .listening: return ("👀","在听")
        case .thinking: return ("🤔","思考中")
        case .talking: return ("💬","回答中")
        case .happy: return ("😸","开心")
        case .caring: return ("🫂","安慰")
        case .surprised: return ("😮","惊喜")
        case .shy: return ("😳","害羞")
        }
    }
}

struct PetDock108 {
    var right=true
    var bottom=false
    func point(in size:CGSize, side:CGFloat, shift:CGSize)->CGPoint {
        func axis(_ length:CGFloat,_ far:Bool,_ change:CGFloat)->CGFloat {
            let edge=min(length/2,side/2+6)
            return min(length-edge,max(edge,(far ? length-edge:edge)+change))
        }
        return CGPoint(x:axis(size.width,right,shift.width),y:axis(size.height,bottom,shift.height))
    }
    mutating func settle(in size:CGSize,side:CGFloat,shift:CGSize) {
        let p=point(in:size,side:side,shift:shift)
        if size.width>side+12 {right=p.x>=size.width/2}
        if size.height>side+12 {bottom=p.y>=size.height/2}
    }
}
