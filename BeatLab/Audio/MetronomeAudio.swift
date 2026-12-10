import Foundation
import AVFoundation
import AudioToolbox
import Combine
import UIKit
import Darwin
import os.lock
import BeatLabCore
import BeatLabDSP

final class RenderKernel: @unchecked Sendable {
    let pointer: OpaquePointer
    init?(rate: UInt32, settings: BLSettings) {
        guard let pointer = BLDSPCreate(rate, settings) else { return nil }
        self.pointer = pointer
    }
    deinit { BLDSPDestroy(pointer) }
}

/// Render-owned gain state; control updates never wait on the audio thread.
final class DrummerStemMixer: @unchecked Sendable {
    private let basePtr: UnsafeMutablePointer<Float>
    private let stem0: UnsafeMutablePointer<Float>
    private let stem1: UnsafeMutablePointer<Float>
    private let stem2: UnsafeMutablePointer<Float>
    private let stem3: UnsafeMutablePointer<Float>
    let frameCount: Int
    let startFrame: Int64
    let boundaryFrames: Int64
    let rampFrames: Float
    private var lock = os_unfair_lock()
    private var requestedMask: UInt8 = 0
    private var requestedGain: Float
    private var cachedMask: UInt8 = 0
    private var cachedGain: Float
    private var committedMask: UInt8 = 0
    private var stemGains: (Float, Float, Float, Float) = (0, 0, 0, 0)

    init(stems: DrummerBandStems, startFrame: Int64, gain: Float, bpm: Int = 60) {
        frameCount = stems.base.count
        self.startFrame = startFrame
        boundaryFrames = max(1, Int64((30.0 / Double(max(30, min(240, bpm))) * stems.sampleRate).rounded()))
        rampFrames = max(1, Float((stems.sampleRate * 0.025).rounded()))
        let initialGain = gain.isFinite ? min(1, max(0, gain)) : 0
        requestedGain = initialGain; cachedGain = initialGain
        let count = stems.base.count
        func copy(_ samples: [Float]) -> UnsafeMutablePointer<Float> {
            let ptr = UnsafeMutablePointer<Float>.allocate(capacity: count)
            samples.withUnsafeBufferPointer { ptr.initialize(from: $0.baseAddress!, count: count) }
            return ptr
        }
        basePtr = copy(stems.base)
        stem0 = copy(stems.stems[0])
        stem1 = copy(stems.stems[1])
        stem2 = copy(stems.stems[2])
        stem3 = copy(stems.stems[3])
    }
    deinit {
        for ptr in [basePtr, stem0, stem1, stem2, stem3] {
            ptr.deinitialize(count: frameCount); ptr.deallocate()
        }
    }
    func setMask(_ mask: UInt8) {
        os_unfair_lock_lock(&lock); requestedMask = mask & 0x0f; os_unfair_lock_unlock(&lock)
    }
    func setGain(_ gain: Float) {
        os_unfair_lock_lock(&lock); requestedGain = gain.isFinite ? min(1, max(0, gain)) : 0; os_unfair_lock_unlock(&lock)
    }
    func mix(into output: UnsafeMutablePointer<Float>, startFrame renderStart: Int64, count: UInt32) {
        if os_unfair_lock_trylock(&lock) {
            cachedMask = requestedMask; cachedGain = requestedGain
            os_unfair_lock_unlock(&lock)
        }
        let step = 1 / rampFrames
        for i in 0..<Int(count) {
            let frame = renderStart + Int64(i)
            guard frame >= startFrame, frame - startFrame < Int64(frameCount) else { continue }
            let offset = Int(frame - startFrame)
            if committedMask != cachedMask && (frame - startFrame) % boundaryFrames == 0 { committedMask = cachedMask }
            stemGains.0 = committedMask & 1 != 0 ? min(1, stemGains.0 + step) : max(0, stemGains.0 - step)
            stemGains.1 = committedMask & 2 != 0 ? min(1, stemGains.1 + step) : max(0, stemGains.1 - step)
            stemGains.2 = committedMask & 4 != 0 ? min(1, stemGains.2 + step) : max(0, stemGains.2 - step)
            stemGains.3 = committedMask & 8 != 0 ? min(1, stemGains.3 + step) : max(0, stemGains.3 - step)
            let bed = basePtr[offset] + stemGains.0 * stem0[offset] + stemGains.1 * stem1[offset] + stemGains.2 * stem2[offset] + stemGains.3 * stem3[offset]
            output[i] = max(-1, min(1, output[i] + bed * cachedGain))
        }
    }
}

