import Foundation

public enum SoundCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case noiseColor
    case rainStorm
    case nature
    case cozyFire
    case mechanical
    case soothing

    public var id: String { rawValue }

    public var sfSymbol: String {
        switch self {
        case .noiseColor: return "waveform"
        case .rainStorm: return "cloud.rain.fill"
        case .nature: return "leaf.fill"
        case .cozyFire: return "flame.fill"
        case .mechanical: return "fan.fill"
        case .soothing: return "heart.circle.fill"
        }
    }

    public func localizedTitle(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .noiseColor: return L10n.tr("Color Noise", locale: locale)
        case .rainStorm: return L10n.tr("Rain & Storm", locale: locale)
        case .nature: return L10n.tr("Water & Nature", locale: locale)
        case .cozyFire: return L10n.tr("Fire & Cozy", locale: locale)
        case .mechanical: return L10n.tr("Fans & Travel", locale: locale)
        case .soothing: return L10n.tr("Baby & Melodies", locale: locale)
        }
    }
}

public enum ProceduralSoundType: String, Codable, CaseIterable, Identifiable, Sendable {
    // Color Noise (4 Free DSP)
    case whiteNoise
    case pinkNoise
    case brownNoise
    case greenNoise

    // Rain & Storm (1 Free + 4 Pro Field Recordings)
    case rain
    case rainOnWindow
    case heavyRain
    case rainOnPorchRoof
    case distantThunder

    // Water & Nature (2 Free + 3 Pro Field Recordings)
    case oceanSurf
    case pineForestBreeze
    case forestStream
    case nightCrickets
    case morningBirds

    // Fire & Cozy (3 Pro Field Recordings)
    case cozyFireplace
    case coffeeShop
    case purringCat

    // Fans & Travel (1 Free DSP + 4 Pro Field Recordings)
    case boxFan
    case airConditioner
    case clothesDryer
    case cabinDrone
    case nightTrain

    // Baby & Melodies (1 Free DSP + 2 Pro Field Recordings)
    case wombHeartbeat
    case warmPiano
    case deepSleepDrone

    public var id: String { rawValue }

    public var isProOnly: Bool {
        switch self {
        case .whiteNoise, .pinkNoise, .brownNoise, .greenNoise,
             .rain, .oceanSurf, .pineForestBreeze, .boxFan, .wombHeartbeat:
            return false
        case .rainOnWindow, .heavyRain, .rainOnPorchRoof, .distantThunder,
             .forestStream, .nightCrickets, .morningBirds,
             .cozyFireplace, .coffeeShop, .purringCat,
             .airConditioner, .clothesDryer, .cabinDrone, .nightTrain,
             .warmPiano, .deepSleepDrone:
            return true
        }
    }

    public var audioResourceName: String? {
        switch self {
        case .whiteNoise, .pinkNoise, .brownNoise, .greenNoise, .boxFan, .wombHeartbeat:
            return nil
        case .rain: return "01_gentle_rain"
        case .rainOnWindow: return "02_rain_on_window"
        case .heavyRain: return "03_heavy_rain"
        case .rainOnPorchRoof: return "04_rain_on_porch_roof"
        case .distantThunder: return "05_distant_thunder"
        case .oceanSurf: return "06_ocean_waves"
        case .forestStream: return "07_forest_stream"
        case .pineForestBreeze: return "08_pine_forest_breeze"
        case .nightCrickets: return "09_night_crickets"
        case .morningBirds: return "10_morning_birds"
        case .cozyFireplace: return "11_cozy_fireplace"
        case .coffeeShop: return "12_coffee_shop"
        case .purringCat: return "13_purring_cat"
        case .airConditioner: return "14_air_conditioner"
        case .clothesDryer: return "15_clothes_dryer"
        case .cabinDrone: return "16_airplane_cabin"
        case .nightTrain: return "17_night_train"
        case .warmPiano: return "18_warm_piano_lullaby"
        case .deepSleepDrone: return "19_deep_sleep_drone"
        }
    }

    public var isFieldRecording: Bool {
        audioResourceName != nil
    }

    public var category: SoundCategory {
        switch self {
        case .whiteNoise, .pinkNoise, .brownNoise, .greenNoise:
            return .noiseColor
        case .rain, .rainOnWindow, .heavyRain, .rainOnPorchRoof, .distantThunder:
            return .rainStorm
        case .oceanSurf, .pineForestBreeze, .forestStream, .nightCrickets, .morningBirds:
            return .nature
        case .cozyFireplace, .coffeeShop, .purringCat:
            return .cozyFire
        case .boxFan, .airConditioner, .clothesDryer, .cabinDrone, .nightTrain:
            return .mechanical
        case .wombHeartbeat, .warmPiano, .deepSleepDrone:
            return .soothing
        }
    }

