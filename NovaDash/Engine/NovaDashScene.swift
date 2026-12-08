import SpriteKit
import UIKit

// MARK: - Internal Entity & Pooled VFX Models

private final class EnemyEntity {
    let id = UUID()
    let kind: EnemyKind
    let rootNode: SKNode
    let bodySprite: SKSpriteNode
    let glowSprite: SKSpriteNode
    var innerSprite: SKSpriteNode?
    var shieldSprite: SKSpriteNode?
    var laserSprite: SKSpriteNode?
    var spawnRing: SKSpriteNode?

    var pos: CGPoint
    var vel: CGPoint = .zero
    var radius: CGFloat
    var hp: CGFloat
    var maxHP: CGFloat
    var angle: CGFloat = 0
    var shieldAngle: CGFloat = 0
    var spawnTimer: CGFloat = 0.72
    var hitFlash: CGFloat = 0
    var isDead: Bool = false

    // AI timers
    var attackTimer: CGFloat = 1.6
    var aimAngle: CGFloat = 0
    var sniperState: Int = 0 // 0=idle, 1=tracking, 2=locked, 3=firing
    var bossTier: Int = 1
    var bossPhase: Int = 0
    var bossPhaseTimer: CGFloat = 3.2
    var bossCrossAngle: CGFloat = 0
    var bossLaserSprites: [SKSpriteNode] = []

    init(
        kind: EnemyKind,
        pos: CGPoint,
        radius: CGFloat,
        hp: CGFloat,
        rootNode: SKNode,
        bodySprite: SKSpriteNode,
        glowSprite: SKSpriteNode
    ) {
        self.kind = kind
        self.pos = pos
        self.radius = radius
        self.hp = hp
        self.maxHP = hp
        self.rootNode = rootNode
        self.bodySprite = bodySprite
        self.glowSprite = glowSprite
    }
}

private final class ProjectileEntity {
    let node: SKSpriteNode
    var pos: CGPoint
    var vel: CGPoint
    var radius: CGFloat
    var life: CGFloat
    let isPlayerSpark: Bool
    var damage: CGFloat

    init(node: SKSpriteNode, pos: CGPoint, vel: CGPoint, radius: CGFloat, life: CGFloat, isPlayerSpark: Bool, damage: CGFloat = 1) {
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
    var value: Int
    var life: CGFloat = 12.0

    init(node: SKSpriteNode, pos: CGPoint, vel: CGPoint, value: Int) {
        self.node = node
        self.pos = pos
        self.vel = vel
        self.value = value
    }
}

private final class BladeEmberEntity {
    let node: SKSpriteNode
    var pos: CGPoint
    let radius: CGFloat
    var life: CGFloat
    let maxLife: CGFloat
    let damage: CGFloat
    var hitEnemyIDs: Set<UUID> = []

    init(node: SKSpriteNode, pos: CGPoint, radius: CGFloat, life: CGFloat, damage: CGFloat) {
        self.node = node
        self.pos = pos
        self.radius = radius
        self.life = life
        self.maxLife = life
        self.damage = damage
    }
}

private struct PooledParticle {
    let node: SKSpriteNode
    var active: Bool = false
    var pos: CGPoint = .zero
    var vx: CGFloat = 0
    var vy: CGFloat = 0
    var life: CGFloat = 0
    var maxLife: CGFloat = 0.3
    var baseSize: CGFloat = 8
}

private struct PooledRing {
    let node: SKSpriteNode
    var active: Bool = false
    var life: CGFloat = 0
    var maxLife: CGFloat = 0.25
    var startSize: CGFloat = 24
    var endSize: CGFloat = 100
}

private struct PooledBolt {
    let node: SKSpriteNode
    var active: Bool = false
    var life: CGFloat = 0
    var maxLife: CGFloat = 0.16
}

private struct PooledLabel {
    let node: SKLabelNode
    var active: Bool = false
    var life: CGFloat = 0
    var maxLife: CGFloat = 0.58
    var startY: CGFloat = 0
}

private struct StarSpec {
    let node: SKSpriteNode
    let speed: CGFloat
    let phase: CGFloat
    let baseAlpha: CGFloat
}

// MARK: - High-Performance Pooled Metal SpriteKit Engine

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

    // Pre-baked Procedural Textures (Single-pass GPU batching, zero runtime shape rasterization!)
    private var glowTexture: SKTexture!
    private var starTexture: SKTexture!
    private var ringTexture: SKTexture!
    private var beamTexture: SKTexture!
    private var orbTexture: SKTexture!
    private var shieldArcTexture: SKTexture!
    private var bossInnerTexture: SKTexture!
    private var enemyTextures: [EnemyKind: SKTexture] = [:]

    // Background & Arena
    private var stars: [StarSpec] = []
    private let nebulaGlow = SKSpriteNode()
    private let arenaBorder = SKShapeNode()
    private let slowMoOverlay = SKSpriteNode()

    // Zero-Allocation VFX Pools
    private var particlePool: [PooledParticle] = []
    private var particleCursor: Int = 0
    private var ringPool: [PooledRing] = []
    private var ringCursor: Int = 0
    private var boltPool: [PooledBolt] = []
    private var boltCursor: Int = 0
    private var labelPool: [PooledLabel] = []
    private var labelCursor: Int = 0
    private var lastScorePopupTime: CGFloat = -1

    // Player Nodes & State
    private let playerRoot = SKNode()
    private let playerGlow = SKSpriteNode()
    private let playerAura = SKShapeNode()
    private let playerBody = SKShapeNode()
    private let playerRing = SKShapeNode()
    private var slowMoDots: [SKSpriteNode] = []
    private var trailSprites: [SKSpriteNode] = []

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

    // Aiming & Bullet-Time (all pooled SKSpriteNode!)
    private var isAiming: Bool = false
    private var aimTouchStart: CGPoint = .zero
    private var aimTouchCurrent: CGPoint = .zero
    private var slowMoStamina: CGFloat = 1.0
    private var worldTimeScale: CGFloat = 1.0
    private let aimAnchorSprite = SKSpriteNode()
    private let aimTetherSprite = SKSpriteNode()
    private var aimDotPool: [SKSpriteNode] = []
    private var aimBounceMarkers: [SKSpriteNode] = []

    // Tutorial hint
    private let tutorialNode = SKNode()
    private var tutorialPhase: CGFloat = 0

    // Simulation, Campaign Location & Autosave State
    private var isTitleMode: Bool = true
    private var isSimPaused: Bool = false
    private var isAlive: Bool = false
    private var lastUpdateTime: TimeInterval = 0
    private var elapsedRealTime: CGFloat = 0
    private var hitStopTimer: CGFloat = 0
    private var shakeStrength: CGFloat = 0

    private var currentLocation: LocationDefinition = GameContent.locations[0]
    private var stage: Int = 1
    private var score: Int = 0
    private var bankedScore: Int = 0
    private var runDust: Int = 0
    private var bankedDust: Int = 0
    private var kills: Int = 0
    private var bankedKills: Int = 0
    private var combo: Int = 0
    private var maxCombo: Int = 0
    private var comboTimer: CGFloat = 0
    private var hp: Int = 4
    private var maxHP: Int = 4
    private var vampiricUsedThisStage: Bool = false
    private var stageClearPending: Bool = false
    private var stageTransitionTriggered: Bool = false
    private var stageDelayTimer: CGFloat = 0
    private var perks: [PerkID: Int] = [:]
    private var permUpgrades: [UpgradeID: Int] = [:]

    // Dynamic Entities
    private var enemies: [EnemyEntity] = []
    private var projectiles: [ProjectileEntity] = []
    private var dustMotes: [DustEntity] = []
    private var bladeEmbers: [BladeEmberEntity] = []

    // Throttled HUD & Autosave timers
    private var hudSyncAccumulator: CGFloat = 0
    private var autosaveAccumulator: CGFloat = 0

    // Constants
    private let dashKillSpeed: CGFloat = 330
    private let maxPullDistance: CGFloat = 155
    private let minCancelDistance: CGFloat = 18
    private let maxActiveDustMotes: Int = 24
    private let maxActiveEmbers: Int = 16

    private var arenaRect: CGRect {
        let side: CGFloat = 14
        let top = max(112, topSafeInset)
        let bottom = max(24, bottomSafeInset)
        let w = max(220, size.width - side * 2)
        let h = max(320, size.height - top - bottom)
        return CGRect(x: side, y: bottom, width: w, height: h)
    }

    // MARK: - Scene Lifecycle