/// One render thread owns this state. Four beats are rendered in samples,
/// then the original kernel resumes at its unchanged next frame.
final class PracticeResumeBridge: @unchecked Sendable {
    let original: RenderKernel
    let countIn: RenderKernel
    var remaining: UInt32
    let ticksPerFrame: Double
    let stemMixer: DrummerStemMixer?
    init(original: RenderKernel, countIn: RenderKernel, frames: UInt32, rate: Double, stemMixer: DrummerStemMixer? = nil) {
        self.stemMixer = stemMixer
        self.original = original; self.countIn = countIn; remaining = frames; ticksPerFrame = Double(AVAudioTime.hostTime(forSeconds: 1)) / rate
    }
    func render(_ output: UnsafeMutablePointer<Float>, count: UInt32, host: UInt64) {
        let prefix = min(count, remaining)
        if prefix > 0 { BLDSPRender(countIn.pointer, output, prefix, host); remaining -= prefix }
        if prefix < count {
            let tailHost = host + UInt64((Double(prefix) * ticksPerFrame).rounded())
            let tail = output.advanced(by: Int(prefix))
            BLDSPRender(original.pointer, tail, count - prefix, tailHost)
            var clock = BLClock()
            if BLDSPReadClock(original.pointer, &clock) { stemMixer?.mix(into: tail, startFrame: clock.renderStartFrame, count: count - prefix) }
        }
    }
}

/// A bounded input-feedback voice. Musical cues and judgments remain elsewhere.
@MainActor
final class PracticeFeedbackVoice {
    let node = AVAudioPlayerNode()
    private weak var graph: AVAudioEngine?
    private let buffers: [TimingGrade: AVAudioPCMBuffer]
    private let drums: [Stroke: AVAudioPCMBuffer]
    private var gain: Float

    init?(graph: AVAudioEngine, sampleRate: Double, gain: Float) {
        guard sampleRate.isFinite, (8_000...192_000).contains(sampleRate),
              let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1),
              let perfect = Self.makeBuffer(grade: .perfect, sampleRate: sampleRate) else { return nil }
        buffers = [.perfect: perfect, .early: perfect, .late: perfect, .extra: perfect]
        var drums: [Stroke: AVAudioPCMBuffer] = [:]
        for stroke in [Stroke.left, .right] { drums[stroke] = Self.makeDrumBuffer(stroke: stroke, sampleRate: sampleRate) }
        self.drums = drums
        self.gain = gain.isFinite ? min(1, max(0, gain)) : 0
        self.graph = graph
        graph.attach(node)
        graph.connect(node, to: graph.mainMixerNode, format: format)
        node.volume = self.gain
        node.prepare(withFrameCount: max(perfect.frameLength, drums.values.map(\.frameLength).max() ?? 0))
    }

    /// Drummer-stage tom for one hand (DRUM-01). The same sample plays for
    /// every judgment; left and right differ only in pitch. Deterministic noise
    /// gives a stick "snap" without randomness between runs.
    static func makeDrumBuffer(stroke: Stroke, sampleRate: Double) -> AVAudioPCMBuffer? {
        guard stroke != .rest, sampleRate.isFinite, (8_000...192_000).contains(sampleRate),
              let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else { return nil }
        let duration = 0.110
        let count = Int(sampleRate * duration)
        guard count > 2, let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count)),
              let samples = buffer.floatChannelData?.pointee else { return nil }
        buffer.frameLength = AVAudioFrameCount(count)
        let base = stroke == .left ? 128.0 : 196.0
        var seed: UInt32 = stroke == .left ? 0x9E37_79B9 : 0x85EB_CA6B
        var phase = 0.0
        for index in 0..<count {
            let time = Double(index) / sampleRate
            // Pitch drops quickly like a struck drum head.
            let frequency = base * (1 + 0.9 * exp(-time * 60))
            phase += 2 * .pi * frequency / sampleRate
            let body = 0.30 * exp(-time * 32) * sin(phase)
            seed = seed &* 1_664_525 &+ 1_013_904_223
            let noise = Double(Int32(bitPattern: seed)) / Double(Int32.max)
            let snap = 0.10 * exp(-time * 220) * noise
            let fadeIn = min(1, time / 0.0015)
            let fadeOut = min(1, Double(count - 1 - index) / (sampleRate * 0.012))
            samples[index] = index == 0 || index == count - 1 ? 0
                : Float(max(-0.35, min(0.35, (body + snap) * fadeIn * fadeOut)))
        }
        return buffer
    }

    /// Plays the hand's drum for a judged press on the drummer stage only.
    @discardableResult
    func playDrum(_ stroke: Stroke) -> Bool {
        guard graph?.isRunning == true, gain > 0, let buffer = drums[stroke] else { return false }
        node.scheduleBuffer(buffer, at: nil, options: .interrupts)
        if !node.isPlaying { node.play() }
        return true
    }

    static func makeBuffer(grade: TimingGrade, sampleRate: Double) -> AVAudioPCMBuffer? {
        guard sampleRate.isFinite, (8_000...192_000).contains(sampleRate),
              let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else { return nil }
        let duration = 0.040
        let count = Int(sampleRate * duration)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count)),
              let samples = buffer.floatChannelData?.pointee else { return nil }
        buffer.frameLength = AVAudioFrameCount(count)
        for index in 0..<count {
            let time = Double(index) / sampleRate
            let taper = pow(sin(.pi * Double(index) / Double(count - 1)), 2)
            // Same authored percussion sample for every valid press/hand/grade.
            let wave = 0.20 * exp(-time * 95) * sin(2 * .pi * (180 * time + 10 * (1 - exp(-time * 35))))
            samples[index] = index == 0 || index == count - 1 ? 0 : Float(taper * wave)
        }
        return buffer
    }

    @discardableResult
    func play(_ grade: TimingGrade) -> Bool {
        guard graph?.isRunning == true, gain > 0, let buffer = buffers[grade] else { return false }
        // Replace the previous short effect; rapid/extra inputs cannot queue a song.
        node.scheduleBuffer(buffer, at: nil, options: .interrupts)
        if !node.isPlaying { node.play() }
        return true
    }
    func setGain(_ value: Float) {
        gain = value.isFinite ? min(1, max(0, value)) : 0
        node.volume = gain
        if gain == 0 { node.stop() }
    }
    func detach() {
        node.stop()
        graph?.detach(node)
        graph = nil
    }
}