    public var sfSymbol: String {
        switch self {
        case .whiteNoise: return "speaker.wave.2.fill"
        case .pinkNoise: return "waveform.path"
        case .brownNoise: return "waveform.circle.fill"
        case .greenNoise: return "leaf.circle.fill"
        case .rain: return "cloud.rain.fill"
        case .rainOnWindow: return "window.vertical.closed"
        case .heavyRain: return "cloud.heavyrain.fill"
        case .rainOnPorchRoof: return "house.fill"
        case .distantThunder: return "cloud.bolt.rain.fill"
        case .oceanSurf: return "water.waves"
        case .pineForestBreeze: return "wind"
        case .forestStream: return "drop.fill"
        case .nightCrickets: return "moon.stars.fill"
        case .morningBirds: return "bird.fill"
        case .cozyFireplace: return "flame.fill"
        case .coffeeShop: return "cup.and.saucer.fill"
        case .purringCat: return "cat.fill"
        case .boxFan: return "fan.fill"
        case .airConditioner: return "wind.snow"
        case .clothesDryer: return "washer.fill"
        case .cabinDrone: return "airplane"
        case .nightTrain: return "tram.fill"
        case .wombHeartbeat: return "heart.fill"
        case .warmPiano: return "pianokeys"
        case .deepSleepDrone: return "sparkles"
        }
    }

    public var accentColorHex: String {
        switch self {
        case .whiteNoise: return "#94A3B8"
        case .pinkNoise: return "#F472B6"
        case .brownNoise: return "#D97706"
        case .greenNoise: return "#10B981"
        case .rain: return "#60A5FA"
        case .rainOnWindow: return "#3B82F6"
        case .heavyRain: return "#2563EB"
        case .rainOnPorchRoof: return "#0EA5E9"
        case .distantThunder: return "#6366F1"
        case .oceanSurf: return "#06B6D4"
        case .pineForestBreeze: return "#34D399"
        case .forestStream: return "#14B8A6"
        case .nightCrickets: return "#8B5CF6"
        case .morningBirds: return "#22C55E"
        case .cozyFireplace: return "#F97316"
        case .coffeeShop: return "#B45309"
        case .purringCat: return "#FB923C"
        case .boxFan: return "#38BDF8"
        case .airConditioner: return "#0284C7"
        case .clothesDryer: return "#64748B"
        case .cabinDrone: return "#818CF8"
        case .nightTrain: return "#6D28D9"
        case .wombHeartbeat: return "#FB7185"
        case .warmPiano: return "#EC4899"
        case .deepSleepDrone: return "#4F46E5"
        }
    }

    public var defaultVolume: Double {
        switch self {
        case .whiteNoise: return 0.56
        case .pinkNoise: return 0.68
        case .brownNoise: return 0.72
        case .greenNoise: return 0.70
        case .rain: return 0.72
        case .rainOnWindow: return 0.72
        case .heavyRain: return 0.68
        case .rainOnPorchRoof: return 0.72
        case .distantThunder: return 0.55
        case .oceanSurf: return 0.70
        case .pineForestBreeze: return 0.68
        case .forestStream: return 0.70
        case .nightCrickets: return 0.62
        case .morningBirds: return 0.60
        case .cozyFireplace: return 0.72
        case .coffeeShop: return 0.64
        case .purringCat: return 0.68
        case .boxFan: return 0.65
        case .airConditioner: return 0.68
        case .clothesDryer: return 0.68
        case .cabinDrone: return 0.68
        case .nightTrain: return 0.70
        case .wombHeartbeat: return 0.72
        case .warmPiano: return 0.66
        case .deepSleepDrone: return 0.68
        }
    }

