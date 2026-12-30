import Foundation
import AVFoundation
@main struct CheckOmni {
    static func main() throws {
        verify106()
        verifyCall106()
        let format=AVAudioFormat(standardFormatWithSampleRate:24000,channels:1)!
        let data=Data([0,128,0,0,255,127])
        let audio=OmniWire.decode(data,format:format)!
        precondition(audio.frameLength==3)
        let p=audio.floatChannelData![0]
        precondition(p[0] == -1 && p[1] == 0 && p[2] > 0.999)
        precondition(OmniWire.decode(Data([1]),format:format)==nil)
        for m in ["qwen3-omni-flash-realtime","qwen3.5-omni-flash-realtime","qwen3.8-omni-flash-realtime"] {
            let cfg=OmniWire.config(model:m,voice:"Cherry",target:OmniTarget(name:"测试",video:true))
            let session=cfg["session"] as! [String:Any]
            precondition((session["turn_detection"] as? [String:Any])?["type"] as? String == "server_vad")
            precondition((session["modalities"] as? [String])==["text","audio"])
            let json=try JSONSerialization.data(withJSONObject:cfg)
            precondition(!json.isEmpty)
        }
        print("Omni session JSON and PCM16 decoding PASS")
    }
}

func verify106() {
    let capture=OmniCapture106()
    for (rate,channels) in [(48000.0,2),(44100.0,1),(16000.0,1)] {
        let format=AVAudioFormat(standardFormatWithSampleRate:rate,channels:AVAudioChannelCount(channels))!
        let b=AVAudioPCMBuffer(pcmFormat:format,frameCapacity:1024)!
        b.frameLength=1024
        for c in 0..<channels {
            for i in 0..<1024 {b.floatChannelData![c][i] = (c==channels-1 ? 0.12 : 0)*sin(Float(i)*0.1)}
        }
        let pcm=capture.read(b)!
        precondition(OmniTurn106.level(pcm) > -42)
        precondition(abs(Double(pcm.count)/2-1024*16000/rate)<100)
    }
    let silent=Data(count:640)
    let speech=Array(repeating:Int16(400),count:320).withUnsafeBytes{Data($0)}
    let db=OmniTurn106.level(speech)
    var gate=OmniTurn106()
    for _ in 0..<2 {
        for _ in 0..<100 {precondition(gate.ingest(silent,db:-100).audio==nil)}
        precondition(gate.ingest(speech,db:db).audio==nil)
        precondition(gate.ingest(silent,db:-100).audio==nil)
        for _ in 0..<40 {_=gate.ingest(speech,db:db)}
        precondition(gate.speaking)
        for _ in 0..<34 {precondition(!gate.ingest(silent,db:-100).commit)}
        precondition(gate.ingest(silent,db:-100).commit && !gate.speaking)
    }
    let cfg=OmniWire.config(model:"qwen3.8-omni-flash-realtime",voice:"Tina",target:OmniTarget(name:"测试",video:true),local:true)
    precondition((cfg["session"] as! [String:Any])["turn_detection"] is NSNull)
    print("106 · mono/stereo, changed input rates, pre-roll, silence and two automatic turns PASS")
}

func tone106(_ ms: Int) -> Data {
var out = Data()
for i in 0..<(ms * 16) {
    var sample = Int16(3200.0 * sin(Double(i) * 0.17)).littleEndian
    withUnsafeBytes(of: &sample) { out.append(contentsOf: $0) }
}
return out
}

func silence106(_ ms: Int) -> Data { Data(count: ms * 32) }

func kinds(_ actions: [OmniCall106.Action]) -> [String] {
actions.compactMap {
    if case .send(let event) = $0 { return event["type"] as? String }
    return nil
}
}

func feed(_ call: inout OmniCall106, _ pcm: Data, at start: Date, frame: Data? = nil) -> [OmniCall106.Action] {
var actions: [OmniCall106.Action] = []
var offset = 0
var step = 0
while offset < pcm.count {
    let end = min(pcm.count, offset + 640)
    let now = start.addingTimeInterval(Double(step) * 0.02)
    if let frame { call.frame(frame, at: now) }
    actions += call.capture(pcm.subdata(in: offset..<end), at: now)
    offset = end
    step += 1
}
return actions
}

func delta(_ pcm: Data) -> [String: Any] {
["type": "response.audio.delta", "delta": pcm.base64EncodedString()]
}