    override func didMove(to view: SKView) {
        backgroundColor = UIColor(hex: 0x050712)
        scaleMode = .resizeFill
        anchorPoint = .zero

        if glowTexture == nil {
            buildAllTextures()
            setupLayers()
            setupBackground()
            setupVFXPools()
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

    private func buildAllTextures() {
        glowTexture = Self.makeRadialGlowTexture()
        starTexture = Self.makeSparkTexture()
        ringTexture = Self.makeRingTexture()
        beamTexture = Self.makeBeamTexture()
        orbTexture = Self.makeOrbTexture()
        shieldArcTexture = Self.makeShieldArcTexture()
        bossInnerTexture = Self.makeStarSpriteTexture(
            points: 6, outerR: 31, innerR: 20, stroke: UIColor(hex: 0xFFBE2E), fill: .clear, lineWidth: 2.6, canvasDim: 76
        )

        enemyTextures[.shard] = Self.makePolygonSpriteTexture(
            path: Self.makeDiamondPath(rx: 13, ry: 18),
            stroke: UIColor(hex: 0xFF4D6D),
            fill: UIColor(hex: 0xFF4D6D, alpha: 0.28),
            coreRadius: 4.5,
            coreColor: UIColor.white.withAlphaComponent(0.9),
            lineWidth: 2.5,
            canvasDim: 48
        )
        enemyTextures[.miniShard] = Self.makePolygonSpriteTexture(
            path: Self.makeDiamondPath(rx: 9, ry: 13),
            stroke: UIColor(hex: 0xD946EF),
            fill: UIColor(hex: 0xD946EF, alpha: 0.30),
            coreRadius: 3.5,
            coreColor: UIColor.white.withAlphaComponent(0.9),
            lineWidth: 2.2,
            canvasDim: 36
        )
        enemyTextures[.spinner] = Self.makePolygonSpriteTexture(
            path: Self.makePolygonPath(sides: 6, radius: 18),
            stroke: UIColor(hex: 0xFFAE2B),
            fill: UIColor(hex: 0xFFAE2B, alpha: 0.25),
            coreRadius: 5.0,
            coreColor: UIColor.white.withAlphaComponent(0.9),
            lineWidth: 2.5,
            canvasDim: 48
        )
        enemyTextures[.aegis] = Self.makePolygonSpriteTexture(
            path: Self.makePolygonPath(sides: 8, radius: 18),
            stroke: UIColor(hex: 0x3B8BFF),
            fill: UIColor(hex: 0x3B8BFF, alpha: 0.26),
            coreRadius: 4.5,
            coreColor: UIColor.white.withAlphaComponent(0.9),
            lineWidth: 2.5,
            canvasDim: 48
        )
        enemyTextures[.sniper] = Self.makePolygonSpriteTexture(
            path: Self.makeTrianglePath(radius: 19),
            stroke: UIColor(hex: 0xFF3BA7),
            fill: UIColor(hex: 0xFF3BA7, alpha: 0.26),
            coreRadius: 4.5,
            coreColor: UIColor.white.withAlphaComponent(0.9),
            lineWidth: 2.5,
            canvasDim: 52
        )
        enemyTextures[.novaBomb] = Self.makePolygonSpriteTexture(
            path: Self.makeStarPath(points: 8, outerR: 20, innerR: 11),
            stroke: UIColor(hex: 0xFFD24D),
            fill: UIColor(hex: 0xFF6B35, alpha: 0.38),
            coreRadius: 5.5,
            coreColor: UIColor(hex: 0xFFF3B0),
            lineWidth: 2.5,
            canvasDim: 52
        )
        enemyTextures[.splitter] = Self.makePolygonSpriteTexture(
            path: Self.makePolygonPath(sides: 4, radius: 19),
            stroke: UIColor(hex: 0xA855F7),
            fill: UIColor(hex: 0xA855F7, alpha: 0.28),
            coreRadius: 4.5,
            coreColor: UIColor.white.withAlphaComponent(0.9),
            lineWidth: 2.5,
            canvasDim: 50
        )
        enemyTextures[.boss] = Self.makePolygonSpriteTexture(
            path: Self.makePolygonPath(sides: 8, radius: 44),
            stroke: UIColor(hex: 0xFF3B7F),
            fill: UIColor(hex: 0x5B1038, alpha: 0.58),
            coreRadius: 15.0,
            coreColor: UIColor.white.withAlphaComponent(0.92),
            lineWidth: 3.6,
            canvasDim: 108
        )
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
        nebulaGlow.alpha = 0.26
        nebulaGlow.size = CGSize(width: 340, height: 340)
        bgLayer.addChild(nebulaGlow)

        for _ in 0..<36 {
            let s = SKSpriteNode(texture: starTexture)
            let dim = CGFloat.random(in: 2.2...5.4)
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
            let baseA = CGFloat.random(in: 0.20...0.60)
            s.alpha = baseA
            bgLayer.addChild(s)
            stars.append(StarSpec(
                node: s,
                speed: CGFloat.random(in: 6...22),
                phase: CGFloat.random(in: 0...(CGFloat.pi * 2)),
                baseAlpha: baseA
            ))
        }

        arenaBorder.fillColor = .clear
        arenaBorder.lineWidth = 1.5
        arenaBorder.strokeColor = UIColor(hex: 0x38BDF8, alpha: 0.28)
        arenaLayer.addChild(arenaBorder)

        slowMoOverlay.texture = glowTexture
        slowMoOverlay.blendMode = .add
        slowMoOverlay.color = UIColor(hex: 0x00F0FF)
        slowMoOverlay.colorBlendFactor = 1.0
        slowMoOverlay.alpha = 0
        slowMoOverlay.size = CGSize(width: 320, height: 320)
        arenaLayer.addChild(slowMoOverlay)
    }

    private func setupVFXPools() {
        // 72 Zero-allocation pooled particles
        for _ in 0..<72 {
            let s = SKSpriteNode(texture: starTexture)
            s.blendMode = .add
            s.colorBlendFactor = 1.0
            s.isHidden = true
            fxFrontLayer.addChild(s)
            particlePool.append(PooledParticle(node: s))
        }

        // 10 Zero-allocation pooled rings
        for _ in 0..<10 {
            let r = SKSpriteNode(texture: ringTexture)
            r.blendMode = .add
            r.colorBlendFactor = 1.0
            r.isHidden = true
            fxFrontLayer.addChild(r)
            ringPool.append(PooledRing(node: r))
        }

        // 20 Zero-allocation pooled lightning segments
        for _ in 0..<20 {
            let b = SKSpriteNode(texture: beamTexture)
            b.anchorPoint = CGPoint(x: 0, y: 0.5)
            b.blendMode = .add
            b.color = UIColor(hex: 0x7DF9FF)
            b.colorBlendFactor = 1.0
            b.isHidden = true
            fxFrontLayer.addChild(b)
            boltPool.append(PooledBolt(node: b))
        }

        // 10 Zero-allocation pooled floating text labels (prevents CoreText stalls!)
        for _ in 0..<10 {
            let l = SKLabelNode(fontNamed: "AvenirNext-Heavy")
            l.zPosition = 40
            l.isHidden = true
            fxFrontLayer.addChild(l)
            labelPool.append(PooledLabel(node: l))
        }
    }

    private func setupPlayerVisuals() {
        for _ in 0..<16 {
            let dot = SKSpriteNode(texture: glowTexture)
            dot.blendMode = .add
            dot.colorBlendFactor = 1.0
            dot.isHidden = true
            fxBackLayer.addChild(dot)
            trailSprites.append(dot)
        }

        playerGlow.texture = glowTexture
        playerGlow.size = CGSize(width: 66, height: 66)
        playerGlow.blendMode = .add
        playerGlow.colorBlendFactor = 1.0
        playerGlow.alpha = 0.72
        playerRoot.addChild(playerGlow)

        playerAura.path = Self.makeCometPath(radius: 25)
        playerAura.blendMode = .add
        playerAura.lineWidth = 2.2
        playerAura.alpha = 0
        playerRoot.addChild(playerAura)

        playerRing.path = Self.makePolygonPath(sides: 4, radius: 19)
        playerRing.fillColor = .clear
        playerRing.lineWidth = 1.6
        playerRing.alpha = 0.65
        playerRoot.addChild(playerRing)

        playerBody.path = CGPath(ellipseIn: CGRect(x: -11, y: -11, width: 22, height: 22), transform: nil)
        playerBody.lineWidth = 2.5
        playerRoot.addChild(playerBody)

        for i in 0..<16 {
            let angle = CGFloat.pi * 0.5 - (CGFloat(i) / 16.0) * CGFloat.pi * 2.0
            let d = SKSpriteNode(texture: starTexture)
            d.size = CGSize(width: 6.0, height: 6.0)
            d.position = CGPoint(x: cos(angle) * 29, y: sin(angle) * 29)
            d.blendMode = .add
            d.colorBlendFactor = 1.0
            d.alpha = 0
            playerRoot.addChild(d)
            slowMoDots.append(d)
        }

        playerRoot.zPosition = 28
        entityLayer.addChild(playerRoot)
    }

    private func setupAimVisuals() {
        aimAnchorSprite.texture = ringTexture
        aimAnchorSprite.size = CGSize(width: 50, height: 50)
        aimAnchorSprite.color = UIColor(hex: 0x00F0FF)
        aimAnchorSprite.colorBlendFactor = 1.0
        aimAnchorSprite.blendMode = .add
        aimAnchorSprite.alpha = 0.55
        aimAnchorSprite.isHidden = true
        aimLayer.addChild(aimAnchorSprite)

        aimTetherSprite.texture = beamTexture
        aimTetherSprite.anchorPoint = CGPoint(x: 0, y: 0.5)
        aimTetherSprite.color = .white
        aimTetherSprite.colorBlendFactor = 1.0
        aimTetherSprite.alpha = 0.35
        aimTetherSprite.isHidden = true
        aimLayer.addChild(aimTetherSprite)

        for _ in 0..<26 {
            let dot = SKSpriteNode(texture: glowTexture)
            dot.size = CGSize(width: 12, height: 12)
            dot.color = UIColor(hex: 0x00F0FF)
            dot.colorBlendFactor = 1.0
            dot.blendMode = .add
            dot.isHidden = true
            aimLayer.addChild(dot)
            aimDotPool.append(dot)
        }

        for _ in 0..<2 {
            let marker = SKSpriteNode(texture: ringTexture)
            marker.size = CGSize(width: 24, height: 24)
            marker.color = UIColor(hex: 0xFFBE2E)
            marker.colorBlendFactor = 1.0
            marker.blendMode = .add
            marker.isHidden = true
            aimLayer.addChild(marker)
            aimBounceMarkers.append(marker)
        }
    }

    private func setupTutorialNode() {
        let ring = SKSpriteNode(texture: ringTexture)
        ring.size = CGSize(width: 54, height: 54)
        ring.color = UIColor(hex: 0x00F0FF)
        ring.colorBlendFactor = 1.0
        ring.blendMode = .add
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
        arenaBorder.path = UIBezierPath(roundedRect: rect, cornerRadius: 22).cgPath
        slowMoOverlay.position = CGPoint(x: rect.midX, y: rect.midY)

        for star in stars {
            if star.node.position == .zero {
                star.node.position = CGPoint(
                    x: Self.safeRandom(0, size.width),
                    y: Self.safeRandom(0, size.height)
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

    // MARK: - Permanent Upgrade & Perk Accessors

    private func upgLevel(_ id: UpgradeID) -> Int {
        permUpgrades[id] ?? 0
    }

    private func perkLevel(_ id: PerkID) -> Int {
        perks[id] ?? 0
    }

    private var effectivePlayerHitRadius: CGFloat {
        let upgScale = 1.0 + CGFloat(upgLevel(.plasmaRadius)) * 0.06
        let heavyBonus = CGFloat(perkLevel(.heavyCore)) * 5.0
        return (playerRadius + 10) * upgScale + heavyBonus
    }

    private var canPierceAegisShield: Bool {
        upgLevel(.plasmaRadius) >= 5 || perkLevel(.heavyCore) > 0
    }

    private var baseDashDamage: CGFloat {
        let permBase = 1.0 + CGFloat(upgLevel(.attackPower)) * 0.55
        let heavyMult = 1.0 + CGFloat(perkLevel(.heavyCore)) * 0.35
        return permBase * heavyMult
    }

    private var scoreRewardMultiplier: Double {
        let permMult = 1.0 + Double(upgLevel(.scoreMultiplier)) * 0.18
        let perkMult = perkLevel(.magnetSurge) > 1 ? 1.25 : 1.0
        return currentLocation.rewardMult * permMult * perkMult
    }

    private var isPlayerDashing: Bool {
        hypot(playerVel.x, playerVel.y) >= dashKillSpeed
    }

    // MARK: - Public Control API

    @MainActor
    func applyActiveSkin() {
        activeSkin = SaveStore.shared.activeSkin
        playerGlow.color = activeSkin.primaryUIColor
        playerBody.fillColor = activeSkin.coreUIColor
        playerBody.strokeColor = activeSkin.primaryUIColor
        playerRing.strokeColor = activeSkin.secondaryUIColor
        playerAura.fillColor = activeSkin.primaryUIColor.withAlphaComponent(0.28)
        playerAura.strokeColor = activeSkin.secondaryUIColor
    }

    @MainActor
    private func loadPermanentUpgrades() {
        permUpgrades = SaveStore.shared.upgradeLevels
        let shieldLvl = upgLevel(.shieldArmor)
        maxHP = 4 + (shieldLvl + 1) / 3
        let dashLvl = upgLevel(.dashEnergy)
        maxDashCharges = 3 + (dashLvl >= 6 ? 1 : 0) + (dashLvl >= 12 ? 1 : 0)
    }

    @MainActor
    private func applyLocationTheme(_ loc: LocationDefinition) {
        currentLocation = loc
        nebulaGlow.color = loc.nebulaUIColor
        arenaBorder.strokeColor = loc.borderUIColor
    }

    @MainActor
    func enterTitleMode() {
        clearAllEntities()
        resetVFXPools()
        isTitleMode = true
        isAlive = false
        isSimPaused = false
        isAiming = false
        hideAimVisuals()
        tutorialNode.isHidden = true
        clearTrail()
        hideSlowMoDots()
        slowMoOverlay.alpha = 0
        applyActiveSkin()
        applyLocationTheme(SaveStore.shared.selectedLocation)

        if size.width > 10 {
            playerPos = CGPoint(x: size.width * 0.5, y: size.height * 0.52)
            playerRoot.position = playerPos
        }
        playerRoot.alpha = 1
    }

    @MainActor
    func startNewGame(locationID: Int) {
        clearAllEntities()
        resetVFXPools()
        applyActiveSkin()
        loadPermanentUpgrades()
        applyLocationTheme(GameContent.location(for: locationID))

        isTitleMode = false
        isSimPaused = false
        isAlive = true
        isAiming = false
        hideAimVisuals()
        clearTrail()

        let rect = arenaRect
        playerPos = CGPoint(x: rect.midX, y: rect.minY + rect.height * 0.32)
        playerVel = .zero
        playerRoot.position = playerPos
        playerRoot.alpha = 1

        stage = 1
        score = 0
        bankedScore = 0
        runDust = 0
        bankedDust = 0
        kills = 0
        bankedKills = 0
        combo = 0
        maxCombo = 0
        comboTimer = 0
        hp = maxHP
        dashCharge = CGFloat(maxDashCharges)
        invulnTimer = 0
        slowMoStamina = 1.0
        worldTimeScale = 1.0
        hitStopTimer = 0
        shakeStrength = 0
        perks = [:]
        stageClearPending = false
        stageTransitionTriggered = false
        stageDelayTimer = 0
        vampiricUsedThisStage = false
        autosaveAccumulator = 0

        syncHUD(force: true)
        startStage(1)
    }

    @MainActor
    func resumeFromSnapshot(_ snap: SavedRunSnapshot) {
        clearAllEntities()
        resetVFXPools()
        applyActiveSkin()
        loadPermanentUpgrades()
        applyLocationTheme(GameContent.location(for: snap.locationID))

        isTitleMode = false
        isSimPaused = false
        isAlive = true
        isAiming = false
        hideAimVisuals()
        clearTrail()

        let rect = arenaRect
        playerPos = CGPoint(x: rect.midX, y: rect.minY + rect.height * 0.32)
        playerVel = .zero
        playerRoot.position = playerPos
        playerRoot.alpha = 1

        var restoredPerks: [PerkID: Int] = [:]
        for (raw, lvl) in snap.activePerks {
            if let pid = PerkID(rawValue: raw), lvl > 0 {
                restoredPerks[pid] = lvl
            }
        }
        perks = restoredPerks
        maxHP = max(maxHP, snap.maxHP)
        hp = max(1, min(maxHP, snap.hp))

        score = snap.runScore
        bankedScore = snap.runScore
        runDust = snap.runDust
        bankedDust = snap.runDust
        kills = snap.kills
        bankedKills = snap.kills
        maxCombo = snap.maxCombo
        combo = 0
        comboTimer = 0
        dashCharge = min(CGFloat(maxDashCharges), max(1.0, CGFloat(snap.dashCharge)))
        invulnTimer = 0.8
        slowMoStamina = 1.0
        worldTimeScale = 1.0
        hitStopTimer = 0
        shakeStrength = 0
        stageClearPending = false
        stageTransitionTriggered = false
        stageDelayTimer = 0
        vampiricUsedThisStage = false
        autosaveAccumulator = 0

        syncHUD(force: true)
        startStage(max(1, min(currentLocation.stagesCount, snap.stage)))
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
        startStage(stage + 1)
    }

    @MainActor
    func saveProgressNow() {
        flushLiveBank()
        guard isAlive, !isTitleMode else { return }
        var rawPerks: [String: Int] = [:]
        for (k, v) in perks where v > 0 {
            rawPerks[k.rawValue] = v
        }
        let snap = SavedRunSnapshot(
            locationID: currentLocation.id,
            stage: stage,
            runScore: score,
            runDust: runDust,
            hp: hp,
            maxHP: maxHP,
            kills: kills,
            maxCombo: maxCombo,
            dashCharge: Double(dashCharge),
            activePerks: rawPerks,
            savedAt: Date().timeIntervalSince1970
        )
        SaveStore.shared.saveRunSnapshot(snap)
    }

    @MainActor
    private func flushLiveBank() {
        let dScore = max(0, score - bankedScore)
        let dDust = max(0, runDust - bankedDust)
        let dKills = max(0, kills - bankedKills)
        guard dScore > 0 || dDust > 0 || dKills > 0 || maxCombo > 0 else { return }
        bankedScore = score
        bankedDust = runDust
        bankedKills = kills
        SaveStore.shared.bankIncremental(points: dScore, dust: dDust, kills: dKills, combo: maxCombo)
    }

    // MARK: - Stage Management

    @MainActor
    private func startStage(_ stageNumber: Int) {
        stage = stageNumber
        stageClearPending = false
        stageTransitionTriggered = false
        vampiricUsedThisStage = false
        let spec = GameContent.generateStage(locationID: currentLocation.id, stage: stageNumber)

        if spec.isBoss {
            nebulaGlow.color = UIColor(hex: 0x6B1036)
            SoundEngine.shared.playBossAlert()
            HapticManager.shared.bossAlert()
            gameState?.presentWaveBanner(
                subtitle: "БОСС ЛОКАЦИИ \(currentLocation.id) • ЭТАП \(stageNumber)/\(currentLocation.stagesCount)",
                title: currentLocation.bossName,
                isBoss: true
            )
            gameState?.showBossBar = true
            gameState?.bossName = currentLocation.bossName
            gameState?.bossHPFraction = 1.0
        } else {
            nebulaGlow.color = currentLocation.nebulaUIColor
            gameState?.showBossBar = false
            gameState?.presentWaveBanner(
                subtitle: "\(currentLocation.name.uppercased())",
                title: "ЭТАП \(stageNumber) / \(currentLocation.stagesCount)",
                isBoss: false
            )
        }

        for item in spec.spawns {
            spawnEnemy(kind: item.kind, bossTier: item.bossTier)
        }

        if currentLocation.id == 1 && stageNumber == 1 && !SaveStore.shared.tutorialDone {
            tutorialNode.isHidden = false
            tutorialNode.position = CGPoint(x: playerPos.x, y: playerPos.y - 36)
        }

        saveProgressNow()
        syncHUD(force: true)
    }

    private func pickSafeSpawnPoint(minDistFromPlayer: CGFloat = 120, preferTop: Bool = false) -> CGPoint {
        let rect = arenaRect.insetBy(dx: 34, dy: 38)
        let xLo = min(rect.minX, rect.maxX)
        let xHi = max(rect.minX, rect.maxX)
        let yLo = min(rect.minY, rect.maxY)
        let yHi = max(rect.minY, rect.maxY)
        let topLo = min(rect.midY, max(yLo, yHi - 12))
        let topHi = max(topLo, yHi - 12)

        for _ in 0..<24 {
            let x = Self.safeRandom(xLo, xHi)
            let y = preferTop ? Self.safeRandom(topLo, topHi) : Self.safeRandom(yLo, yHi)
            let candidate = CGPoint(x: x, y: y)
            if hypot(candidate.x - playerPos.x, candidate.y - playerPos.y) >= minDistFromPlayer {
                return candidate
            }
        }
        return CGPoint(x: rect.midX, y: max(yLo, yHi - 40))
    }

    private func spawnEnemy(kind: EnemyKind, at customPos: CGPoint? = nil, bossTier: Int = 1) {
        let pos = customPos ?? pickSafeSpawnPoint(
            minDistFromPlayer: kind == .boss ? 150 : 118,
            preferTop: kind == .boss || stage == 1
        )
        let hpMult = CGFloat(currentLocation.enemyHPMult) * (1.0 + CGFloat(stage - 1) * 0.14)

        let radius: CGFloat
        let hpVal: CGFloat
        let strokeCol = defaultEnemyStroke(kind)

        switch kind {
        case .shard:
            radius = 15
            hpVal = max(1, (1.0 * hpMult).rounded())
        case .miniShard:
            radius = 11
            hpVal = max(1, (0.65 * hpMult).rounded())
        case .spinner:
            radius = 18
            hpVal = max(2, (2.0 * hpMult).rounded())
        case .aegis:
            radius = 19
            hpVal = max(2, (2.2 * hpMult).rounded())
        case .sniper:
            radius = 17
            hpVal = max(2, (1.9 * hpMult).rounded())
        case .novaBomb:
            radius = 19
            hpVal = 1
        case .splitter:
            radius = 18
            hpVal = max(2, (2.1 * hpMult).rounded())
        case .boss:
            radius = 44
            hpVal = max(18, (20.0 * CGFloat(currentLocation.enemyHPMult)).rounded())
        }

        let root = SKNode()
        root.position = pos
        root.zPosition = kind == .boss ? 24 : 22

        // Trimmed additive halo for crisp OLED glow with minimal GPU fill-rate cost
        let glow = SKSpriteNode(texture: glowTexture)
        let glowDim = radius * (kind == .boss ? 2.8 : 2.6)
        glow.size = CGSize(width: glowDim, height: glowDim)
        glow.color = strokeCol
        glow.colorBlendFactor = 1.0
        glow.blendMode = .add
        glow.alpha = 0.42
        root.addChild(glow)

        let tex = enemyTextures[kind] ?? starTexture!
        let body = SKSpriteNode(texture: tex)
        body.color = .white
        body.colorBlendFactor = 0.0
        root.addChild(body)

        let entity = EnemyEntity(
            kind: kind,
            pos: pos,
            radius: radius,
            hp: hpVal,
            rootNode: root,
            bodySprite: body,
            glowSprite: glow
        )
        entity.bossTier = bossTier
        entity.shieldAngle = Self.safeRandom(0, CGFloat.pi * 2)
        entity.attackTimer = Self.safeRandom(1.1, 2.2)

        if kind == .boss {
            let inner = SKSpriteNode(texture: bossInnerTexture)
            root.addChild(inner)
            entity.innerSprite = inner
        }

        if kind == .miniShard {
            entity.spawnTimer = 0.0
        } else {
            let ring = SKSpriteNode(texture: ringTexture)
            ring.size = CGSize(width: radius * 3.4, height: radius * 3.4)
            ring.color = strokeCol
            ring.colorBlendFactor = 1.0
            ring.blendMode = .add
            ring.alpha = 0.78
            root.addChild(ring)
            entity.spawnRing = ring
            body.alpha = 0.15
            glow.alpha = 0.12
        }

        if kind == .aegis {
            let shield = SKSpriteNode(texture: shieldArcTexture)
            shield.zRotation = entity.shieldAngle
            root.addChild(shield)
            entity.shieldSprite = shield
        }

        if kind == .sniper {
            let beam = SKSpriteNode(texture: beamTexture)
            beam.anchorPoint = CGPoint(x: 0, y: 0.5)
            beam.size = CGSize(width: 900, height: 2.0)
            beam.color = UIColor(hex: 0xFF3BA7)
            beam.colorBlendFactor = 1.0
            beam.blendMode = .add
            beam.zPosition = 18
            beam.isHidden = true
            fxFrontLayer.addChild(beam)
            entity.laserSprite = beam
        }

        if kind == .boss {
            for _ in 0..<4 {
                let beam = SKSpriteNode(texture: beamTexture)
                beam.anchorPoint = CGPoint(x: 0, y: 0.5)
                beam.size = CGSize(width: 900, height: 2.5)
                beam.color = UIColor(hex: 0xFF4D6D)
                beam.colorBlendFactor = 1.0
                beam.blendMode = .add
                beam.zPosition = 18
                beam.isHidden = true
                fxFrontLayer.addChild(beam)
                entity.bossLaserSprites.append(beam)
            }
        }

        entityLayer.addChild(root)
        enemies.append(entity)
    }

    // MARK: - Touch Controls

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard !isTitleMode, !isSimPaused, isAlive, let touch = touches.first else { return }
        guard dashCharge >= 1.0 else { return }

        let loc = touch.location(in: self)
        isAiming = true
        aimTouchStart = loc
        aimTouchCurrent = loc

        HapticManager.shared.aimStart()
        SoundEngine.shared.playSlowMoEnter()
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
            SaveStore.shared.tutorialDone = true
        }

        spawnBurst(at: playerPos, color: activeSkin.primaryUIColor, count: 8, speedRange: 90...250)
        spawnRing(at: playerPos, color: activeSkin.secondaryUIColor, startR: 12, endR: 52, duration: 0.22)
        addShake(5.0)

        let sparksLvl = perkLevel(.homingSparks)
        if sparksLvl > 0 {
            let sparkCount = 1 + sparksLvl
            let baseAngle = atan2(aim.dir.dy, aim.dir.dx)
            for i in 0..<sparkCount {
                let offset = (CGFloat(i) - CGFloat(sparkCount - 1) * 0.5) * 0.45
                spawnPlayerSpark(angle: baseAngle + offset)
            }
        }

        HapticManager.shared.dashLaunch(power: aim.pullRatio)
        SoundEngine.shared.playDash()
        syncHUD(force: true)
    }

    private func hideAimVisuals() {
        aimAnchorSprite.isHidden = true
        aimTetherSprite.isHidden = true
        for dot in aimDotPool { dot.isHidden = true }
        for marker in aimBounceMarkers { marker.isHidden = true }
    }

    private func updateAimVisuals() {
        let aim = computeAimVector()
        let inCancel = aim.rawDist < minCancelDistance

        aimAnchorSprite.isHidden = false
        aimAnchorSprite.position = aimTouchStart
        aimAnchorSprite.color = inCancel ? .white : activeSkin.primaryUIColor
        aimAnchorSprite.alpha = inCancel ? 0.25 : 0.65

        if inCancel {
            aimTetherSprite.isHidden = true
        } else {
            let tdx = aimTouchCurrent.x - aimTouchStart.x
            let tdy = aimTouchCurrent.y - aimTouchStart.y
            let tLen = hypot(tdx, tdy)
            aimTetherSprite.position = aimTouchStart
            aimTetherSprite.zRotation = atan2(tdy, tdx)
            aimTetherSprite.size = CGSize(width: tLen, height: 2.4)
            aimTetherSprite.isHidden = false
        }

        for dot in aimDotPool { dot.isHidden = true }
        for marker in aimBounceMarkers { marker.isHidden = true }
        guard !inCancel else { return }

        let hasTwoBounces = perkLevel(.chronoFocus) > 0 || upgLevel(.chronoCore) >= 3
        let maxBounces = hasTwoBounces ? 2 : 1
        let chronoExtra = CGFloat(perkLevel(.chronoFocus)) * 90 + CGFloat(upgLevel(.chronoCore)) * 18
        let maxLength: CGFloat = (260 + aim.pullRatio * 220) + chronoExtra
        let stepSpacing: CGFloat = 21

        let bounds = arenaRect.insetBy(dx: playerRadius, dy: playerRadius)
        var cur = playerPos
        var vx = aim.dir.dx
        var vy = aim.dir.dy
        var remaining = maxLength
        var bouncesUsed = 0
        var dotIndex = 0
        var distAccum: CGFloat = stepSpacing * 0.7

        var guardSteps = 0
        while remaining > 2 && dotIndex < aimDotPool.count && guardSteps < 8 {
            guardSteps += 1
            var tMin = remaining
            var hitX = false
            var hitY = false

            if vx > 0.0001 {
                let tx = (bounds.maxX - cur.x) / vx
                if tx > 0.01 && tx < tMin { tMin = tx; hitX = true; hitY = false }
            } else if vx < -0.0001 {
                let tx = (bounds.minX - cur.x) / vx
                if tx > 0.01 && tx < tMin { tMin = tx; hitX = true; hitY = false }
            }

            if vy > 0.0001 {
                let ty = (bounds.maxY - cur.y) / vy
                if ty > 0.01 && ty < tMin { tMin = ty; hitX = false; hitY = true }
            } else if vy < -0.0001 {
                let ty = (bounds.minY - cur.y) / vy
                if ty > 0.01 && ty < tMin { tMin = ty; hitX = false; hitY = true }
            }

            var d = distAccum
            while d < tMin && dotIndex < aimDotPool.count {
                let px = cur.x + vx * d
                let py = cur.y + vy * d
                let dot = aimDotPool[dotIndex]
                dot.position = CGPoint(x: px, y: py)
                let progress = CGFloat(dotIndex) / CGFloat(aimDotPool.count)
                let scale = max(0.42, 1.06 - progress * 0.58)
                dot.setScale(scale)
                dot.alpha = max(0.24, 0.95 - progress * 0.68)
                dot.color = bouncesUsed > 0 ? activeSkin.secondaryUIColor : activeSkin.primaryUIColor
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

        updateCamera(dt: rawDt)
        updateVFXPools(dt: rawDt)

        if hitStopTimer > 0 {
            hitStopTimer -= rawDt
            return
        }

        let chronoPerk = perkLevel(.chronoFocus)
        let chronoUpg = upgLevel(.chronoCore)
        let targetSlowScale: CGFloat = max(0.055, 0.14 - CGFloat(chronoPerk) * 0.025 - CGFloat(chronoUpg) * 0.005)
        let drainFactor: CGFloat = 1.0 / (1.0 + CGFloat(chronoUpg) * 0.10 + CGFloat(chronoPerk) * 0.25)
        let drainRate: CGFloat = max(0.11, 0.36 * drainFactor)

        if isAiming && slowMoStamina > 0.02 {
            slowMoStamina = max(0, slowMoStamina - rawDt * drainRate)
            worldTimeScale += (targetSlowScale - worldTimeScale) * min(1, rawDt * 18)
        } else {
            slowMoStamina = min(1.0, slowMoStamina + rawDt * 0.55)
            worldTimeScale += (1.0 - worldTimeScale) * min(1, rawDt * 12)
        }

        let simDt = rawDt * worldTimeScale

        let slowFactor = max(0, min(1, (1.0 - worldTimeScale) / 0.86))
        slowMoOverlay.color = activeSkin.primaryUIColor
        slowMoOverlay.alpha = slowFactor * 0.13
        updateSlowMoDots(visible: isAiming && slowMoStamina < 0.995)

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

        updatePlayer(simDt: simDt, realDt: rawDt)
        updateBladeEmbers(dt: simDt)
        updateEnemies(dt: simDt)
        updateProjectiles(dt: simDt)
        updateDust(dt: simDt)
        checkStageProgression(dt: rawDt)

        hudSyncAccumulator += rawDt
        if hudSyncAccumulator >= 0.10 {
            hudSyncAccumulator = 0
            syncHUD(force: false)
        }

        autosaveAccumulator += rawDt
        if autosaveAccumulator >= 4.0 {
            autosaveAccumulator = 0
            saveProgressNow()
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

        appendTrailPoint(playerPos, maxCount: 16)
        renderSpriteTrail(scaleMult: 0.72)
    }

    private func updateStars(dt: CGFloat) {
        guard size.width > 10, size.height > 10 else { return }
        for star in stars {
            var p = star.node.position
            p.y -= star.speed * dt
            if p.y < -8 {
                p.y = size.height + 8
                p.x = Self.safeRandom(0, size.width)
            }
            star.node.position = p
            let twinkle = 0.74 + 0.26 * sin(elapsedRealTime * 2.1 + star.phase)
            star.node.alpha = star.baseAlpha * twinkle
        }
    }

    private func updateCamera(dt: CGFloat) {
        let baseCenter = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
        if shakeStrength > 0.25 {
            let ox = CGFloat.random(in: -shakeStrength...shakeStrength)
            let oy = CGFloat.random(in: -shakeStrength...shakeStrength)
            worldCamera.position = CGPoint(x: baseCenter.x + ox, y: baseCenter.y + oy)
            shakeStrength *= pow(CGFloat(0.0012), dt)
        } else {
            shakeStrength = 0
            worldCamera.position = baseCenter
        }
    }

    private func hideSlowMoDots() {
        for d in slowMoDots { d.alpha = 0 }
    }

    private func updateSlowMoDots(visible: Bool) {
        if !visible {
            for d in slowMoDots {
                if d.alpha > 0 { d.alpha = max(0, d.alpha - 0.16) }
            }
            return
        }
        let litCount = Int(ceil(slowMoStamina * CGFloat(slowMoDots.count)))
        let dotCol = slowMoStamina < 0.28 ? UIColor(hex: 0xFF4769) : activeSkin.primaryUIColor
        for (idx, d) in slowMoDots.enumerated() {
            d.color = dotCol
            d.alpha = idx < litCount ? 0.90 : 0.12
        }
    }

    // MARK: - Zero-Allocation Pooled VFX Loop

    private func resetVFXPools() {
        for i in 0..<particlePool.count {
            particlePool[i].active = false
            particlePool[i].node.isHidden = true
        }
        for i in 0..<ringPool.count {
            ringPool[i].active = false
            ringPool[i].node.isHidden = true
        }
        for i in 0..<boltPool.count {
            boltPool[i].active = false
            boltPool[i].node.isHidden = true
        }
        for i in 0..<labelPool.count {
            labelPool[i].active = false
            labelPool[i].node.isHidden = true
        }
    }

    private func updateVFXPools(dt: CGFloat) {
        let drag = exp(-4.8 * dt)
        for i in 0..<particlePool.count where particlePool[i].active {
            particlePool[i].life -= dt
            if particlePool[i].life <= 0 {
                particlePool[i].active = false
                particlePool[i].node.isHidden = true
                continue
            }
            particlePool[i].pos.x += particlePool[i].vx * dt
            particlePool[i].pos.y += particlePool[i].vy * dt
            particlePool[i].vx *= drag
            particlePool[i].vy *= drag
            let frac = particlePool[i].life / particlePool[i].maxLife
            let n = particlePool[i].node
            n.position = particlePool[i].pos
            n.alpha = frac
            let dim = max(2.0, particlePool[i].baseSize * (0.25 + frac * 0.75))
            n.size = CGSize(width: dim, height: dim)
        }

        for i in 0..<ringPool.count where ringPool[i].active {
            ringPool[i].life -= dt
            if ringPool[i].life <= 0 {
                ringPool[i].active = false
                ringPool[i].node.isHidden = true
                continue
            }
            let t = 1.0 - (ringPool[i].life / ringPool[i].maxLife)
            let eased = 1.0 - (1.0 - t) * (1.0 - t)
            let dim = ringPool[i].startSize + (ringPool[i].endSize - ringPool[i].startSize) * eased
            let n = ringPool[i].node
            n.size = CGSize(width: dim, height: dim)
            n.alpha = (1.0 - t) * 0.88
        }

        for i in 0..<boltPool.count where boltPool[i].active {
            boltPool[i].life -= dt
            if boltPool[i].life <= 0 {
                boltPool[i].active = false
                boltPool[i].node.isHidden = true
                continue
            }
            boltPool[i].node.alpha = boltPool[i].life / boltPool[i].maxLife
        }

        for i in 0..<labelPool.count where labelPool[i].active {
            labelPool[i].life -= dt
            if labelPool[i].life <= 0 {
                labelPool[i].active = false
                labelPool[i].node.isHidden = true
                continue
            }
            let t = 1.0 - (labelPool[i].life / labelPool[i].maxLife)
            let eased = 1.0 - (1.0 - t) * (1.0 - t)
            let n = labelPool[i].node
            n.position.y = labelPool[i].startY + eased * 32.0
            n.alpha = t < 0.48 ? 1.0 : max(0, (1.0 - t) / 0.52)
        }
    }

    // MARK: - Sprite Trail

    private func clearTrail() {
        trailPoints.removeAll()
        for s in trailSprites { s.isHidden = true }
    }

    private func appendTrailPoint(_ pt: CGPoint, maxCount: Int) {
        if let last = trailPoints.last {
            if hypot(pt.x - last.x, pt.y - last.y) >= 3.5 {
                trailPoints.append(pt)
            } else if !trailPoints.isEmpty {
                trailPoints.removeFirst()
            }
        } else {
            trailPoints.append(pt)
        }
        while trailPoints.count > min(maxCount, trailSprites.count) {
            trailPoints.removeFirst()
        }
    }

    private func renderSpriteTrail(scaleMult: CGFloat) {
        let count = trailPoints.count
        for i in 0..<trailSprites.count {
            let sprite = trailSprites[i]
            if i >= count {
                sprite.isHidden = true
                continue
            }
            let frac = CGFloat(i + 1) / CGFloat(max(1, count))
            sprite.position = trailPoints[i]
            let dim = (7.0 + frac * 21.0) * scaleMult
            sprite.size = CGSize(width: dim, height: dim)
            sprite.alpha = frac * 0.54
            sprite.color = frac > 0.55 ? activeSkin.primaryUIColor : activeSkin.accentUIColor
            sprite.isHidden = false
        }
    }

    // MARK: - Player Simulation

    private func updatePlayer(simDt: CGFloat, realDt: CGFloat) {
        guard isAlive else { return }

        let magnetLvl = perkLevel(.magnetSurge)
        let dashUpgMult: CGFloat = 1.0 + CGFloat(upgLevel(.dashEnergy)) * 0.12
        let perkMult: CGFloat = 1.0 + (magnetLvl > 0 ? 0.30 + CGFloat(magnetLvl - 1) * 0.25 : 0)
        let rechargeRate: CGFloat = 0.62 * dashUpgMult * perkMult
        dashCharge = min(CGFloat(maxDashCharges), dashCharge + realDt * rechargeRate)

        if combo > 0 {
            comboTimer -= simDt
            if comboTimer <= 0 {
                combo = 0
                syncHUD(force: true)
            }
        }

        if invulnTimer > 0 {
            invulnTimer = max(0, invulnTimer - realDt)
            playerRoot.alpha = (Int(elapsedRealTime * 22) % 2 == 0) ? 0.38 : 1.0
        } else {
            playerRoot.alpha = 1.0
        }

        if !dashHitCooldowns.isEmpty {
            var nextMap: [UUID: CGFloat] = [:]
            for (eid, t) in dashHitCooldowns {
                let rem = t - simDt
                if rem > 0 { nextMap[eid] = rem }
            }
            dashHitCooldowns = nextMap
        }

        playerPos.x += playerVel.x * simDt
        playerPos.y += playerVel.y * simDt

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

        let drag: CGFloat = isPlayerDashing ? 2.25 : 4.2
        let damping = exp(-drag * simDt)
        playerVel.x *= damping
        playerVel.y *= damping

        let speed = hypot(playerVel.x, playerVel.y)
        if speed < 8 {
            playerVel = .zero
        }

        playerRoot.position = playerPos
        playerRing.zRotation += simDt * (isPlayerDashing ? 7.5 : 1.8)

        if isPlayerDashing {
            playerAura.zRotation = atan2(playerVel.y, playerVel.x)
            let auraIntensity = min(1.0, (speed - dashKillSpeed) / 520.0 + 0.35)
            playerAura.alpha = auraIntensity
            let radiusScale = 1.0 + CGFloat(upgLevel(.plasmaRadius)) * 0.06 + CGFloat(perkLevel(.heavyCore)) * 0.14
            playerAura.setScale(radiusScale * (0.95 + auraIntensity * 0.25))
            playerGlow.setScale(1.22)

            let bladeLvl = perkLevel(.bladeTrail)
            if bladeLvl > 0 {
                bladeEmberTimer -= simDt
                if bladeEmberTimer <= 0 {
                    bladeEmberTimer = 0.045
                    spawnBladeEmber(at: playerPos, level: bladeLvl)
                }
            }
        } else {
            playerAura.alpha = max(0, playerAura.alpha - realDt * 6.5)
            playerGlow.setScale(1.0)
        }

        appendTrailPoint(playerPos, maxCount: isPlayerDashing ? 16 : 8)
        renderSpriteTrail(scaleMult: isPlayerDashing ? 1.2 : 0.65)
    }

    private func handleWallRicochet(at point: CGPoint) {
        dashBounces += 1
        spawnBurst(at: point, color: activeSkin.secondaryUIColor, count: 7, speedRange: 80...210)
        spawnRing(at: point, color: activeSkin.secondaryUIColor, startR: 10, endR: 48, duration: 0.20)
        addShake(4.0)

        HapticManager.shared.ricochet()
        SoundEngine.shared.playBounce()

        let textY = min(arenaRect.maxY - 24, max(arenaRect.minY + 24, point.y))
        let label = dashBounces == 1 ? "РИКОШЕТ!" : "РИКОШЕТ x\(dashBounces)!"
        spawnFloatingText(label, at: CGPoint(x: point.x, y: textY), color: UIColor(hex: 0xFFBE2E), size: 14, priority: true)

        let shockLvl = perkLevel(.shockwave)
        let ricUpg = upgLevel(.ricochetForce)
        let hasPassiveWave = ricUpg >= 4
        if shockLvl > 0 || hasPassiveWave {
            let effLvl = shockLvl + (hasPassiveWave ? 1 : 0)
            let shockR: CGFloat = 105 + CGFloat(effLvl) * 26
            let shockDmg: CGFloat = baseDashDamage * (0.65 + CGFloat(effLvl) * 0.30)
            spawnRing(at: point, color: activeSkin.primaryUIColor, startR: 18, endR: shockR, duration: 0.28)
            for enemy in Array(enemies) {
                guard !enemy.isDead, enemy.spawnTimer <= 0 else { continue }
                if hypot(enemy.pos.x - point.x, enemy.pos.y - point.y) <= shockR + enemy.radius {
                    damageEnemy(enemy, amount: shockDmg, fromDash: false, isExplosion: true)
                }
            }
        }
    }

    // MARK: - Blade Trail Embers (Capped)

    private func spawnBladeEmber(at pos: CGPoint, level: Int) {
        if bladeEmbers.count >= maxActiveEmbers {
            let oldest = bladeEmbers.removeFirst()
            oldest.node.removeFromParent()
        }
        let r: CGFloat = 14 + CGFloat(level) * 4.5
        let life: CGFloat = 0.50 + CGFloat(level) * 0.18
        let node = SKSpriteNode(texture: glowTexture)
        node.position = pos
        node.size = CGSize(width: r * 2.1, height: r * 2.1)
        node.color = activeSkin.accentUIColor
        node.colorBlendFactor = 1.0
        node.blendMode = .add
        node.alpha = 0.68
        fxBackLayer.addChild(node)

        bladeEmbers.append(BladeEmberEntity(
            node: node,
            pos: pos,
            radius: r,
            life: life,
            damage: baseDashDamage * (0.45 + CGFloat(level) * 0.20)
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
            ember.node.alpha = ratio * 0.68
            ember.node.setScale(0.45 + ratio * 0.60)

            for enemy in Array(enemies) {
                guard !enemy.isDead, enemy.spawnTimer <= 0, !ember.hitEnemyIDs.contains(enemy.id) else { continue }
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
        let speedMult = CGFloat(currentLocation.enemySpeedMult)

        for enemy in Array(enemies) {
            guard !enemy.isDead else { continue }

            if enemy.spawnTimer > 0 {
                enemy.spawnTimer -= dt
                let p = max(0, enemy.spawnTimer / 0.72)
                enemy.spawnRing?.setScale(0.45 + p * 0.90)
                enemy.spawnRing?.alpha = 0.80 * (1.0 - p * 0.35)
                enemy.bodySprite.alpha = 0.2 + (1.0 - p) * 0.8
                enemy.glowSprite.alpha = 0.12 + (1.0 - p) * 0.32
                if enemy.spawnTimer <= 0 {
                    enemy.spawnRing?.removeFromParent()
                    enemy.spawnRing = nil
                    enemy.bodySprite.alpha = 1.0
                    enemy.glowSprite.alpha = 0.42
                }
                continue
            }

            if enemy.hitFlash > 0 {
                enemy.hitFlash = max(0, enemy.hitFlash - dt)
                enemy.bodySprite.colorBlendFactor = enemy.hitFlash > 0 ? 0.9 : 0.0
            }

            let toPlayer = CGPoint(x: playerPos.x - enemy.pos.x, y: playerPos.y - enemy.pos.y)
            let distToPlayer = max(0.001, hypot(toPlayer.x, toPlayer.y))
            let dirX = toPlayer.x / distToPlayer
            let dirY = toPlayer.y / distToPlayer

            switch enemy.kind {
            case .shard:
                let spd: CGFloat = min(155, (68 + CGFloat(stage) * 5.0) * speedMult)
                enemy.vel.x += (dirX * spd - enemy.vel.x) * min(1, dt * 3.5)
                enemy.vel.y += (dirY * spd - enemy.vel.y) * min(1, dt * 3.5)
                enemy.angle = atan2(enemy.vel.y, enemy.vel.x) - CGFloat.pi * 0.5

            case .miniShard:
                let spd: CGFloat = min(190, (108 + CGFloat(stage) * 5.0) * speedMult)
                enemy.vel.x += (dirX * spd - enemy.vel.x) * min(1, dt * 4.0)
                enemy.vel.y += (dirY * spd - enemy.vel.y) * min(1, dt * 4.0)
                enemy.angle = atan2(enemy.vel.y, enemy.vel.x) - CGFloat.pi * 0.5

            case .spinner:
                let desiredDist: CGFloat = 155
                let radial: CGFloat = distToPlayer > desiredDist ? 55 : (distToPlayer < 105 ? -45 : 0)
                let tangentX = -dirY * 54 * speedMult
                let tangentY = dirX * 54 * speedMult
                enemy.vel.x += (dirX * radial + tangentX - enemy.vel.x) * min(1, dt * 2.5)
                enemy.vel.y += (dirY * radial + tangentY - enemy.vel.y) * min(1, dt * 2.5)
                enemy.angle += dt * 2.2

                enemy.attackTimer -= dt
                enemy.glowSprite.setScale((enemy.attackTimer <= 0.55 && enemy.attackTimer > 0) ? 1.32 : 1.0)
                if enemy.attackTimer <= 0 {
                    enemy.attackTimer = max(1.55, 2.75 / speedMult)
                    let base = atan2(dirY, dirX)
                    let orbSpd: CGFloat = min(255, 175 * speedMult)
                    for offset in [-0.30, 0.0, 0.30] as [CGFloat] {
                        spawnEnemyOrb(at: enemy.pos, angle: base + offset, speed: orbSpd, color: UIColor(hex: 0xFFAE2B))
                    }
                }

            case .aegis:
                let spd: CGFloat = min(120, 58 * speedMult)
                enemy.vel.x += (dirX * spd - enemy.vel.x) * min(1, dt * 2.5)
                enemy.vel.y += (dirY * spd - enemy.vel.y) * min(1, dt * 2.5)
                let targetAngle = atan2(dirY, dirX)
                let diff = Self.normalizeAngle(targetAngle - enemy.shieldAngle)
                enemy.shieldAngle += diff * min(1, dt * (1.85 * speedMult))
                enemy.shieldSprite?.zRotation = enemy.shieldAngle
                enemy.angle += dt * 0.9

            case .sniper:
                let radial: CGFloat = distToPlayer < 165 ? -55 : (distToPlayer > 250 ? 45 : 0)
                enemy.vel.x += (dirX * radial - enemy.vel.x) * min(1, dt * 2.8)
                enemy.vel.y += (dirY * radial - enemy.vel.y) * min(1, dt * 2.8)
                updateSniperAI(enemy, dt: dt, dirAngle: atan2(dirY, dirX), speedMult: speedMult)

            case .novaBomb:
                enemy.angle += dt * 1.1
                let pulse = 1.0 + sin(elapsedRealTime * 6.5) * 0.08
                enemy.bodySprite.setScale(pulse)
                enemy.vel.x *= max(0, 1.0 - dt * 1.2)
                enemy.vel.y *= max(0, 1.0 - dt * 1.2)

            case .splitter:
                let spd: CGFloat = min(138, 66 * speedMult)
                enemy.vel.x += (dirX * spd - enemy.vel.x) * min(1, dt * 3.0)
                enemy.vel.y += (dirY * spd - enemy.vel.y) * min(1, dt * 3.0)
                enemy.angle += dt * 2.6

            case .boss:
                updateBossAI(enemy, dt: dt, rect: rect, dirAngle: atan2(dirY, dirX), speedMult: speedMult)
            }

            enemy.pos.x += enemy.vel.x * dt
            enemy.pos.y += enemy.vel.y * dt

            let eb = rect.insetBy(dx: enemy.radius + 6, dy: enemy.radius + 6)
            if enemy.pos.x < eb.minX { enemy.pos.x = eb.minX; enemy.vel.x = abs(enemy.vel.x) * 0.7 }
            if enemy.pos.x > eb.maxX { enemy.pos.x = eb.maxX; enemy.vel.x = -abs(enemy.vel.x) * 0.7 }
            if enemy.pos.y < eb.minY { enemy.pos.y = eb.minY; enemy.vel.y = abs(enemy.vel.y) * 0.7 }
            if enemy.pos.y > eb.maxY { enemy.pos.y = eb.maxY; enemy.vel.y = -abs(enemy.vel.y) * 0.7 }

            enemy.rootNode.position = enemy.pos
            enemy.bodySprite.zRotation = enemy.angle

            let collisionDist = hypot(enemy.pos.x - playerPos.x, enemy.pos.y - playerPos.y)
            if dashingNow {
                if collisionDist <= hitR + enemy.radius && dashHitCooldowns[enemy.id] == nil {
                    handleDashEnemyCollision(enemy)
                }
            } else {
                if enemy.kind != .novaBomb && collisionDist <= playerRadius + enemy.radius - 4 {
                    damagePlayer(from: enemy.pos)
                }
            }
        }
    }

    private func updateSniperAI(_ enemy: EnemyEntity, dt: CGFloat, dirAngle: CGFloat, speedMult: CGFloat) {
        enemy.attackTimer -= dt
        guard let beam = enemy.laserSprite else { return }

        switch enemy.sniperState {
        case 0:
            enemy.aimAngle = dirAngle
            enemy.angle = dirAngle - CGFloat.pi * 0.5
            beam.isHidden = true
            if enemy.attackTimer <= 0 {
                enemy.sniperState = 1
                enemy.attackTimer = max(0.95, 1.45 / sqrt(speedMult))
            }

        case 1:
            let diff = Self.normalizeAngle(dirAngle - enemy.aimAngle)
            enemy.aimAngle += diff * min(1, dt * 4.5)
            enemy.angle = enemy.aimAngle - CGFloat.pi * 0.5
            positionBeam(beam, from: enemy.pos, angle: enemy.aimAngle, thickness: 2.0, color: UIColor(hex: 0xFF3BA7), alpha: 0.45)
            if enemy.attackTimer <= 0 {
                enemy.sniperState = 2
                enemy.attackTimer = 0.42
            }

        case 2:
            let flash = (Int(elapsedRealTime * 28) % 2 == 0)
            positionBeam(beam, from: enemy.pos, angle: enemy.aimAngle, thickness: 3.4, color: flash ? .white : UIColor(hex: 0xFF3B7F), alpha: 0.9)
            if enemy.attackTimer <= 0 {
                enemy.sniperState = 3
                enemy.attackTimer = 0.22
                SoundEngine.shared.playLaserFire()
                addShake(4.0)
            }

        case 3:
            positionBeam(beam, from: enemy.pos, angle: enemy.aimAngle, thickness: 11.5, color: UIColor(hex: 0xFF85C8), alpha: 0.95)
            if !isPlayerDashing && pointToRayDistance(point: playerPos, origin: enemy.pos, angle: enemy.aimAngle) < playerRadius + 8 {
                damagePlayer(from: enemy.pos)
            }
            if enemy.attackTimer <= 0 {
                enemy.sniperState = 0
                enemy.attackTimer = max(1.35, 2.3 / speedMult)
                beam.isHidden = true
            }

        default:
            enemy.sniperState = 0
        }
    }

    private func updateBossAI(_ boss: EnemyEntity, dt: CGFloat, rect: CGRect, dirAngle: CGFloat, speedMult: CGFloat) {
        boss.angle += dt * 0.65
        boss.innerSprite?.zRotation -= dt * 1.9

        let targetX = rect.midX + sin(elapsedRealTime * 0.72 * sqrt(speedMult)) * (rect.width * 0.26)
        let targetY = rect.minY + rect.height * 0.68 + cos(elapsedRealTime * 1.1) * 44
        boss.vel.x += ((targetX - boss.pos.x) * 2.0 - boss.vel.x) * min(1, dt * 3.0)
        boss.vel.y += ((targetY - boss.pos.y) * 2.0 - boss.vel.y) * min(1, dt * 3.0)

        boss.bossPhaseTimer -= dt
        boss.attackTimer -= dt

        let inLaserPhase = (boss.bossPhase == 1)
        for b in boss.bossLaserSprites {
            b.isHidden = !inLaserPhase
        }

        switch boss.bossPhase {
        case 0:
            if boss.attackTimer <= 0 {
                boss.attackTimer = max(0.75, 1.25 / sqrt(speedMult))
                let count = 8 + min(5, boss.bossTier)
                let offset = elapsedRealTime * 1.4
                let orbSpd: CGFloat = min(255, 170 * speedMult)
                for i in 0..<count {
                    let a = offset + (CGFloat(i) / CGFloat(count)) * CGFloat.pi * 2.0
                    spawnEnemyOrb(at: boss.pos, angle: a, speed: orbSpd, color: UIColor(hex: 0xFF4D8D))
                }
            }

        case 1:
            let elapsedPhase = 3.8 - boss.bossPhaseTimer
            let firing = elapsedPhase > 1.25
            boss.bossCrossAngle += dt * (firing ? 0.56 * sqrt(speedMult) : 0.24)

            for (idx, beam) in boss.bossLaserSprites.enumerated() {
                let a = boss.bossCrossAngle + CGFloat(idx) * (CGFloat.pi * 0.5)
                if !firing {
                    let blink = (Int(elapsedRealTime * 20) % 2 == 0)
                    positionBeam(beam, from: boss.pos, angle: a, thickness: 2.6, color: blink ? UIColor(hex: 0xFFBE2E) : UIColor(hex: 0xFF3B7F), alpha: blink ? 0.8 : 0.4)
                } else {
                    positionBeam(beam, from: boss.pos, angle: a, thickness: 11.0, color: UIColor(hex: 0xFF5C93), alpha: 0.92)
                    if !isPlayerDashing && pointToRayDistance(point: playerPos, origin: boss.pos, angle: a) < playerRadius + 7 {
                        damagePlayer(from: boss.pos)
                    }
                }
            }

        default:
            if boss.attackTimer <= 0 {
                boss.attackTimer = 99
                if enemies.count < 7 {
                    spawnEnemy(kind: .novaBomb)
                    spawnEnemy(kind: .shard)
                    spawnEnemy(kind: .shard)
                }
                let orbSpd: CGFloat = min(265, 190 * speedMult)
                for offset in [-0.45, -0.22, 0.0, 0.22, 0.45] as [CGFloat] {
                    spawnEnemyOrb(at: boss.pos, angle: dirAngle + offset, speed: orbSpd, color: UIColor(hex: 0xFFBE2E))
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
        guard !enemy.isDead else { return }
        dashHitCooldowns[enemy.id] = 0.24

        if enemy.kind == .aegis && !canPierceAegisShield {
            let approachAngle = atan2(playerPos.y - enemy.pos.y, playerPos.x - enemy.pos.x)
            let diff = abs(Self.normalizeAngle(approachAngle - enemy.shieldAngle))
            if diff < 1.32 {
                let nx = cos(approachAngle)
                let ny = sin(approachAngle)
                let spd = max(460, hypot(playerVel.x, playerVel.y) * 0.85)
                playerVel = CGPoint(x: nx * spd, y: ny * spd)
                enemy.vel.x -= nx * 160
                enemy.vel.y -= ny * 160

                let hitPt = CGPoint(x: enemy.pos.x + nx * enemy.radius, y: enemy.pos.y + ny * enemy.radius)
                spawnBurst(at: hitPt, color: UIColor(hex: 0xFFD24D), count: 8, speedRange: 100...230)
                spawnFloatingText("ЩИТ!", at: enemy.pos, color: UIColor(hex: 0xFFD24D), size: 15, priority: true)
                addShake(5.0)
                HapticManager.shared.shieldClang()
                SoundEngine.shared.playShieldClang()
                return
            }
        }

        let ricUpgBonus = CGFloat(upgLevel(.ricochetForce)) * 0.18
        let chronoPerkBonus = CGFloat(perkLevel(.chronoFocus)) * 0.35
        let bounceMult = 1.0 + CGFloat(dashBounces) * (0.35 + ricUpgBonus + chronoPerkBonus)
        let dmg = baseDashDamage * bounceMult

        if enemy.kind == .boss {
            let away = atan2(playerPos.y - enemy.pos.y, playerPos.x - enemy.pos.x)
            let spd = max(460, hypot(playerVel.x, playerVel.y) * 0.78)
            playerVel = CGPoint(x: cos(away) * spd, y: sin(away) * spd)
        }

        damageEnemy(enemy, amount: dmg, fromDash: true, isExplosion: false)

        let lightPerk = perkLevel(.chainLightning)
        let staticUpg = upgLevel(.staticArc)
        if lightPerk > 0 || staticUpg > 0 {
            let targetsCount = (lightPerk > 0 ? (1 + lightPerk) : 0) + (staticUpg > 0 ? (1 + staticUpg / 5) : 0)
            let arcDmg: CGFloat = (lightPerk > 0 ? (0.85 + CGFloat(lightPerk) * 0.55) : 0)
                + (staticUpg > 0 ? (0.40 + CGFloat(staticUpg) * 0.35) : 0)
            triggerChainLightning(from: enemy, maxTargets: min(5, targetsCount), damage: arcDmg)
        }
    }

    private func triggerChainLightning(from source: EnemyEntity, maxTargets: Int, damage: CGFloat) {
        let targets = enemies
            .filter { !$0.isDead && $0.id != source.id && $0.spawnTimer <= 0 }
            .sorted {
                hypot($0.pos.x - source.pos.x, $0.pos.y - source.pos.y) <
                hypot($1.pos.x - source.pos.x, $1.pos.y - source.pos.y)
            }
            .prefix(maxTargets)

        var struckAny = false
        for target in targets {
            let d = hypot(target.pos.x - source.pos.x, target.pos.y - source.pos.y)
            guard d <= 225 else { continue }
            struckAny = true
            spawnLightningArc(from: source.pos, to: target.pos)
            damageEnemy(target, amount: damage, fromDash: false, isExplosion: false)
        }
        if struckAny {
            SoundEngine.shared.playLightning()
        }
    }

    private func damageEnemy(_ enemy: EnemyEntity, amount: CGFloat, fromDash: Bool, isExplosion: Bool) {
        guard !enemy.isDead, let idx = enemies.firstIndex(where: { $0.id == enemy.id }) else { return }

        enemy.hp -= amount
        enemy.hitFlash = 0.085

        if enemy.kind == .boss {
            gameState?.bossHPFraction = max(0, Double(enemy.hp / enemy.maxHP))
        }

        if enemy.hp > 0 {
            spawnBurst(at: enemy.pos, color: .white, count: 4, speedRange: 60...150)
            addShake(2.8)
            let curCombo = max(1, combo)
            HapticManager.shared.enemyHit(combo: curCombo, killed: false)
            SoundEngine.shared.playHit(combo: curCombo, killed: false)
            return
        }

        enemy.isDead = true
        enemies.remove(at: idx)
        enemy.laserSprite?.removeFromParent()
        for b in enemy.bossLaserSprites { b.removeFromParent() }
        enemy.rootNode.removeFromParent()

        kills += 1
        combo += 1
        comboTimer = 1.65
        if combo > maxCombo { maxCombo = combo }

        if fromDash {
            dashKills += 1
            dashCharge = min(CGFloat(maxDashCharges), dashCharge + 1.0)
        }

        let vampLvl = perkLevel(.vampiric)
        if vampLvl > 0 && !vampiricUsedThisStage {
            let threshold = vampLvl >= 2 ? 4 : 5
            if combo >= threshold && hp < maxHP {
                vampiricUsedThisStage = true
                hp = min(maxHP, hp + 1)
                spawnFloatingText("+1 ЩИТ", at: playerPos, color: UIColor(hex: 0x26F7A8), size: 15, priority: true)
            }
        }

        let basePts: Int
        switch enemy.kind {
        case .boss:               basePts = 900
        case .aegis, .sniper:     basePts = 145
        case .spinner, .splitter: basePts = 125
        case .novaBomb:           basePts = 100
        case .miniShard:          basePts = 50
        case .shard:              basePts = 85
        }
        let bounceMult: Double = dashBounces > 0 ? (1.0 + Double(dashBounces) * 0.5) : 1.0
        let gained = Int(Double(basePts * max(1, combo)) * bounceMult * scoreRewardMultiplier)
        score += gained

        let dustMult = 1.0 + Double(upgLevel(.scoreMultiplier)) * 0.14
        let dustCount: Int
        switch enemy.kind {
        case .boss: dustCount = Int((20.0 + Double(currentLocation.id) * 8.0) * dustMult)
        case .miniShard: dustCount = 1
        default: dustCount = max(1, Int(Double(Int.random(in: 2...3)) * dustMult))
        }
        spawnDustMotes(at: enemy.pos, totalValue: dustCount)

        let burstColor = defaultEnemyStroke(enemy.kind)
        let isBigKill = enemy.kind == .boss || enemy.kind == .novaBomb
        spawnBurst(at: enemy.pos, color: burstColor, count: isBigKill ? 14 : 7, speedRange: isBigKill ? 120...340 : 80...220)
        spawnRing(at: enemy.pos, color: burstColor, startR: enemy.radius * 0.6, endR: isBigKill ? 115 : 54, duration: isBigKill ? 0.34 : 0.22)
        spawnFloatingText("+\(gained)", at: enemy.pos, color: combo >= 3 ? UIColor(hex: 0xFFBE2E) : .white, size: combo >= 3 ? 15 : 13, priority: isBigKill)

        hitStopTimer = max(hitStopTimer, isBigKill ? 0.045 : 0.022)
        addShake(isBigKill ? 10.0 : min(7.5, 3.8 + CGFloat(combo) * 0.55))

        HapticManager.shared.enemyHit(combo: combo, killed: true)
        SoundEngine.shared.playHit(combo: combo, killed: true)

        if enemy.kind == .novaBomb {
            let bombDmg = max(5.5, baseDashDamage * 3.5)
            detonateNovaExplosion(at: enemy.pos, radius: 170, damage: bombDmg, big: true)
        } else if enemy.kind == .splitter && !isExplosion && dashBounces == 0 {
            for offsetAngle in [0.0, CGFloat.pi] {
                let sp = CGPoint(
                    x: enemy.pos.x + cos(offsetAngle) * 18,
                    y: enemy.pos.y + sin(offsetAngle) * 18
                )
                spawnEnemy(kind: .miniShard, at: sp)
            }
        } else if enemy.kind == .boss {
            hp = min(maxHP, hp + 1)
            clearEnemyProjectiles()
            gameState?.showBossBar = false
        }

        let supLvl = perkLevel(.supernova)
        if supLvl > 0 && fromDash && dashKills > 0 && dashKills % 3 == 0 {
            let r: CGFloat = 215 + CGFloat(supLvl) * 42
            spawnFloatingText("СВЕРХНОВАЯ!", at: playerPos, color: UIColor(hex: 0xFFBE2E), size: 18, priority: true)
            detonateNovaExplosion(at: playerPos, radius: r, damage: baseDashDamage * (2.5 + CGFloat(supLvl)), big: true)
        }

        syncHUD(force: true)
    }

    private func detonateNovaExplosion(at center: CGPoint, radius: CGFloat, damage: CGFloat, big: Bool) {
        spawnRing(at: center, color: UIColor(hex: 0xFFBE2E), startR: 18, endR: radius, duration: 0.36)
        spawnRing(at: center, color: UIColor(hex: 0xFF3B7F), startR: 10, endR: radius * 0.80, duration: 0.28)
        spawnBurst(at: center, color: UIColor(hex: 0xFFD24D), count: 14, speedRange: 130...360)
        addShake(big ? 12.0 : 8.0)

        HapticManager.shared.explosion(big: big)
        SoundEngine.shared.playExplosion(big: big)

        for i in (0..<projectiles.count).reversed() {
            let p = projectiles[i]
            if !p.isPlayerSpark && hypot(p.pos.x - center.x, p.pos.y - center.y) <= radius {
                p.node.removeFromParent()
                projectiles.remove(at: i)
            }
        }

        for enemy in Array(enemies) {
            guard !enemy.isDead, enemy.spawnTimer <= 0 else { continue }
            if hypot(enemy.pos.x - center.x, enemy.pos.y - center.y) <= radius + enemy.radius {
                damageEnemy(enemy, amount: damage, fromDash: false, isExplosion: true)
            }
        }
    }

    private func damagePlayer(from sourcePos: CGPoint) {
        guard isAlive, invulnTimer <= 0, !isPlayerDashing else { return }

        hp -= 1
        combo = 0
        invulnTimer = 1.2 + CGFloat(upgLevel(.shieldArmor)) * 0.08
        hitStopTimer = 0.048
        addShake(11.5)

        let away = atan2(playerPos.y - sourcePos.y, playerPos.x - sourcePos.x)
        playerVel = CGPoint(x: cos(away) * 320, y: sin(away) * 320)

        spawnBurst(at: playerPos, color: UIColor(hex: 0xFF4769), count: 12, speedRange: 90...250)
        spawnRing(at: playerPos, color: UIColor(hex: 0xFF4769), startR: 12, endR: 84, duration: 0.30)

        HapticManager.shared.playerDamage()
        SoundEngine.shared.playPlayerHit()

        if hp <= 0 {
            triggerGameOver()
        } else {
            saveProgressNow()
            syncHUD(force: true)
        }
    }

    private func triggerGameOver() {
        isAlive = false
        isAiming = false
        hideAimVisuals()
        playerRoot.alpha = 0
        clearTrail()
        flushLiveBank()

        spawnBurst(at: playerPos, color: activeSkin.primaryUIColor, count: 18, speedRange: 90...340)
        spawnRing(at: playerPos, color: UIColor(hex: 0xFF3B7F), startR: 14, endR: 150, duration: 0.48)

        let locID = currentLocation.id
        let st = stage
        let finalScore = score
        let finalMaxCombo = maxCombo
        let finalKills = kills
        let finalDust = runDust

        syncHUD(force: true)
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 500_000_000)
            guard let self = self, !self.isAlive, !self.isTitleMode else { return }
            self.gameState?.finishRun(
                locationID: locID,
                stageReached: st,
                victory: false,
                scoreEarned: finalScore,
                maxCombo: finalMaxCombo,
                kills: finalKills,
                dustEarned: finalDust
            )
        }
    }

    // MARK: - Projectiles (Single-Sprite Batched)

    private func spawnEnemyOrb(at pos: CGPoint, angle: CGFloat, speed: CGFloat, color: UIColor) {
        guard projectiles.count < 42 else { return }
        let orb = SKSpriteNode(texture: orbTexture)
        orb.size = CGSize(width: 22, height: 22)
        orb.position = pos
        orb.zPosition = 26
        orb.color = color
        orb.colorBlendFactor = 0.72
        orb.blendMode = .add
        entityLayer.addChild(orb)

        projectiles.append(ProjectileEntity(
            node: orb,
            pos: pos,
            vel: CGPoint(x: cos(angle) * speed, y: sin(angle) * speed),
            radius: 6.0,
            life: 6.0,
            isPlayerSpark: false
        ))
    }

    private func spawnPlayerSpark(angle: CGFloat) {
        let spark = SKSpriteNode(texture: starTexture)
        spark.size = CGSize(width: 16, height: 16)
        spark.position = playerPos
        spark.zPosition = 26
        spark.color = activeSkin.secondaryUIColor
        spark.colorBlendFactor = 0.65
        spark.blendMode = .add
        entityLayer.addChild(spark)

        let speed: CGFloat = 420
        projectiles.append(ProjectileEntity(
            node: spark,
            pos: playerPos,
            vel: CGPoint(x: cos(angle) * speed, y: sin(angle) * speed),
            radius: 7.0,
            life: 2.6,
            isPlayerSpark: true,
            damage: baseDashDamage * (0.65 + CGFloat(max(0, perkLevel(.homingSparks) - 1)) * 0.25)
        ))
    }

    private func updateProjectiles(dt: CGFloat) {
        let rect = arenaRect.insetBy(dx: -24, dy: -24)

        for i in (0..<projectiles.count).reversed() {
            let proj = projectiles[i]
            proj.life -= dt

            if proj.isPlayerSpark {
                if let target = enemies
                    .filter({ !$0.isDead && $0.spawnTimer <= 0 })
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
                        guard !enemy.isDead, enemy.spawnTimer <= 0 else { continue }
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
                            spawnBurst(at: proj.pos, color: activeSkin.primaryUIColor, count: 4, speedRange: 60...130)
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

    // MARK: - Stardust Motes (Hard-Capped for Smooth FPS)

    private func spawnDustMotes(at pos: CGPoint, totalValue: Int) {
        guard totalValue > 0 else { return }
        let room = max(0, maxActiveDustMotes - dustMotes.count)
        let visualCount = min(room, min(6, totalValue))

        if visualCount == 0 {
            // Merge cleanly into existing mote or award directly — zero lag!
            if let existing = dustMotes.last {
                existing.value += totalValue
            } else {
                runDust += totalValue
            }
            return
        }

        let perMote = max(1, totalValue / visualCount)
        let remainder = totalValue - perMote * visualCount

        for idx in 0..<visualCount {
            let s = SKSpriteNode(texture: starTexture)
            s.size = CGSize(width: 13, height: 13)
            s.color = UIColor(hex: 0xFFD966)
            s.colorBlendFactor = 1.0
            s.blendMode = .add
            s.position = pos
            s.zPosition = 16
            fxBackLayer.addChild(s)

            let a = Self.safeRandom(0, CGFloat.pi * 2)
            let spd = Self.safeRandom(75, 185)
            dustMotes.append(DustEntity(
                node: s,
                pos: pos,
                vel: CGPoint(x: cos(a) * spd, y: sin(a) * spd),
                value: perMote + (idx == 0 ? remainder : 0)
            ))
        }
    }

    private func updateDust(dt: CGFloat) {
        let magnetRadius: CGFloat = perkLevel(.magnetSurge) > 0 ? 900 : (125 + CGFloat(upgLevel(.scoreMultiplier)) * 22)
        let bounds = arenaRect.insetBy(dx: 12, dy: 12)

        for i in (0..<dustMotes.count).reversed() {
            let mote = dustMotes[i]
            mote.life -= dt

            let dx = playerPos.x - mote.pos.x
            let dy = playerPos.y - mote.pos.y
            let dist = max(0.001, hypot(dx, dy))

            if dist < magnetRadius && isAlive {
                let pull: CGFloat = perkLevel(.magnetSurge) > 0 ? 640 : 490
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
                score += Int(18.0 * Double(mote.value) * scoreRewardMultiplier)
                mote.node.removeFromParent()
                dustMotes.remove(at: i)
                SoundEngine.shared.playDust()
            } else if mote.life <= 0 {
                mote.node.removeFromParent()
                dustMotes.remove(at: i)
            }
        }
    }

    // MARK: - Stage Progression, Location Victory & Perks

    private func checkStageProgression(dt: CGFloat) {
        guard isAlive else { return }

        if !stageClearPending {
            if enemies.isEmpty {
                stageClearPending = true
                stageDelayTimer = 0.85
                clearEnemyProjectiles()

                for mote in dustMotes {
                    runDust += mote.value
                    mote.node.removeFromParent()
                }
                dustMotes.removeAll()

                let stageBonus = Int(Double(150 * stage) * scoreRewardMultiplier)
                score += stageBonus
                flushLiveBank()

                HapticManager.shared.waveClear()
                SoundEngine.shared.playWaveClear()
                syncHUD(force: true)
            }
            return
        }

        stageDelayTimer -= dt
        guard stageDelayTimer <= 0, !stageTransitionTriggered else { return }
        stageTransitionTriggered = true

        if stage >= currentLocation.stagesCount {
            isAlive = false
            isAiming = false
            hideAimVisuals()
            let victoryBonus = Int(600.0 * scoreRewardMultiplier)
            score += victoryBonus
            flushLiveBank()

            gameState?.finishRun(
                locationID: currentLocation.id,
                stageReached: stage,
                victory: true,
                scoreEarned: score,
                maxCombo: maxCombo,
                kills: kills,
                dustEarned: runDust
            )
            return
        }

        let shouldDraftPerk = (stage == 2 || stage == 4)
        let choices = GameContent.pickPerkChoices(currentPerks: perks, count: 3, isBossReward: stage == 4)

        if shouldDraftPerk && !choices.isEmpty {
            isSimPaused = true
            isAiming = false
            hideAimVisuals()
            saveProgressNow()
            let kicker = stage == 4 ? "ПОДГОТОВКА К БОССУ" : "ЭТАП \(stage) ПРОЙДЕН"
            gameState?.presentPerkDraft(choices: choices, kicker: kicker)
        } else {
            startStage(stage + 1)
        }
    }

    // MARK: - HUD Sync

    private func syncHUD(force: Bool) {
        guard let state = gameState else { return }
        if state.locationID != currentLocation.id { state.locationID = currentLocation.id }
        if state.locationName != currentLocation.name { state.locationName = currentLocation.name }
        if state.stage != stage { state.stage = stage }
        if state.totalStages != currentLocation.stagesCount { state.totalStages = currentLocation.stagesCount }
        if state.score != score { state.score = score }
        if state.combo != combo {
            state.combo = combo
            if combo >= 2 { state.comboPulseID += 1 }
        }
        if state.hp != hp { state.hp = hp }
        if state.maxHP != maxHP { state.maxHP = maxHP }
        if abs(state.dashCharge - dashCharge) > 0.02 || force {
            state.dashCharge = dashCharge
        }
        if state.maxDashCharges != maxDashCharges { state.maxDashCharges = maxDashCharges }
        if state.runDust != runDust { state.runDust = runDust }
        if force {
            state.activePerks = perks
        }
    }

    // MARK: - Zero-Allocation Pooled VFX Spawners

    private func addShake(_ amount: CGFloat) {
        shakeStrength = min(14.0, max(shakeStrength, amount))
    }

    private func spawnBurst(at pos: CGPoint, color: UIColor, count: Int, speedRange: ClosedRange<CGFloat>) {
        guard !particlePool.isEmpty else { return }
        let clampedCount = min(count, 16)
        for _ in 0..<clampedCount {
            let idx = particleCursor
            particleCursor = (particleCursor + 1) % particlePool.count
            let a = Self.safeRandom(0, CGFloat.pi * 2)
            let spd = Self.safeRandom(speedRange.lowerBound, speedRange.upperBound)
            let life = Self.safeRandom(0.20, 0.38)
            let dim = Self.safeRandom(5.5, 10.5)

            particlePool[idx].active = true
            particlePool[idx].pos = pos
            particlePool[idx].vx = cos(a) * spd
            particlePool[idx].vy = sin(a) * spd
            particlePool[idx].life = life
            particlePool[idx].maxLife = life
            particlePool[idx].baseSize = dim

            let n = particlePool[idx].node
            n.position = pos
            n.color = color
            n.alpha = 1.0
            n.size = CGSize(width: dim, height: dim)
            n.isHidden = false
        }
    }

    private func spawnRing(at pos: CGPoint, color: UIColor, startR: CGFloat, endR: CGFloat, duration: TimeInterval) {
        guard !ringPool.isEmpty else { return }
        let idx = ringCursor
        ringCursor = (ringCursor + 1) % ringPool.count

        let startDim = max(12, startR * 2.0)
        let endDim = max(startDim + 8, endR * 2.0)
        let dur = CGFloat(duration)

        ringPool[idx].active = true
        ringPool[idx].life = dur
        ringPool[idx].maxLife = dur
        ringPool[idx].startSize = startDim
        ringPool[idx].endSize = endDim

        let n = ringPool[idx].node
        n.position = pos
        n.color = color
        n.alpha = 0.88
        n.size = CGSize(width: startDim, height: startDim)
        n.isHidden = false
    }

    private func spawnLightningArc(from a: CGPoint, to b: CGPoint) {
        guard !boltPool.isEmpty else { return }
        let steps = 4
        var prev = a
        for i in 1...steps {
            let t = CGFloat(i) / CGFloat(steps)
            let next: CGPoint = (i == steps)
                ? b
                : CGPoint(
                    x: a.x + (b.x - a.x) * t + Self.safeRandom(-12, 12),
                    y: a.y + (b.y - a.y) * t + Self.safeRandom(-12, 12)
                )
            let dx = next.x - prev.x
            let dy = next.y - prev.y
            let len = max(2, hypot(dx, dy))

            let idx = boltCursor
            boltCursor = (boltCursor + 1) % boltPool.count
            boltPool[idx].active = true
            boltPool[idx].life = 0.16
            boltPool[idx].maxLife = 0.16

            let seg = boltPool[idx].node
            seg.position = prev
            seg.zRotation = atan2(dy, dx)
            seg.size = CGSize(width: len, height: 3.8)
            seg.alpha = 1.0
            seg.isHidden = false
            prev = next
        }
    }

    private func spawnFloatingText(_ text: String, at pos: CGPoint, color: UIColor, size: CGFloat, priority: Bool = false) {
        guard !labelPool.isEmpty else { return }
        // Throttle non-priority score popups during massive chain explosions so CoreText never stutters
        if !priority && elapsedRealTime - lastScorePopupTime < 0.075 {
            return
        }
        if !priority {
            lastScorePopupTime = elapsedRealTime
        }

        let idx = labelCursor
        labelCursor = (labelCursor + 1) % labelPool.count

        let startY = pos.y + 12
        labelPool[idx].active = true
        labelPool[idx].life = 0.56
        labelPool[idx].maxLife = 0.56
        labelPool[idx].startY = startY

        let lbl = labelPool[idx].node
        lbl.text = text
        lbl.fontSize = size
        lbl.fontColor = color
        lbl.position = CGPoint(x: pos.x, y: startY)
        lbl.alpha = 1.0
        lbl.isHidden = false
    }

    private func positionBeam(_ beam: SKSpriteNode, from origin: CGPoint, angle: CGFloat, thickness: CGFloat, color: UIColor, alpha: CGFloat) {
        beam.position = origin
        beam.zRotation = angle
        beam.size = CGSize(width: 900, height: thickness)
        beam.color = color
        beam.alpha = alpha
        beam.isHidden = false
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
            e.laserSprite?.removeFromParent()
            for b in e.bossLaserSprites { b.removeFromParent() }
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

    // MARK: - Colors, Math & Pre-Baked Textures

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

    private static func safeRandom(_ a: CGFloat, _ b: CGFloat) -> CGFloat {
        let lo = min(a, b)
        let hi = max(a, b)
        if hi - lo < 0.0001 { return lo }
        return CGFloat.random(in: lo...hi)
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

    private static func makePolygonSpriteTexture(
        path: CGPath,
        stroke: UIColor,
        fill: UIColor,
        coreRadius: CGFloat,
        coreColor: UIColor,
        lineWidth: CGFloat,
        canvasDim: CGFloat
    ) -> SKTexture {
        let fmt = UIGraphicsImageRendererFormat()
        fmt.scale = 2.0
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: canvasDim, height: canvasDim), format: fmt)
        let img = renderer.image { ctx in
            let cg = ctx.cgContext
            cg.translateBy(x: canvasDim * 0.5, y: canvasDim * 0.5)
            cg.scaleBy(x: 1, y: -1)

            cg.addPath(path)
            cg.setFillColor(fill.cgColor)
            cg.fillPath()

            cg.addPath(path)
            cg.setStrokeColor(stroke.cgColor)
            cg.setLineWidth(lineWidth)
            cg.setLineJoin(.round)
            cg.strokePath()

            if coreRadius > 0 {
                let r = CGRect(x: -coreRadius, y: -coreRadius, width: coreRadius * 2, height: coreRadius * 2)
                cg.setFillColor(coreColor.cgColor)
                cg.fillEllipse(in: r)
            }
        }
        return SKTexture(image: img)
    }

    private static func makeStarSpriteTexture(
        points: Int, outerR: CGFloat, innerR: CGFloat, stroke: UIColor, fill: UIColor, lineWidth: CGFloat, canvasDim: CGFloat
    ) -> SKTexture {
        return makePolygonSpriteTexture(
            path: makeStarPath(points: points, outerR: outerR, innerR: innerR),
            stroke: stroke,
            fill: fill,
            coreRadius: 0,
            coreColor: .clear,
            lineWidth: lineWidth,
            canvasDim: canvasDim
        )
    }

    private static func makeShieldArcTexture() -> SKTexture {
        let dim: CGFloat = 68
        let fmt = UIGraphicsImageRendererFormat()
        fmt.scale = 2.0
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: dim, height: dim), format: fmt)
        let img = renderer.image { ctx in
            let cg = ctx.cgContext
            cg.translateBy(x: dim * 0.5, y: dim * 0.5)
            cg.scaleBy(x: 1, y: -1)
            let arc = UIBezierPath(arcCenter: .zero, radius: 26, startAngle: -1.31, endAngle: 1.31, clockwise: true)
            cg.addPath(arc.cgPath)
            cg.setStrokeColor(UIColor(hex: 0xFFD24D, alpha: 0.35).cgColor)
            cg.setLineWidth(9.0)
            cg.setLineCap(.round)
            cg.strokePath()

            cg.addPath(arc.cgPath)
            cg.setStrokeColor(UIColor(hex: 0xFFD24D).cgColor)
            cg.setLineWidth(4.0)
            cg.setLineCap(.round)
            cg.strokePath()
        }
        return SKTexture(image: img)
    }

    private static func makeOrbTexture() -> SKTexture {
        let dim: CGFloat = 48
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: dim, height: dim))
        let img = renderer.image { ctx in
            let cg = ctx.cgContext
            let c = CGPoint(x: dim * 0.5, y: dim * 0.5)
            let colors = [
                UIColor.white.cgColor,
                UIColor.white.withAlphaComponent(0.75).cgColor,
                UIColor.white.withAlphaComponent(0.0).cgColor
            ] as CFArray
            let locs: [CGFloat] = [0.0, 0.38, 1.0]
            if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: locs) {
                cg.drawRadialGradient(grad, startCenter: c, startRadius: 0, endCenter: c, endRadius: dim * 0.5, options: [])
            }
        }
        return SKTexture(image: img)
    }

    private static func makeRadialGlowTexture() -> SKTexture {
        let dim: CGFloat = 96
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
        let dim: CGFloat = 48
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

    private static func makeRingTexture() -> SKTexture {
        let dim: CGFloat = 96
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: dim, height: dim))
        let img = renderer.image { ctx in
            let cg = ctx.cgContext
            let rect = CGRect(x: 8, y: 8, width: dim - 16, height: dim - 16)
            cg.setStrokeColor(UIColor.white.withAlphaComponent(0.32).cgColor)
            cg.setLineWidth(9)
            cg.strokeEllipse(in: rect)
            cg.setStrokeColor(UIColor.white.cgColor)
            cg.setLineWidth(3.5)
            cg.strokeEllipse(in: rect)
        }
        return SKTexture(image: img)
    }

    private static func makeBeamTexture() -> SKTexture {
        let w: CGFloat = 16
        let h: CGFloat = 24
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: w, height: h))
        let img = renderer.image { ctx in
            let cg = ctx.cgContext
            let colors = [
                UIColor.white.withAlphaComponent(0.0).cgColor,
                UIColor.white.withAlphaComponent(0.85).cgColor,
                UIColor.white.withAlphaComponent(1.0).cgColor,
                UIColor.white.withAlphaComponent(0.85).cgColor,
                UIColor.white.withAlphaComponent(0.0).cgColor
            ] as CFArray
            let locs: [CGFloat] = [0.0, 0.35, 0.5, 0.65, 1.0]
            if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: locs) {
                cg.drawLinearGradient(grad, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: h), options: [])
            }
        }
        return SKTexture(image: img)
    }
}
