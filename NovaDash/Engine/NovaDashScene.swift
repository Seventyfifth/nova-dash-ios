import SpriteKit
import UIKit

// MARK: - Internal Entity Models

private final class EnemyEntity {
    let id = UUID()
    let kind: EnemyKind
    let rootNode: SKNode
    let bodyShape: SKShapeNode
    let glowSprite: SKSpriteNode
    var shieldNode: SKShapeNode?
    var laserLine: SKShapeNode?
    var spawnRing: SKShapeNode?

    var pos: CGPoint
    var vel: CGPoint = .zero
    var radius: CGFloat
    var hp: CGFloat
    var maxHP: CGFloat
    var angle: CGFloat = 0
    var shieldAngle: CGFloat = 0
    var spawnTimer: CGFloat = 0.75
    var hitFlash: CGFloat = 0
    var hitCooldown: CGFloat = 0

    // AI timers
    var attackTimer: CGFloat = 1.6
    var aimAngle: CGFloat = 0
    var sniperState: Int = 0 // 0=idle, 1=tracking, 2=locked, 3=firing
    var bossTier: Int = 1
    var bossPhase: Int = 0
    var bossPhaseTimer: CGFloat = 3.2
    var bossCrossAngle: CGFloat = 0
    var bossLaserNodes: [SKShapeNode] = []

    init(
        kind: EnemyKind,
        pos: CGPoint,
        radius: CGFloat,
        hp: CGFloat,
        rootNode: SKNode,
        bodyShape: SKShapeNode,
        glowSprite: SKSpriteNode
    ) {
        self.kind = kind
        self.pos = pos
        self.radius = radius
        self.hp = hp
        self.maxHP = hp
        self.rootNode = rootNode
        self.bodyShape = bodyShape
        self.glowSprite = glowSprite
    }
}

private final class ProjectileEntity {
    let node: SKNode
    var pos: CGPoint
    var vel: CGPoint
    var radius: CGFloat
    var life: CGFloat
    let isPlayerSpark: Bool
    var damage: CGFloat

    init(node: SKNode, pos: CGPoint, vel: CGPoint, radius: CGFloat, life: CGFloat, isPlayerSpark: Bool, damage: CGFloat = 1) {
        self.node = node
        self.pos = pos
        self.vel = vel
        self.radius = radius
        self.life = life
        self.isPlayerSpark = isPlayerSpark
        self.damage = damage
    }
}

private final class DustEntity {
    let node: SKSpriteNode
    var pos: CGPoint
    var vel: CGPoint
    let value: Int
    var life: CGFloat = 12.0

    init(node: SKSpriteNode, pos: CGPoint, vel: CGPoint, value: Int) {
        self.node = node
        self.pos = pos
        self.vel = vel
        self.value = value
    }
}

private final class BladeEmberEntity {
    let node: SKShapeNode
    var pos: CGPoint
    let radius: CGFloat
    var life: CGFloat
    let maxLife: CGFloat
    let damage: CGFloat
    var hitEnemyIDs: Set<UUID> = []

    init(node: SKShapeNode, pos: CGPoint, radius: CGFloat, life: CGFloat, damage: CGFloat) {
        self.node = node
        self.pos = pos
        self.radius = radius
        self.life = life
        self.maxLife = life
        self.damage = damage
    }
}

private struct StarSpec {
    let node: SKSpriteNode
    let speed: CGFloat
    let phase: CGFloat
    let baseAlpha: CGFloat
}

// MARK: - NovaDash SpriteKit Engine

final class NovaDashScene: SKScene {

    weak var gameState: GameState?

    // Safe area insets & settings pushed from SwiftUI
    var topSafeInset: CGFloat = 128
    var bottomSafeInset: CGFloat = 28
    var slingshotAimEnabled: Bool = true

    func updateSafeInsets(top: CGFloat, bottom: CGFloat) {
        guard abs(topSafeInset - top) > 0.5 || abs(bottomSafeInset - bottom) > 0.5 else { return }
        topSafeInset = top
        bottomSafeInset = bottom
        if glowTexture != nil {
            layoutForCurrentSize()
        }
    }

    // Layers
    private let worldCamera = SKCameraNode()
    private let bgLayer = SKNode()
    private let arenaLayer = SKNode()
    private let fxBackLayer = SKNode()
    private let entityLayer = SKNode()
    private let fxFrontLayer = SKNode()
    private let aimLayer = SKNode()

    // Procedural Textures
    private var glowTexture: SKTexture!
    private var starTexture: SKTexture!

    // Background & Arena
    private var stars: [StarSpec] = []
    private let nebulaGlow = SKSpriteNode()
    private let arenaBorder = SKShapeNode()
    private let slowMoVignette = SKShapeNode()

    // Player Nodes & State
    private let playerRoot = SKNode()
    private let playerGlow = SKSpriteNode()
    private let playerAura = SKShapeNode()
    private let playerBody = SKShapeNode()
    private let playerRing = SKShapeNode()
    private let slowMoRing = SKShapeNode()
    private let trailGlowNode = SKShapeNode()
    private let trailCoreNode = SKShapeNode()

    private var playerPos: CGPoint = .zero
    private var playerVel: CGPoint = .zero
    private var playerRadius: CGFloat = 15
    private var trailPoints: [CGPoint] = []
    private var invulnTimer: CGFloat = 0
    private var dashCharge: CGFloat = 3.0
    private var maxDashCharges: Int = 3
    private var dashBounces: Int = 0
    private var dashKills: Int = 0
    private var dashHitCooldowns: [UUID: CGFloat] = [:]
    private var bladeEmberTimer: CGFloat = 0
    private var activeSkin: CoreSkin = GameContent.skins[0]

    // Aiming & Bullet-Time
    private var isAiming: Bool = false
    private var aimTouchStart: CGPoint = .zero
    private var aimTouchCurrent: CGPoint = .zero
    private var slowMoStamina: CGFloat = 1.0
    private var worldTimeScale: CGFloat = 1.0
    private let aimAnchorRing = SKShapeNode()
    private let aimTetherLine = SKShapeNode()
    private var aimDotPool: [SKShapeNode] = []
    private var aimBounceMarkers: [SKShapeNode] = []

    // Tutorial hint
    private let tutorialNode = SKNode()
    private var tutorialPhase: CGFloat = 0

    // Simulation & Wave State
    private var isTitleMode: Bool = true
    private var isSimPaused: Bool = false
    private var isAlive: Bool = false
    private var lastUpdateTime: TimeInterval = 0
    private var elapsedRealTime: CGFloat = 0
    private var hitStopTimer: CGFloat = 0
    private var shakeStrength: CGFloat = 0

    private var wave: Int = 1
    private var score: Int = 0
    private var combo: Int = 0
    private var maxCombo: Int = 0
    private var comboTimer: CGFloat = 0
    private var kills: Int = 0
    private var runDust: Int = 0
    private var hp: Int = 4
    private var maxHP: Int = 4
    private var vampiricUsedThisWave: Bool = false
    private var waveClearPending: Bool = false
    private var waveTransitionTriggered: Bool = false
    private var waveDelayTimer: CGFloat = 0
    private var perks: [PerkID: Int] = [:]

    // Dynamic Entities
    private var enemies: [EnemyEntity] = []
    private var projectiles: [ProjectileEntity] = []
    private var dustMotes: [DustEntity] = []
    private var bladeEmbers: [BladeEmberEntity] = []

    // Throttled HUD sync
    private var hudSyncAccumulator: CGFloat = 0

    // Constants
    private let dashKillSpeed: CGFloat = 335
    private let maxPullDistance: CGFloat = 155
    private let minCancelDistance: CGFloat = 18

    private var arenaRect: CGRect {
        let side: CGFloat = 14
        let top = max(112, topSafeInset)
        let bottom = max(24, bottomSafeInset)
        let w = max(200, size.width - side * 2)
        let h = max(300, size.height - top - bottom)
        return CGRect(x: side, y: bottom, width: w, height: h)
    }

    // MARK: - Scene Lifecycle

    override func didMove(to view: SKView) {
        backgroundColor = UIColor(hex: 0x050712)
        scaleMode = .resizeFill
        anchorPoint = .zero

        if glowTexture == nil {
            glowTexture = Self.makeRadialGlowTexture()
            starTexture = Self.makeSparkTexture()
            setupLayers()
            setupBackground()
            setupPlayerVisuals()
            setupAimVisuals()
            setupTutorialNode()
            applyActiveSkin()
        }

        layoutForCurrentSize()
        enterTitleMode()
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        guard glowTexture != nil else { return }
        layoutForCurrentSize()
    }

    private func setupLayers() {
        camera = worldCamera
        addChild(worldCamera)

        bgLayer.zPosition = 0
        arenaLayer.zPosition = 5
        fxBackLayer.zPosition = 10
        entityLayer.zPosition = 20
        fxFrontLayer.zPosition = 35
        aimLayer.zPosition = 45

        addChild(bgLayer)
        addChild(arenaLayer)
        addChild(fxBackLayer)
        addChild(entityLayer)
        addChild(fxFrontLayer)
        addChild(aimLayer)
    }

    private func setupBackground() {
        nebulaGlow.texture = glowTexture
        nebulaGlow.blendMode = .add
        nebulaGlow.color = UIColor(hex: 0x162C6E)
        nebulaGlow.colorBlendFactor = 1.0
        nebulaGlow.alpha = 0.28
        nebulaGlow.size = CGSize(width: 560, height: 560)
        bgLayer.addChild(nebulaGlow)

        for _ in 0..<58 {
            let s = SKSpriteNode(texture: starTexture)
            let dim = CGFloat.random(in: 2.2...6.2)
            s.size = CGSize(width: dim, height: dim)
            s.blendMode = .add
            let colors: [UIColor] = [
                UIColor(hex: 0xD8F3FF),
                UIColor(hex: 0x99E9FF),
                UIColor(hex: 0xFFE6A7),
                UIColor(hex: 0xD8B4FE)
            ]
            s.color = colors.randomElement() ?? .white
            s.colorBlendFactor = 1.0
            let baseA = CGFloat.random(in: 0.18...0.65)
            s.alpha = baseA
            bgLayer.addChild(s)
            stars.append(StarSpec(
                node: s,
                speed: CGFloat.random(in: 6...24),
                phase: CGFloat.random(in: 0...(CGFloat.pi * 2)),
                baseAlpha: baseA
            ))
        }

        arenaBorder.fillColor = .clear
        arenaBorder.lineWidth = 1.5
        arenaBorder.strokeColor = UIColor(hex: 0x38BDF8, alpha: 0.24)
        arenaLayer.addChild(arenaBorder)

        slowMoVignette.fillColor = .clear
        slowMoVignette.lineWidth = 10
        slowMoVignette.strokeColor = UIColor(hex: 0x00F0FF, alpha: 0.0)
        slowMoVignette.glowWidth = 16
        arenaLayer.addChild(slowMoVignette)
    }

    private func setupPlayerVisuals() {
        trailGlowNode.lineCap = .round
        trailGlowNode.lineJoin = .round
        trailGlowNode.fillColor = .clear
        trailGlowNode.blendMode = .add
        fxBackLayer.addChild(trailGlowNode)

        trailCoreNode.lineCap = .round
        trailCoreNode.lineJoin = .round
        trailCoreNode.fillColor = .clear
        trailCoreNode.blendMode = .add
        fxBackLayer.addChild(trailCoreNode)

        playerGlow.texture = glowTexture
        playerGlow.size = CGSize(width: 92, height: 92)
        playerGlow.blendMode = .add
        playerGlow.colorBlendFactor = 1.0
        playerGlow.alpha = 0.72
        playerRoot.addChild(playerGlow)

        // Plasma aura (visible during lethal dash)
        let auraPath = Self.makeCometPath(radius: 26)
        playerAura.path = auraPath
        playerAura.blendMode = .add
        playerAura.lineWidth = 2.2
        playerAura.alpha = 0
        playerRoot.addChild(playerAura)

        // Rotating outer halo ring
        playerRing.path = Self.makePolygonPath(sides: 4, radius: 19)
        playerRing.fillColor = .clear
        playerRing.lineWidth = 1.6
        playerRing.alpha = 0.65
        playerRoot.addChild(playerRing)

        // Bright Star Core
        playerBody.path = CGPath(ellipseIn: CGRect(x: -11, y: -11, width: 22, height: 22), transform: nil)
        playerBody.lineWidth = 2.5
        playerRoot.addChild(playerBody)

        // Bullet-time stamina ring
        slowMoRing.fillColor = .clear
        slowMoRing.lineWidth = 3.0
        slowMoRing.lineCap = .round
        slowMoRing.alpha = 0
        playerRoot.addChild(slowMoRing)

        playerRoot.zPosition = 28
        entityLayer.addChild(playerRoot)
    }