func verifyCall106() {
    let origin = Date(timeIntervalSince1970: 1_800_000_000)
    let jpeg = Data([0xFF, 0xD8, 0xFF, 0xD9])
    for name in ["弥音", "Bot"] {
        let target = OmniTarget(name: name, video: true, role: "测试")
        let config = OmniWire.config(model: "qwen3.8-omni-flash-realtime", voice: "Tina", target: target, local: true)
        let session = config["session"] as! [String: Any]
        precondition(session["turn_detection"] is NSNull, name)
        let input = ((session["audio"] as! [String: Any])["input"] as! [String: Any])["format"] as! [String: Any]
        precondition(input["sample_rate"] as? Int == 16000)
        precondition((session["instructions"] as? String)?.contains(name) == true)

        var call = OmniCall106()
        precondition(feed(&call, silence106(1200), at: origin).isEmpty, "\(name) silence")
        call.frame(jpeg, at: origin)
        precondition(call.capture(silence106(20), at: origin).isEmpty)

        for round in 1...2 {
            let start = origin.addingTimeInterval(Double(round) * 10)
            let sent = feed(&call, tone106(800), at: start, frame: jpeg) + feed(&call, silence106(900), at: start.addingTimeInterval(1))
            let order = kinds(sent)
            precondition(order.first == "input_audio_buffer.append", "\(name) round \(round)")
            precondition(order.last == "input_audio_buffer.commit")
            precondition(order.filter { $0 == "input_audio_buffer.commit" }.count == 1)
            let audioAt = order.firstIndex(of: "input_audio_buffer.append")!
            let imageAt = order.firstIndex(of: "input_image_buffer.append")!
            precondition(imageAt > audioAt, "\(name) camera frame follows audio")
            precondition(call.waiting && call.committing && call.state == "语音已发送")

            let held = feed(&call, tone106(400), at: start.addingTimeInterval(3))
            precondition(held.isEmpty, "\(name) waits before reply")

            let committed = call.handle(["type": "input_audio_buffer.committed"], at: start.addingTimeInterval(3))
            precondition(kinds(committed) == ["response.create"])
            precondition(call.handle(["type": "input_audio_buffer.committed"], at: start).isEmpty)

            _ = call.handle(["type": "response.created"], at: start)
            // A server speech event in local mode must not cancel the reply.
            precondition(call.handle(["type": "input_audio_buffer.speech_started"], at: start).isEmpty)
            let reply = tone106(40)
            let played = call.handle(delta(reply), at: start)
            precondition(played.contains { if case .play = $0 { return true }; return false })
            precondition(call.state == "正在回答" && call.playing == 1)
            _ = call.handle(["type": "response.audio_transcript.delta", "delta": "你好"], at: start)
            precondition(call.words == "你好")
            _ = call.handle(["type": "response.done", "response": ["status": "completed"]], at: start)
            precondition(feed(&call, tone106(300), at: start.addingTimeInterval(4)).isEmpty, "\(name) playback holds upload")
            call.playedBack(at: start.addingTimeInterval(4))
            precondition(call.playing == 0 && call.state == "正在聆听" && !call.waiting)
            // Speaker tail is ignored, then the next sentence can start.
            precondition(call.capture(tone106(20), at: start.addingTimeInterval(4.1)).isEmpty)
        }
    }

    // response.done before audio keeps the microphone closed, then late audio plays.
    var late = OmniCall106()
    let t = origin.addingTimeInterval(100)
    _ = feed(&late, tone106(700), at: t)
    _ = feed(&late, silence106(900), at: t.addingTimeInterval(1))
    _ = late.handle(["type": "input_audio_buffer.committed"], at: t)
    _ = late.handle(["type": "response.created"], at: t)
    _ = late.handle(["type": "response.done", "response": ["status": "completed"]], at: t)
    precondition(late.waiting)
    precondition(feed(&late, tone106(400), at: t.addingTimeInterval(2)).isEmpty)
    let latePlay = late.handle(delta(tone106(40)), at: t.addingTimeInterval(2.1))
    precondition(latePlay.contains { if case .play = $0 { return true }; return false })
    late.playedBack(at: t.addingTimeInterval(2.2))
    precondition(late.state == "正在聆听" && !late.waiting)

    // A finished reply with no audio returns to listening instead of staying stuck.
    var quiet = OmniCall106()
    _ = feed(&quiet, tone106(700), at: t)
    _ = feed(&quiet, silence106(900), at: t.addingTimeInterval(1))
    _ = quiet.handle(["type": "input_audio_buffer.committed"], at: t)
    _ = quiet.handle(["type": "response.created"], at: t)
    _ = quiet.handle(["type": "response.done", "response": ["status": "completed"]], at: t)
    quiet.tick(at: t.addingTimeInterval(2))
    precondition(!quiet.waiting && quiet.state == "本轮未返回语音，请再说一次")

    // Errors and hangup stop the call. Later audio is not uploaded.
    var failed = OmniCall106()
    let closed = failed.handle(["type": "error", "error": ["code": "invalid_api_key"]], at: t)
    precondition(closed.contains { if case .close = $0 { return true }; return false })
    precondition(failed.closed && feed(&failed, tone106(700), at: t).isEmpty)

    var hung = OmniCall106()
    _ = feed(&hung, tone106(300), at: t)
    hung.hangup()
    precondition(hung.closed && feed(&hung, tone106(800), at: t).isEmpty)
    precondition(hung.handle(["type": "input_audio_buffer.committed"], at: t).isEmpty)

    // Cloud mode still streams continuously and drops audio after a barge-in.
    var cloud = OmniCall106()
    cloud.local = false
    let streamed = feed(&cloud, tone106(200), at: t)
    precondition(kinds(streamed).allSatisfy { $0 == "input_audio_buffer.append" })
    _ = cloud.handle(["type": "response.created"], at: t)
    _ = cloud.handle(delta(tone106(20)), at: t)
    let barge = cloud.handle(["type": "input_audio_buffer.speech_started"], at: t)
    precondition(barge.contains { if case .stopPlayback = $0 { return true }; return false })
    precondition(cloud.handle(delta(tone106(20)), at: t).isEmpty)

    print("106 · Miyin and Bot two turns, commit order, camera frames, playback hold, silence, hangup and errors PASS")
}
