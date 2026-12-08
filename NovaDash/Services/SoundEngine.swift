import Foundation
import AVFoundation
import QuartzCore

@MainActor
final class SoundEngine {
    static let shared = SoundEngine()

    var isEnabled: Bool = true

    private let sampleRate: Double = 44100.0
    private let format: AVAudioFormat
    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var nextPlayerIndex: Int = 0
    private var isConfigured: Bool = false
    private var isInterrupted: Bool = false
    private var needsRestart: Bool = false

    private var lastDustTime: TimeInterval = 0
    private var lastBounceTime: TimeInterval = 0
    private var lastHitTime: TimeInterval = 0
    private var lastExplosionTime: TimeInterval = 0
    private var lastLightningTime: TimeInterval = 0

    // Pre-synthesized zero-latency buffers
    private var uiTapBuf: AVAudioPCMBuffer?
    private var slowMoBuf: AVAudioPCMBuffer?
    private var dashBuf: AVAudioPCMBuffer?
    private var bounceBuf: AVAudioPCMBuffer?
    private var shieldClangBuf: AVAudioPCMBuffer?
    private var explosionSmallBuf: AVAudioPCMBuffer?
    private var explosionBigBuf: AVAudioPCMBuffer?
    private var lightningBuf: AVAudioPCMBuffer?
    private var laserBuf: AVAudioPCMBuffer?
    private var playerHitBuf: AVAudioPCMBuffer?
    private var dustBuf: AVAudioPCMBuffer?
    private var waveClearBuf: AVAudioPCMBuffer?
    private var bossAlertBuf: AVAudioPCMBuffer?
    private var perkPickBuf: AVAudioPCMBuffer?
    private var gameOverBuf: AVAudioPCMBuffer?
    private var comboKillBufs: [AVAudioPCMBuffer] = []
    private var softHitBuf: AVAudioPCMBuffer?

    private static let pentatonic: [Double] = [
        523.25, 587.33, 659.25, 783.99, 880.00,
        1046.50, 1174.66, 1318.51, 1567.98, 1760.00,
        2093.00, 2349.32
    ]

    private init() {
        self.format = AVAudioFormat(standardFormatWithSampleRate: 44100.0, channels: 1)!
        synthesizeAllBuffers()
        setupAudioSessionAndEngine()
        observeAudioNotifications()
    }

