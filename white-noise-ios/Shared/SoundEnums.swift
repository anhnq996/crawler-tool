import Foundation

public enum SoundCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case noiseColor
    case nature
    case mechanical
    case soothing

    public var id: String { rawValue }

    public var sfSymbol: String {
        switch self {
        case .noiseColor: return "waveform"
        case .nature: return "cloud.rain.fill"
        case .mechanical: return "fan.fill"
        case .soothing: return "heart.circle.fill"
        }
    }

    public func localizedTitle(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .noiseColor: return L10n.tr("Color Noise", locale: locale)
        case .nature: return L10n.tr("Nature", locale: locale)
        case .mechanical: return L10n.tr("Ambient Fan & Cabin", locale: locale)
        case .soothing: return L10n.tr("Infant & Comfort", locale: locale)
        }
    }
}

public enum ProceduralSoundType: String, Codable, CaseIterable, Identifiable, Sendable {
    case whiteNoise
    case pinkNoise
    case brownNoise
    case greenNoise
    case boxFan
    case rain
    case oceanSurf
    case cabinDrone
    case wombHeartbeat

    public var id: String { rawValue }

    public var isProOnly: Bool {
        switch self {
        case .whiteNoise, .pinkNoise, .brownNoise, .greenNoise, .boxFan:
            return false
        case .rain, .oceanSurf, .cabinDrone, .wombHeartbeat:
            return true
        }
    }

    public var category: SoundCategory {
        switch self {
        case .whiteNoise, .pinkNoise, .brownNoise, .greenNoise:
            return .noiseColor
        case .rain, .oceanSurf:
            return .nature
        case .boxFan, .cabinDrone:
            return .mechanical
        case .wombHeartbeat:
            return .soothing
        }
    }

    public var sfSymbol: String {
        switch self {
        case .whiteNoise: return "speaker.wave.2.fill"
        case .pinkNoise: return "waveform.path"
        case .brownNoise: return "water.waves"
        case .greenNoise: return "leaf.fill"
        case .boxFan: return "fan.fill"
        case .rain: return "cloud.rain.fill"
        case .oceanSurf: return "wind"
        case .cabinDrone: return "airplane"
        case .wombHeartbeat: return "heart.fill"
        }
    }

    public var accentColorHex: String {
        switch self {
        case .whiteNoise: return "#94A3B8"
        case .pinkNoise: return "#F472B6"
        case .brownNoise: return "#D97706"
        case .greenNoise: return "#10B981"
        case .boxFan: return "#38BDF8"
        case .rain: return "#60A5FA"
        case .oceanSurf: return "#06B6D4"
        case .cabinDrone: return "#818CF8"
        case .wombHeartbeat: return "#FB7185"
        }
    }

    public var defaultVolume: Double {
        switch self {
        case .whiteNoise: return 0.58
        case .pinkNoise: return 0.68
        case .brownNoise: return 0.72
        case .greenNoise: return 0.70
        case .boxFan: return 0.65
        case .rain: return 0.68
        case .oceanSurf: return 0.68
        case .cabinDrone: return 0.66
        case .wombHeartbeat: return 0.72
        }
    }

    public func localizedTitle(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .whiteNoise: return L10n.tr("White Noise", locale: locale)
        case .pinkNoise: return L10n.tr("Pink Noise", locale: locale)
        case .brownNoise: return L10n.tr("Brown Noise", locale: locale)
        case .greenNoise: return L10n.tr("Green Noise", locale: locale)
        case .boxFan: return L10n.tr("Box Fan", locale: locale)
        case .rain: return L10n.tr("Steady Rain", locale: locale)
        case .oceanSurf: return L10n.tr("Ocean Surf", locale: locale)
        case .cabinDrone: return L10n.tr("Cabin Drone", locale: locale)
        case .wombHeartbeat: return L10n.tr("Womb & Heartbeat", locale: locale)
        }
    }

    public func localizedSubtitle(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .whiteNoise:
            return L10n.tr("Crisp flat masking spectrum for sudden street or hallway sounds.", locale: locale)
        case .pinkNoise:
            return L10n.tr("Voss-McCartney -3 dB/oct balance tailored for natural deep sleep.", locale: locale)
        case .brownNoise:
            return L10n.tr("Warm -6 dB/oct low rumble ideal for bass blocking & ADHD focus.", locale: locale)
        case .greenNoise:
            return L10n.tr("500 Hz mid-band foliage warmth gentle on tired ears & tinnitus.", locale: locale)
        case .boxFan:
            return L10n.tr("Steady mechanical bedroom airflow with subtle blade modulation.", locale: locale)
        case .rain:
            return L10n.tr("Seamless procedural rainfall with randomized roof droplets.", locale: locale)
        case .oceanSurf:
            return L10n.tr("Slow rolling shore swells synthesized continuously with zero loops.", locale: locale)
        case .cabinDrone:
            return L10n.tr("Pressurized aircraft hum & steady cabin ventilation wash.", locale: locale)
        case .wombHeartbeat:
            return L10n.tr("Muffled low-pass pulse at 64 BPM for infant soothing.", locale: locale)
        }
    }

    public func spectralTag(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .whiteNoise: return L10n.tr("0 dB/oct Flat", locale: locale)
        case .pinkNoise: return L10n.tr("-3 dB/oct Pink", locale: locale)
        case .brownNoise: return L10n.tr("-6 dB/oct Deep", locale: locale)
        case .greenNoise: return L10n.tr("500 Hz Nature", locale: locale)
        case .boxFan: return L10n.tr("58 Hz Airflow", locale: locale)
        case .rain: return L10n.tr("Droplet DSP", locale: locale)
        case .oceanSurf: return L10n.tr("Dual Swell LFO", locale: locale)
        case .cabinDrone: return L10n.tr("92 Hz Turbine", locale: locale)
        case .wombHeartbeat: return L10n.tr("64 BPM Pulse", locale: locale)
        }
    }
}

