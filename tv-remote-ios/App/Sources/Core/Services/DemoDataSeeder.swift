import Foundation
import SwiftData

public enum DemoDataSeeder {
    @MainActor
    @discardableResult
    public static func seedIfNeeded(
        into context: ModelContext,
        locale: Locale = L10n.activeLocale,
        forceReset: Bool = false
    ) -> Int {
        if forceReset {
            let existingDevices = (try? context.fetch(FetchDescriptor<TVDevice>())) ?? []
            for item in existingDevices where item.isDemo {
                context.delete(item)
            }
        }

        let currentDevices = (try? context.fetch(FetchDescriptor<TVDevice>())) ?? []
        let currentMacros = (try? context.fetch(FetchDescriptor<TVMacro>())) ?? []
        var inserted = 0

        let demoTV: TVDevice
        if let existingDemo = currentDevices.first(where: \.isDemo) {
            demoTV = existingDemo
        } else {
            let tv = TVDevice(
                name: L10n.tr("Interactive Demo TV", locale: locale),
                roomName: L10n.tr("Living Room", locale: locale),
                brand: .demoTV,
                ipAddress: "demo-tv.local",
                port: 0,
                macAddress: "AA:BB:CC:DD:EE:FF",
                modelName: "Virtual OLED 4K",
                isDemo: true,
                isFavorite: true,
                sortOrder: 0
            )
            context.insert(tv)
            demoTV = tv
            inserted += 1
        }

        if currentMacros.isEmpty {
            let movieNight = TVMacro(
                name: L10n.tr("Movie Night", locale: locale),
                symbolName: "popcorn.fill",
                accentHex: "#E50914",
                deviceID: demoTV.id,
                steps: [
                    TVMacroStep(command: .powerOn, delayMilliseconds: 600),
                    TVMacroStep(command: .launchApp(.netflix), delayMilliseconds: 400),
                    TVMacroStep(command: .volumeUp, delayMilliseconds: 250)
                ]
            )
            let bedtimeOff = TVMacro(
                name: L10n.tr("Bedtime Off", locale: locale),
                symbolName: "moon.stars.fill",
                accentHex: "#6366F1",
                deviceID: demoTV.id,
                steps: [
                    TVMacroStep(command: .mute, delayMilliseconds: 200),
                    TVMacroStep(command: .powerOff, delayMilliseconds: 200)
                ]
            )
            context.insert(movieNight)
            context.insert(bedtimeOff)
            inserted += 2
        }

        try? context.save()
        return inserted
    }
}