    private func setupAimVisuals() {
        aimAnchorRing.path = CGPath(ellipseIn: CGRect(x: -24, y: -24, width: 48, height: 48), transform: nil)
        aimAnchorRing.fillColor = UIColor.white.withAlphaComponent(0.05)
        aimAnchorRing.strokeColor = UIColor(hex: 0x00F0FF, alpha: 0.45)
        aimAnchorRing.lineWidth = 1.8
        aimAnchorRing.isHidden = true
        aimLayer.addChild(aimAnchorRing)

        aimTetherLine.fillColor = .clear
        aimTetherLine.strokeColor = UIColor.white.withAlphaComponent(0.28)
        aimTetherLine.lineWidth = 2.0
        aimTetherLine.lineCap = .round
        aimTetherLine.isHidden = true
        aimLayer.addChild(aimTetherLine)

        for _ in 0..<28 {
            let dot = SKShapeNode(circleOfRadius: 3.4)
            dot.strokeColor = .clear
            dot.fillColor = UIColor(hex: 0x00F0FF)
            dot.blendMode = .add
            dot.isHidden = true
            aimLayer.addChild(dot)
            aimDotPool.append(dot)
        }

        for _ in 0..<2 {
            let marker = SKShapeNode(circleOfRadius: 9)
            marker.fillColor = .clear
            marker.strokeColor = UIColor(hex: 0xFFBE2E)
            marker.lineWidth = 2.2
            marker.blendMode = .add
            marker.isHidden = true
            aimLayer.addChild(marker)
            aimBounceMarkers.append(marker)
        }
    }

    private func setupTutorialNode() {
        let ring = SKShapeNode(circleOfRadius: 24)
        ring.strokeColor = UIColor(hex: 0x00F0FF, alpha: 0.85)
        ring.fillColor = UIColor(hex: 0x00F0FF, alpha: 0.10)
        ring.lineWidth = 2.2
        ring.name = "tutRing"
        tutorialNode.addChild(ring)

        let label = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        label.text = "ТЯНИ НАЗАД И ОТПУСКАЙ"
        label.fontSize = 13
        label.fontColor = UIColor(hex: 0xB8F7FF)
        label.position = CGPoint(x: 0, y: -56)
        label.name = "tutLabel"
        tutorialNode.addChild(label)

        tutorialNode.zPosition = 42
        tutorialNode.isHidden = true
        aimLayer.addChild(tutorialNode)
    }

    private func layoutForCurrentSize() {
        guard size.width > 10, size.height > 10 else { return }
        worldCamera.position = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
        nebulaGlow.position = CGPoint(x: size.width * 0.5, y: size.height * 0.58)

        let rect = arenaRect
        let borderPath = UIBezierPath(roundedRect: rect, cornerRadius: 22).cgPath
        arenaBorder.path = borderPath
        slowMoVignette.path = borderPath

        for star in stars {
            if star.node.position == .zero {
                star.node.position = CGPoint(
                    x: CGFloat.random(in: 0...size.width),
                    y: CGFloat.random(in: 0...size.height)
                )
            }
        }

        if isTitleMode {
            playerPos = CGPoint(x: size.width * 0.5, y: size.height * 0.52)
            playerRoot.position = playerPos
        } else {
            playerPos.x = min(max(playerPos.x, rect.minX + playerRadius), rect.maxX - playerRadius)
            playerPos.y = min(max(playerPos.y, rect.minY + playerRadius), rect.maxY - playerRadius)
            playerRoot.position = playerPos
        }
    }

    // MARK: - Public Control API (Called by GameState)

    @MainActor
    func applyActiveSkin() {
        activeSkin = SaveStore.shared.activeSkin
        playerGlow.color = activeSkin.primaryUIColor
        playerBody.fillColor = activeSkin.coreUIColor
        playerBody.strokeColor = activeSkin.primaryUIColor
        playerRing.strokeColor = activeSkin.secondaryUIColor
        playerAura.fillColor = activeSkin.primaryUIColor.withAlphaComponent(0.28)
        playerAura.strokeColor = activeSkin.secondaryUIColor
        trailGlowNode.strokeColor = activeSkin.primaryUIColor.withAlphaComponent(0.45)
        trailCoreNode.strokeColor = activeSkin.coreUIColor.withAlphaComponent(0.85)
    }

    @MainActor
    func enterTitleMode() {
        clearAllEntities()
        isTitleMode = true
        isAlive = false
        isSimPaused = false
        isAiming = false
        hideAimVisuals()
        tutorialNode.isHidden = true
        trailPoints.removeAll()
        trailGlowNode.path = nil
        trailCoreNode.path = nil
        slowMoRing.alpha = 0
        slowMoVignette.strokeColor = UIColor(hex: 0x00F0FF, alpha: 0)
        applyActiveSkin()

        if size.width > 10 {
            playerPos = CGPoint(x: size.width * 0.5, y: size.height * 0.52)
            playerRoot.position = playerPos
        }
        playerRoot.alpha = 1
        nebulaGlow.color = UIColor(hex: 0x162C6E)
    }

    @MainActor
    func startNewGame() {
        clearAllEntities()
        applyActiveSkin()

        isTitleMode = false
        isSimPaused = false
        isAlive = true
        isAiming = false
        hideAimVisuals()

        let rect = arenaRect
        playerPos = CGPoint(x: rect.midX, y: rect.minY + rect.height * 0.32)
        playerVel = .zero
        playerRoot.position = playerPos
        playerRoot.alpha = 1
        trailPoints.removeAll()
        trailGlowNode.path = nil
        trailCoreNode.path = nil

        wave = 1
        score = 0
        combo = 0
        maxCombo = 0
        comboTimer = 0
        kills = 0
        runDust = 0
        maxHP = 4
        hp = 4
        maxDashCharges = 3
        dashCharge = 3.0
        invulnTimer = 0
        slowMoStamina = 1.0
        worldTimeScale = 1.0
        hitStopTimer = 0
        shakeStrength = 0
        perks = [:]
        waveClearPending = false
        waveTransitionTriggered = false
        waveDelayTimer = 0
        vampiricUsedThisWave = false

        syncHUD(force: true)
        startWave(1)
    }

    func setSimulationPaused(_ paused: Bool) {
        isSimPaused = paused
        if paused {
            isAiming = false
            hideAimVisuals()
        }
    }

    @MainActor
    func applySelectedPerk(_ perkID: PerkID) {
        let current = perks[perkID] ?? 0
        perks[perkID] = current + 1

        if perkID == .extraShield {
            maxHP += 1
            hp = min(maxHP, hp + 2)
        }

        isSimPaused = false
        syncHUD(force: true)
        startWave(wave + 1)
    }

    // MARK: - Perk Accessors

    private func perkLevel(_ id: PerkID) -> Int {
        perks[id] ?? 0
    }

    private var effectivePlayerHitRadius: CGFloat {
        let heavy = perkLevel(.heavyCore)
        return playerRadius + 10 + CGFloat(heavy) * 5.0
    }

    private var baseDashDamage: CGFloat {
        return 1.0 + CGFloat(perkLevel(.heavyCore))
    }

    private var isPlayerDashing: Bool {
        let spd = hypot(playerVel.x, playerVel.y)
        return spd >= dashKillSpeed
    }

    // MARK: - Wave Management

    @MainActor
    private func startWave(_ waveNumber: Int) {
        wave = waveNumber
        waveClearPending = false
        waveTransitionTriggered = false
        vampiricUsedThisWave = false
        let spec = GameContent.generateWave(waveNumber)

        if spec.isBoss {
            nebulaGlow.color = UIColor(hex: 0x5B1038)
            SoundEngine.shared.playBossAlert()
            HapticManager.shared.bossAlert()
            gameState?.presentWaveBanner(
                subtitle: "ОПАСНОСТЬ • ВОЛНА \(waveNumber)",
                title: spec.bossName,
                isBoss: true
            )
            gameState?.showBossBar = true
            gameState?.bossName = spec.bossName
            gameState?.bossHPFraction = 1.0
        } else {
            nebulaGlow.color = UIColor(hex: 0x162C6E)
            gameState?.showBossBar = false
            gameState?.presentWaveBanner(
                subtitle: waveNumber == 1 ? "ПРИГОТОВЬСЯ" : "СЛЕДУЮЩАЯ ВОЛНА",
                title: "ВОЛНА \(waveNumber)",
                isBoss: false
            )
        }

        for item in spec.spawns {
            spawnEnemy(kind: item.kind, bossTier: item.bossTier)
        }

        if waveNumber == 1 && !SaveStore.shared.tutorialDone {
            tutorialNode.isHidden = false
            tutorialNode.position = CGPoint(x: playerPos.x, y: playerPos.y - 36)
        }

        syncHUD(force: true)
    }

    private func pickSafeSpawnPoint(minDistFromPlayer: CGFloat = 120, preferTop: Bool = false) -> CGPoint {
        let rect = arenaRect.insetBy(dx: 34, dy: 38)
        for _ in 0..<24 {
            let x = CGFloat.random(in: rect.minX...rect.maxX)
            let yRange: ClosedRange<CGFloat> = preferTop
                ? (rect.midY...(rect.maxY - 12))
                : (rect.minY...rect.maxY)
            let y = CGFloat.random(in: yRange)
            let candidate = CGPoint(x: x, y: y)
            if hypot(candidate.x - playerPos.x, candidate.y - playerPos.y) >= minDistFromPlayer {
                return candidate
            }
        }
        return CGPoint(x: rect.midX, y: rect.maxY - 40)
    }