@MainActor
final class MetronomeAudio: ObservableObject {
    struct DisplayBeat: Equatable {
        let index: Int
        let count: Int
        let phase: Double
        let configuration: MetronomeConfiguration
        let bar: UInt64
        let muted: Bool
        let number: UInt64
    }

    @Published private(set) var isPlaying = false
    @Published private(set) var status: String?
    @Published private(set) var volume: Float = 0.7
    @Published private(set) var sound: CountSound = .click
    @Published private(set) var gapBars = 0
    @Published private(set) var ladderBars = 0
    @Published private(set) var preparingVoice = false
    private var voiceSamples: [[Float]] = []
    private var voiceRate: Double = 0
    private let countVoice = CountVoice()
    private var preparation: Task<Void, Never>?
    private var voiceGeneration = 0
    private var requestedTempo = 80
    private var engine: AVAudioEngine?
    private var source: AVAudioSourceNode?
    private var feedbackVoice: PracticeFeedbackVoice?
    private var practicePlaybackKernel: RenderKernel?
    private var pausedKernel: RenderKernel?
    private var kernel: RenderKernel?
    private var observers: [NSObjectProtocol] = []
    private var latencyEstimate: Double = 0
    private var drummerStemMixer: DrummerStemMixer?
    private var drummerStemBPM: Int?
    private(set) var drummerDynamicStemsAvailable = false
    private(set) var drummerBandMask: UInt8 = 0
    private var finaleEngine: AVAudioEngine?
    private var finaleNode: AVAudioPlayerNode?
    private var demoEngine: AVAudioEngine?
    private var demoNodes: [AVAudioPlayerNode] = []
    private var demoTapVoice: PracticeFeedbackVoice?

