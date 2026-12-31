import Foundation

// MARK: - Visual Atlas Pack Models (Atlas Tab: Scenes · Forces · Storyboards)

public enum VerbPhysicsMotionKind: String, Codable, CaseIterable, Hashable, Sendable {
    case reachShift = "reach-shift"
    case grabDraw = "grab-draw"
    case forgeNew = "forge-new"
    case holdInside = "hold-inside"
    case moveAway = "move-away"
    case moveToward = "move-toward"
    // Expansion 6 Core Verbs (PUT · GIVE · KEEP · TURN · PICK · LOOK)
    case placeSet = "place-set"
    case handOver = "hand-over"
    case sustainLoop = "sustain-loop"
    case pivotFlip = "pivot-flip"
    case pluckSelect = "pluck-select"
    case beamFocus = "beam-focus"
}

public struct VerbPhysicsCard: Codable, Identifiable, Hashable, Sendable {
    public let verb: VerbID
    public let archetypeEn: String
    public let archetypeVi: String
    public let mentalRuleEn: String
    public let mentalRuleVi: String
    public let motionKind: VerbPhysicsMotionKind
    public let featuredPhraseIds: [String]

    public var id: String { verb.rawValue }

    public init(
        verb: VerbID,
        archetypeEn: String,
        archetypeVi: String,
        mentalRuleEn: String,
        mentalRuleVi: String,
        motionKind: VerbPhysicsMotionKind,
        featuredPhraseIds: [String]
    ) {
        self.verb = verb
        self.archetypeEn = archetypeEn
        self.archetypeVi = archetypeVi
        self.mentalRuleEn = mentalRuleEn
        self.mentalRuleVi = mentalRuleVi
        self.motionKind = motionKind
        self.featuredPhraseIds = featuredPhraseIds
    }
}

// MARK: - Style 1: Illustrated Life Scenes with Spatial Hotspots

public struct SceneHotspot: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let phraseId: String
    public let x: Double          // Normalized 0.05 ... 0.95
    public let y: Double          // Normalized 0.05 ... 0.95
    public let enCue: String      // Short 4-7 word English visual trigger

    public init(
        id: String,
        phraseId: String,
        x: Double,
        y: Double,
        enCue: String
    ) {
        self.id = id
        self.phraseId = phraseId
        self.x = x
        self.y = y
        self.enCue = enCue
    }
}

public struct IllustratedScene: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let subtitleEn: String
    public let subtitleVi: String
    public let imageName: String
    public let palette: PaletteColorKey
    public let hotspots: [SceneHotspot]

    public init(
        id: String,
        title: String,
        subtitleEn: String,
        subtitleVi: String,
        imageName: String,
        palette: PaletteColorKey,
        hotspots: [SceneHotspot]
    ) {
        self.id = id
        self.title = title
        self.subtitleEn = subtitleEn
        self.subtitleVi = subtitleVi
        self.imageName = imageName
        self.palette = palette
        self.hotspots = hotspots
    }
}

// MARK: - Style 2: Animated Geometric Force Diagrams

public enum ForceDiagramKind: String, Codable, CaseIterable, Hashable, Sendable {
    // Space & Vehicles
    case stepOntoDeck = "step-onto-deck"
    case stepOffDeck = "step-off-deck"
    case enterBox = "enter-box"
    case exitBox = "exit-box"
    case pinDestination = "pin-destination"
    case directHomeBeacon = "direct-home-beacon"

    // Time Physics
    case openSlot = "open-slot"
    case flowingHourglass = "flowing-hourglass"
    case carvePackedSlot = "carve-packed-slot"
    case calmSlowWave = "calm-slow-wave"

    // Obstacles & Momentum
    case suddenSpike = "sudden-spike"
    case jammedGears = "jammed-gears"
    case darkTunnelWalk = "dark-tunnel-walk"
    case hopOverWall = "hop-over-wall"
    case breakIntoLight = "break-into-light"
    case orbitBackToCorner = "orbit-back-to-corner"

    // Look & Review Depth
    case quickGlanceRay = "quick-glance-ray"
    case focusedLens = "focused-lens"
    case capturePins = "capture-pins"
    case lineScanBeam = "line-scan-beam"
    case stackXRay = "stack-x-ray"

    // Idea -> Decision Pipeline
    case blankFog = "blank-fog"
    case radarRipple = "radar-ripple"
    case risingSpark = "rising-spark"
    case uTurnFork = "u-turn-fork"
    case convergingLock = "converging-lock"
    case launchArrow = "launch-arrow"

    // Perspective Vectors (Host <-> Guest & Social)
    case arrowIntoHome = "arrow-into-home"
    case homeWelcomeRing = "home-welcome-ring"
    case doubleExitHome = "double-exit-home"
    case leadingArcOut = "leading-arc-out"
    case pingPongWave = "ping-pong-wave"

    // Agency & Effort
    case delegatedGear = "delegated-gear"
    case finishTapeCross = "finish-tape-cross"
    case uphillPush = "uphill-push"
    case generousDetour = "generous-detour"

    // Opportunity & Risk
    case openWindow = "open-window"
    case gentleDip = "gentle-dip"
    case leapGap = "leap-gap"
    case rocketTarget = "rocket-target"

    // Health & Energy Wave
    case dippingWave = "dipping-wave"
    case heavyJaggedLoad = "heavy-jagged-load"
    case pauseBars = "pause-bars"
    case gentleFlatWave = "gentle-flat-wave"
    case risingRecovery = "rising-recovery"

