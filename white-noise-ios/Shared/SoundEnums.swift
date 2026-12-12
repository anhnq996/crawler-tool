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
    // Color Noise (4 Free DSP + 3 Pro DSP)
    case whiteNoise
    case pinkNoise
    case brownNoise
    case greenNoise
    case blueNoise
    case violetNoise
    case grayNoise

    // Rain & Storm (1 Free + 5 Pro Field Recordings)
    case rain
    case rainOnWindow
    case heavyRain
    case rainOnPorchRoof
    case distantThunder
    case summerThunderstorm

    // Water & Nature (2 Free + 10 Pro Field Recordings)
    case oceanSurf
    case pineForestBreeze
    case forestStream
    case nightCrickets
    case morningBirds
    case recedingTide
    case riverRapids
    case steadyShower
    case meadowWind
    case nightFrogs
    case summerCicadas
    case forestWalk

    // Fire & Cozy (7 Pro Field Recordings)
    case cozyFireplace
    case coffeeShop
    case purringCat
    case windChimes
    case cabinWoodstove
    case vinylCrackle
    case clockTicking

    // Fans & Travel (1 Free DSP + 9 Pro Field Recordings)
    case boxFan
    case airConditioner
    case clothesDryer
    case cabinDrone
    case nightTrain
    case tableFan
    case dishwasherHum
    case washingMachine
    case nightSailboat
    case distantHighway

    // Baby & Melodies (1 Free DSP + 3 Pro DSP + 4 Pro Field Recordings)
    case wombHeartbeat
    case deltaSleepTone
    case thetaCalmTone
    case babyShush
    case warmPiano
    case deepSleepDrone
    case chillLofi
    case acousticGuitar

    public var id: String { rawValue }

    public var isProOnly: Bool {
        switch self {
        case .whiteNoise, .pinkNoise, .brownNoise, .greenNoise,
             .rain, .oceanSurf, .pineForestBreeze, .boxFan, .wombHeartbeat:
            return false
        case .blueNoise, .violetNoise, .grayNoise,
             .rainOnWindow, .heavyRain, .rainOnPorchRoof, .distantThunder, .summerThunderstorm,
             .forestStream, .nightCrickets, .morningBirds, .recedingTide, .riverRapids,
             .steadyShower, .meadowWind, .nightFrogs, .summerCicadas, .forestWalk,
             .cozyFireplace, .coffeeShop, .purringCat, .windChimes, .cabinWoodstove, .vinylCrackle, .clockTicking,
             .airConditioner, .clothesDryer, .cabinDrone, .nightTrain,
             .tableFan, .dishwasherHum, .washingMachine, .nightSailboat, .distantHighway,
             .deltaSleepTone, .thetaCalmTone, .babyShush, .warmPiano, .deepSleepDrone, .chillLofi, .acousticGuitar:
            return true
        }
    }

    public var audioResourceName: String? {
        switch self {
        case .whiteNoise, .pinkNoise, .brownNoise, .greenNoise,
             .blueNoise, .violetNoise, .grayNoise,
             .boxFan, .wombHeartbeat, .deltaSleepTone, .thetaCalmTone, .babyShush:
            return nil
        case .rain: return "01_gentle_rain"
        case .rainOnWindow: return "02_rain_on_window"
        case .heavyRain: return "03_heavy_rain"
        case .rainOnPorchRoof: return "04_rain_on_porch_roof"
        case .distantThunder: return "05_distant_thunder"
        case .summerThunderstorm: return "20_summer_thunderstorm"
        case .oceanSurf: return "06_ocean_waves"
        case .forestStream: return "07_forest_stream"
        case .pineForestBreeze: return "08_pine_forest_breeze"
        case .nightCrickets: return "09_night_crickets"
        case .morningBirds: return "10_morning_birds"
        case .recedingTide: return "22_receding_tide"
        case .riverRapids: return "23_river_rapids"
        case .steadyShower: return "24_steady_shower"
        case .meadowWind: return "25_meadow_wind"
        case .nightFrogs: return "26_night_frogs"
        case .summerCicadas: return "27_summer_cicadas"
        case .forestWalk: return "29_forest_trail_walk"
        case .cozyFireplace: return "11_cozy_fireplace"
        case .coffeeShop: return "12_coffee_shop"
        case .purringCat: return "13_purring_cat"
        case .windChimes: return "28_wind_chimes"
        case .cabinWoodstove: return "30_cabin_woodstove"
        case .vinylCrackle: return "31_vinyl_crackle"
        case .clockTicking: return "32_clock_ticking"
        case .airConditioner: return "14_air_conditioner"
        case .clothesDryer: return "15_clothes_dryer"
        case .cabinDrone: return "16_airplane_cabin"
        case .nightTrain: return "17_night_train"
        case .tableFan: return "33_table_fan"
        case .dishwasherHum: return "34_dishwasher_hum"
        case .washingMachine: return "35_washing_machine"
        case .nightSailboat: return "36_night_sailboat"
        case .distantHighway: return "37_distant_highway"
        case .warmPiano: return "18_warm_piano_lullaby"
        case .deepSleepDrone: return "19_deep_sleep_drone"
        case .chillLofi: return "21_chill_lofi"
        case .acousticGuitar: return "38_acoustic_guitar"
        }
    }

    public var isFieldRecording: Bool {
        audioResourceName != nil
    }

    public var category: SoundCategory {
        switch self {
        case .whiteNoise, .pinkNoise, .brownNoise, .greenNoise, .blueNoise, .violetNoise, .grayNoise:
            return .noiseColor
        case .rain, .rainOnWindow, .heavyRain, .rainOnPorchRoof, .distantThunder, .summerThunderstorm:
            return .rainStorm
        case .oceanSurf, .pineForestBreeze, .forestStream, .nightCrickets, .morningBirds,
             .recedingTide, .riverRapids, .steadyShower, .meadowWind, .nightFrogs, .summerCicadas, .forestWalk:
            return .nature
        case .cozyFireplace, .coffeeShop, .purringCat, .windChimes, .cabinWoodstove, .vinylCrackle, .clockTicking:
            return .cozyFire
        case .boxFan, .airConditioner, .clothesDryer, .cabinDrone, .nightTrain,
             .tableFan, .dishwasherHum, .washingMachine, .nightSailboat, .distantHighway:
            return .mechanical
        case .wombHeartbeat, .deltaSleepTone, .thetaCalmTone, .babyShush,
             .warmPiano, .deepSleepDrone, .chillLofi, .acousticGuitar:
            return .soothing
        }
    }

    public var sfSymbol: String {
        switch self {
        case .whiteNoise: return "speaker.wave.2.fill"
        case .pinkNoise: return "waveform.path"
        case .brownNoise: return "waveform.circle.fill"
        case .greenNoise: return "leaf.circle.fill"
        case .blueNoise: return "waveform.badge.magnifyingglass"
        case .violetNoise: return "waveform.and.mic"
        case .grayNoise: return "ear.fill"
        case .rain: return "cloud.rain.fill"
        case .rainOnWindow: return "window.vertical.closed"
        case .heavyRain: return "cloud.heavyrain.fill"
        case .rainOnPorchRoof: return "house.fill"
        case .distantThunder: return "cloud.bolt.rain.fill"
        case .summerThunderstorm: return "cloud.bolt.fill"
        case .oceanSurf: return "water.waves"
        case .pineForestBreeze: return "wind"
        case .forestStream: return "drop.fill"
        case .nightCrickets: return "moon.stars.fill"
        case .morningBirds: return "bird.fill"
        case .recedingTide: return "water.waves.and.arrow.down"
        case .riverRapids: return "water.waves.and.arrow.up"
        case .steadyShower: return "shower.fill"
        case .meadowWind: return "wind.circle.fill"
        case .nightFrogs: return "leaf.fill"
        case .summerCicadas: return "sun.max.fill"
        case .forestWalk: return "figure.walk"
        case .cozyFireplace: return "flame.fill"
        case .coffeeShop: return "cup.and.saucer.fill"
        case .purringCat: return "cat.fill"
        case .windChimes: return "bell.fill"
        case .cabinWoodstove: return "fireplace.fill"
        case .vinylCrackle: return "opticaldisc.fill"
        case .clockTicking: return "clock.fill"
        case .boxFan: return "fan.fill"
        case .airConditioner: return "wind.snow"
        case .clothesDryer: return "washer.fill"
        case .cabinDrone: return "airplane"
        case .nightTrain: return "tram.fill"
        case .tableFan: return "fan.desk.fill"
        case .dishwasherHum: return "dishwasher.fill"
        case .washingMachine: return "washer"
        case .nightSailboat: return "sailboat.fill"
        case .distantHighway: return "road.lanes"
        case .wombHeartbeat: return "heart.fill"
        case .deltaSleepTone: return "moon.zzz.fill"
        case .thetaCalmTone: return "brain.head.profile"
        case .babyShush: return "waveform.path.ecg"
        case .warmPiano: return "pianokeys"
        case .deepSleepDrone: return "sparkles"
        case .chillLofi: return "headphones"
        case .acousticGuitar: return "guitars.fill"
        }
    }

    public var accentColorHex: String {
        switch self {
        case .whiteNoise: return "#94A3B8"
        case .pinkNoise: return "#F472B6"
        case .brownNoise: return "#D97706"
        case .greenNoise: return "#10B981"
        case .blueNoise: return "#38BDF8"
        case .violetNoise: return "#A855F7"
        case .grayNoise: return "#64748B"
        case .rain: return "#60A5FA"
        case .rainOnWindow: return "#3B82F6"
        case .heavyRain: return "#2563EB"
        case .rainOnPorchRoof: return "#0EA5E9"
        case .distantThunder: return "#6366F1"
        case .summerThunderstorm: return "#4F46E5"
        case .oceanSurf: return "#06B6D4"
        case .pineForestBreeze: return "#34D399"
        case .forestStream: return "#14B8A6"
        case .nightCrickets: return "#8B5CF6"
        case .morningBirds: return "#22C55E"
        case .recedingTide: return "#0891B2"
        case .riverRapids: return "#0D9488"
        case .steadyShower: return "#2DD4BF"
        case .meadowWind: return "#10B981"
        case .nightFrogs: return "#16A34A"
        case .summerCicadas: return "#F59E0B"
        case .forestWalk: return "#65A30D"
        case .cozyFireplace: return "#F97316"
        case .coffeeShop: return "#B45309"
        case .purringCat: return "#FB923C"
        case .windChimes: return "#FBBF24"
        case .cabinWoodstove: return "#EA580C"
        case .vinylCrackle: return "#D97706"
        case .clockTicking: return "#F59E0B"
        case .boxFan: return "#38BDF8"
        case .airConditioner: return "#0284C7"
        case .clothesDryer: return "#64748B"
        case .cabinDrone: return "#818CF8"
        case .nightTrain: return "#6D28D9"
        case .tableFan: return "#0EA5E9"
        case .dishwasherHum: return "#475569"
        case .washingMachine: return "#60A5FA"
        case .nightSailboat: return "#06B6D4"
        case .distantHighway: return "#6366F1"
        case .wombHeartbeat: return "#FB7185"
        case .deltaSleepTone: return "#7C3AED"
        case .thetaCalmTone: return "#8B5CF6"
        case .babyShush: return "#F43F5E"
        case .warmPiano: return "#EC4899"
        case .deepSleepDrone: return "#4F46E5"
        case .chillLofi: return "#C084FC"
        case .acousticGuitar: return "#F472B6"
        }
    }

    public var defaultVolume: Double {
        switch self {
        case .whiteNoise, .blueNoise, .violetNoise: return 0.56
        case .pinkNoise, .grayNoise, .heavyRain, .oceanSurf, .pineForestBreeze,
             .airConditioner, .clothesDryer, .cabinDrone, .tableFan, .dishwasherHum,
             .washingMachine, .deepSleepDrone, .deltaSleepTone, .thetaCalmTone: return 0.68
        case .brownNoise, .greenNoise, .rain, .rainOnWindow, .rainOnPorchRoof,
             .cozyFireplace, .wombHeartbeat, .cabinWoodstove, .babyShush: return 0.72
        case .distantThunder, .summerThunderstorm: return 0.58
        case .forestStream, .nightTrain, .recedingTide, .riverRapids, .steadyShower,
             .meadowWind, .nightSailboat, .distantHighway: return 0.70
        case .nightCrickets, .coffeeShop, .summerCicadas, .clockTicking, .vinylCrackle: return 0.62
        case .morningBirds, .nightFrogs, .forestWalk, .windChimes: return 0.60
        case .purringCat, .boxFan, .warmPiano, .chillLofi, .acousticGuitar: return 0.66
        }
    }

    public func localizedTitle(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .whiteNoise: return L10n.tr("White Noise", locale: locale)
        case .pinkNoise: return L10n.tr("Pink Noise", locale: locale)
        case .brownNoise: return L10n.tr("Brown Noise", locale: locale)
        case .greenNoise: return L10n.tr("Green Noise", locale: locale)
        case .blueNoise: return L10n.tr("Blue Noise", locale: locale)
        case .violetNoise: return L10n.tr("Violet Noise", locale: locale)
        case .grayNoise: return L10n.tr("Gray Noise", locale: locale)
        case .rain: return L10n.tr("Gentle Rain", locale: locale)
        case .rainOnWindow: return L10n.tr("Rain on Window", locale: locale)
        case .heavyRain: return L10n.tr("Heavy Rain", locale: locale)
        case .rainOnPorchRoof: return L10n.tr("Rain on Porch Roof", locale: locale)
        case .distantThunder: return L10n.tr("Distant Thunder", locale: locale)
        case .summerThunderstorm: return L10n.tr("Summer Thunderstorm", locale: locale)
        case .oceanSurf: return L10n.tr("Ocean Waves", locale: locale)
        case .pineForestBreeze: return L10n.tr("Pine Forest Breeze", locale: locale)
        case .forestStream: return L10n.tr("Forest Stream", locale: locale)
        case .nightCrickets: return L10n.tr("Night Crickets", locale: locale)
        case .morningBirds: return L10n.tr("Morning Forest Birds", locale: locale)
        case .recedingTide: return L10n.tr("Receding Tide", locale: locale)
        case .riverRapids: return L10n.tr("River Rapids", locale: locale)
        case .steadyShower: return L10n.tr("Steady Shower", locale: locale)
        case .meadowWind: return L10n.tr("Open Meadow Wind", locale: locale)
        case .nightFrogs: return L10n.tr("Night Tree Frogs", locale: locale)
        case .summerCicadas: return L10n.tr("Summer Cicadas", locale: locale)
        case .forestWalk: return L10n.tr("Forest Path Steps", locale: locale)
        case .cozyFireplace: return L10n.tr("Cozy Fireplace", locale: locale)
        case .coffeeShop: return L10n.tr("Coffee Shop Murmur", locale: locale)
        case .purringCat: return L10n.tr("Purring Cat", locale: locale)
        case .windChimes: return L10n.tr("Gentle Wind Chimes", locale: locale)
        case .cabinWoodstove: return L10n.tr("Cabin Woodstove", locale: locale)
        case .vinylCrackle: return L10n.tr("Warm Vinyl Crackle", locale: locale)
        case .clockTicking: return L10n.tr("Analog Clock Tick", locale: locale)
        case .boxFan: return L10n.tr("Box Fan", locale: locale)
        case .airConditioner: return L10n.tr("Air Conditioner", locale: locale)
        case .clothesDryer: return L10n.tr("Clothes Dryer", locale: locale)
        case .cabinDrone: return L10n.tr("Airplane Cabin", locale: locale)
        case .nightTrain: return L10n.tr("Night Train Ride", locale: locale)
        case .tableFan: return L10n.tr("Bedroom Desk Fan", locale: locale)
        case .dishwasherHum: return L10n.tr("Dishwasher Rinse", locale: locale)
        case .washingMachine: return L10n.tr("Washing Machine Spin", locale: locale)
        case .nightSailboat: return L10n.tr("Night Sailboat Hull", locale: locale)
        case .distantHighway: return L10n.tr("Distant Highway", locale: locale)
        case .wombHeartbeat: return L10n.tr("Womb & Heartbeat", locale: locale)
        case .deltaSleepTone: return L10n.tr("Delta Binaural", locale: locale)
        case .thetaCalmTone: return L10n.tr("Theta Calm", locale: locale)
        case .babyShush: return L10n.tr("Rhythm Baby Shush", locale: locale)
        case .warmPiano: return L10n.tr("Warm Piano Lullaby", locale: locale)
        case .deepSleepDrone: return L10n.tr("Deep Sleep Drone", locale: locale)
        case .chillLofi: return L10n.tr("Chill Lo-Fi Beats", locale: locale)
        case .acousticGuitar: return L10n.tr("Acoustic Guitar", locale: locale)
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
        case .blueNoise:
            return L10n.tr("Airy +3 dB/oct high-frequency sheen ideal for sharp hissing & focus.", locale: locale)
        case .violetNoise:
            return L10n.tr("Crisp +6 dB/oct differentiated noise commonly used for tinnitus relief.", locale: locale)
        case .grayNoise:
            return L10n.tr("Psychoacoustic equal-loudness curve balanced softly across all bands.", locale: locale)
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
        case .summerThunderstorm:
            return L10n.tr("Full summer evening thunderstorm with warm deep rumble and steady rain.", locale: locale)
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
        case .recedingTide:
            return L10n.tr("Gentle coastal tide pulling smoothly back across smooth pebbles.", locale: locale)
        case .riverRapids:
            return L10n.tr("Rich up-close river flow forming natural broadband water masking.", locale: locale)
        case .steadyShower:
            return L10n.tr("Warm continuous shower spray that masks household noise cleanly.", locale: locale)
        case .meadowWind:
            return L10n.tr("Expansive open-field breeze rising and falling across grass.", locale: locale)
        case .nightFrogs:
            return L10n.tr("Authentic evening wetland chorus of gentle green tree frogs.", locale: locale)
        case .summerCicadas:
            return L10n.tr("Sun-drenched afternoon cicada chorus steady for focus & naps.", locale: locale)
        case .forestWalk:
            return L10n.tr("Calm, unhurried footsteps along a quiet gravel forest trail.", locale: locale)
        case .cozyFireplace:
            return L10n.tr("Warm, steady crackling hearth fire for deep winter coziness.", locale: locale)
        case .coffeeShop:
            return L10n.tr("Indistinct warm café chatter ideal for study and creative focus.", locale: locale)
        case .purringCat:
            return L10n.tr("Soothing rhythmic cat purr comforting like a bedside companion.", locale: locale)
        case .windChimes:
            return L10n.tr("Soft porch chimes floating gently in a calm twilight breeze.", locale: locale)
        case .cabinWoodstove:
            return L10n.tr("Intimate crackling woodstove captured inside a cozy timber cabin.", locale: locale)
        case .vinylCrackle:
            return L10n.tr("Warm analog vinyl surface dust crackle free of distracting melodies.", locale: locale)
        case .clockTicking:
            return L10n.tr("Steady mechanical clock tick for calm timing & mindfulness.", locale: locale)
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
        case .tableFan:
            return L10n.tr("Real bedside tabletop ventilator hum without sharp motor rattle.", locale: locale)
        case .dishwasherHum:
            return L10n.tr("Comforting late-night kitchen rinse & cabinet drone.", locale: locale)
        case .washingMachine:
            return L10n.tr("Warm rhythmic wash cycle hum loved by overtired babies.", locale: locale)
        case .nightSailboat:
            return L10n.tr("Quiet harbor water lapping against a moored wooden sailboat.", locale: locale)
        case .distantHighway:
            return L10n.tr("Smoothed faraway evening road traffic resembling soft brown noise.", locale: locale)
        case .wombHeartbeat:
            return L10n.tr("Muffled low-pass pulse at 64 BPM for infant soothing.", locale: locale)
        case .deltaSleepTone:
            return L10n.tr("128 Hz warm stereo sine carrier with 2 Hz Delta beat for deep sleep.", locale: locale)
        case .thetaCalmTone:
            return L10n.tr("174 Hz soothing stereo carrier with 6 Hz Theta beat for meditation.", locale: locale)
        case .babyShush:
            return L10n.tr("Rhythmic softly filtered bedside 'shhh' cycle to calm fussy infants.", locale: locale)
        case .warmPiano:
            return L10n.tr("Gentle upright piano lullaby composed for slow drifting into sleep.", locale: locale)
        case .deepSleepDrone:
            return L10n.tr("Beatless ambient synth pad designed for deep nocturnal calm.", locale: locale)
        case .chillLofi:
            return L10n.tr("Warm dusty lo-fi instrumental groove tailored for study & unwinding.", locale: locale)
        case .acousticGuitar:
            return L10n.tr("Gentle open-D acoustic guitar fingerpicking for tranquil bedtime.", locale: locale)
        }
    }

    public func spectralTag(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .whiteNoise: return L10n.tr("0 dB/oct Flat", locale: locale)
        case .pinkNoise: return L10n.tr("-3 dB/oct Pink", locale: locale)
        case .brownNoise: return L10n.tr("-6 dB/oct Deep", locale: locale)
        case .greenNoise: return L10n.tr("500 Hz Nature", locale: locale)
        case .blueNoise: return L10n.tr("+3 dB/oct Air", locale: locale)
        case .violetNoise: return L10n.tr("+6 dB/oct Crisp", locale: locale)
        case .grayNoise: return L10n.tr("Equal Loudness", locale: locale)
        case .rain: return L10n.tr("Stereo Field", locale: locale)
        case .rainOnWindow: return L10n.tr("79s Real Loop", locale: locale)
        case .heavyRain: return L10n.tr("Deep Downpour", locale: locale)
        case .rainOnPorchRoof: return L10n.tr("Steady Roof", locale: locale)
        case .distantThunder: return L10n.tr("Low Rumble", locale: locale)
        case .summerThunderstorm: return L10n.tr("62s Storm", locale: locale)
        case .oceanSurf: return L10n.tr("Pebble Shore", locale: locale)
        case .pineForestBreeze: return L10n.tr("52s Real Loop", locale: locale)
        case .forestStream: return L10n.tr("148s Brook", locale: locale)
        case .nightCrickets: return L10n.tr("Night Chorus", locale: locale)
        case .morningBirds: return L10n.tr("128s Forest", locale: locale)
        case .recedingTide: return L10n.tr("26s Tide", locale: locale)
        case .riverRapids: return L10n.tr("62s River", locale: locale)
        case .steadyShower: return L10n.tr("62s Spray", locale: locale)
        case .meadowWind: return L10n.tr("62s Breeze", locale: locale)
        case .nightFrogs: return L10n.tr("18s Wetland", locale: locale)
        case .summerCicadas: return L10n.tr("58s Summer", locale: locale)
        case .forestWalk: return L10n.tr("27s Trail", locale: locale)
        case .cozyFireplace: return L10n.tr("117s Hearth", locale: locale)
        case .coffeeShop: return L10n.tr("117s Café", locale: locale)
        case .purringCat: return L10n.tr("Warm Purr", locale: locale)
        case .windChimes: return L10n.tr("62s Chimes", locale: locale)
        case .cabinWoodstove: return L10n.tr("22s Stove", locale: locale)
        case .vinylCrackle: return L10n.tr("21s Analog", locale: locale)
        case .clockTicking: return L10n.tr("16s Tick", locale: locale)
        case .boxFan: return L10n.tr("58 Hz Airflow", locale: locale)
        case .airConditioner: return L10n.tr("66s AC Hum", locale: locale)
        case .clothesDryer: return L10n.tr("Baby Soother", locale: locale)
        case .cabinDrone: return L10n.tr("In-Flight Hum", locale: locale)
        case .nightTrain: return L10n.tr("97s Rail Cruise", locale: locale)
        case .tableFan: return L10n.tr("38s Fan", locale: locale)
        case .dishwasherHum: return L10n.tr("62s Wash", locale: locale)
        case .washingMachine: return L10n.tr("55s Cycle", locale: locale)
        case .nightSailboat: return L10n.tr("36s Harbor", locale: locale)
        case .distantHighway: return L10n.tr("62s Traffic", locale: locale)
        case .wombHeartbeat: return L10n.tr("64 BPM Pulse", locale: locale)
        case .deltaSleepTone: return L10n.tr("2 Hz Delta", locale: locale)
        case .thetaCalmTone: return L10n.tr("6 Hz Theta", locale: locale)
        case .babyShush: return L10n.tr("0.65 Hz Shush", locale: locale)
        case .warmPiano: return L10n.tr("132s Lullaby", locale: locale)
        case .deepSleepDrone: return L10n.tr("157s Ambient", locale: locale)
        case .chillLofi: return L10n.tr("62s Lo-Fi", locale: locale)
        case .acousticGuitar: return L10n.tr("62s Guitar", locale: locale)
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