    init() {
        let center = NotificationCenter.default
        for name in [AVAudioSession.interruptionNotification,
                     AVAudioSession.routeChangeNotification,
                     AVAudioSession.mediaServicesWereResetNotification,
                     Notification.Name.AVAudioEngineConfigurationChange,
                     UIApplication.didEnterBackgroundNotification] {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                Task { @MainActor [weak self] in self?.handle(note) }
            })
        }
    }

    deinit {
        // App root owns this object for its lifetime; stop graph before freeing C state.
        demoEngine?.stop()
        finaleEngine?.stop()
        engine?.stop()
        if let node = source { engine?.detach(node) }
        for observer in observers { NotificationCenter.default.removeObserver(observer) }
    }

    var practiceFeedbackAvailable: Bool { feedbackVoice != nil }
    var practiceFeedbackIsPlaying: Bool { isPlaying && feedbackVoice?.node.isPlaying == true }
    private(set) var practiceGrooveAvailable = false
    private(set) var drummerAccompanimentAvailable = false

    func start(configuration: MetronomeConfiguration, practiceFeedback: Bool = false, eggMission: Bool = false, drummerAccompaniment: Bool = false, drummerBars: Int = 4, drummerStyle: DrummerMusicStyle = .forestMarch) {
        guard !isPlaying else { return }
        stop()
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .default)
            try session.setPreferredIOBufferDuration(0.005)
            try session.setActive(true)
            let sampleRate = session.sampleRate
            guard sound == .click || (voiceRate == sampleRate && voiceSamples.count == 5) else {
                stop(reason: "語音尚未準備完成，請稍候或切回 Click。")
                selectSound(sound)
                return
            }
            guard sampleRate == sampleRate.rounded(),
                  let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1),
                  let owner = RenderKernel(rate: UInt32(sampleRate), settings: Self.settings(configuration)) else {
                throw AudioFailure.unsupportedRoute
            }
            kernel = owner
            practicePlaybackKernel = practiceFeedback ? owner : nil
            if drummerAccompaniment, practiceFeedback, sound == .click, gapBars == 0, ladderBars == 0,
               (30...240).contains(configuration.tempo.bpm), configuration.timeSignature == .fourFour,
               configuration.subdivision == .quarter {
                let bpm = configuration.tempo.bpm
                let bars = max(1, min(16, drummerBars))
                let countInFrames = Int64((4.0 * 60.0 / Double(bpm) * sampleRate).rounded())
                if let stems = DrummerBackingTrack.bandStems(
                    sampleRate: sampleRate, bpm: bpm, bars: bars, style: drummerStyle
                ) {
                    drummerStemMixer = DrummerStemMixer(
                        stems: stems, startFrame: countInFrames, gain: volume, bpm: bpm
                    )
                    drummerStemBPM = bpm
                    drummerAccompanimentAvailable = true; drummerDynamicStemsAvailable = true
                }
            } else if !drummerAccompaniment, eggMission, practiceFeedback, sound == .click, gapBars == 0, ladderBars == 0,
               configuration.tempo.bpm == 60, configuration.timeSignature == .fourFour,
               configuration.subdivision == .quarter,
               let samples = PracticeGroove.samples(sampleRate: sampleRate) {
                practiceGrooveAvailable = samples.withUnsafeBufferPointer {
                    BLDSPSetPracticeBed(owner.pointer, $0.baseAddress, UInt32($0.count), UInt32(sampleRate) * 4)
                }
            }
            for (index, samples) in voiceSamples.enumerated() where voiceRate == sampleRate {
                let loaded = samples.withUnsafeBufferPointer {
                    BLDSPSetVoice(owner.pointer, Int32(index), $0.baseAddress, UInt32($0.count))
                }
                guard loaded else { throw AudioFailure.unsupportedRoute }
            }
            BLDSPSetGain(owner.pointer, volume)
            _ = BLDSPSetPracticeOptions(owner.pointer, Int32(sound.rawValue), Int32(gapBars), Int32(ladderBars))
            requestedTempo = configuration.tempo.bpm
            let graph = AVAudioEngine()
            let stemMixer = drummerStemMixer
            let node = AVAudioSourceNode(format: format) { silence, timestamp, count, bufferList in
                let buffers = UnsafeMutableAudioBufferListPointer(bufferList)
                guard buffers.count == 1, let data = buffers[0].mData else {
                    for buffer in buffers {
                        if let data = buffer.mData { memset(data, 0, Int(buffer.mDataByteSize)) }
                    }
                    silence.pointee = true
                    return noErr
                }
                let ptr = data.assumingMemoryBound(to: Float.self)
                BLDSPRender(owner.pointer, ptr, count, timestamp.pointee.mHostTime)
                var clock = BLClock()
                if BLDSPReadClock(owner.pointer, &clock) { stemMixer?.mix(into: ptr, startFrame: clock.renderStartFrame, count: count) }
                silence.pointee = false
                return noErr
            }
            engine = graph
            source = node
            graph.attach(node)
            graph.connect(node, to: graph.mainMixerNode, format: format)
            if practiceFeedback {
                feedbackVoice = PracticeFeedbackVoice(graph: graph, sampleRate: sampleRate, gain: volume)
            }
            graph.prepare()
            // An estimate for display, not a measured score/calibration guarantee.
            latencyEstimate = session.outputLatency + session.ioBufferDuration
            try graph.start()
            isPlaying = true
            status = nil
        } catch {
            stop(reason: "暫時無法播放。請確認音訊輸出後再試。")
        }
    }

    func stop(reason: String? = nil) {
        stopDrummerDemo(); stopDrummerFinale()
        // stop() closes rendering before detached node releases its callback capture.
        engine?.stop()
        feedbackVoice?.detach(); feedbackVoice = nil
        if let source { engine?.detach(source) }
        source = nil
        engine = nil
        // The callback retains RenderKernel, so an in-flight callback never sees freed state.
        kernel = nil; practicePlaybackKernel = nil; pausedKernel = nil
        practiceGrooveAvailable = false
        drummerAccompanimentAvailable = false
        drummerStemMixer = nil; drummerStemBPM = nil; drummerBandMask = 0; drummerDynamicStemsAvailable = false
        isPlaying = false
        status = reason
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    /// Freeze at the next frame after the last rendered buffer, not an invented
    /// sub-buffer touch time. No future cue is rendered while paused.
    func pausePractice() -> Double? {
        guard isPlaying, let owner = practicePlaybackKernel, let graph = engine else { return nil }
        graph.pause(); feedbackVoice?.node.stop()
        var clock = BLClock()
        guard BLDSPReadClock(owner.pointer, &clock), clock.sampleRate > 0 else {
            do { try graph.start() } catch { stop(reason: "未能暫停，請重新開始。") }
            return nil
        }
        pausedKernel = owner; isPlaying = false
        return Double(clock.renderStartFrame + Int64(clock.frameCount)) / Double(clock.sampleRate)
    }
    func resumePractice(bpm: Int) -> Double? {
        guard !isPlaying, let original = pausedKernel,
              let tempo = try? Tempo(bpm: bpm),
              let config = try? MetronomeConfiguration(tempo: tempo, timeSignature: .fourFour, subdivision: .quarter, accentEnabled: true),
              let countIn = RenderKernel(rate: UInt32(sampleRate), settings: Self.settings(config)),
              let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else { return nil }
        let frames = UInt32((4 * 60 / Double(bpm) * sampleRate).rounded())
        let bridge = PracticeResumeBridge(original: original, countIn: countIn, frames: frames, rate: sampleRate, stemMixer: drummerStemMixer)
        BLDSPSetGain(countIn.pointer, volume)
        engine?.stop(); feedbackVoice?.detach()
        if let source { engine?.detach(source) }
        let graph = AVAudioEngine()
        let node = AVAudioSourceNode(format: format) { silence, stamp, count, list in
            let buffers = UnsafeMutableAudioBufferListPointer(list)
            guard buffers.count == 1, let data = buffers[0].mData else { silence.pointee = true; return noErr }
            bridge.render(data.assumingMemoryBound(to: Float.self), count: count, host: stamp.pointee.mHostTime)
            silence.pointee = false; return noErr
        }
        engine = graph; source = node; kernel = countIn; practicePlaybackKernel = original
        graph.attach(node); graph.connect(node, to: graph.mainMixerNode, format: format)
        feedbackVoice = PracticeFeedbackVoice(graph: graph, sampleRate: sampleRate, gain: volume)
        graph.prepare()
        do { try graph.start(); pausedKernel = nil; isPlaying = true; status = nil; return Double(frames) / sampleRate }
        catch { stop(reason: "未能續玩，請重新開始。"); return nil }
    }

    func request(_ configuration: MetronomeConfiguration) {
        if let bpm = drummerStemBPM, configuration.tempo.bpm != bpm || configuration.timeSignature != .fourFour || configuration.subdivision != .quarter {
            drummerStemMixer?.setGain(0); drummerStemMixer = nil; drummerStemBPM = nil
            drummerDynamicStemsAvailable = false; drummerAccompanimentAvailable = false
        }
        var settings = Self.settings(configuration)
        if configuration.tempo.bpm != requestedTempo { setLadder(0) }
        else if ladderBars > 0, let kernel { settings.bpm = BLDSPRequestedSettings(kernel.pointer).bpm }
        requestedTempo = configuration.tempo.bpm
        if let kernel { _ = BLDSPRequest(kernel.pointer, settings) }
    }

    func selectSound(_ value: CountSound) {
        sound = value
        if value == .click {
            voiceGeneration += 1; preparation?.cancel(); countVoice.cancel(); preparingVoice = false
            updateOptions()
            if !isPlaying { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }
            return
        }
        // Loading voices requires a stopped kernel; switching an active graph stops safely.
        if isPlaying { stop(reason: "語音模式已變更，請重新開始。") }
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .default)
            try session.setActive(true)
        } catch { status = "無法準備語音，請切回 Click。"; return }
        let rate = session.sampleRate
        guard rate >= 8000 else { status = "音訊輸出尚未準備完成。"; return }
        guard voiceRate != rate || voiceSamples.count != 5 else {
            if !isPlaying { try? session.setActive(false, options: .notifyOthersOnDeactivation) }
            return
        }
        preparation?.cancel(); countVoice.cancel(); voiceGeneration += 1
        let generation = voiceGeneration
        preparingVoice = true
        preparation = Task { [weak self] in
            guard let self else { return }
            do {
                let samples = try await countVoice.prepare(sampleRate: rate)
                guard !Task.isCancelled, generation == voiceGeneration else { return }
                voiceSamples = samples; voiceRate = rate; status = nil
            } catch {
                guard generation == voiceGeneration else { return }
                status = "無法準備語音，請切回 Click 或再試一次。"
            }
            if generation == voiceGeneration { preparingVoice = false }
            if !isPlaying { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }
        }
    }
    func setGap(_ bars: Int) { gapBars = min(2, max(0, bars)); updateOptions() }
    func setLadder(_ bars: Int) { ladderBars = min(32, max(0, bars)); updateOptions() }
    private func updateOptions() {
        if let kernel { _ = BLDSPSetPracticeOptions(kernel.pointer, Int32(sound.rawValue), Int32(gapBars), Int32(ladderBars)) }
    }

    var routeIdentity: String {
        AVAudioSession.sharedInstance().currentRoute.outputs.map { "\($0.portType.rawValue):\($0.uid)" }.joined(separator: "|")
    }
    var sampleRate: Double { AVAudioSession.sharedInstance().sampleRate }
    var supportsCalibration: Bool {
        AVAudioSession.sharedInstance().currentRoute.outputs.allSatisfy {
            ![AVAudioSession.Port.bluetoothA2DP, .bluetoothHFP, .bluetoothLE].contains($0.portType)
        }
    }
    /// Engine sample zero projected to estimated audible host time; refreshed from rendered data.
    func audibleEpoch() -> Double? {
        guard isPlaying, let kernel else { return nil }
        var clock = BLClock()
        guard BLDSPReadClock(kernel.pointer, &clock), clock.hostTime > 0 else { return nil }
        return AVAudioTime.seconds(forHostTime: clock.hostTime) - Double(clock.renderStartFrame) / Double(clock.sampleRate) + latencyEstimate
    }

    func setGain(_ value: Float) {
        volume = min(1, max(0, value))
        if let kernel { BLDSPSetGain(kernel.pointer, volume) }
        if let practicePlaybackKernel { BLDSPSetGain(practicePlaybackKernel.pointer, volume) }
        feedbackVoice?.setGain(volume)
        drummerStemMixer?.setGain(volume)
        finaleNode?.volume = volume
        demoNodes.forEach { $0.volume = volume }
        demoTapVoice?.setGain(volume)
    }

    @discardableResult
    func playPracticeFeedback(_ grade: TimingGrade) -> Bool {
        guard isPlaying else { return false }
        return feedbackVoice?.play(grade) ?? false
    }

    /// DRUM-01: drummer-stage hand drum; other lessons keep the click above.
    @discardableResult
    func playPracticeDrum(_ stroke: Stroke) -> Bool {
        guard isPlaying else { return false }
        return feedbackVoice?.playDrum(stroke) ?? false
    }

    func displayBeat(now: Double? = nil) -> DisplayBeat? {
        guard isPlaying, let kernel else { return nil }
        var clock = BLClock()
        guard BLDSPReadClock(kernel.pointer, &clock), clock.hostTime > 0 else { return nil }
        let now = now ?? AVAudioTime.seconds(forHostTime: mach_absolute_time())
        let renderTime = AVAudioTime.seconds(forHostTime: clock.hostTime)
        let frame = clock.renderStartFrame + Int64(((now - renderTime - latencyEstimate) * Double(clock.sampleRate)).rounded(.down))
        var beat = BLBeat()
        guard BLDSPReadBeat(kernel.pointer, frame, &beat),
              let configuration = Self.configuration(beat.settings) else { return nil }
        let phase = Double(frame - beat.startFrame) / Double(beat.endFrame - beat.startFrame)
        return DisplayBeat(index: Int(beat.beatInBar), count: configuration.timeSignature.beatsPerBar,
                           phase: min(1, max(0, phase)), configuration: configuration, bar: beat.barNumber,
                           muted: beat.muted, number: beat.beatNumber)
    }

    struct DemoSchedule {
        let stepDuration: Double
        let drums: [(frame: AVAudioFramePosition, stroke: Stroke)]
        let clicks: [AVAudioFramePosition]
    }

    static func demoSchedule(steps: [Stroke], stepsPerBeat: Int, bpm: Int, sampleRate: Double) -> DemoSchedule? {
        guard !steps.isEmpty, stepsPerBeat > 0, bpm > 0,
              sampleRate.isFinite, (8_000...192_000).contains(sampleRate) else { return nil }
        let duration = 60.0 / Double(bpm) / Double(stepsPerBeat)
        let framesPerStep = duration * sampleRate
        let maxFrame = max(Double(steps.count - 1) * framesPerStep, 3 * 60.0 / Double(bpm) * sampleRate)
        guard framesPerStep.isFinite, duration > 0, maxFrame.isFinite,
              maxFrame < Double(Int64.max) else { return nil }
        let drums = steps.enumerated().compactMap { index, stroke -> (frame: AVAudioFramePosition, stroke: Stroke)? in
            guard stroke != .rest else { return nil }
            return (AVAudioFramePosition((Double(index) * framesPerStep).rounded()), stroke)
        }
        let clicks = (0..<4).map { AVAudioFramePosition((Double($0) * 60.0 / Double(bpm) * sampleRate).rounded()) }
        return DemoSchedule(stepDuration: duration, drums: drums, clicks: clicks)
    }

    func playDrummerDemo(steps: [Stroke], stepsPerBeat: Int, bpm: Int, style: DrummerMusicStyle = .forestMarch) -> DrummerDemoTiming? {
        // Do not interrupt an active judged transport.
        guard !isPlaying, pausedKernel == nil, (30...240).contains(bpm),
              Self.demoSchedule(steps: steps, stepsPerBeat: stepsPerBeat, bpm: bpm, sampleRate: 48_000) != nil else { return nil }
        stopDrummerDemo(); stopDrummerFinale()
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .default)
            try session.setPreferredIOBufferDuration(0.005)
            try session.setActive(true)
            let rate = session.sampleRate
            guard let schedule = Self.demoSchedule(steps: steps, stepsPerBeat: stepsPerBeat, bpm: bpm, sampleRate: rate),
                  let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1),
                  let click = PracticeFeedbackVoice.makeBuffer(grade: .perfect, sampleRate: rate),
                  let left = PracticeFeedbackVoice.makeDrumBuffer(stroke: .left, sampleRate: rate),
                  let right = PracticeFeedbackVoice.makeDrumBuffer(stroke: .right, sampleRate: rate) else { throw AudioFailure.unsupportedRoute }
            let graph = AVAudioEngine()
            let drums = AVAudioPlayerNode(), pulse = AVAudioPlayerNode()
            demoEngine = graph
            demoNodes = [drums, pulse]
            if let samples = DrummerBackingTrack.demoSamples(sampleRate: rate, bpm: bpm, style: style),
               let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)),
               let channel = buffer.floatChannelData?.pointee {
                buffer.frameLength = AVAudioFrameCount(samples.count)
                samples.withUnsafeBufferPointer { channel.update(from: $0.baseAddress!, count: $0.count) }
                let backing = AVAudioPlayerNode()
                demoNodes.append(backing)
                graph.attach(backing); graph.connect(backing, to: graph.mainMixerNode, format: format)
                backing.volume = volume
                backing.scheduleBuffer(buffer, at: AVAudioTime(sampleTime: 0, atRate: rate))
            }
            for node in [drums, pulse] {
                graph.attach(node); graph.connect(node, to: graph.mainMixerNode, format: format)
                node.volume = volume
            }
            guard let tap = PracticeFeedbackVoice(graph: graph, sampleRate: rate, gain: volume) else { throw AudioFailure.unsupportedRoute }
            demoTapVoice = tap
            graph.prepare()
            try graph.start()
            for event in schedule.drums {
                drums.scheduleBuffer(event.stroke == .left ? left : right,
                                     at: AVAudioTime(sampleTime: event.frame, atRate: rate))
            }
            for frame in schedule.clicks {
                pulse.scheduleBuffer(click, at: AVAudioTime(sampleTime: frame, atRate: rate))
            }
            let host = mach_absolute_time() + AVAudioTime.hostTime(forSeconds: 0.25)
            let start = AVAudioTime(hostTime: host)
            demoNodes.forEach { $0.play(at: start) }
            return DrummerDemoTiming(start: AVAudioTime.seconds(forHostTime: host) + session.outputLatency + session.ioBufferDuration,
                                     steps: steps, stepDuration: schedule.stepDuration)
        } catch {
            stopDrummerDemo()
            return nil
        }
    }

    func updateDrummerBandMask(_ mask: UInt8) {
        drummerBandMask = mask & 0x0f
        drummerStemMixer?.setMask(drummerBandMask)
    }

    @discardableResult
    func playDrummerFinale(mask: UInt8, bpm: Int = 60, style: DrummerMusicStyle = .forestMarch) -> Bool {
        guard !isPlaying, pausedKernel == nil, (30...240).contains(bpm), mask & 0x0f != 0, volume > 0 else { return false }
        stopDrummerFinale()
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .default)
            try session.setActive(true)
            let rate = session.sampleRate
            guard let stems = DrummerBackingTrack.bandStems(sampleRate: rate, bpm: bpm, bars: 4, style: style),
                  let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1) else { throw AudioFailure.unsupportedRoute }
            let samples = stems.mixCoda(mask: mask & 0x0f)
            guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)),
                  let channel = buffer.floatChannelData?.pointee else { throw AudioFailure.unsupportedRoute }
            buffer.frameLength = AVAudioFrameCount(samples.count)
            samples.withUnsafeBufferPointer { channel.update(from: $0.baseAddress!, count: $0.count) }
            let graph = AVAudioEngine(), node = AVAudioPlayerNode()
            finaleEngine = graph; finaleNode = node
            graph.attach(node); graph.connect(node, to: graph.mainMixerNode, format: format)
            node.volume = volume; graph.prepare(); try graph.start()
            node.scheduleBuffer(buffer, completionCallbackType: .dataPlayedBack) { [weak self, weak node] _ in
                Task { @MainActor [weak self, weak node] in
                    guard let self, self.finaleNode === node else { return }
                    self.stopDrummerFinale()
                }
            }
            node.play()
            return true
        } catch { stopDrummerFinale(); return false }
    }
    func stopDrummerFinale() {
        finaleNode?.stop(); finaleEngine?.stop()
        finaleNode = nil; finaleEngine = nil
    }

    func stopDrummerDemo() {
        demoNodes.forEach { $0.stop() }
        demoTapVoice?.detach(); demoTapVoice = nil
        demoEngine?.stop()
        demoNodes.removeAll()
        demoEngine = nil
    }

    @discardableResult
    func playDrummerDemoTap(_ stroke: Stroke) -> Bool {
        demoTapVoice?.playDrum(stroke) ?? false
    }

    private enum AudioFailure: Error { case unsupportedRoute }

    private func handle(_ note: Notification) {
        if note.name == AVAudioSession.routeChangeNotification,
           let reason = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
           reason == AVAudioSession.RouteChangeReason.categoryChange.rawValue { return }
        if note.name == AVAudioSession.routeChangeNotification || note.name == AVAudioSession.mediaServicesWereResetNotification {
            voiceGeneration += 1; preparation?.cancel(); countVoice.cancel()
            voiceSamples = []; voiceRate = 0; preparingVoice = false
        }
        if note.name == UIApplication.didEnterBackgroundNotification || note.name == AVAudioSession.interruptionNotification {
            voiceGeneration += 1; preparation?.cancel(); countVoice.cancel(); preparingVoice = false
            if !isPlaying { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }
        }
        // A paused practice still owns a live graph/kernel. An environment
        // change invalidates it even though it is not currently rendering.
        guard isPlaying || pausedKernel != nil || demoEngine != nil || finaleEngine != nil else { return }
        if note.name == Notification.Name.AVAudioEngineConfigurationChange,
           let changed = note.object as? AVAudioEngine, changed !== engine && changed !== demoEngine && changed !== finaleEngine { return }
        if note.name == AVAudioSession.interruptionNotification,
           let kind = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
           kind != AVAudioSession.InterruptionType.began.rawValue { return }
        stop(reason: "音訊環境已改變。準備好後，請重新開始。")
    }

    static func settings(_ configuration: MetronomeConfiguration) -> BLSettings {
        let meter = TimeSignature.allCases.firstIndex(of: configuration.timeSignature) ?? 2
        let sub = Subdivision.allCases.firstIndex(of: configuration.subdivision) ?? 0
        return BLSettings(bpm: Int32(configuration.tempo.bpm), meter: Int32(meter),
                          subdivision: Int32(sub), accent: configuration.accentEnabled ? 1 : 0,
                          beatPattern: Int32(configuration.encodedBeatPattern), timbre: Int32(configuration.clickTimbre.rawValue))
    }

    private static func configuration(_ settings: BLSettings) -> MetronomeConfiguration? {
        guard TimeSignature.allCases.indices.contains(Int(settings.meter)),
              Subdivision.allCases.indices.contains(Int(settings.subdivision)),
              let tempo = try? Tempo(bpm: Int(settings.bpm)),
              let timbre = ClickTimbre(rawValue: Int(settings.timbre)) else { return nil }
        let signature = TimeSignature.allCases[Int(settings.meter)]
        let pattern: [BeatEmphasis]? = settings.beatPattern == 0 ? nil : (0..<signature.beatsPerBar).compactMap {
            BeatEmphasis(rawValue: (Int(settings.beatPattern) >> ($0 * 2)) & 3)
        }
        return try? MetronomeConfiguration(tempo: tempo,
            timeSignature: signature,
            subdivision: Subdivision.allCases[Int(settings.subdivision)], accentEnabled: settings.accent != 0,
            beatEmphases: pattern, clickTimbre: timbre)
    }
}