    private func setupAudioSessionAndEngine() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            // Non-fatal
        }

        let poolCount = 12
        for _ in 0..<poolCount {
            let node = AVAudioPlayerNode()
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: format)
            players.append(node)
        }
        engine.mainMixerNode.outputVolume = 0.65
        engine.prepare()
        do {
            try engine.start()
            isConfigured = true
        } catch {
            isConfigured = true
            needsRestart = true
        }
    }

    private func observeAudioNotifications() {
        let center = NotificationCenter.default
        center.addObserver(
            forName: .AVAudioEngineConfigurationChange,
            object: engine,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.needsRestart = true
            }
        }

        center.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            let typeRaw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            Task { @MainActor in
                guard let self = self else { return }
                if typeRaw == AVAudioSession.InterruptionType.began.rawValue {
                    self.isInterrupted = true
                    self.needsRestart = true
                } else if typeRaw == AVAudioSession.InterruptionType.ended.rawValue {
                    self.isInterrupted = false
                    self.needsRestart = true
                }
            }
        }
    }

    private func ensureRunning() -> Bool {
        guard isEnabled, isConfigured, !isInterrupted else { return false }
        if needsRestart || !engine.isRunning {
            needsRestart = false
            do {
                try AVAudioSession.sharedInstance().setActive(true)
                engine.prepare()
                try engine.start()
            } catch {
                needsRestart = true
                return false
            }
        }
        return engine.isRunning
    }

    private func play(_ buffer: AVAudioPCMBuffer?, volume: Float = 1.0) {
        guard let buffer = buffer, ensureRunning(), !players.isEmpty else { return }
        let player = players[nextPlayerIndex]
        nextPlayerIndex = (nextPlayerIndex + 1) % players.count

        // Safety: verify node is still attached to our running engine to prevent NSException
        guard player.engine === engine, engine.isRunning else {
            needsRestart = true
            return
        }

        player.volume = volume
        player.scheduleBuffer(buffer, at: nil, options: .interrupts, completionHandler: nil)
        if !player.isPlaying {
            player.play()
        }
    }

    // MARK: - Public Playback API

    func playUiTap() { play(uiTapBuf, volume: 0.55) }
    func playSlowMoEnter() { play(slowMoBuf, volume: 0.45) }
    func playDash() { play(dashBuf, volume: 0.90) }

    func playBounce() {
        let now = CACurrentMediaTime()
        guard now - lastBounceTime > 0.05 else { return }
        lastBounceTime = now
        play(bounceBuf, volume: 0.68)
    }

    func playHit(combo: Int, killed: Bool) {
        let now = CACurrentMediaTime()
        guard now - lastHitTime > 0.032 else { return }
        lastHitTime = now

        if !killed {
            play(softHitBuf, volume: 0.65)
            return
        }
        guard !comboKillBufs.isEmpty else { return }
        let idx = min(comboKillBufs.count - 1, max(0, combo - 1))
        play(comboKillBufs[idx], volume: 0.88)
    }

    func playShieldClang() { play(shieldClangBuf, volume: 0.78) }

    func playExplosion(big: Bool) {
        let now = CACurrentMediaTime()
        guard now - lastExplosionTime > 0.06 else { return }
        lastExplosionTime = now
        play(big ? explosionBigBuf : explosionSmallBuf, volume: big ? 0.95 : 0.78)
    }

    func playLightning() {
        let now = CACurrentMediaTime()
        guard now - lastLightningTime > 0.055 else { return }
        lastLightningTime = now
        play(lightningBuf, volume: 0.62)
    }

    func playLaserFire() { play(laserBuf, volume: 0.70) }
    func playPlayerHit() { play(playerHitBuf, volume: 0.95) }

    func playDust() {
        let now = CACurrentMediaTime()
        guard now - lastDustTime > 0.065 else { return }
        lastDustTime = now
        play(dustBuf, volume: 0.42)
    }

    func playWaveClear() { play(waveClearBuf, volume: 0.82) }
    func playBossAlert() { play(bossAlertBuf, volume: 0.90) }
    func playPerkPick() { play(perkPickBuf, volume: 0.82) }
    func playGameOver() { play(gameOverBuf, volume: 0.80) }

    // MARK: - Procedural Waveform Synthesis

    private func makeBuffer(duration: Double, generator: (Double, Double) -> Double) -> AVAudioPCMBuffer {
        let count = max(1, Int(duration * sampleRate))
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count))!
        buffer.frameLength = AVAudioFrameCount(count)
        guard let ptr = buffer.floatChannelData?[0] else { return buffer }

        var seed: UInt64 = 0x5EED123456789ABC
        func nextRand() -> Double {
            seed = seed &* 6364136223846793005 &+ 1
            let val = Double((seed >> 33) & 0x7FFFFFFF) / Double(0x7FFFFFFF)
            return val * 2.0 - 1.0
        }

        for i in 0..<count {
            let t = Double(i) / sampleRate
            let sample = generator(t, nextRand())
            let clamped = max(-0.98, min(0.98, sample))
            ptr[i] = Float(clamped)
        }
        return buffer
    }

    private func triangle(_ phase: Double) -> Double {
        let x = phase - floor(phase)
        return 4.0 * abs(x - 0.5) - 1.0
    }

    private func synthesizeAllBuffers() {
        let twoPi = Double.pi * 2.0

        uiTapBuf = makeBuffer(duration: 0.065) { t, _ in
            let env = exp(-t * 58.0)
            let freq = 680.0 + t * 4200.0
            return sin(twoPi * freq * t) * env * 0.35
        }

        slowMoBuf = makeBuffer(duration: 0.19) { t, _ in
            let env = sin(min(1.0, t / 0.03) * Double.pi * 0.5) * exp(-t * 16.0)
            let freq = 310.0 * pow(0.45, t / 0.19)
            return sin(twoPi * freq * t) * env * 0.32
        }

        var lpState = 0.0
        dashBuf = makeBuffer(duration: 0.24) { t, noise in
            let subEnv = exp(-t * 17.0)
            let subFreq = 240.0 * pow(0.22, t / 0.20)
            let sub = sin(twoPi * subFreq * t) * subEnv * 0.55

            let whooshEnv = sin(min(1.0, t / 0.035) * Double.pi * 0.5) * exp(-t * 12.0)
            lpState += 0.22 * (noise - lpState)
            return sub + lpState * whooshEnv * 0.55
        }

        bounceBuf = makeBuffer(duration: 0.11) { t, _ in
            let env = exp(-t * 32.0)
            let f1 = 780.0 + t * 3200.0
            return (sin(twoPi * f1 * t) * 0.65 + sin(twoPi * f1 * 2.0 * t) * 0.25) * env * 0.45
        }

        softHitBuf = makeBuffer(duration: 0.11) { t, _ in
            let env = exp(-t * 28.0)
            let f = 420.0 * pow(0.7, t / 0.11)
            return sin(twoPi * f * t) * env * 0.42
        }

        comboKillBufs = Self.pentatonic.map { freq in
            makeBuffer(duration: 0.27) { t, _ in
                let env = exp(-t * 11.5)
                let snap = exp(-t * 85.0) * sin(twoPi * freq * 3.0 * t) * 0.28
                let body = self.triangle(freq * t) * 0.48 + sin(twoPi * freq * 2.0 * t) * 0.24
                return (body * env + snap) * 0.62
            }
        }

        shieldClangBuf = makeBuffer(duration: 0.17) { t, _ in
            let env = exp(-t * 20.0)
            let s = sin(twoPi * 315.0 * t) * 0.45
                + sin(twoPi * 472.0 * t) * 0.35
                + sin(twoPi * 935.0 * t) * 0.25
            return tanh(s * 1.4) * env * 0.50
        }

        var expLp1 = 0.0
        explosionSmallBuf = makeBuffer(duration: 0.30) { t, noise in
            let env = exp(-t * 10.5)
            let boom = sin(twoPi * (145.0 * pow(0.24, t / 0.30)) * t) * 0.55
            expLp1 += 0.14 * (noise - expLp1)
            return (boom + expLp1 * 0.75) * env * 0.72
        }

        var expLp2 = 0.0
        explosionBigBuf = makeBuffer(duration: 0.48) { t, noise in
            let env = exp(-t * 6.5)
            let boom = sin(twoPi * (120.0 * pow(0.20, t / 0.48)) * t) * 0.62
            expLp2 += 0.11 * (noise - expLp2)
            let crackle = noise * exp(-t * 16.0) * 0.22
            return tanh((boom + expLp2 * 0.85 + crackle) * 1.25) * env * 0.78
        }

        lightningBuf = makeBuffer(duration: 0.10) { t, noise in
            let env = exp(-t * 28.0)
            let f = 1750.0 * pow(0.22, t / 0.10)
            return (self.triangle(f * t) * 0.55 + noise * 0.28) * env * 0.52
        }

        laserBuf = makeBuffer(duration: 0.24) { t, _ in
            let env = exp(-t * 12.0)
            let f = 920.0 * pow(0.26, t / 0.24)
            return tanh(self.triangle(f * t) * 1.6) * env * 0.50
        }

        var hitLp = 0.0
        playerHitBuf = makeBuffer(duration: 0.36) { t, noise in
            let env = exp(-t * 8.5)
            let f = 195.0 * pow(0.22, t / 0.36)
            hitLp += 0.18 * (noise - hitLp)
            return tanh((sin(twoPi * f * t) * 0.7 + hitLp * 0.6) * 1.4) * env * 0.78
        }

        dustBuf = makeBuffer(duration: 0.075) { t, _ in
            let env = exp(-t * 42.0)
            let f = 1480.0 + t * 3800.0
            return sin(twoPi * f * t) * env * 0.36
        }

        let waveNotes = [523.25, 659.25, 783.99, 1046.50]
        waveClearBuf = makeBuffer(duration: 0.56) { t, _ in
            var sum = 0.0
            for (idx, freq) in waveNotes.enumerated() {
                let dt = t - Double(idx) * 0.065
                if dt > 0 {
                    let env = min(1.0, dt / 0.015) * exp(-dt * 8.0)
                    sum += self.triangle(freq * dt) * env * 0.28
                }
            }
            return sum
        }

        bossAlertBuf = makeBuffer(duration: 0.62) { t, _ in
            var sum = 0.0
            for offset in [0.0, 0.30] {
                let dt = t - offset
                if dt > 0 && dt < 0.26 {
                    let env = sin((dt / 0.26) * Double.pi)
                    let f = dt < 0.13 ? (110.0 + dt * 360.0) : (156.8 - (dt - 0.13) * 480.0)
                    sum += tanh(self.triangle(f * dt) * 1.5) * env * 0.45
                }
            }
            return sum
        }

        let perkNotes = [659.25, 987.77, 1318.51]
        perkPickBuf = makeBuffer(duration: 0.42) { t, _ in
            var sum = 0.0
            for (idx, freq) in perkNotes.enumerated() {
                let dt = t - Double(idx) * 0.05
                if dt > 0 {
                    let env = exp(-dt * 9.5)
                    sum += sin(twoPi * freq * dt) * env * 0.30
                }
            }
            return sum
        }

        let goNotes = [440.0, 349.23, 293.66, 220.0]
        gameOverBuf = makeBuffer(duration: 0.72) { t, _ in
            var sum = 0.0
            for (idx, freq) in goNotes.enumerated() {
                let dt = t - Double(idx) * 0.11
                if dt > 0 {
                    let env = exp(-dt * 6.5)
                    sum += self.triangle(freq * dt) * env * 0.26
                }
            }
            return sum
        }
    }
}
