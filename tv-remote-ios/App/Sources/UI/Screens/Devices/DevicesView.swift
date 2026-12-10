import SwiftData
import SwiftUI

public struct DevicesView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(TVDiscoveryService.self) private var discoveryService
    @Environment(TVConnectionManager.self) private var connectionManager
    @Environment(TVStoreManager.self) private var storeManager

    @Query(sort: [SortDescriptor(\TVDevice.sortOrder), SortDescriptor(\TVDevice.createdAt)])
    private var devices: [TVDevice]

    @State private var showManualAddSheet = false
    @State private var editingDevice: TVDevice? = nil
    @State private var showPairingGuideBrand: TVBrand? = nil
    @State private var bannerMessage: String? = nil

    public init() {}

    private var nonDemoDeviceCount: Int {
        devices.filter { !$0.isDemo }.count
    }

    public var body: some View {
        NavigationStack {
            List {
                if let bannerMessage {
                    Section {
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(ThemeColors.statusConnected)
                            Text(bannerMessage)
                                .font(AppTypography.caption)
                        }
                    }
                }

                // Wi-Fi Discovery Radar Section
                Section {
                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(ThemeColors.brandPrimary.opacity(0.15))
                                .frame(width: 44, height: 44)
                            if discoveryService.isScanning {
                                ProgressView()
                            } else {
                                Image(systemName: "dot.radiowaves.left.and.right")
                                    .foregroundStyle(ThemeColors.brandPrimary)
                            }
                        }

                        VStack(alignment: .leading, spacing: 3) {
                            Text(discoveryService.isScanning ? L10n.tr("Scanning Home Wi-Fi…") : L10n.tr("Scan Wi-Fi for Smart TVs"))
                                .font(AppTypography.sectionHeader)
                            Text(L10n.tr("Detects Samsung, LG, Roku & Android TVs via Bonjour & SSDP."))
                                .font(AppTypography.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                        }

                        Spacer(minLength: 8)

                        Button(discoveryService.isScanning ? L10n.tr("Stop") : L10n.tr("Scan")) {
                            HapticEngine.impact(.light)
                            preferences.hasRequestedLocalNetwork = true
                            if discoveryService.isScanning {
                                discoveryService.stopScan()
                            } else {
                                discoveryService.startScan()
                            }
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .padding(.vertical, 4)

                    ForEach(discoveryService.discoveredTVs) { candidate in
                        HStack(spacing: 12) {
                            Image(systemName: candidate.brand.sfSymbol)
                                .foregroundStyle(ThemeColors.fromHex(candidate.brand.accentColorHex))
                                .frame(width: 28)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(candidate.name)
                                    .font(AppTypography.cardTitle)
                                Text("\(candidate.brand.shortName) · \(candidate.ipAddress) · \(candidate.discoverySource)")
                                    .font(AppTypography.monoIP)
                                    .foregroundStyle(ThemeColors.textSecondary)
                            }

                            Spacer()

                            if isAlreadySaved(candidate) {
                                Text(L10n.tr("Saved"))
                                    .font(AppTypography.caption.weight(.semibold))
                                    .foregroundStyle(ThemeColors.statusConnected)
                            } else {
                                Button(L10n.tr("Add")) {
                                    addDiscoveredTV(candidate)
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                    }
                } header: {
                    Text(L10n.tr("Wi-Fi Discovery"))
                }

                // Saved TVs Section
                Section {
                    if devices.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(L10n.tr("No TVs saved yet."))
                                .font(AppTypography.cardTitle)
                            Text(L10n.tr("Scan your Wi-Fi above, add a TV manually by IP, or load the Interactive Demo TV."))
                                .font(AppTypography.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                            Button(L10n.tr("Load Demo TV")) {
                                DemoDataSeeder.seedIfNeeded(into: modelContext, locale: preferences.effectiveLocale)
                                TVSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
                            }
                            .buttonStyle(.bordered)
                        }
                        .padding(.vertical, 6)
                    } else {
                        ForEach(devices) { device in
                            savedDeviceRow(device)
                                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                    Button(role: .destructive) {
                                        deleteDevice(device)
                                    } label: {
                                        Label(L10n.tr("Delete"), systemImage: "trash")
                                    }

                                    if !device.isDemo {
                                        Button {
                                            editingDevice = device
                                        } label: {
                                            Label(L10n.tr("Edit"), systemImage: "pencil")
                                        }
                                        .tint(.orange)
                                    }
                                }
                        }
                    }
                } header: {
                    HStack {
                        Text(L10n.tr("Saved TVs"))
                        Spacer()
                        if !storeManager.isPro {
                            Text(L10n.tr("%d/%d Free TV", nonDemoDeviceCount, AppConstants.freeDeviceLimit))
                                .font(AppTypography.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                        }
                    }
                }

                // Brand Pairing Tips Section
                Section(L10n.tr("TV Pairing Guides")) {
                    ForEach([TVBrand.samsungTizen, .lgWebOS, .roku, .androidTV, .appleTV], id: \.self) { brand in
                        Button {
                            showPairingGuideBrand = brand
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: brand.sfSymbol)
                                    .foregroundStyle(ThemeColors.fromHex(brand.accentColorHex))
                                    .frame(width: 24)
                                Text(brand.displayName)
                                    .foregroundStyle(ThemeColors.textPrimary)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundStyle(ThemeColors.textSecondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle(L10n.tr("Devices"))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        if storeManager.canAddDevice(currentNonDemoCount: nonDemoDeviceCount) {
                            showManualAddSheet = true
                        } else {
                            router.showPaywall = true
                        }
                    } label: {
                        Label(L10n.tr("Add by IP"), systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $showManualAddSheet) {
                ManualTVSheetView(
                    existingDevice: nil,
                    onSave: { newDevice in
                        modelContext.insert(newDevice)
                        try? modelContext.save()
                        preferences.activeDeviceID = newDevice.id
                        TVSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
                        Task {
                            await connectionManager.connect(to: newDevice, modelContext: modelContext)
                        }
                    }
                )
            }
            .sheet(item: $editingDevice) { device in
                ManualTVSheetView(
                    existingDevice: device,
                    onSave: { updatedDevice in
                        try? modelContext.save()
                        TVSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
                        if connectionManager.activeDeviceID == updatedDevice.id {
                            connectionManager.syncActiveDeviceMetadata(updatedDevice)
                            Task {
                                await connectionManager.connect(to: updatedDevice, modelContext: modelContext)
                            }
                        }
                    }
                )
            }
            .alert(item: $showPairingGuideBrand) { brand in
                Alert(
                    title: Text(brand.displayName),
                    message: Text(L10n.tr(brand.pairingInstructionsKey)),
                    dismissButton: .default(Text(L10n.tr("OK")))
                )
            }
        }
    }

    private func savedDeviceRow(_ device: TVDevice) -> some View {
        let isActive = device.id == preferences.activeDeviceID

        return Button {
            HapticEngine.impact(.light)
            preferences.activeDeviceID = device.id
            Task {
                await connectionManager.connect(to: device, modelContext: modelContext)
                router.selectedTab = .remote
            }
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(ThemeColors.fromHex(device.brand.accentColorHex).opacity(0.16))
                        .frame(width: 42, height: 42)
                    Image(systemName: device.brand.sfSymbol)
                        .foregroundStyle(ThemeColors.fromHex(device.brand.accentColorHex))
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(device.name)
                            .font(AppTypography.cardTitle)
                            .foregroundStyle(ThemeColors.textPrimary)
                        if device.isDemo {
                            Text(L10n.tr("DEMO"))
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(ThemeColors.brandAccent.opacity(0.2), in: Capsule())
                                .foregroundStyle(ThemeColors.brandAccent)
                        }
                    }
                    Text("\(device.displaySubtitle) · \(device.ipAddress)")
                        .font(AppTypography.monoIP)
                        .foregroundStyle(ThemeColors.textSecondary)
                }

                Spacer()

                if isActive {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(ThemeColors.statusConnected)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func isAlreadySaved(_ candidate: DiscoveredTV) -> Bool {
        devices.contains { $0.ipAddress == candidate.ipAddress && $0.brand == candidate.brand }
    }

    private func addDiscoveredTV(_ candidate: DiscoveredTV) {
        guard storeManager.canAddDevice(currentNonDemoCount: nonDemoDeviceCount) else {
            router.showPaywall = true
            return
        }
        HapticEngine.success()
        let device = TVDevice(
            name: candidate.name,
            brand: candidate.brand,
            ipAddress: candidate.ipAddress,
            port: candidate.port,
            macAddress: candidate.macAddress,
            modelName: candidate.modelName,
            sortOrder: devices.count
        )
        modelContext.insert(device)
        try? modelContext.save()
        preferences.activeDeviceID = device.id
        TVSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
        bannerMessage = L10n.tr("Added %@.", device.name)
        Task {
            await connectionManager.connect(to: device, modelContext: modelContext)
            router.selectedTab = .remote
        }
    }

    private func deleteDevice(_ device: TVDevice) {
        if connectionManager.activeDeviceID == device.id {
            connectionManager.disconnect()
        }
        if preferences.activeDeviceID == device.id {
            preferences.activeDeviceID = nil
        }
        modelContext.delete(device)
        try? modelContext.save()
        TVSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
    }
}

public struct ManualTVSheetView: View {
    private enum Field: Hashable {
        case name
        case room
        case ipAddress
        case port
        case macAddress
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(TVDiscoveryService.self) private var discoveryService

    public let existingDevice: TVDevice?
    public let onSave: (TVDevice) -> Void

    @State private var name: String = ""
    @State private var roomName: String = ""
    @State private var brand: TVBrand = .samsungTizen
    @State private var ipAddress: String = ""
    @State private var portText: String = "8002"
    @State private var macAddress: String = ""
    @State private var isFavorite: Bool = false
    @State private var validationMessage: String? = nil
    @State private var isProbing: Bool = false
    @FocusState private var focusedField: Field?

    public init(
        existingDevice: TVDevice?,
        onSave: @escaping (TVDevice) -> Void
    ) {
        self.existingDevice = existingDevice
        self.onSave = onSave
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section(L10n.tr("TV Identity")) {
                    Picker(L10n.tr("Brand"), selection: $brand) {
                        ForEach(TVBrand.allCases.filter { $0 != .demoTV }) { option in
                            Label(option.displayName, systemImage: option.sfSymbol)
                                .tag(option)
                        }
                    }
                    .onChange(of: brand) { _, newBrand in
                        if existingDevice == nil {
                            portText = String(newBrand.defaultPort)
                        }
                    }

                    TextField(L10n.tr("TV Name (e.g. Living Room TV)"), text: $name)
                        .focused($focusedField, equals: .name)

                    TextField(L10n.tr("Room (optional)"), text: $roomName)
                        .focused($focusedField, equals: .room)

                    Toggle(L10n.tr("Favorite TV"), isOn: $isFavorite)
                }

                Section(L10n.tr("Local Network Connection")) {
                    HStack {
                        TextField("192.168.1.42", text: $ipAddress)
                            .keyboardType(.URL)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                            .focused($focusedField, equals: .ipAddress)

                        Button {
                            probeEnteredIP()
                        } label: {
                            if isProbing {
                                ProgressView()
                            } else {
                                Text(L10n.tr("Probe"))
                            }
                        }
                        .disabled(isProbing || ipAddress.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }

                    TextField(L10n.tr("Port (default: %d)", brand.defaultPort), text: $portText)
                        .keyboardType(.numberPad)
                        .focused($focusedField, equals: .port)

                    TextField(L10n.tr("MAC Address for Wake-on-LAN (optional)"), text: $macAddress)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.characters)
                        .focused($focusedField, equals: .macAddress)
                }

                if let validationMessage {
                    Section {
                        Text(validationMessage)
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.statusDisconnected)
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(existingDevice == nil ? L10n.tr("Add TV Manually") : L10n.tr("Edit TV"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.tr("Cancel")) {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.tr("Save")) {
                        saveDevice()
                    }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button(L10n.tr("Done")) {
                        focusedField = nil
                    }
                }
            }
            .onAppear {
                if let existing = existingDevice {
                    name = existing.name
                    roomName = existing.roomName
                    brand = existing.brand
                    ipAddress = existing.ipAddress
                    portText = String(existing.port)
                    macAddress = existing.macAddress
                    isFavorite = existing.isFavorite
                }
            }
        }
    }

    private func probeEnteredIP() {
        let cleanIP = ipAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        guard LANHostValidator.isValidLANTargetHost(cleanIP) else {
            validationMessage = L10n.tr("Enter a valid local IPv4 address (e.g. 192.168.1.42) or .local hostname.")
            return
        }
        validationMessage = nil
        isProbing = true
        Task {
            defer { isProbing = false }
            if let detected = await discoveryService.probeHost(cleanIP) {
                brand = detected.brand
                if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    name = detected.name
                }
                portText = String(detected.port)
                if !detected.macAddress.isEmpty {
                    macAddress = detected.macAddress
                }
            } else {
                validationMessage = L10n.tr("No automatic response on %@. Check TV Wi-Fi or enter brand & port manually.", cleanIP)
            }
        }
    }

    private func saveDevice() {
        let cleanIP = ipAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        guard LANHostValidator.isValidLANTargetHost(cleanIP) else {
            validationMessage = L10n.tr("Enter a valid local IPv4 address (e.g. 192.168.1.42) or .local hostname.")
            return
        }

        let trimmedPort = portText.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedPort: Int
        if trimmedPort.isEmpty {
            resolvedPort = brand.defaultPort
        } else if let parsed = Int(trimmedPort), (1...65_535).contains(parsed) {
            resolvedPort = parsed
        } else {
            validationMessage = L10n.tr("Port must be a number between 1 and 65535.")
            return
        }

        let cleanMAC = macAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        var formattedMAC = ""
        if !cleanMAC.isEmpty {
            guard let normalized = WakeOnLANService.formatMACAddress(cleanMAC) else {
                validationMessage = L10n.tr("Enter a valid MAC address (e.g. AA:BB:CC:DD:EE:FF).")
                return
            }
            formattedMAC = normalized
        }

        if let existing = existingDevice {
            existing.name = TVDevice.sanitizeName(name, fallbackBrand: brand)
            existing.roomName = roomName.trimmingCharacters(in: .whitespacesAndNewlines)
            existing.brand = brand
            existing.ipAddress = cleanIP
            existing.port = resolvedPort
            existing.macAddress = formattedMAC
            existing.isFavorite = isFavorite
            existing.updatedAt = Date()
            onSave(existing)
        } else {
            let created = TVDevice(
                name: name,
                roomName: roomName,
                brand: brand,
                ipAddress: cleanIP,
                port: resolvedPort,
                macAddress: formattedMAC,
                isFavorite: isFavorite
            )
            onSave(created)
        }

        HapticEngine.success()
        dismiss()
    }
}
