import SwiftData
import SwiftUI

public struct RemoteControlView: View {
    private enum DeckMode: String, CaseIterable, Identifiable {
        case dpad
        case touchpad
        case numpad

        var id: String { rawValue }

        func title(locale: Locale) -> String {
            switch self {
            case .dpad: return L10n.tr("D-Pad", locale: locale)
            case .touchpad: return L10n.tr("Touchpad", locale: locale)
            case .numpad: return L10n.tr("123", locale: locale)
            }
        }
    }

    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(TVConnectionManager.self) private var connectionManager
    @Environment(TVStoreManager.self) private var storeManager

    @Query(sort: [SortDescriptor(\TVDevice.sortOrder), SortDescriptor(\TVDevice.createdAt)])
    private var devices: [TVDevice]

    @State private var deckMode: DeckMode = .dpad
    @State private var accumulatedDrag: CGSize = .zero
    @State private var lastTouchpadStepAt: Date = .distantPast
    @State private var feedbackMessage: String? = nil
    @State private var feedbackIsError: Bool = false
    @State private var showNoDeviceAlert = false

    public init() {}

    private var activeDevice: TVDevice? {
        if let activeID = preferences.activeDeviceID,
           let matched = devices.first(where: { $0.id == activeID }) {
            return matched
        }
        return devices.first(where: \.isFavorite) ?? devices.first
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                ThemeColors.appBackground
                    .ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        activeDeviceHeader

                        if activeDevice?.brand == .demoTV {
                            demoTelemetryCard
                        }

                        if let feedbackMessage {
                            feedbackBanner(message: feedbackMessage, isError: feedbackIsError)
                        }

                        topActionRow
                        deckModePicker
                        activeInputDeck
                        rockersAndMediaSection
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                }
            }
            .navigationTitle(L10n.tr("Remote", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if !storeManager.isPro {
                        Button {
                            router.showPaywall = true
                        } label: {
                            Label(L10n.tr("Pro", locale: locale), systemImage: "sparkles")
                                .font(AppTypography.caption.weight(.semibold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(ThemeColors.brandPrimary.opacity(0.15), in: Capsule())
                        }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        router.selectedTab = .devices
                    } label: {
                        Image(systemName: "plus.circle")
                    }
                    .accessibilityLabel(L10n.tr("Manage TVs", locale: locale))
                }
            }
            .alert(L10n.tr("No TV Selected", locale: locale), isPresented: $showNoDeviceAlert) {
                Button(L10n.tr("Find a TV", locale: locale)) {
                    router.selectedTab = .devices
                }
                Button(L10n.tr("Load Demo TV", locale: locale)) {
                    DemoDataSeeder.seedIfNeeded(into: modelContext, locale: preferences.effectiveLocale)
                    if let first = fetchFirstDevice() {
                        selectDevice(first)
                    }
                }
                Button(L10n.tr("Cancel", locale: locale), role: .cancel) {}
            } message: {
                Text(L10n.tr("Add your Smart TV on Wi-Fi or load the Interactive Demo TV to start sending commands.", locale: locale))
            }
        }
    }

    private var activeDeviceHeader: some View {
        CardSurface(padding: 14, cornerRadius: 18) {
            HStack(spacing: 12) {
                Menu {
                    if devices.isEmpty {
                        Button(L10n.tr("Add a TV…", locale: locale)) {
                            router.selectedTab = .devices
                        }
                    } else {
                        ForEach(devices) { device in
                            Button {
                                selectDevice(device)
                            } label: {
                                Label(
                                    device.name,
                                    systemImage: device.id == activeDevice?.id ? "checkmark.circle.fill" : device.brand.sfSymbol
                                )
                            }
                        }
                        Divider()
                        Button(L10n.tr("Manage Devices…", locale: locale)) {
                            router.selectedTab = .devices
                        }
                    }
                } label: {
                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(ThemeColors.fromHex(activeDevice?.brand.accentColorHex ?? "#2563EB").opacity(0.16))
                                .frame(width: 42, height: 42)
                            Image(systemName: activeDevice?.brand.sfSymbol ?? "tv")
                                .foregroundStyle(ThemeColors.fromHex(activeDevice?.brand.accentColorHex ?? "#2563EB"))
                                .accessibilityHidden(true)
                        }

                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(activeDevice?.name ?? L10n.tr("No TV Selected", locale: locale))
                                    .font(AppTypography.sectionHeader)
                                    .foregroundStyle(ThemeColors.textPrimary)
                                    .lineLimit(1)
                                Image(systemName: "chevron.down")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(ThemeColors.textSecondary)
                                    .accessibilityHidden(true)
                            }

                            HStack(spacing: 6) {
                                Circle()
                                    .fill(statusColor)
                                    .frame(width: 8, height: 8)
                                Text(statusText)
                                    .font(AppTypography.caption)
                                    .foregroundStyle(ThemeColors.textSecondary)
                                    .lineLimit(1)
                            }
                        }
                    }
                }

                Spacer(minLength: 8)

                if let device = activeDevice {
                    Button {
                        HapticEngine.impact(.light)
                        Task {
                            if isActiveDeviceConnected {
                                connectionManager.disconnect()
                            } else {
                                await connectionManager.connect(to: device, modelContext: modelContext)
                            }
                        }
                    } label: {
                        Text(isActiveDeviceConnected ? L10n.tr("Disconnect", locale: locale) : L10n.tr("Connect", locale: locale))
                            .font(AppTypography.caption.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(
                                isActiveDeviceConnected
                                    ? ThemeColors.remoteKeySurface
                                    : ThemeColors.brandPrimary,
                                in: Capsule()
                            )
                            .foregroundStyle(
                                isActiveDeviceConnected
                                    ? ThemeColors.textPrimary
                                    : Color.white
                            )
                    }
                }
            }
        }
    }

    private var demoTelemetryCard: some View {
        let state = connectionManager.demoState
        return CardSurface(padding: 12, cornerRadius: 16) {
            HStack(spacing: 12) {
                Image(systemName: state.isPoweredOn ? "sparkles.tv.fill" : "tv.slash")
                    .font(.title3)
                    .foregroundStyle(state.isPoweredOn ? ThemeColors.brandAccent : ThemeColors.textSecondary)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(state.isPoweredOn ? L10n.tr("Demo TV On", locale: locale) : L10n.tr("Demo TV Standby", locale: locale))
                            .font(AppTypography.cardTitle)
                        Text("·")
                            .foregroundStyle(ThemeColors.textSecondary)
                        Text(state.isMuted ? L10n.tr("Muted", locale: locale) : L10n.tr("Vol %d", locale: locale, arguments: [state.volume]))
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                        if let app = state.activeApp {
                            Text("· \(app.displayName)")
                                .font(AppTypography.caption.weight(.semibold))
                                .foregroundStyle(ThemeColors.fromHex(app.brandColorHex))
                        } else {
                            Text("· \(state.activeInput) · Ch \(state.channel)")
                                .font(AppTypography.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                        }
                    }

                    if !state.lastActionLabel.isEmpty {
                        Text(L10n.tr("Last signal: %@", locale: locale, arguments: [state.lastActionLabel]))
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 0)
            }
        }
    }

    private var topActionRow: some View {
        HStack(spacing: 12) {
            Button {
                trigger(.power, style: .heavy)
            } label: {
                VStack(spacing: 4) {
                    Image(systemName: "power")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(ThemeColors.powerRed)
                        .accessibilityHidden(true)
                    Text(L10n.tr("Power", locale: locale))
                        .font(AppTypography.keySubLabel)
                        .foregroundStyle(ThemeColors.textPrimary)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 58)
            }
            .buttonStyle(RemoteTactileButtonStyle())

            Button {
                HapticEngine.impact(.medium)
                if storeManager.canUseWakeOnLAN() {
                    trigger(.powerOn, style: .medium)
                } else {
                    router.showPaywall = true
                }
            } label: {
                VStack(spacing: 4) {
                    HStack(spacing: 4) {
                        Image(systemName: "bolt.horizontal.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(ThemeColors.statusConnected)
                            .accessibilityHidden(true)
                        if !storeManager.isPro {
                            Image(systemName: "lock.fill")
                                .font(.caption2)
                                .foregroundStyle(ThemeColors.textSecondary)
                                .accessibilityHidden(true)
                        }
                    }
                    Text(L10n.tr("Wake LAN", locale: locale))
                        .font(AppTypography.keySubLabel)
                        .foregroundStyle(ThemeColors.textPrimary)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 58)
            }
            .buttonStyle(RemoteTactileButtonStyle())

            Button {
                trigger(.source)
            } label: {
                VStack(spacing: 4) {
                    Image(systemName: "rectangle.connected.to.line.below")
                        .font(.subheadline.weight(.semibold))
                        .accessibilityHidden(true)
                    Text(L10n.tr("Source", locale: locale))
                        .font(AppTypography.keySubLabel)
                }
                .foregroundStyle(ThemeColors.textPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: 58)
            }
            .buttonStyle(RemoteTactileButtonStyle())

            Button {
                HapticEngine.impact(.light)
                if storeManager.canUseKeyboard() {
                    router.showKeyboardSheet = true
                } else {
                    router.showPaywall = true
                }
            } label: {
                VStack(spacing: 4) {
                    HStack(spacing: 4) {
                        Image(systemName: "keyboard.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(ThemeColors.brandPrimary)
                            .accessibilityHidden(true)
                        if !storeManager.isPro {
                            Image(systemName: "lock.fill")
                                .font(.caption2)
                                .foregroundStyle(ThemeColors.textSecondary)
                                .accessibilityHidden(true)
                        }
                    }
                    Text(L10n.tr("Keyboard", locale: locale))
                        .font(AppTypography.keySubLabel)
                        .foregroundStyle(ThemeColors.textPrimary)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 58)
            }
            .buttonStyle(RemoteTactileButtonStyle())
        }
    }

    private var deckModePicker: some View {
        Picker(L10n.tr("Input Mode", locale: locale), selection: $deckMode) {
            ForEach(DeckMode.allCases) { mode in
                Text(mode.title(locale: locale)).tag(mode)
            }
        }
        .pickerStyle(.segmented)
        .onChange(of: deckMode) { _, newValue in
            if newValue == .touchpad && !storeManager.canUseTouchpad() {
                deckMode = .dpad
                router.showPaywall = true
            }
        }
    }

    @ViewBuilder
    private var activeInputDeck: some View {
        switch deckMode {
        case .dpad:
            dpadDeck
        case .touchpad:
            touchpadDeck
        case .numpad:
            numpadDeck
        }
    }

    private var dpadDeck: some View {
        CardSurface(padding: 18, cornerRadius: 26) {
            VStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(ThemeColors.remoteKeySurface.opacity(0.65))
                        .frame(width: 224, height: 224)
                        .overlay(
                            Circle()
                                .strokeBorder(ThemeColors.subtleBorder, lineWidth: 1)
                        )

                    VStack(spacing: 0) {
                        Button {
                            trigger(.up)
                        } label: {
                            Image(systemName: "chevron.up")
                                .font(.title3.weight(.bold))
                                .frame(width: 72, height: 58)
                        }
                        .buttonStyle(RemoteCircleButtonStyle(fillColor: .clear))
                        .accessibilityLabel(L10n.tr("Navigate Up", locale: locale))

                        HStack(spacing: 0) {
                            Button {
                                trigger(.left)
                            } label: {
                                Image(systemName: "chevron.left")
                                    .font(.title3.weight(.bold))
                                    .frame(width: 58, height: 72)
                            }
                            .buttonStyle(RemoteCircleButtonStyle(fillColor: .clear))
                            .accessibilityLabel(L10n.tr("Navigate Left", locale: locale))

                            Button {
                                trigger(.select, style: .medium)
                            } label: {
                                Text(L10n.tr("OK", locale: locale))
                                    .font(.system(.title3, design: .rounded).weight(.bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 82, height: 82)
                            }
                            .buttonStyle(RemoteCircleButtonStyle(fillColor: ThemeColors.brandPrimary))
                            .accessibilityLabel(L10n.tr("OK / Select", locale: locale))

                            Button {
                                trigger(.right)
                            } label: {
                                Image(systemName: "chevron.right")
                                    .font(.title3.weight(.bold))
                                    .frame(width: 58, height: 72)
                            }
                            .buttonStyle(RemoteCircleButtonStyle(fillColor: .clear))
                            .accessibilityLabel(L10n.tr("Navigate Right", locale: locale))
                        }

                        Button {
                            trigger(.down)
                        } label: {
                            Image(systemName: "chevron.down")
                                .font(.title3.weight(.bold))
                                .frame(width: 72, height: 58)
                        }
                        .buttonStyle(RemoteCircleButtonStyle(fillColor: .clear))
                        .accessibilityLabel(L10n.tr("Navigate Down", locale: locale))
                    }
                    .foregroundStyle(ThemeColors.textPrimary)
                }

                HStack(spacing: 12) {
                    smallDeckButton(title: L10n.tr("Back", locale: locale), symbol: "arrow.uturn.backward", command: .back)
                    smallDeckButton(title: L10n.tr("Home", locale: locale), symbol: "house.fill", command: .home)
                    smallDeckButton(title: L10n.tr("Menu", locale: locale), symbol: "line.3.horizontal", command: .menu)
                }
            }
        }
    }

    private var touchpadDeck: some View {
        let stepThreshold = preferences.touchpadSensitivity.swipeStepPoints

        return CardSurface(padding: 16, cornerRadius: 26) {
            VStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(ThemeColors.remoteKeySurface)
                        .overlay(
                            RoundedRectangle(cornerRadius: 22, style: .continuous)
                                .strokeBorder(ThemeColors.subtleBorder, lineWidth: 1)
                        )

                    VStack(spacing: 10) {
                        Image(systemName: "hand.draw.fill")
                            .font(.largeTitle)
                            .foregroundStyle(ThemeColors.brandAccent)
                            .accessibilityHidden(true)
                        Text(L10n.tr("Swipe to Navigate · Tap to Select", locale: locale))
                            .font(AppTypography.cardTitle)
                            .foregroundStyle(ThemeColors.textPrimary)
                        Text(
                            L10n.tr(
                                "Sensitivity: %@",
                                locale: locale,
                                arguments: [preferences.touchpadSensitivity.localizedTitle(locale: locale)]
                            )
                        )
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                    }
                    .padding()
                }
                .frame(height: 220)
                .contentShape(Rectangle())
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isButton)
                .onTapGesture {
                    trigger(.select, style: .medium)
                }
                .highPriorityGesture(
                    DragGesture(minimumDistance: 12)
                        .onChanged { value in
                            let dx = value.translation.width - accumulatedDrag.width
                            let dy = value.translation.height - accumulatedDrag.height
                            let now = Date()

                            if (abs(dx) >= stepThreshold || abs(dy) >= stepThreshold),
                               now.timeIntervalSince(lastTouchpadStepAt) >= 0.08 {
                                if abs(dx) > abs(dy) {
                                    trigger(dx > 0 ? .right : .left, style: .soft)
                                } else {
                                    trigger(dy > 0 ? .down : .up, style: .soft)
                                }
                                lastTouchpadStepAt = now
                                accumulatedDrag = value.translation
                            }
                        }
                        .onEnded { _ in
                            accumulatedDrag = .zero
                            lastTouchpadStepAt = .distantPast
                        }
                )

                HStack(spacing: 12) {
                    smallDeckButton(title: L10n.tr("Back", locale: locale), symbol: "arrow.uturn.backward", command: .back)
                    smallDeckButton(title: L10n.tr("Home", locale: locale), symbol: "house.fill", command: .home)
                    smallDeckButton(title: L10n.tr("Info", locale: locale), symbol: "info.circle", command: .info)
                }
            }
        }
    }

    private var numpadDeck: some View {
        let rows: [[Int]] = [
            [1, 2, 3],
            [4, 5, 6],
            [7, 8, 9]
        ]

        return CardSurface(padding: 16, cornerRadius: 26) {
            VStack(spacing: 10) {
                ForEach(rows, id: \.self) { row in
                    HStack(spacing: 10) {
                        ForEach(row, id: \.self) { digit in
                            Button {
                                trigger(.number(digit))
                            } label: {
                                Text("\(digit)")
                                    .font(.system(.title3, design: .rounded).weight(.semibold))
                                    .foregroundStyle(ThemeColors.textPrimary)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 52)
                            }
                            .buttonStyle(RemoteTactileButtonStyle())
                            .accessibilityLabel(L10n.tr("Number %d", locale: locale, arguments: [digit]))
                        }
                    }
                }

                HStack(spacing: 10) {
                    Button {
                        trigger(.info)
                    } label: {
                        Text(L10n.tr("Info", locale: locale))
                            .font(AppTypography.keyLabel)
                            .foregroundStyle(ThemeColors.textPrimary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                    }
                    .buttonStyle(RemoteTactileButtonStyle())

                    Button {
                        trigger(.number(0))
                    } label: {
                        Text("0")
                            .font(.system(.title3, design: .rounded).weight(.semibold))
                            .foregroundStyle(ThemeColors.textPrimary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                    }
                    .buttonStyle(RemoteTactileButtonStyle())
                    .accessibilityLabel(L10n.tr("Number %d", locale: locale, arguments: [0]))

                    Button {
                        trigger(.back)
                    } label: {
                        Image(systemName: "arrow.uturn.backward")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(ThemeColors.textPrimary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                    }
                    .buttonStyle(RemoteTactileButtonStyle())
                    .accessibilityLabel(L10n.tr("Back", locale: locale))
                }
            }
        }
    }

    private var rockersAndMediaSection: some View {
        VStack(spacing: 14) {
            HStack(spacing: 14) {
                // Volume Rocker
                CardSurface(padding: 10, cornerRadius: 22) {
                    VStack(spacing: 8) {
                        Button {
                            trigger(.volumeUp)
                        } label: {
                            Image(systemName: "plus")
                                .font(.title3.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .frame(height: 48)
                        }
                        .buttonStyle(RemoteTactileButtonStyle())
                        .accessibilityLabel(L10n.tr("Volume Up", locale: locale))

                        Text(L10n.tr("VOL", locale: locale))
                            .font(AppTypography.keySubLabel)
                            .foregroundStyle(ThemeColors.textSecondary)

                        Button {
                            trigger(.volumeDown)
                        } label: {
                            Image(systemName: "minus")
                                .font(.title3.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .frame(height: 48)
                        }
                        .buttonStyle(RemoteTactileButtonStyle())
                        .accessibilityLabel(L10n.tr("Volume Down", locale: locale))
                    }
                    .foregroundStyle(ThemeColors.textPrimary)
                }

                // Center Utilities (Mute + Settings)
                VStack(spacing: 10) {
                    Button {
                        trigger(.mute, style: .medium)
                    } label: {
                        VStack(spacing: 6) {
                            Image(systemName: "speaker.slash.fill")
                                .font(.title3)
                                .accessibilityHidden(true)
                            Text(L10n.tr("Mute", locale: locale))
                                .font(AppTypography.keySubLabel)
                        }
                        .foregroundStyle(ThemeColors.textPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 68)
                    }
                    .buttonStyle(RemoteTactileButtonStyle())

                    Button {
                        trigger(.settings)
                    } label: {
                        VStack(spacing: 6) {
                            Image(systemName: "slider.horizontal.3")
                                .font(.title3)
                                .accessibilityHidden(true)
                            Text(L10n.tr("TV Menu", locale: locale))
                                .font(AppTypography.keySubLabel)
                        }
                        .foregroundStyle(ThemeColors.textPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 68)
                    }
                    .buttonStyle(RemoteTactileButtonStyle())
                }

                // Channel Rocker
                CardSurface(padding: 10, cornerRadius: 22) {
                    VStack(spacing: 8) {
                        Button {
                            trigger(.channelUp)
                        } label: {
                            Image(systemName: "chevron.up")
                                .font(.title3.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .frame(height: 48)
                        }
                        .buttonStyle(RemoteTactileButtonStyle())
                        .accessibilityLabel(L10n.tr("Channel Up", locale: locale))

                        Text(L10n.tr("CH", locale: locale))
                            .font(AppTypography.keySubLabel)
                            .foregroundStyle(ThemeColors.textSecondary)

                        Button {
                            trigger(.channelDown)
                        } label: {
                            Image(systemName: "chevron.down")
                                .font(.title3.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .frame(height: 48)
                        }
                        .buttonStyle(RemoteTactileButtonStyle())
                        .accessibilityLabel(L10n.tr("Channel Down", locale: locale))
                    }
                    .foregroundStyle(ThemeColors.textPrimary)
                }
            }

            // Media Transport Row
            HStack(spacing: 12) {
                Button {
                    trigger(.rewind)
                } label: {
                    Image(systemName: "backward.fill")
                        .font(.title3)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                }
                .buttonStyle(RemoteTactileButtonStyle())
                .accessibilityLabel(L10n.tr("Rewind", locale: locale))

                Button {
                    trigger(.playPause, style: .medium)
                } label: {
                    Image(systemName: "playpause.fill")
                        .font(.title3)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                }
                .buttonStyle(RemoteTactileButtonStyle())
                .accessibilityLabel(L10n.tr("Play / Pause", locale: locale))

                Button {
                    trigger(.fastForward)
                } label: {
                    Image(systemName: "forward.fill")
                        .font(.title3)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                }
                .buttonStyle(RemoteTactileButtonStyle())
                .accessibilityLabel(L10n.tr("Fast Forward", locale: locale))
            }
            .foregroundStyle(ThemeColors.textPrimary)
        }
    }

    private func smallDeckButton(title: String, symbol: String, command: TVCommand) -> some View {
        Button {
            trigger(command)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.subheadline.weight(.semibold))
                    .accessibilityHidden(true)
                Text(title)
                    .font(AppTypography.keyLabel)
            }
            .foregroundStyle(ThemeColors.textPrimary)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
        }
        .buttonStyle(RemoteTactileButtonStyle(cornerRadius: 14))
    }

    private func feedbackBanner(message: String, isError: Bool) -> some View {
        HStack(spacing: 8) {
            Image(systemName: isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .foregroundStyle(isError ? ThemeColors.statusConnecting : ThemeColors.statusConnected)
                .accessibilityHidden(true)
            Text(message)
                .font(AppTypography.caption)
                .foregroundStyle(ThemeColors.textPrimary)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            (isError ? ThemeColors.statusConnecting : ThemeColors.statusConnected).opacity(0.14),
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
    }

    private var isActiveDeviceConnected: Bool {
        guard let device = activeDevice else { return false }
        return connectionManager.activeDeviceID == device.id && connectionManager.connectionState.isConnected
    }

    private var statusColor: Color {
        guard let device = activeDevice, connectionManager.activeDeviceID == device.id else {
            return ThemeColors.statusDisconnected
        }
        switch connectionManager.connectionState {
        case .connected: return ThemeColors.statusConnected
        case .connecting, .awaitingTVApproval: return ThemeColors.statusConnecting
        case .disconnected, .failed: return ThemeColors.statusDisconnected
        }
    }

    private var statusText: String {
        guard let device = activeDevice else {
            return L10n.tr("Tap Devices to pair a TV", locale: locale)
        }
        guard connectionManager.activeDeviceID == device.id else {
            return "\(device.brand.shortName) · \(L10n.tr("Disconnected", locale: locale))"
        }
        if case .disconnected = connectionManager.connectionState {
            return "\(device.brand.shortName) · \(L10n.tr("Disconnected", locale: locale))"
        }
        return "\(device.brand.shortName) · \(connectionManager.connectionState.localizedLabel(locale: locale))"
    }

    private func selectDevice(_ device: TVDevice) {
        HapticEngine.impact(.light)
        preferences.activeDeviceID = device.id
        Task {
            await connectionManager.connect(to: device, modelContext: modelContext)
        }
    }

    private func fetchFirstDevice() -> TVDevice? {
        let descriptor = FetchDescriptor<TVDevice>(
            sortBy: [SortDescriptor(\.sortOrder), SortDescriptor(\.createdAt)]
        )
        return (try? modelContext.fetch(descriptor))?.first
    }

    private func trigger(
        _ command: TVCommand,
        style: UIImpactFeedbackGenerator.FeedbackStyle = .light
    ) {
        HapticEngine.impact(style)

        guard let device = activeDevice else {
            showNoDeviceAlert = true
            return
        }

        Task {
            if connectionManager.activeDeviceID != device.id || !connectionManager.connectionState.isConnected {
                if case .powerOn = command {
                    // Wake-on-LAN works even while TV is in standby/disconnected.
                    if connectionManager.activeDeviceID != device.id {
                        connectionManager.syncActiveDeviceMetadata(device)
                    }
                } else {
                    await connectionManager.connect(to: device, modelContext: modelContext)
                }
            }

            let ok = await connectionManager.send(command)
            if ok {
                if case .powerOn = command {
                    showTemporaryFeedback(L10n.tr("Wake signal sent to %@", locale: locale, arguments: [device.name]), isError: false)
                } else {
                    feedbackMessage = nil
                }
            } else {
                HapticEngine.warning()
                let msg = connectionManager.lastErrorMessage ?? L10n.tr("Command failed.", locale: locale)
                showTemporaryFeedback(msg, isError: true)
            }
        }
    }

    private func showTemporaryFeedback(_ message: String, isError: Bool) {
        feedbackMessage = message
        feedbackIsError = isError
        Task {
            try? await Task.sleep(for: .seconds(3.2))
            if feedbackMessage == message {
                feedbackMessage = nil
            }
        }
    }
}