public enum PresetCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case sleep
    case baby
    case tinnitus
    case focus
    case custom

    public var id: String { rawValue }

    public var isProCategory: Bool {
        switch self {
        case .baby, .tinnitus:
            return true
        case .sleep, .focus, .custom:
            return false
        }
    }

    public var sfSymbol: String {
        switch self {
        case .sleep: return "moon.stars.fill"
        case .baby: return "moon.zzz.fill"
        case .tinnitus: return "waveform.path.ecg"
        case .focus: return "sparkles"
        case .custom: return "slider.horizontal.3"
        }
    }

    public func localizedTitle(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .sleep: return L10n.tr("Sleep", locale: locale)
        case .baby: return L10n.tr("Baby & Nursery", locale: locale)
        case .tinnitus: return L10n.tr("Tinnitus Relief", locale: locale)
        case .focus: return L10n.tr("Focus", locale: locale)
        case .custom: return L10n.tr("My Mixes", locale: locale)
        }
    }
}

public enum SleepTimerPreset: String, Codable, CaseIterable, Identifiable, Sendable {
    case minutes15
    case minutes30
    case minutes45
    case minutes60
    case minutes90
    case hours8
    case continuous

    public var id: String { rawValue }

    public var minutes: Int? {
        switch self {
        case .minutes15: return 15
        case .minutes30: return 30
        case .minutes45: return 45
        case .minutes60: return 60
        case .minutes90: return 90
        case .hours8: return 480
        case .continuous: return nil
        }
    }

    public var durationSeconds: TimeInterval? {
        guard let minutes else { return nil }
        return TimeInterval(minutes * 60)
    }

    public func localizedTitle(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .minutes15: return L10n.tr("15 min", locale: locale)
        case .minutes30: return L10n.tr("30 min", locale: locale)
        case .minutes45: return L10n.tr("45 min", locale: locale)
        case .minutes60: return L10n.tr("60 min", locale: locale)
        case .minutes90: return L10n.tr("90 min", locale: locale)
        case .hours8: return L10n.tr("8 hrs", locale: locale)
        case .continuous: return L10n.tr("All Night", locale: locale)
        }
    }
}

public enum ToneEQPreset: String, Codable, CaseIterable, Identifiable, Sendable {
    case flat
    case warmSleep
    case babySoft
    case tinnitusRelief
    case brightMasking

    public var id: String { rawValue }

    public var gainsDB: (low: Double, mid: Double, high: Double) {
        switch self {
        case .flat: return (0.0, 0.0, 0.0)
        case .warmSleep: return (3.5, -1.5, -5.5)
        case .babySoft: return (2.0, -3.0, -8.0)
        case .tinnitusRelief: return (1.5, 2.5, -4.0)
        case .brightMasking: return (-2.0, 1.5, 4.0)
        }
    }

    public func localizedTitle(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .flat: return L10n.tr("Flat", locale: locale)
        case .warmSleep: return L10n.tr("Warm Sleep", locale: locale)
        case .babySoft: return L10n.tr("Nursery Soft", locale: locale)
        case .tinnitusRelief: return L10n.tr("Tinnitus Notch", locale: locale)
        case .brightMasking: return L10n.tr("Crisp Mask", locale: locale)
        }
    }
}

public enum SleepFadeCurve: String, Codable, CaseIterable, Identifiable, Sendable {
    case smoothCosine
    case linear

    public var id: String { rawValue }

    public func localizedTitle(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .smoothCosine: return L10n.tr("Smooth S-Curve", locale: locale)
        case .linear: return L10n.tr("Linear Ramp", locale: locale)
        }
    }

    /// Evaluates normalized envelope progress `t` in `[0, 1]` -> gain in `[0, 1]`.
    public func evaluate(progress: Double) -> Double {
        let clamped = min(1.0, max(0.0, progress))
        switch self {
        case .linear:
            return clamped
        case .smoothCosine:
            return 0.5 - 0.5 * cos(clamped * .pi)
        }
    }
}

public struct SoundLayerConfig: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var soundType: ProceduralSoundType
    public var volume: Double
    public var isMuted: Bool
    public var lowGainDB: Double
    public var midGainDB: Double
    public var highGainDB: Double

    public init(
        id: UUID = UUID(),
        soundType: ProceduralSoundType,
        volume: Double? = nil,
        isMuted: Bool = false,
        lowGainDB: Double = 0.0,
        midGainDB: Double = 0.0,
        highGainDB: Double = 0.0
    ) {
        self.id = id
        self.soundType = soundType
        self.volume = min(1.0, max(0.0, volume ?? soundType.defaultVolume))
        self.isMuted = isMuted
        self.lowGainDB = min(AppConstants.maxEQGainDB, max(AppConstants.minEQGainDB, lowGainDB))
        self.midGainDB = min(AppConstants.maxEQGainDB, max(AppConstants.minEQGainDB, midGainDB))
        self.highGainDB = min(AppConstants.maxEQGainDB, max(AppConstants.minEQGainDB, highGainDB))
    }

    public mutating func applyEQPreset(_ preset: ToneEQPreset) {
        let g = preset.gainsDB
        lowGainDB = g.low
        midGainDB = g.mid
        highGainDB = g.high
    }

    public var hasCustomEQ: Bool {
        abs(lowGainDB) >= 0.1 || abs(midGainDB) >= 0.1 || abs(highGainDB) >= 0.1
    }
}