    private func spawnEnemy(kind: EnemyKind, at customPos: CGPoint? = nil, bossTier: Int = 1) {
        let pos = customPos ?? pickSafeSpawnPoint(
            minDistFromPlayer: kind == .boss ? 150 : 120,
            preferTop: kind == .boss || wave == 1
        )
        let scaleHP = 1.0 + CGFloat(max(0, wave - 4)) * 0.14

        let radius: CGFloat
        let hpVal: CGFloat
        let strokeCol: UIColor
        let fillCol: UIColor
        let shapePath: CGPath

        switch kind {
        case .shard:
            radius = 15
            hpVal = max(1, floor(1.0 * scaleHP))
            strokeCol = UIColor(hex: 0xFF4D6D)
            fillCol = UIColor(hex: 0xFF4D6D, alpha: 0.25)
            shapePath = Self.makeDiamondPath(rx: 13, ry: 18)

        case .miniShard:
            radius = 11
            hpVal = 1
            strokeCol = UIColor(hex: 0xD946EF)
            fillCol = UIColor(hex: 0xD946EF, alpha: 0.28)
            shapePath = Self.makeDiamondPath(rx: 9, ry: 13)

        case .spinner:
            radius = 18
            hpVal = max(2, floor(2.0 * scaleHP))
            strokeCol = UIColor(hex: 0xFFAE2B)
            fillCol = UIColor(hex: 0xFFAE2B, alpha: 0.22)
            shapePath = Self.makePolygonPath(sides: 6, radius: 18)

        case .aegis:
            radius = 19
            hpVal = max(2, floor(2.0 * scaleHP))
            strokeCol = UIColor(hex: 0x3B8BFF)
            fillCol = UIColor(hex: 0x3B8BFF, alpha: 0.24)
            shapePath = Self.makePolygonPath(sides: 8, radius: 18)

        case .sniper:
            radius = 17
            hpVal = max(2, floor(1.8 * scaleHP))
            strokeCol = UIColor(hex: 0xFF3BA7)
            fillCol = UIColor(hex: 0xFF3BA7, alpha: 0.24)
            shapePath = Self.makeTrianglePath(radius: 19)

        case .novaBomb:
            radius = 19
            hpVal = 1
            strokeCol = UIColor(hex: 0xFFD24D)
            fillCol = UIColor(hex: 0xFF6B35, alpha: 0.34)
            shapePath = Self.makeStarPath(points: 8, outerR: 20, innerR: 11)

        case .splitter:
            radius = 18
            hpVal = max(2, floor(2.0 * scaleHP))
            strokeCol = UIColor(hex: 0xA855F7)
            fillCol = UIColor(hex: 0xA855F7, alpha: 0.26)
            shapePath = Self.makePolygonPath(sides: 4, radius: 19)

        case .boss:
            radius = 44
            hpVal = CGFloat(18 + (bossTier - 1) * 14)
            strokeCol = UIColor(hex: 0xFF3B7F)
            fillCol = UIColor(hex: 0x5B1038, alpha: 0.55)
            shapePath = Self.makePolygonPath(sides: 8, radius: 44)
        }

        let root = SKNode()
        root.position = pos
        root.zPosition = kind == .boss ? 24 : 22

        let glow = SKSpriteNode(texture: glowTexture)
        glow.size = CGSize(width: radius * 4.4, height: radius * 4.4)
        glow.color = strokeCol
        glow.colorBlendFactor = 1.0
        glow.blendMode = .add
        glow.alpha = 0.48
        root.addChild(glow)

        let body = SKShapeNode(path: shapePath)
        body.fillColor = fillCol
        body.strokeColor = strokeCol
        body.lineWidth = kind == .boss ? 3.5 : 2.3
        body.lineJoin = .round
        root.addChild(body)

        // Inner bright core
        let core = SKShapeNode(circleOfRadius: kind == .boss ? 16 : 4.5)
        core.fillColor = kind == .novaBomb ? UIColor(hex: 0xFFF3B0) : UIColor.white.withAlphaComponent(0.85)
        core.strokeColor = .clear
        body.addChild(core)

        if kind == .boss {
            let innerPoly = SKShapeNode(path: Self.makeStarPath(points: 6, outerR: 31, innerR: 20))
            innerPoly.fillColor = .clear
            innerPoly.strokeColor = UIColor(hex: 0xFFBE2E, alpha: 0.85)
            innerPoly.lineWidth = 2.4
            innerPoly.name = "bossInner"
            body.addChild(innerPoly)
        }

        let entity = EnemyEntity(
            kind: kind,
            pos: pos,
            radius: radius,
            hp: hpVal,
            rootNode: root,
            bodyShape: body,
            glowSprite: glow
        )
        entity.bossTier = bossTier
        entity.shieldAngle = CGFloat.random(in: 0...(CGFloat.pi * 2))
        entity.attackTimer = CGFloat.random(in: 1.2...2.3)

        if kind == .miniShard {
            entity.spawnTimer = 0.0
        } else {
            // Warp-in telegraph ring
            let ring = SKShapeNode(circleOfRadius: radius * 1.9)
            ring.fillColor = .clear
            ring.strokeColor = strokeCol.withAlphaComponent(0.75)
            ring.lineWidth = 2.0
            ring.blendMode = .add
            root.addChild(ring)
            entity.spawnRing = ring
            body.alpha = 0.15
            glow.alpha = 0.12
        }

        if kind == .aegis {
            let arc = UIBezierPath(
                arcCenter: .zero,
                radius: radius + 7,
                startAngle: -1.31,
                endAngle: 1.31,
                clockwise: true
            )
            let shield = SKShapeNode(path: arc.cgPath)
            shield.strokeColor = UIColor(hex: 0xFFD24D)
            shield.lineWidth = 4.2
            shield.lineCap = .round
            shield.glowWidth = 3.0
            shield.zRotation = entity.shieldAngle
            root.addChild(shield)
            entity.shieldNode = shield
        }

        if kind == .sniper {
            let line = SKShapeNode()
            line.strokeColor = UIColor(hex: 0xFF3BA7, alpha: 0.5)
            line.lineWidth = 1.6
            line.blendMode = .add
            line.zPosition = 18
            fxFrontLayer.addChild(line)
            entity.laserLine = line
        }

        if kind == .boss {
            for _ in 0..<4 {
                let l = SKShapeNode()
                l.strokeColor = UIColor(hex: 0xFF4D6D, alpha: 0)
                l.lineWidth = 2.0
                l.blendMode = .add
                l.zPosition = 18
                fxFrontLayer.addChild(l)
                entity.bossLaserNodes.append(l)
            }
        }

        entityLayer.addChild(root)
        enemies.append(entity)
    }

    // MARK: - Touch Controls (Slingshot Bullet-Time)

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard !isTitleMode, !isSimPaused, isAlive, let touch = touches.first else { return }
        guard dashCharge >= 1.0 else { return }

        let loc = touch.location(in: self)
        isAiming = true
        aimTouchStart = loc
        aimTouchCurrent = loc