    // Mistake & Repair
    case derailedTrack = "derailed-track"
    case crackLine = "crack-line"
    case deflectShield = "deflect-shield"
    case fillMissingPiece = "fill-missing-piece"
    case bridgeToPerson = "bridge-to-person"

    // Skill & Habit Curve
    case plantSeed = "plant-seed"
    case magneticPull = "magnetic-pull"
    case alignWaves = "align-waves"
    case clickBalance = "click-balance"
    case ascendingSteps = "ascending-steps"

    // Back Direction Quartet
    case reverseItemReturn = "reverse-item-return"
    case retreatAway = "retreat-away"
    case returnToCenter = "return-to-center"

    // Devices, Switches, Placement & Expansion Forces (PUT / TURN / PICK / GIVE / KEEP / LOOK + Full 195 Coverage)
    case switchFlipOn = "switch-flip-on"
    case switchFlipOff = "switch-flip-off"
    case dialBoostUp = "dial-boost-up"
    case dialLowerDown = "dial-lower-down"
    case placeDownPad = "place-down-pad"
    case tuckIntoDrawer = "tuck-into-drawer"
    case snapPiecesTogether = "snap-pieces-together"
    case drapeLayerOn = "drape-layer-on"
    case pushLaterClock = "push-later-clock"
    case endureHeavyWaves = "endure-heavy-waves"
    case liftFromCluster = "lift-from-cluster"
    case swoopGrabGo = "swoop-grab-go"
    case carPickupArc = "car-pickup-arc"
    case absorbAirSparks = "absorb-air-sparks"
    case releaseDropFlag = "release-drop-flag"
    case lendHelpingArc = "lend-helping-arc"
    case bendYieldWall = "bend-yield-wall"
    case ringSignalWave = "ring-signal-wave"
    case watchfulEyeArc = "watchful-eye-arc"
    case paceSyncRunners = "pace-sync-runners"
    case lockedVaultDot = "locked-vault-dot"
    case searchRadarSweep = "search-radar-sweep"
    case horizonLookAhead = "horizon-look-ahead"
    case twistRevealFlip = "twist-reveal-flip"
    case splitScalesTilt = "split-scales-tilt"
    case spotlightFrame = "spotlight-frame"
    case burstSpikeWave = "burst-spike-wave"
    case magnetBondTwo = "magnet-bond-two"
    case rippleImpactRings = "ripple-impact-rings"
    case crossroadsCompass = "crossroads-compass"
}

public struct ForceDiagramItem: Codable, Identifiable, Hashable, Sendable {
    public let phraseId: String
    public let diagramKind: ForceDiagramKind
    public let shortLabelEn: String
    public let enCue: String
    public let microContrastEn: String

    public var id: String { phraseId }

    public init(
        phraseId: String,
        diagramKind: ForceDiagramKind,
        shortLabelEn: String,
        enCue: String,
        microContrastEn: String
    ) {
        self.phraseId = phraseId
        self.diagramKind = diagramKind
        self.shortLabelEn = shortLabelEn
        self.enCue = enCue
        self.microContrastEn = microContrastEn
    }
}

public struct ForceDiagramBoard: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let subtitleEn: String
    public let subtitleVi: String
    public let leftAnchorEn: String
    public let rightAnchorEn: String
    public let items: [ForceDiagramItem]

    public init(
        id: String,
        title: String,
        subtitleEn: String,
        subtitleVi: String,
        leftAnchorEn: String,
        rightAnchorEn: String,
        items: [ForceDiagramItem]
    ) {
        self.id = id
        self.title = title
        self.subtitleEn = subtitleEn
        self.subtitleVi = subtitleVi
        self.leftAnchorEn = leftAnchorEn
        self.rightAnchorEn = rightAnchorEn
        self.items = items
    }
}

// MARK: - Style 3: Silent 3-Panel Comic Storyboards

public struct StoryboardPanel: Codable, Identifiable, Hashable, Sendable {
    public let index: Int
    public let imageName: String
    public let enCue: String

    public var id: Int { index }

    public init(index: Int, imageName: String, enCue: String) {
        self.index = index
        self.imageName = imageName
        self.enCue = enCue
    }
}

public struct VisualStoryboard: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let chainId: String
    public let moodTagEn: String
    public let panels: [StoryboardPanel]

    public init(
        id: String,
        chainId: String,
        moodTagEn: String,
        panels: [StoryboardPanel]
    ) {
        self.id = id
        self.chainId = chainId
        self.moodTagEn = moodTagEn
        self.panels = panels
    }
}

// MARK: - Root Visual Atlas Pack

public struct VisualAtlasPack: Codable, Hashable, Sendable {
    public let verbPhysics: [VerbPhysicsCard]
    public let scenes: [IllustratedScene]
    public let forceBoards: [ForceDiagramBoard]
    public let storyboards: [VisualStoryboard]
    public let phraseCues: [String: String]?

    public static let empty = VisualAtlasPack(
        verbPhysics: [],
        scenes: [],
        forceBoards: [],
        storyboards: [],
        phraseCues: nil
    )

    public var isEmpty: Bool {
        verbPhysics.isEmpty && scenes.isEmpty && forceBoards.isEmpty && storyboards.isEmpty
    }

    public init(
        verbPhysics: [VerbPhysicsCard],
        scenes: [IllustratedScene],
        forceBoards: [ForceDiagramBoard],
        storyboards: [VisualStoryboard],
        phraseCues: [String: String]? = nil
    ) {
        self.verbPhysics = verbPhysics
        self.scenes = scenes
        self.forceBoards = forceBoards
        self.storyboards = storyboards
        self.phraseCues = phraseCues
    }
}