    public func localizedTitle(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .whiteNoise: return L10n.tr("White Noise", locale: locale)
        case .pinkNoise: return L10n.tr("Pink Noise", locale: locale)
        case .brownNoise: return L10n.tr("Brown Noise", locale: locale)
        case .greenNoise: return L10n.tr("Green Noise", locale: locale)
        case .rain: return L10n.tr("Gentle Rain", locale: locale)
        case .rainOnWindow: return L10n.tr("Rain on Window", locale: locale)
        case .heavyRain: return L10n.tr("Heavy Rain", locale: locale)
        case .rainOnPorchRoof: return L10n.tr("Rain on Porch Roof", locale: locale)
        case .distantThunder: return L10n.tr("Distant Thunder", locale: locale)
        case .oceanSurf: return L10n.tr("Ocean Waves", locale: locale)
        case .pineForestBreeze: return L10n.tr("Pine Forest Breeze", locale: locale)
        case .forestStream: return L10n.tr("Forest Stream", locale: locale)
        case .nightCrickets: return L10n.tr("Night Crickets", locale: locale)
        case .morningBirds: return L10n.tr("Morning Forest Birds", locale: locale)
        case .cozyFireplace: return L10n.tr("Cozy Fireplace", locale: locale)
        case .coffeeShop: return L10n.tr("Coffee Shop Murmur", locale: locale)
        case .purringCat: return L10n.tr("Purring Cat", locale: locale)
        case .boxFan: return L10n.tr("Box Fan", locale: locale)
        case .airConditioner: return L10n.tr("Air Conditioner", locale: locale)
        case .clothesDryer: return L10n.tr("Clothes Dryer", locale: locale)
        case .cabinDrone: return L10n.tr("Airplane Cabin", locale: locale)
        case .nightTrain: return L10n.tr("Night Train Ride", locale: locale)
        case .wombHeartbeat: return L10n.tr("Womb & Heartbeat", locale: locale)
        case .warmPiano: return L10n.tr("Warm Piano Lullaby", locale: locale)
        case .deepSleepDrone: return L10n.tr("Deep Sleep Drone", locale: locale)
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
        case .rain:
            return L10n.tr("Authentic stereo evening rainfall recorded with gentle distant thunder.", locale: locale)
        case .rainOnWindow:
            return L10n.tr("Cozy droplets tapping steadily against bedroom window glass.", locale: locale)
        case .heavyRain:
            return L10n.tr("Dense downpour field recording for strong outside noise masking.", locale: locale)
        case .rainOnPorchRoof:
            return L10n.tr("Ultra-steady rainfall pattering softly over a sheltered veranda roof.", locale: locale)
        case .distantThunder:
            return L10n.tr("Soft, rolling low-frequency thunder captured safely from afar.", locale: locale)
        case .oceanSurf:
            return L10n.tr("Natural coastal waves rolling smoothly onto a pebble shore.", locale: locale)
        case .pineForestBreeze:
            return L10n.tr("Steady evening breeze whispering softly through tall pine needles.", locale: locale)
        case .forestStream:
            return L10n.tr("Peaceful woodland brook flowing gently over mossy stones.", locale: locale)
        case .nightCrickets:
            return L10n.tr("Rhythmic countryside cricket chorus under a calm night sky.", locale: locale)
        case .morningBirds:
            return L10n.tr("Soft distant songbirds in deep morning woods for calm focus.", locale: locale)
        case .cozyFireplace:
            return L10n.tr("Warm, steady crackling hearth fire for deep winter coziness.", locale: locale)
        case .coffeeShop:
            return L10n.tr("Indistinct warm café chatter ideal for study and creative focus.", locale: locale)
        case .purringCat:
            return L10n.tr("Soothing rhythmic cat purr comforting like a bedside companion.", locale: locale)
        case .boxFan:
            return L10n.tr("Steady mechanical bedroom airflow with subtle blade modulation.", locale: locale)
        case .airConditioner:
            return L10n.tr("Real steady bedroom air-conditioner airflow for crisp masking.", locale: locale)
        case .clothesDryer:
            return L10n.tr("Warm, rhythmic dryer rumble favored for soothing newborns.", locale: locale)
        case .cabinDrone:
            return L10n.tr("Authentic pressurized in-flight aircraft cabin hum for red-eye sleep.", locale: locale)
        case .nightTrain:
            return L10n.tr("Steady nocturnal railcar cruise trimmed for uninterrupted sleep.", locale: locale)
        case .wombHeartbeat:
            return L10n.tr("Muffled low-pass pulse at 64 BPM for infant soothing.", locale: locale)
        case .warmPiano:
            return L10n.tr("Gentle upright piano lullaby composed for slow drifting into sleep.", locale: locale)
        case .deepSleepDrone:
            return L10n.tr("Beatless ambient synth pad designed for deep nocturnal calm.", locale: locale)
        }
    }

    public func spectralTag(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .whiteNoise: return L10n.tr("0 dB/oct Flat", locale: locale)
        case .pinkNoise: return L10n.tr("-3 dB/oct Pink", locale: locale)
        case .brownNoise: return L10n.tr("-6 dB/oct Deep", locale: locale)
        case .greenNoise: return L10n.tr("500 Hz Nature", locale: locale)
        case .rain: return L10n.tr("Stereo Field", locale: locale)
        case .rainOnWindow: return L10n.tr("79s Real Loop", locale: locale)
        case .heavyRain: return L10n.tr("Deep Downpour", locale: locale)
        case .rainOnPorchRoof: return L10n.tr("Steady Roof", locale: locale)
        case .distantThunder: return L10n.tr("Low Rumble", locale: locale)
        case .oceanSurf: return L10n.tr("Pebble Shore", locale: locale)
        case .pineForestBreeze: return L10n.tr("52s Real Loop", locale: locale)
        case .forestStream: return L10n.tr("148s Brook", locale: locale)
        case .nightCrickets: return L10n.tr("Night Chorus", locale: locale)
        case .morningBirds: return L10n.tr("128s Forest", locale: locale)
        case .cozyFireplace: return L10n.tr("117s Hearth", locale: locale)
        case .coffeeShop: return L10n.tr("117s Café", locale: locale)
        case .purringCat: return L10n.tr("Warm Purr", locale: locale)
        case .boxFan: return L10n.tr("58 Hz Airflow", locale: locale)
        case .airConditioner: return L10n.tr("66s AC Hum", locale: locale)
        case .clothesDryer: return L10n.tr("Baby Soother", locale: locale)
        case .cabinDrone: return L10n.tr("In-Flight Hum", locale: locale)
        case .nightTrain: return L10n.tr("97s Rail Cruise", locale: locale)
        case .wombHeartbeat: return L10n.tr("64 BPM Pulse", locale: locale)
        case .warmPiano: return L10n.tr("132s Lullaby", locale: locale)
        case .deepSleepDrone: return L10n.tr("157s Ambient", locale: locale)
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