        Task { @MainActor in
            HapticManager.shared.aimStart()
            SoundEngine.shared.playSlowMoEnter()
        }
        updateAimVisuals()
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard isAiming, let touch = touches.first else { return }
        aimTouchCurrent = touch.location(in: self)
        updateAimVisuals()
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard isAiming else { return }
        if let touch = touches.first {
            aimTouchCurrent = touch.location(in: self)
        }
        commitDashFromAim()
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        isAiming = false
        hideAimVisuals()
    }

    private func computeAimVector() -> (dir: CGVector, pullRatio: CGFloat, rawDist: CGFloat) {
        var dx = aimTouchStart.x - aimTouchCurrent.x
        var dy = aimTouchStart.y - aimTouchCurrent.y
        if !slingshotAimEnabled {
            dx = -dx
            dy = -dy
        }
        let dist = hypot(dx, dy)
        guard dist > 0.001 else {
            return (CGVector(dx: 0, dy: 1), 0, 0)
        }
        let ratio = min(1.0, dist / maxPullDistance)
        return (CGVector(dx: dx / dist, dy: dy / dist), ratio, dist)
    }

    private func commitDashFromAim() {
        isAiming = false
        hideAimVisuals()

        guard isAlive, !isSimPaused, dashCharge >= 1.0 else { return }
        let aim = computeAimVector()
        guard aim.rawDist >= minCancelDistance else { return }

        dashCharge = max(0, dashCharge - 1.0)
        dashBounces = 0
        dashKills = 0
        dashHitCooldowns.removeAll()

        let speed = 940 + aim.pullRatio * 560
        playerVel = CGPoint(x: aim.dir.dx * speed, y: aim.dir.dy * speed)

        if !tutorialNode.isHidden {
            tutorialNode.isHidden = true
            Task { @MainActor in
                SaveStore.shared.tutorialDone = true
            }
        }

        // Launch particles & ring
        spawnBurst(at: playerPos, color: activeSkin.primaryUIColor, count: 14, speedRange: 90...280)
        spawnRing(at: playerPos, color: activeSkin.secondaryUIColor, startR: 12, endR: 54, duration: 0.24)
        addShake(5.5)

        // Homing Sparks perk
        let sparksLvl = perkLevel(.homingSparks)
        if sparksLvl > 0 {
            let sparkCount = 1 + sparksLvl
            let baseAngle = atan2(aim.dir.dy, aim.dir.dx)
            for i in 0..<sparkCount {
                let offset = (CGFloat(i) - CGFloat(sparkCount - 1) * 0.5) * 0.45
                spawnPlayerSpark(angle: baseAngle + offset)
            }
        }

        Task { @MainActor in
            HapticManager.shared.dashLaunch(power: aim.pullRatio)
            SoundEngine.shared.playDash()
        }
        syncHUD(force: true)
    }

    private func hideAimVisuals() {
        aimAnchorRing.isHidden = true
        aimTetherLine.isHidden = true
        for dot in aimDotPool { dot.isHidden = true }
        for marker in aimBounceMarkers { marker.isHidden = true }
    }

    private func updateAimVisuals() {
        let aim = computeAimVector()
        let inCancel = aim.rawDist < minCancelDistance

        aimAnchorRing.isHidden = false
        aimAnchorRing.position = aimTouchStart
        aimAnchorRing.strokeColor = inCancel
            ? UIColor.white.withAlphaComponent(0.28)
            : activeSkin.primaryUIColor.withAlphaComponent(0.55)

        let tetherPath = CGMutablePath()
        tetherPath.move(to: aimTouchStart)
        tetherPath.addLine(to: aimTouchCurrent)
        aimTetherLine.path = tetherPath
        aimTetherLine.isHidden = inCancel

        for dot in aimDotPool { dot.isHidden = true }
        for marker in aimBounceMarkers { marker.isHidden = true }
        guard !inCancel else { return }

        // Raycast trajectory with wall ricochets
        let maxBounces = perkLevel(.chronoFocus) > 0 ? 2 : 1
        let maxLength: CGFloat = (260 + aim.pullRatio * 220) + CGFloat(perkLevel(.chronoFocus)) * 90
        let stepSpacing: CGFloat = 20

        let bounds = arenaRect.insetBy(dx: playerRadius, dy: playerRadius)
        var cur = playerPos
        var vx = aim.dir.dx
        var vy = aim.dir.dy
        var remaining = maxLength
        var bouncesUsed = 0
        var dotIndex = 0
        var distAccum: CGFloat = stepSpacing * 0.7

        while remaining > 2 && dotIndex < aimDotPool.count {
            var tMin = remaining
            var hitX = false
            var hitY = false

            if vx > 0.0001 {
                let tx = (bounds.maxX - cur.x) / vx
                if tx > 0 && tx < tMin { tMin = tx; hitX = true; hitY = false }
            } else if vx < -0.0001 {
                let tx = (bounds.minX - cur.x) / vx
                if tx > 0 && tx < tMin { tMin = tx; hitX = true; hitY = false }
            }

            if vy > 0.0001 {
                let ty = (bounds.maxY - cur.y) / vy
                if ty > 0 && ty < tMin { tMin = ty; hitX = false; hitY = true }
            } else if vy < -0.0001 {
                let ty = (bounds.minY - cur.y) / vy
                if ty > 0 && ty < tMin { tMin = ty; hitX = false; hitY = true }
            }

            var d = distAccum
            while d < tMin && dotIndex < aimDotPool.count {
                let px = cur.x + vx * d
                let py = cur.y + vy * d
                let dot = aimDotPool[dotIndex]
                dot.position = CGPoint(x: px, y: py)
                let progress = CGFloat(dotIndex) / CGFloat(aimDotPool.count)
                let scale = max(0.45, 1.12 - progress * 0.65)
                dot.setScale(scale)
                dot.alpha = max(0.22, 0.95 - progress * 0.7)
                dot.fillColor = bouncesUsed > 0 ? activeSkin.secondaryUIColor : activeSkin.primaryUIColor
                dot.isHidden = false
                dotIndex += 1
                d += stepSpacing
            }

            cur = CGPoint(x: cur.x + vx * tMin, y: cur.y + vy * tMin)
            distAccum = max(2, d - tMin)
            remaining -= tMin

            if (hitX || hitY) && bouncesUsed < maxBounces && remaining > 12 {
                if bouncesUsed < aimBounceMarkers.count {
                    let m = aimBounceMarkers[bouncesUsed]
                    m.position = cur
                    m.isHidden = false
                }
                if hitX { vx = -vx }
                if hitY { vy = -vy }
                bouncesUsed += 1
            } else {
                break
            }
        }
    }

    // MARK: - Main Frame Loop

    override func update(_ currentTime: TimeInterval) {
        if lastUpdateTime == 0 {
            lastUpdateTime = currentTime
            return
        }
        let rawDt = min(CGFloat(currentTime - lastUpdateTime), 1.0 / 24.0)
        lastUpdateTime = currentTime
        guard rawDt > 0 else { return }

        elapsedRealTime += rawDt
        updateStars(dt: rawDt * (isTitleMode ? 0.85 : max(0.25, worldTimeScale)))

        if isTitleMode {
            updateTitleAttract(dt: rawDt)
            return
        }

        if isSimPaused {
            return
        }

        // Camera shake decay
        updateCamera(dt: rawDt)

        // Hit-stop micro freeze
        if hitStopTimer > 0 {
            hitStopTimer -= rawDt
            return
        }

        // Bullet-time calculation
        let chronoLvl = perkLevel(.chronoFocus)
        let targetSlowScale: CGFloat = max(0.06, 0.14 - CGFloat(chronoLvl) * 0.03)
        let drainRate: CGFloat = max(0.18, 0.36 - CGFloat(chronoLvl) * 0.06)

        if isAiming && slowMoStamina > 0.02 {
            slowMoStamina = max(0, slowMoStamina - rawDt * drainRate)
            worldTimeScale += (targetSlowScale - worldTimeScale) * min(1, rawDt * 18)
        } else {
            slowMoStamina = min(1.0, slowMoStamina + rawDt * 0.55)
            worldTimeScale += (1.0 - worldTimeScale) * min(1, rawDt * 12)
        }

        let simDt = rawDt * worldTimeScale

        // Slow-mo UI cues
        let slowFactor = max(0, min(1, (1.0 - worldTimeScale) / 0.86))
        slowMoVignette.strokeColor = activeSkin.primaryUIColor.withAlphaComponent(slowFactor * 0.26)
        updateSlowMoRing(visible: isAiming && slowMoStamina < 0.995)

        if isAiming {
            updateAimVisuals()
        }

        if !tutorialNode.isHidden {
            tutorialPhase += rawDt * 2.6
            let pullY = sin(tutorialPhase) * 18 - 18
            if let ring = tutorialNode.childNode(withName: "tutRing") {
                ring.position = CGPoint(x: 0, y: pullY)
            }
        }

        // Core gameplay updates
        updatePlayer(simDt: simDt, realDt: rawDt)
        updateBladeEmbers(dt: simDt)
        updateEnemies(dt: simDt)
        updateProjectiles(dt: simDt)
        updateDust(dt: simDt)
        checkWaveProgression(dt: rawDt)

        hudSyncAccumulator += rawDt
        if hudSyncAccumulator >= 0.06 {
            hudSyncAccumulator = 0
            syncHUD(force: false)
        }
    }

    private func updateTitleAttract(dt: CGFloat) {
        let center = CGPoint(x: size.width * 0.5, y: size.height * 0.52)
        let orbitX = cos(elapsedRealTime * 0.9) * 58
        let orbitY = sin(elapsedRealTime * 1.35) * 26
        playerPos = CGPoint(x: center.x + orbitX, y: center.y + orbitY)
        playerRoot.position = playerPos
        playerRing.zRotation += dt * 1.4
        playerAura.alpha = 0

        trailPoints.append(playerPos)
        if trailPoints.count > 22 {
            trailPoints.removeFirst()
        }
        renderTrail(widthScale: 0.72)
    }

    private func updateStars(dt: CGFloat) {
        guard size.width > 10, size.height > 10 else { return }
        for star in stars {
            var p = star.node.position
            p.y -= star.speed * dt
            if p.y < -8 {
                p.y = size.height + 8
                p.x = CGFloat.random(in: 0...size.width)
            }
            star.node.position = p
            let twinkle = 0.72 + 0.28 * sin(elapsedRealTime * 2.3 + star.phase)
            star.node.alpha = star.baseAlpha * twinkle
        }
    }

    private func updateCamera(dt: CGFloat) {
        let baseCenter = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
        if shakeStrength > 0.2 {
            let ox = CGFloat.random(in: -shakeStrength...shakeStrength)
            let oy = CGFloat.random(in: -shakeStrength...shakeStrength)
            worldCamera.position = CGPoint(x: baseCenter.x + ox, y: baseCenter.y + oy)
            shakeStrength *= pow(CGFloat(0.0012), dt)
        } else {
            shakeStrength = 0
            worldCamera.position = baseCenter
        }
    }

    private func updateSlowMoRing(visible: Bool) {
        if !visible {
            slowMoRing.alpha = max(0, slowMoRing.alpha - 0.15)
            return
        }
        slowMoRing.alpha = 0.85
        let endAngle = CGFloat.pi * 0.5 - slowMoStamina * CGFloat.pi * 2.0
        let arc = UIBezierPath(
            arcCenter: .zero,
            radius: 28,
            startAngle: CGFloat.pi * 0.5,
            endAngle: endAngle,
            clockwise: false
        )
        slowMoRing.path = arc.cgPath
        slowMoRing.strokeColor = slowMoStamina < 0.28
            ? UIColor(hex: 0xFF4769)
            : activeSkin.primaryUIColor
    }

    // MARK: - Player Simulation

    private func updatePlayer(simDt: CGFloat, realDt: CGFloat) {
        guard isAlive else { return }

        // Recharge dashes smoothly
        let magnetLvl = perkLevel(.magnetSurge)
        let rechargeRate: CGFloat = 0.62 * (1.0 + (magnetLvl > 0 ? 0.30 + CGFloat(magnetLvl - 1) * 0.25 : 0))
        dashCharge = min(CGFloat(maxDashCharges), dashCharge + realDt * rechargeRate)

        // Combo decay
        if combo > 0 {
            comboTimer -= simDt
            if comboTimer <= 0 {
                combo = 0
                syncHUD(force: true)
            }
        }

        // Invulnerability grace frames
        if invulnTimer > 0 {
            invulnTimer = max(0, invulnTimer - realDt)
            playerRoot.alpha = (Int(elapsedRealTime * 22) % 2 == 0) ? 0.38 : 1.0
        } else {
            playerRoot.alpha = 1.0
        }

        // Decay per-enemy dash hit cooldowns
        for (eid, t) in dashHitCooldowns {
            let next = t - simDt
            if next <= 0 {
                dashHitCooldowns.removeValue(forKey: eid)
            } else {
                dashHitCooldowns[eid] = next
            }
        }

        // Integrate velocity
        playerPos.x += playerVel.x * simDt
        playerPos.y += playerVel.y * simDt

        // Arena wall ricochet
        let bounds = arenaRect.insetBy(dx: playerRadius, dy: playerRadius)
        var bounced = false
        var bouncePoint = playerPos

        if playerPos.x < bounds.minX {
            playerPos.x = bounds.minX
            playerVel.x = abs(playerVel.x) * 0.94
            bounced = true
            bouncePoint = CGPoint(x: arenaRect.minX, y: playerPos.y)
        } else if playerPos.x > bounds.maxX {
            playerPos.x = bounds.maxX
            playerVel.x = -abs(playerVel.x) * 0.94
            bounced = true
            bouncePoint = CGPoint(x: arenaRect.maxX, y: playerPos.y)
        }

        if playerPos.y < bounds.minY {
            playerPos.y = bounds.minY
            playerVel.y = abs(playerVel.y) * 0.94
            bounced = true
            bouncePoint = CGPoint(x: playerPos.x, y: arenaRect.minY)
        } else if playerPos.y > bounds.maxY {
            playerPos.y = bounds.maxY
            playerVel.y = -abs(playerVel.y) * 0.94
            bounced = true
            bouncePoint = CGPoint(x: playerPos.x, y: arenaRect.maxY)
        }

        if bounced && isPlayerDashing {
            handleWallRicochet(at: bouncePoint)
        }

        // Smooth drag deceleration
        let drag: CGFloat = isPlayerDashing ? 2.25 : 4.2
        let damping = exp(-drag * simDt)
        playerVel.x *= damping
        playerVel.y *= damping

        let speed = hypot(playerVel.x, playerVel.y)
        if speed < 8 {
            playerVel = .zero
        }

        // Update player visual orientation & aura
        playerRoot.position = playerPos
        playerRing.zRotation += simDt * (isPlayerDashing ? 7.5 : 1.8)

        if isPlayerDashing {
            let dirAngle = atan2(playerVel.y, playerVel.x)
            playerAura.zRotation = dirAngle
            let auraIntensity = min(1.0, (speed - dashKillSpeed) / 520.0 + 0.35)
            playerAura.alpha = auraIntensity
            let heavyScale = 1.0 + CGFloat(perkLevel(.heavyCore)) * 0.16
            playerAura.setScale(heavyScale * (0.95 + auraIntensity * 0.25))
            playerGlow.setScale(1.25)

            // Blade Trail perk embers
            let bladeLvl = perkLevel(.bladeTrail)
            if bladeLvl > 0 {
                bladeEmberTimer -= simDt
                if bladeEmberTimer <= 0 {
                    bladeEmberTimer = 0.032
                    spawnBladeEmber(at: playerPos, level: bladeLvl)
                }
            }
        } else {
            playerAura.alpha = max(0, playerAura.alpha - realDt * 6.5)
            playerGlow.setScale(1.0)
        }

        // Trail ribbon
        trailPoints.append(playerPos)
        let maxTrail = isPlayerDashing ? 20 : 10
        while trailPoints.count > maxTrail {
            trailPoints.removeFirst()
        }
        renderTrail(widthScale: isPlayerDashing ? 1.25 : 0.65)
    }

    private func handleWallRicochet(at point: CGPoint) {
        dashBounces += 1
        spawnBurst(at: point, color: activeSkin.secondaryUIColor, count: 12, speedRange: 80...240)
        spawnRing(at: point, color: activeSkin.secondaryUIColor, startR: 8, endR: 48, duration: 0.22)
        addShake(4.2)

        Task { @MainActor in
            HapticManager.shared.ricochet()
            SoundEngine.shared.playBounce()
        }

        if dashBounces == 1 {
            spawnFloatingText("РИКОШЕТ!", at: CGPoint(x: point.x, y: min(arenaRect.maxY - 24, max(arenaRect.minY + 24, point.y))), color: UIColor(hex: 0xFFBE2E), size: 14)
        } else {
            spawnFloatingText("РИКОШЕТ x\(dashBounces)!", at: CGPoint(x: point.x, y: min(arenaRect.maxY - 24, max(arenaRect.minY + 24, point.y))), color: UIColor(hex: 0xFFBE2E), size: 15)
        }

        // Shockwave perk
        let shockLvl = perkLevel(.shockwave)
        if shockLvl > 0 {
            let shockR: CGFloat = 115 + CGFloat(shockLvl) * 28
            let shockDmg: CGFloat = 1.0 + CGFloat(shockLvl) * 0.75
            spawnRing(at: point, color: activeSkin.primaryUIColor, startR: 16, endR: shockR, duration: 0.30, lineWidth: 4.0)
            for enemy in Array(enemies) {
                guard enemy.spawnTimer <= 0 else { continue }
                if hypot(enemy.pos.x - point.x, enemy.pos.y - point.y) <= shockR + enemy.radius {
                    damageEnemy(enemy, amount: shockDmg, fromDash: false, isExplosion: true)
                }
            }
        }
    }

    private func renderTrail(widthScale: CGFloat) {
        guard trailPoints.count >= 2 else {
            trailGlowNode.path = nil
            trailCoreNode.path = nil
            return
        }
        let path = CGMutablePath()
        path.move(to: trailPoints[0])
        for i in 1..<trailPoints.count {
            path.addLine(to: trailPoints[i])
        }
        trailGlowNode.path = path
        trailGlowNode.lineWidth = 13.0 * widthScale
        trailCoreNode.path = path
        trailCoreNode.lineWidth = 4.2 * widthScale
    }

    // MARK: - Blade Trail Embers

    private func spawnBladeEmber(at pos: CGPoint, level: Int) {
        let r: CGFloat = 13 + CGFloat(level) * 4.5
        let life: CGFloat = 0.55 + CGFloat(level) * 0.22
        let node = SKShapeNode(circleOfRadius: r)
        node.position = pos
        node.fillColor = activeSkin.accentUIColor.withAlphaComponent(0.32)
        node.strokeColor = activeSkin.secondaryUIColor.withAlphaComponent(0.75)
        node.lineWidth = 1.6
        node.blendMode = .add
        fxBackLayer.addChild(node)

        bladeEmbers.append(BladeEmberEntity(
            node: node,
            pos: pos,
            radius: r,
            life: life,
            damage: 0.8 + CGFloat(level) * 0.45
        ))
    }

    private func updateBladeEmbers(dt: CGFloat) {
        for i in (0..<bladeEmbers.count).reversed() {
            let ember = bladeEmbers[i]
            ember.life -= dt
            if ember.life <= 0 {
                ember.node.removeFromParent()
                bladeEmbers.remove(at: i)
                continue
            }
            let ratio = ember.life / ember.maxLife
            ember.node.alpha = ratio
            ember.node.setScale(0.45 + ratio * 0.65)

            for enemy in Array(enemies) {
                guard enemy.spawnTimer <= 0, !ember.hitEnemyIDs.contains(enemy.id) else { continue }
                if hypot(enemy.pos.x - ember.pos.x, enemy.pos.y - ember.pos.y) < ember.radius + enemy.radius {
                    ember.hitEnemyIDs.insert(enemy.id)
                    damageEnemy(enemy, amount: ember.damage, fromDash: false, isExplosion: false)
                }
            }
        }
    }

    // MARK: - Enemies Simulation

    private func updateEnemies(dt: CGFloat) {
        let rect = arenaRect
        let dashingNow = isPlayerDashing
        let hitR = effectivePlayerHitRadius

        for enemy in Array(enemies) {
            guard enemies.contains(where: { $0.id == enemy.id }) else { continue }

            // Spawn warp-in phase
            if enemy.spawnTimer > 0 {
                enemy.spawnTimer -= dt
                let p = max(0, enemy.spawnTimer / 0.75)
                enemy.spawnRing?.setScale(0.55 + p * 0.9)
                enemy.spawnRing?.alpha = 0.85 * (1.0 - p * 0.4)
                enemy.bodyShape.alpha = 0.2 + (1.0 - p) * 0.8
                enemy.glowSprite.alpha = 0.15 + (1.0 - p) * 0.4
                if enemy.spawnTimer <= 0 {
                    enemy.spawnRing?.removeFromParent()
                    enemy.spawnRing = nil
                    enemy.bodyShape.alpha = 1.0
                    enemy.glowSprite.alpha = 0.52
                }
                continue
            }

            if enemy.hitCooldown > 0 {
                enemy.hitCooldown = max(0, enemy.hitCooldown - dt)
            }
            if enemy.hitFlash > 0 {
                enemy.hitFlash = max(0, enemy.hitFlash - dt)
                enemy.bodyShape.fillColor = enemy.hitFlash > 0
                    ? UIColor.white.withAlphaComponent(0.85)
                    : defaultEnemyFill(enemy.kind)
            }

            let toPlayer = CGPoint(x: playerPos.x - enemy.pos.x, y: playerPos.y - enemy.pos.y)
            let distToPlayer = max(0.001, hypot(toPlayer.x, toPlayer.y))
            let dirX = toPlayer.x / distToPlayer
            let dirY = toPlayer.y / distToPlayer

            // Archetype AI
            switch enemy.kind {
            case .shard:
                let spd: CGFloat = min(130, 68 + CGFloat(wave) * 4.5)
                enemy.vel.x += (dirX * spd - enemy.vel.x) * min(1, dt * 3.5)
                enemy.vel.y += (dirY * spd - enemy.vel.y) * min(1, dt * 3.5)
                enemy.angle = atan2(enemy.vel.y, enemy.vel.x) - CGFloat.pi * 0.5

            case .miniShard:
                let spd: CGFloat = min(168, 108 + CGFloat(wave) * 4.0)
                enemy.vel.x += (dirX * spd - enemy.vel.x) * min(1, dt * 4.0)
                enemy.vel.y += (dirY * spd - enemy.vel.y) * min(1, dt * 4.0)
                enemy.angle = atan2(enemy.vel.y, enemy.vel.x) - CGFloat.pi * 0.5

            case .spinner:
                let desiredDist: CGFloat = 155
                let radial: CGFloat = distToPlayer > desiredDist ? 55 : (distToPlayer < 105 ? -45 : 0)
                let tangentX = -dirY * 52
                let tangentY = dirX * 52
                enemy.vel.x += (dirX * radial + tangentX - enemy.vel.x) * min(1, dt * 2.5)
                enemy.vel.y += (dirY * radial + tangentY - enemy.vel.y) * min(1, dt * 2.5)
                enemy.angle += dt * 2.2

                enemy.attackTimer -= dt
                if enemy.attackTimer <= 0.55 && enemy.attackTimer > 0 {
                    enemy.glowSprite.setScale(1.35)
                } else {
                    enemy.glowSprite.setScale(1.0)
                }
                if enemy.attackTimer <= 0 {
                    enemy.attackTimer = max(1.85, 2.85 - CGFloat(wave) * 0.05)
                    let base = atan2(dirY, dirX)
                    for offset in [-0.30, 0.0, 0.30] as [CGFloat] {
                        spawnEnemyOrb(at: enemy.pos, angle: base + offset, speed: 185, color: UIColor(hex: 0xFFAE2B))
                    }
                }

            case .aegis:
                let spd: CGFloat = min(98, 56 + CGFloat(wave) * 3.0)
                enemy.vel.x += (dirX * spd - enemy.vel.x) * min(1, dt * 2.5)
                enemy.vel.y += (dirY * spd - enemy.vel.y) * min(1, dt * 2.5)
                // Shield rotates smoothly toward player
                let targetAngle = atan2(dirY, dirX)
                let diff = Self.normalizeAngle(targetAngle - enemy.shieldAngle)
                enemy.shieldAngle += diff * min(1, dt * 1.9)
                enemy.shieldNode?.zRotation = enemy.shieldAngle
                enemy.angle += dt * 0.9

            case .sniper:
                let radial: CGFloat = distToPlayer < 165 ? -55 : (distToPlayer > 250 ? 45 : 0)
                enemy.vel.x += (dirX * radial - enemy.vel.x) * min(1, dt * 2.8)
                enemy.vel.y += (dirY * radial - enemy.vel.y) * min(1, dt * 2.8)
                updateSniperAI(enemy, dt: dt, dirAngle: atan2(dirY, dirX))

            case .novaBomb:
                // Gentle float & pulse
                enemy.angle += dt * 1.1
                let pulse = 1.0 + sin(elapsedRealTime * 6.5) * 0.09
                enemy.bodyShape.setScale(pulse)
                enemy.vel.x += (-enemy.vel.x) * min(1, dt * 1.2)
                enemy.vel.y += (-enemy.vel.y) * min(1, dt * 1.2)

            case .splitter:
                let spd: CGFloat = min(115, 62 + CGFloat(wave) * 3.5)
                enemy.vel.x += (dirX * spd - enemy.vel.x) * min(1, dt * 3.0)
                enemy.vel.y += (dirY * spd - enemy.vel.y) * min(1, dt * 3.0)
                enemy.angle += dt * 2.6

            case .boss:
                updateBossAI(enemy, dt: dt, rect: rect, dirAngle: atan2(dirY, dirX))
            }

            // Integrate enemy position & clamp softly in arena
            enemy.pos.x += enemy.vel.x * dt
            enemy.pos.y += enemy.vel.y * dt

            let eb = rect.insetBy(dx: enemy.radius + 6, dy: enemy.radius + 6)
            if enemy.pos.x < eb.minX { enemy.pos.x = eb.minX; enemy.vel.x = abs(enemy.vel.x) * 0.7 }
            if enemy.pos.x > eb.maxX { enemy.pos.x = eb.maxX; enemy.vel.x = -abs(enemy.vel.x) * 0.7 }
            if enemy.pos.y < eb.minY { enemy.pos.y = eb.minY; enemy.vel.y = abs(enemy.vel.y) * 0.7 }
            if enemy.pos.y > eb.maxY { enemy.pos.y = eb.maxY; enemy.vel.y = -abs(enemy.vel.y) * 0.7 }

            enemy.rootNode.position = enemy.pos
            enemy.bodyShape.zRotation = enemy.angle

            // Collision with player
            let collisionDist = hypot(enemy.pos.x - playerPos.x, enemy.pos.y - playerPos.y)
            if dashingNow {
                if collisionDist <= hitR + enemy.radius && dashHitCooldowns[enemy.id] == nil {
                    handleDashEnemyCollision(enemy)
                }
            } else {
                // Non-dashing body collision damages player (except passive Nova Bombs!)
                if enemy.kind != .novaBomb && collisionDist <= playerRadius + enemy.radius - 4 {
                    damagePlayer(from: enemy.pos)
                }
            }
        }
    }

    private func updateSniperAI(_ enemy: EnemyEntity, dt: CGFloat, dirAngle: CGFloat) {
        enemy.attackTimer -= dt
        guard let line = enemy.laserLine else { return }

        switch enemy.sniperState {
        case 0: // Idle cooldown
            enemy.aimAngle = dirAngle
            enemy.angle = dirAngle - CGFloat.pi * 0.5
            line.isHidden = true
            if enemy.attackTimer <= 0 {
                enemy.sniperState = 1
                enemy.attackTimer = 1.45
            }

        case 1: // Tracking sightline
            let diff = Self.normalizeAngle(dirAngle - enemy.aimAngle)
            enemy.aimAngle += diff * min(1, dt * 4.5)
            enemy.angle = enemy.aimAngle - CGFloat.pi * 0.5
            drawRayLine(line, from: enemy.pos, angle: enemy.aimAngle, length: 900)
            line.strokeColor = UIColor(hex: 0xFF3BA7, alpha: 0.42)
            line.lineWidth = 1.5
            line.isHidden = false
            if enemy.attackTimer <= 0 {
                enemy.sniperState = 2
                enemy.attackTimer = 0.42
            }

        case 2: // Locked warning pulse
            drawRayLine(line, from: enemy.pos, angle: enemy.aimAngle, length: 900)
            let flash = (Int(elapsedRealTime * 28) % 2 == 0)
            line.strokeColor = flash ? UIColor.white : UIColor(hex: 0xFF3B7F)
            line.lineWidth = 2.8
            line.isHidden = false
            if enemy.attackTimer <= 0 {
                enemy.sniperState = 3
                enemy.attackTimer = 0.22
                Task { @MainActor in
                    SoundEngine.shared.playLaserFire()
                }
                addShake(4.0)
            }

        case 3: // Active lethal laser beam
            drawRayLine(line, from: enemy.pos, angle: enemy.aimAngle, length: 900)
            line.strokeColor = UIColor(hex: 0xFF85C8)
            line.lineWidth = 11.0
            line.isHidden = false
            if !isPlayerDashing && pointToRayDistance(point: playerPos, origin: enemy.pos, angle: enemy.aimAngle) < playerRadius + 8 {
                damagePlayer(from: enemy.pos)
            }
            if enemy.attackTimer <= 0 {
                enemy.sniperState = 0
                enemy.attackTimer = max(1.6, 2.4 - CGFloat(wave) * 0.04)
                line.isHidden = true
            }

        default:
            enemy.sniperState = 0
        }
    }

    private func updateBossAI(_ boss: EnemyEntity, dt: CGFloat, rect: CGRect, dirAngle: CGFloat) {
        boss.angle += dt * 0.65
        if let inner = boss.bodyShape.childNode(withName: "bossInner") {
            inner.zRotation -= dt * 1.9
        }

        // Smooth figure-8 hover in upper-middle arena
        let targetX = rect.midX + sin(elapsedRealTime * 0.72) * (rect.width * 0.26)
        let targetY = rect.minY + rect.height * 0.68 + cos(elapsedRealTime * 1.1) * 44
        boss.vel.x += ((targetX - boss.pos.x) * 2.0 - boss.vel.x) * min(1, dt * 3.0)
        boss.vel.y += ((targetY - boss.pos.y) * 2.0 - boss.vel.y) * min(1, dt * 3.0)

        boss.bossPhaseTimer -= dt
        boss.attackTimer -= dt

        // Hide lasers unless in cross-laser phase
        let inLaserPhase = (boss.bossPhase == 1)
        for l in boss.bossLaserNodes {
            l.isHidden = !inLaserPhase
        }

        switch boss.bossPhase {
        case 0: // Spiral orb ring bursts
            if boss.attackTimer <= 0 {
                boss.attackTimer = max(0.85, 1.25 - CGFloat(boss.bossTier - 1) * 0.1)
                let count = 8 + min(4, boss.bossTier)
                let offset = elapsedRealTime * 1.4
                for i in 0..<count {
                    let a = offset + (CGFloat(i) / CGFloat(count)) * CGFloat.pi * 2.0
                    spawnEnemyOrb(at: boss.pos, angle: a, speed: 175, color: UIColor(hex: 0xFF4D8D))
                }
            }

        case 1: // Rotating cross-lasers with clear telegraph!
            let elapsedPhase = 3.8 - boss.bossPhaseTimer
            let firing = elapsedPhase > 1.25
            boss.bossCrossAngle += dt * (firing ? 0.58 : 0.25)

            for (idx, line) in boss.bossLaserNodes.enumerated() {
                let a = boss.bossCrossAngle + CGFloat(idx) * (CGFloat.pi * 0.5)
                drawRayLine(line, from: boss.pos, angle: a, length: 900)
                if !firing {
                    let blink = (Int(elapsedRealTime * 20) % 2 == 0)
                    line.strokeColor = blink ? UIColor(hex: 0xFFBE2E, alpha: 0.75) : UIColor(hex: 0xFF3B7F, alpha: 0.35)
                    line.lineWidth = 2.2
                } else {
                    line.strokeColor = UIColor(hex: 0xFF5C93, alpha: 0.92)
                    line.lineWidth = 10.5
                    if !isPlayerDashing && pointToRayDistance(point: playerPos, origin: boss.pos, angle: a) < playerRadius + 7 {
                        damagePlayer(from: boss.pos)
                    }
                }
            }

        default: // Phase 2: Summon Nova Bomb + Shards (tactical opportunity!)
            if boss.attackTimer <= 0 {
                boss.attackTimer = 99
                if enemies.count < 7 {
                    spawnEnemy(kind: .novaBomb)
                    spawnEnemy(kind: .shard)
                    spawnEnemy(kind: .shard)
                }
                // Targeted 5-orb fan
                for offset in [-0.45, -0.22, 0.0, 0.22, 0.45] as [CGFloat] {
                    spawnEnemyOrb(at: boss.pos, angle: dirAngle + offset, speed: 195, color: UIColor(hex: 0xFFBE2E))
                }
            }
        }

        if boss.bossPhaseTimer <= 0 {
            boss.bossPhase = (boss.bossPhase + 1) % 3
            boss.bossPhaseTimer = boss.bossPhase == 1 ? 3.8 : (boss.bossPhase == 2 ? 2.4 : 4.0)
            boss.attackTimer = 0.55
            boss.bossCrossAngle = dirAngle + CGFloat.pi * 0.25
        }
    }

    // MARK: - Combat & Damage Resolution

    private func handleDashEnemyCollision(_ enemy: EnemyEntity) {
        dashHitCooldowns[enemy.id] = 0.24

        // Check Aegis frontal shield (unless Heavy Core pierces!)
        if enemy.kind == .aegis && perkLevel(.heavyCore) == 0 {
            let approachAngle = atan2(playerPos.y - enemy.pos.y, playerPos.x - enemy.pos.x)
            let diff = abs(Self.normalizeAngle(approachAngle - enemy.shieldAngle))
            if diff < 1.32 {
                // Deflect player safely off shield!
                let nx = cos(approachAngle)
                let ny = sin(approachAngle)
                let spd = max(460, hypot(playerVel.x, playerVel.y) * 0.85)
                playerVel = CGPoint(x: nx * spd, y: ny * spd)
                enemy.vel.x -= nx * 160
                enemy.vel.y -= ny * 160

                spawnBurst(at: CGPoint(x: enemy.pos.x + nx * enemy.radius, y: enemy.pos.y + ny * enemy.radius), color: UIColor(hex: 0xFFD24D), count: 14, speedRange: 100...260)
                spawnFloatingText("ЩИТ!", at: enemy.pos, color: UIColor(hex: 0xFFD24D), size: 15)
                addShake(5.0)
                Task { @MainActor in
                    HapticManager.shared.shieldClang()
                    SoundEngine.shared.playShieldClang()
                }
                return
            }
        }

        // Compute dash damage with bounce multiplier
        let chronoBonus = CGFloat(perkLevel(.chronoFocus)) * 0.35
        let bounceMult = 1.0 + CGFloat(dashBounces) * (0.35 + chronoBonus)
        let dmg = baseDashDamage * bounceMult

        // Knockback & Boss bounce-back so boss doesn't eat multi-hits weirdly
        if enemy.kind == .boss {
            let away = atan2(playerPos.y - enemy.pos.y, playerPos.x - enemy.pos.x)
            let spd = max(460, hypot(playerVel.x, playerVel.y) * 0.78)
            playerVel = CGPoint(x: cos(away) * spd, y: sin(away) * spd)
        }

        damageEnemy(enemy, amount: dmg, fromDash: true, isExplosion: false)

        // Chain Lightning perk
        let lightLvl = perkLevel(.chainLightning)
        if lightLvl > 0 {
            triggerChainLightning(from: enemy, level: lightLvl)
        }
    }

    private func triggerChainLightning(from source: EnemyEntity, level: Int) {
        let targets = enemies
            .filter { $0.id != source.id && $0.spawnTimer <= 0 }
            .sorted {
                hypot($0.pos.x - source.pos.x, $0.pos.y - source.pos.y) <
                hypot($1.pos.x - source.pos.x, $1.pos.y - source.pos.y)
            }
            .prefix(1 + level)

        var struckAny = false
        for target in targets {
            let d = hypot(target.pos.x - source.pos.x, target.pos.y - source.pos.y)
            guard d <= 220 else { continue }
            struckAny = true
            spawnLightningArc(from: source.pos, to: target.pos)
            damageEnemy(target, amount: 0.9 + CGFloat(level) * 0.55, fromDash: false, isExplosion: false)
        }
        if struckAny {
            Task { @MainActor in
                SoundEngine.shared.playLightning()
            }
        }
    }

    private func damageEnemy(_ enemy: EnemyEntity, amount: CGFloat, fromDash: Bool, isExplosion: Bool) {
        guard let idx = enemies.firstIndex(where: { $0.id == enemy.id }) else { return }

        enemy.hp -= amount
        enemy.hitFlash = 0.09

        if enemy.kind == .boss {
            let frac = max(0, Double(enemy.hp / enemy.maxHP))
            Task { @MainActor [weak self] in
                self?.gameState?.bossHPFraction = frac
            }
        }

        if enemy.hp > 0 {
            spawnBurst(at: enemy.pos, color: .white, count: 7, speedRange: 60...180)
            addShake(3.0)
            let hitCombo = max(1, combo)
            Task { @MainActor in
                HapticManager.shared.enemyHit(combo: hitCombo, killed: false)
                SoundEngine.shared.playHit(combo: hitCombo, killed: false)
            }
            return
        }

        // Enemy destroyed!
        enemies.remove(at: idx)
        enemy.laserLine?.removeFromParent()
        for l in enemy.bossLaserNodes { l.removeFromParent() }
        enemy.rootNode.removeFromParent()

        kills += 1
        combo += 1
        comboTimer = 1.65
        if combo > maxCombo { maxCombo = combo }

        if fromDash {
            dashKills += 1
            // Refill +1 dash charge on kill for addictive chain flow!
            dashCharge = min(CGFloat(maxDashCharges), dashCharge + 1.0)
        }

        // Vampiric Combo perk
        let vampLvl = perkLevel(.vampiric)
        if vampLvl > 0 && !vampiricUsedThisWave {
            let threshold = vampLvl >= 2 ? 4 : 5
            if combo >= threshold && hp < maxHP {
                vampiricUsedThisWave = true
                hp = min(maxHP, hp + 1)
                spawnFloatingText("+1 ЩИТ", at: playerPos, color: UIColor(hex: 0x26F7A8), size: 15)
            }
        }

        // Score calculation
        let basePts: Int
        switch enemy.kind {
        case .boss:      basePts = 800 * enemy.bossTier
        case .aegis, .sniper: basePts = 140
        case .spinner, .splitter: basePts = 120
        case .novaBomb:  basePts = 100
        case .miniShard: basePts = 45
        case .shard:     basePts = 80
        }
        let bounceMult: Double = dashBounces > 0 ? (1.0 + Double(dashBounces) * 0.5) : 1.0
        let gained = Int(Double(basePts * max(1, combo)) * bounceMult)
        score += gained

        // Stardust drop
        let magnetBonus = perkLevel(.magnetSurge) > 1 ? 1.25 : 1.0
        let dustCount: Int
        switch enemy.kind {
        case .boss: dustCount = Int(Double(18 + enemy.bossTier * 6) * magnetBonus)
        case .miniShard: dustCount = 1
        default: dustCount = Int(Double(Int.random(in: 2...3)) * magnetBonus)
        }
        spawnDustMotes(at: enemy.pos, count: dustCount)

        // Juicy VFX, hit-stop, sound, haptics
        let burstColor = defaultEnemyStroke(enemy.kind)
        let isBigKill = enemy.kind == .boss || enemy.kind == .novaBomb
        spawnBurst(at: enemy.pos, color: burstColor, count: isBigKill ? 34 : 18, speedRange: isBigKill ? 110...380 : 80...250)
        spawnRing(at: enemy.pos, color: burstColor, startR: enemy.radius * 0.6, endR: isBigKill ? 120 : 58, duration: isBigKill ? 0.38 : 0.24)
        spawnFloatingText("+\(gained)", at: enemy.pos, color: combo >= 3 ? UIColor(hex: 0xFFBE2E) : .white, size: combo >= 3 ? 16 : 13)

        hitStopTimer = max(hitStopTimer, isBigKill ? 0.055 : 0.028)
        addShake(isBigKill ? 12.0 : min(8.5, 4.2 + CGFloat(combo) * 0.65))

        let currentCombo = combo
        Task { @MainActor in
            HapticManager.shared.enemyHit(combo: currentCombo, killed: true)
            SoundEngine.shared.playHit(combo: currentCombo, killed: true)
        }

        // Special on-death mechanics
        if enemy.kind == .novaBomb {
            detonateNovaExplosion(at: enemy.pos, radius: 170, damage: 5.5, big: true)
        } else if enemy.kind == .splitter && !isExplosion && dashBounces == 0 {
            for offsetAngle in [0.0, CGFloat.pi] {
                let sp = CGPoint(
                    x: enemy.pos.x + cos(offsetAngle) * 18,
                    y: enemy.pos.y + sin(offsetAngle) * 18
                )
                spawnEnemy(kind: .miniShard, at: sp)
            }
        } else if enemy.kind == .boss {
            // Boss defeated bonus heal & celebration
            hp = min(maxHP, hp + 1)
            clearEnemyProjectiles()
            Task { @MainActor [weak self] in
                self?.gameState?.showBossBar = false
            }
        }

        // Supernova perk trigger
        let supLvl = perkLevel(.supernova)
        if supLvl > 0 && fromDash && dashKills > 0 && dashKills % 3 == 0 {
            let r: CGFloat = 215 + CGFloat(supLvl) * 42
            spawnFloatingText("СВЕРХНОВАЯ!", at: playerPos, color: UIColor(hex: 0xFFBE2E), size: 19)
            detonateNovaExplosion(at: playerPos, radius: r, damage: 4.5 + CGFloat(supLvl) * 1.5, big: true)
        }

        syncHUD(force: true)
    }

    private func detonateNovaExplosion(at center: CGPoint, radius: CGFloat, damage: CGFloat, big: Bool) {
        spawnRing(at: center, color: UIColor(hex: 0xFFBE2E), startR: 18, endR: radius, duration: 0.42, lineWidth: 5.5)
        spawnRing(at: center, color: UIColor(hex: 0xFF3B7F), startR: 10, endR: radius * 0.82, duration: 0.34, lineWidth: 3.5)
        spawnBurst(at: center, color: UIColor(hex: 0xFFD24D), count: 32, speedRange: 130...410)
        addShake(big ? 14.0 : 9.0)

        Task { @MainActor in
            HapticManager.shared.explosion(big: big)
            SoundEngine.shared.playExplosion(big: big)
        }

        // Clear enemy projectiles in blast radius
        for i in (0..<projectiles.count).reversed() {
            let p = projectiles[i]
            if !p.isPlayerSpark && hypot(p.pos.x - center.x, p.pos.y - center.y) <= radius {
                p.node.removeFromParent()
                projectiles.remove(at: i)
            }
        }

        for enemy in Array(enemies) {
            guard enemy.spawnTimer <= 0 else { continue }
            if hypot(enemy.pos.x - center.x, enemy.pos.y - center.y) <= radius + enemy.radius {
                damageEnemy(enemy, amount: damage, fromDash: false, isExplosion: true)
            }
        }
    }

    private func damagePlayer(from sourcePos: CGPoint) {
        guard isAlive, invulnTimer <= 0, !isPlayerDashing else { return }

        hp -= 1
        combo = 0
        invulnTimer = 1.25
        hitStopTimer = 0.055
        addShake(13.0)

        // Knockback away from threat
        let away = atan2(playerPos.y - sourcePos.y, playerPos.x - sourcePos.x)
        playerVel = CGPoint(x: cos(away) * 320, y: sin(away) * 320)

        spawnBurst(at: playerPos, color: UIColor(hex: 0xFF4769), count: 24, speedRange: 90...300)
        spawnRing(at: playerPos, color: UIColor(hex: 0xFF4769), startR: 12, endR: 88, duration: 0.32, lineWidth: 3.5)

        Task { @MainActor in
            HapticManager.shared.playerDamage()
            SoundEngine.shared.playPlayerHit()
        }

        if hp <= 0 {
            triggerGameOver()
        } else {
            syncHUD(force: true)
        }
    }

    private func triggerGameOver() {
        isAlive = false
        isAiming = false
        hideAimVisuals()
        playerRoot.alpha = 0
        trailPoints.removeAll()
        trailGlowNode.path = nil
        trailCoreNode.path = nil

        spawnBurst(at: playerPos, color: activeSkin.primaryUIColor, count: 42, speedRange: 90...420)
        spawnRing(at: playerPos, color: UIColor(hex: 0xFF3B7F), startR: 14, endR: 160, duration: 0.55, lineWidth: 4.5)

        let finalScore = score
        let finalWave = wave
        let finalMaxCombo = maxCombo
        let finalKills = kills
        let finalDust = runDust

        syncHUD(force: true)
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 520_000_000)
            guard let self = self, !self.isAlive, !self.isTitleMode else { return }
            self.gameState?.finishRun(
                score: finalScore,
                wave: finalWave,
                maxCombo: finalMaxCombo,
                kills: finalKills,
                dustEarned: finalDust
            )
        }
    }

    // MARK: - Projectiles & Homing Sparks

    private func spawnEnemyOrb(at pos: CGPoint, angle: CGFloat, speed: CGFloat, color: UIColor) {
        let root = SKNode()
        root.position = pos
        root.zPosition = 26

        let glow = SKSpriteNode(texture: glowTexture)
        glow.size = CGSize(width: 26, height: 26)
        glow.color = color
        glow.colorBlendFactor = 1.0
        glow.blendMode = .add
        glow.alpha = 0.75
        root.addChild(glow)

        let dot = SKShapeNode(circleOfRadius: 5.5)
        dot.fillColor = .white
        dot.strokeColor = color
        dot.lineWidth = 2.0
        root.addChild(dot)

        entityLayer.addChild(root)
        projectiles.append(ProjectileEntity(
            node: root,
            pos: pos,
            vel: CGPoint(x: cos(angle) * speed, y: sin(angle) * speed),
            radius: 6.0,
            life: 6.5,
            isPlayerSpark: false
        ))
    }

    private func spawnPlayerSpark(angle: CGFloat) {
        let root = SKNode()
        root.position = playerPos
        root.zPosition = 26

        let glow = SKSpriteNode(texture: glowTexture)
        glow.size = CGSize(width: 24, height: 24)
        glow.color = activeSkin.secondaryUIColor
        glow.colorBlendFactor = 1.0
        glow.blendMode = .add
        root.addChild(glow)

        let star = SKSpriteNode(texture: starTexture)
        star.size = CGSize(width: 13, height: 13)
        star.color = .white
        star.colorBlendFactor = 1.0
        star.blendMode = .add
        root.addChild(star)

        entityLayer.addChild(root)
        let speed: CGFloat = 410
        projectiles.append(ProjectileEntity(
            node: root,
            pos: playerPos,
            vel: CGPoint(x: cos(angle) * speed, y: sin(angle) * speed),
            radius: 7.0,
            life: 2.6,
            isPlayerSpark: true,
            damage: 1.0 + CGFloat(max(0, perkLevel(.homingSparks) - 1)) * 0.35
        ))
    }

    private func updateProjectiles(dt: CGFloat) {
        let rect = arenaRect.insetBy(dx: -24, dy: -24)

        for i in (0..<projectiles.count).reversed() {
            let proj = projectiles[i]
            proj.life -= dt

            if proj.isPlayerSpark {
                // Smooth homing toward closest active enemy
                if let target = enemies
                    .filter({ $0.spawnTimer <= 0 })
                    .min(by: { hypot($0.pos.x - proj.pos.x, $0.pos.y - proj.pos.y) < hypot($1.pos.x - proj.pos.x, $1.pos.y - proj.pos.y) }) {
                    let desired = atan2(target.pos.y - proj.pos.y, target.pos.x - proj.pos.x)
                    let cur = atan2(proj.vel.y, proj.vel.x)
                    let diff = Self.normalizeAngle(desired - cur)
                    let nextAngle = cur + diff * min(1, dt * 7.5)
                    let spd: CGFloat = 460
                    proj.vel = CGPoint(x: cos(nextAngle) * spd, y: sin(nextAngle) * spd)
                }
            }

            proj.pos.x += proj.vel.x * dt
            proj.pos.y += proj.vel.y * dt
            proj.node.position = proj.pos

            var remove = proj.life <= 0 || !rect.contains(proj.pos)

            if !remove {
                if proj.isPlayerSpark {
                    for enemy in Array(enemies) {
                        guard enemy.spawnTimer <= 0 else { continue }
                        if hypot(enemy.pos.x - proj.pos.x, enemy.pos.y - proj.pos.y) <= enemy.radius + proj.radius {
                            damageEnemy(enemy, amount: proj.damage, fromDash: false, isExplosion: false)
                            remove = true
                            break
                        }
                    }
                } else {
                    let dist = hypot(proj.pos.x - playerPos.x, proj.pos.y - playerPos.y)
                    if dist <= playerRadius + proj.radius {
                        if isPlayerDashing {
                            // Slice straight through orbs while dashing!
                            spawnBurst(at: proj.pos, color: activeSkin.primaryUIColor, count: 6, speedRange: 60...150)
                            remove = true
                        } else {
                            damagePlayer(from: proj.pos)
                            remove = true
                        }
                    }
                }
            }

            if remove {
                proj.node.removeFromParent()
                projectiles.remove(at: i)
            }
        }
    }

    private func clearEnemyProjectiles() {
        for i in (0..<projectiles.count).reversed() where !projectiles[i].isPlayerSpark {
            projectiles[i].node.removeFromParent()
            projectiles.remove(at: i)
        }
    }

    // MARK: - Stardust Motes

    private func spawnDustMotes(at pos: CGPoint, count: Int) {
        for _ in 0..<count {
            let s = SKSpriteNode(texture: starTexture)
            s.size = CGSize(width: 14, height: 14)
            s.color = UIColor(hex: 0xFFD966)
            s.colorBlendFactor = 1.0
            s.blendMode = .add
            s.position = pos
            s.zPosition = 16
            fxBackLayer.addChild(s)

            let a = CGFloat.random(in: 0...(CGFloat.pi * 2))
            let spd = CGFloat.random(in: 75...195)
            dustMotes.append(DustEntity(
                node: s,
                pos: pos,
                vel: CGPoint(x: cos(a) * spd, y: sin(a) * spd),
                value: 1
            ))
        }
    }

    private func updateDust(dt: CGFloat) {
        let magnetRadius: CGFloat = perkLevel(.magnetSurge) > 0 ? 900 : 125
        let bounds = arenaRect.insetBy(dx: 12, dy: 12)

        for i in (0..<dustMotes.count).reversed() {
            let mote = dustMotes[i]
            mote.life -= dt

            let dx = playerPos.x - mote.pos.x
            let dy = playerPos.y - mote.pos.y
            let dist = max(0.001, hypot(dx, dy))

            if dist < magnetRadius && isAlive {
                let pull: CGFloat = perkLevel(.magnetSurge) > 0 ? 640 : 480
                mote.vel.x += (dx / dist * pull - mote.vel.x) * min(1, dt * 8.0)
                mote.vel.y += (dy / dist * pull - mote.vel.y) * min(1, dt * 8.0)
            } else {
                let damp = exp(-3.5 * dt)
                mote.vel.x *= damp
                mote.vel.y *= damp
            }

            mote.pos.x = min(max(mote.pos.x + mote.vel.x * dt, bounds.minX), bounds.maxX)
            mote.pos.y = min(max(mote.pos.y + mote.vel.y * dt, bounds.minY), bounds.maxY)
            mote.node.position = mote.pos
            mote.node.zRotation += dt * 3.0

            if dist < playerRadius + 16 && isAlive {
                runDust += mote.value
                score += 15
                mote.node.removeFromParent()
                dustMotes.remove(at: i)
                Task { @MainActor in
                    SoundEngine.shared.playDust()
                }
            } else if mote.life <= 0 {
                mote.node.removeFromParent()
                dustMotes.remove(at: i)
            }
        }
    }

    // MARK: - Wave Progression & Perks

    private func checkWaveProgression(dt: CGFloat) {
        guard isAlive else { return }

        if !waveClearPending {
            if enemies.isEmpty {
                waveClearPending = true
                waveDelayTimer = 0.95
                clearEnemyProjectiles()
                // Vacuum remaining stardust immediately for satisfaction
                for mote in dustMotes {
                    runDust += mote.value
                    mote.node.removeFromParent()
                }
                dustMotes.removeAll()

                Task { @MainActor in
                    HapticManager.shared.waveClear()
                    SoundEngine.shared.playWaveClear()
                }
                syncHUD(force: true)
            }
            return
        }

        waveDelayTimer -= dt
        guard waveDelayTimer <= 0, !waveTransitionTriggered else { return }
        waveTransitionTriggered = true

        let wasBoss = (wave % 5 == 0)
        let shouldDraftPerk = wasBoss || (wave % 2 == 0)
        let choices = GameContent.pickPerkChoices(currentPerks: perks, count: 3, isBossReward: wasBoss)

        if shouldDraftPerk && !choices.isEmpty {
            isSimPaused = true
            isAiming = false
            hideAimVisuals()
            let kicker = wasBoss ? "БОСС ПОВЕРЖЕН • РЕДКАЯ НАГРАДА" : "ВОЛНА \(wave) ПРОЙДЕНА"
            Task { @MainActor [weak self] in
                self?.gameState?.presentPerkDraft(choices: choices, kicker: kicker)
            }
        } else {
            Task { @MainActor [weak self] in
                guard let self = self, self.isAlive else { return }
                self.startWave(self.wave + 1)
            }
        }
    }

    // MARK: - HUD Sync

    private func syncHUD(force: Bool) {
        let snapScore = score
        let snapWave = wave
        let snapCombo = combo
        let snapHP = hp
        let snapMaxHP = maxHP
        let snapDash = dashCharge
        let snapMaxDash = maxDashCharges
        let snapDust = runDust
        let snapPerks = perks

        Task { @MainActor [weak self] in
            guard let state = self?.gameState else { return }
            if state.score != snapScore { state.score = snapScore }
            if state.wave != snapWave { state.wave = snapWave }
            if state.combo != snapCombo {
                state.combo = snapCombo
                if snapCombo >= 2 { state.comboPulseID += 1 }
            }
            if state.hp != snapHP { state.hp = snapHP }
            if state.maxHP != snapMaxHP { state.maxHP = snapMaxHP }
            if abs(state.dashCharge - snapDash) > 0.01 || force {
                state.dashCharge = snapDash
            }
            if state.maxDashCharges != snapMaxDash { state.maxDashCharges = snapMaxDash }
            if state.runDust != snapDust { state.runDust = snapDust }
            if force {
                state.activePerks = snapPerks
            }
        }
    }

    // MARK: - VFX Helpers

    private func addShake(_ amount: CGFloat) {
        shakeStrength = min(16.0, max(shakeStrength, amount))
    }

    private func spawnBurst(at pos: CGPoint, color: UIColor, count: Int, speedRange: ClosedRange<CGFloat>) {
        for _ in 0..<count {
            let p = SKSpriteNode(texture: starTexture)
            let dim = CGFloat.random(in: 5...12)
            p.size = CGSize(width: dim, height: dim)
            p.color = color
            p.colorBlendFactor = 1.0
            p.blendMode = .add
            p.position = pos
            fxFrontLayer.addChild(p)

            let a = CGFloat.random(in: 0...(CGFloat.pi * 2))
            let dist = CGFloat.random(in: speedRange) * CGFloat.random(in: 0.22...0.45)
            let dur = TimeInterval(CGFloat.random(in: 0.22...0.44))
            let move = SKAction.moveBy(x: cos(a) * dist, y: sin(a) * dist, duration: dur)
            move.timingMode = .easeOut
            let fade = SKAction.fadeOut(withDuration: dur)
            let shrink = SKAction.scale(to: 0.15, duration: dur)
            p.run(SKAction.sequence([SKAction.group([move, fade, shrink]), SKAction.removeFromParent()]))
        }
    }

    private func spawnRing(at pos: CGPoint, color: UIColor, startR: CGFloat, endR: CGFloat, duration: TimeInterval, lineWidth: CGFloat = 2.6) {
        let ring = SKShapeNode(circleOfRadius: startR)
        ring.position = pos
        ring.fillColor = .clear
        ring.strokeColor = color
        ring.lineWidth = lineWidth
        ring.blendMode = .add
        fxFrontLayer.addChild(ring)

        let scaleFactor = endR / max(1, startR)
        let expand = SKAction.scale(to: scaleFactor, duration: duration)
        expand.timingMode = .easeOut
        let fade = SKAction.fadeOut(withDuration: duration)
        ring.run(SKAction.sequence([SKAction.group([expand, fade]), SKAction.removeFromParent()]))
    }

    private func spawnLightningArc(from a: CGPoint, to b: CGPoint) {
        let path = CGMutablePath()
        path.move(to: a)
        let steps = 5
        for i in 1..<steps {
            let t = CGFloat(i) / CGFloat(steps)
            let mx = a.x + (b.x - a.x) * t + CGFloat.random(in: -14...14)
            let my = a.y + (b.y - a.y) * t + CGFloat.random(in: -14...14)
            path.addLine(to: CGPoint(x: mx, y: my))
        }
        path.addLine(to: b)

        let bolt = SKShapeNode(path: path)
        bolt.strokeColor = UIColor(hex: 0x7DF9FF)
        bolt.lineWidth = 3.0
        bolt.glowWidth = 5.0
        bolt.blendMode = .add
        fxFrontLayer.addChild(bolt)

        bolt.run(SKAction.sequence([SKAction.fadeOut(withDuration: 0.18), SKAction.removeFromParent()]))
    }

    private func spawnFloatingText(_ text: String, at pos: CGPoint, color: UIColor, size: CGFloat) {
        let lbl = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        lbl.text = text
        lbl.fontSize = size
        lbl.fontColor = color
        lbl.position = CGPoint(x: pos.x, y: pos.y + 12)
        lbl.zPosition = 40
        fxFrontLayer.addChild(lbl)

        let rise = SKAction.moveBy(x: 0, y: 34, duration: 0.62)
        rise.timingMode = .easeOut
        let fade = SKAction.sequence([SKAction.wait(forDuration: 0.28), SKAction.fadeOut(withDuration: 0.34)])
        lbl.run(SKAction.sequence([SKAction.group([rise, fade]), SKAction.removeFromParent()]))
    }

    private func drawRayLine(_ node: SKShapeNode, from origin: CGPoint, angle: CGFloat, length: CGFloat) {
        let path = CGMutablePath()
        path.move(to: origin)
        path.addLine(to: CGPoint(x: origin.x + cos(angle) * length, y: origin.y + sin(angle) * length))
        node.path = path
    }

    private func pointToRayDistance(point: CGPoint, origin: CGPoint, angle: CGFloat) -> CGFloat {
        let dx = cos(angle)
        let dy = sin(angle)
        let px = point.x - origin.x
        let py = point.y - origin.y
        let proj = px * dx + py * dy
        guard proj >= 0 else { return .greatestFiniteMagnitude }
        return abs(px * dy - py * dx)
    }

    private func clearAllEntities() {
        for e in enemies {
            e.laserLine?.removeFromParent()
            for l in e.bossLaserNodes { l.removeFromParent() }
            e.rootNode.removeFromParent()
        }
        enemies.removeAll()

        for p in projectiles { p.node.removeFromParent() }
        projectiles.removeAll()

        for d in dustMotes { d.node.removeFromParent() }
        dustMotes.removeAll()

        for b in bladeEmbers { b.node.removeFromParent() }
        bladeEmbers.removeAll()
    }

    // MARK: - Colors & Geometry Builders

    private func defaultEnemyStroke(_ kind: EnemyKind) -> UIColor {
        switch kind {
        case .shard:     return UIColor(hex: 0xFF4D6D)
        case .miniShard: return UIColor(hex: 0xD946EF)
        case .spinner:   return UIColor(hex: 0xFFAE2B)
        case .aegis:     return UIColor(hex: 0x3B8BFF)
        case .sniper:    return UIColor(hex: 0xFF3BA7)
        case .novaBomb:  return UIColor(hex: 0xFFD24D)
        case .splitter:  return UIColor(hex: 0xA855F7)
        case .boss:      return UIColor(hex: 0xFF3B7F)
        }
    }

    private func defaultEnemyFill(_ kind: EnemyKind) -> UIColor {
        switch kind {
        case .novaBomb: return UIColor(hex: 0xFF6B35, alpha: 0.34)
        case .boss:     return UIColor(hex: 0x5B1038, alpha: 0.55)
        default:        return defaultEnemyStroke(kind).withAlphaComponent(0.24)
        }
    }

    private static func normalizeAngle(_ a: CGFloat) -> CGFloat {
        var r = a
        while r > CGFloat.pi { r -= CGFloat.pi * 2 }
        while r < -CGFloat.pi { r += CGFloat.pi * 2 }
        return r
    }

    private static func makeDiamondPath(rx: CGFloat, ry: CGFloat) -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0, y: ry))
        p.addLine(to: CGPoint(x: rx, y: 0))
        p.addLine(to: CGPoint(x: 0, y: -ry))
        p.addLine(to: CGPoint(x: -rx, y: 0))
        p.closeSubpath()
        return p
    }

    private static func makeTrianglePath(radius: CGFloat) -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0, y: radius * 1.15))
        p.addLine(to: CGPoint(x: radius * 0.92, y: -radius * 0.85))
        p.addLine(to: CGPoint(x: -radius * 0.92, y: -radius * 0.85))
        p.closeSubpath()
        return p
    }

    private static func makePolygonPath(sides: Int, radius: CGFloat) -> CGPath {
        let p = CGMutablePath()
        for i in 0..<sides {
            let a = (CGFloat(i) / CGFloat(sides)) * CGFloat.pi * 2.0
            let pt = CGPoint(x: cos(a) * radius, y: sin(a) * radius)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }

    private static func makeStarPath(points: Int, outerR: CGFloat, innerR: CGFloat) -> CGPath {
        let p = CGMutablePath()
        let total = points * 2
        for i in 0..<total {
            let r = (i % 2 == 0) ? outerR : innerR
            let a = (CGFloat(i) / CGFloat(total)) * CGFloat.pi * 2.0
            let pt = CGPoint(x: cos(a) * r, y: sin(a) * r)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }

    private static func makeCometPath(radius: CGFloat) -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: radius * 1.35, y: 0))
        p.addQuadCurve(to: CGPoint(x: -radius * 1.1, y: radius * 0.72), control: CGPoint(x: 0, y: radius * 1.05))
        p.addLine(to: CGPoint(x: -radius * 0.62, y: 0))
        p.addLine(to: CGPoint(x: -radius * 1.1, y: -radius * 0.72))
        p.addQuadCurve(to: CGPoint(x: radius * 1.35, y: 0), control: CGPoint(x: 0, y: -radius * 1.05))
        p.closeSubpath()
        return p
    }

    private static func makeRadialGlowTexture() -> SKTexture {
        let dim: CGFloat = 128
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: dim, height: dim))
        let img = renderer.image { ctx in
            let cg = ctx.cgContext
            let colors = [
                UIColor.white.withAlphaComponent(1.0).cgColor,
                UIColor.white.withAlphaComponent(0.42).cgColor,
                UIColor.white.withAlphaComponent(0.0).cgColor
            ] as CFArray
            let locs: [CGFloat] = [0.0, 0.36, 1.0]
            if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: locs) {
                let c = CGPoint(x: dim * 0.5, y: dim * 0.5)
                cg.drawRadialGradient(grad, startCenter: c, startRadius: 0, endCenter: c, endRadius: dim * 0.5, options: [])
            }
        }
        return SKTexture(image: img)
    }

    private static func makeSparkTexture() -> SKTexture {
        let dim: CGFloat = 64
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: dim, height: dim))
        let img = renderer.image { ctx in
            let cg = ctx.cgContext
            let c = dim * 0.5
            cg.setFillColor(UIColor.white.cgColor)
            let p = CGMutablePath()
            p.move(to: CGPoint(x: c, y: 2))
            p.addQuadCurve(to: CGPoint(x: dim - 2, y: c), control: CGPoint(x: c, y: c))
            p.addQuadCurve(to: CGPoint(x: c, y: dim - 2), control: CGPoint(x: c, y: c))
            p.addQuadCurve(to: CGPoint(x: 2, y: c), control: CGPoint(x: c, y: c))
            p.addQuadCurve(to: CGPoint(x: c, y: 2), control: CGPoint(x: c, y: c))
            p.closeSubpath()
            cg.addPath(p)
            cg.fillPath()
        }
        return SKTexture(image: img)
    }
}
