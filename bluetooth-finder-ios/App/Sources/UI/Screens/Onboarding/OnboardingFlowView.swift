import SwiftData
import SwiftUI

public struct OnboardingFlowView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(BLEScannerService.self) private var bleScanner
    @Environment(SimulatedBLEScanner.self) private var simulatedScanner
    @Environment(BLEStoreManager.self) private var storeManager

    @State private var currentPage = 0

    public init() {}

    public var body: some View {
        ZStack {
            ThemeColors.appBackground
                .ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button(L10n.tr("Try Demo Radar")) {
                        launchWithDemoRadar()
                    }
                    .font(AppTypography.cardTitle)
                    .foregroundStyle(ThemeColors.brandPrimary)
                }
                .padding(.horizontal, 24)
                .padding(.top, 16)

                TabView(selection: $currentPage) {
                    welcomePage.tag(0)
                    privacyPage.tag(1)
                    startPage.tag(2)
                }
                .tabViewStyle(.page(indexDisplayMode: .always))

                VStack(spacing: 12) {
                    if currentPage < 2 {
                        Button {
                            HapticEngine.impact(.light)
                            withAnimation {
                                currentPage += 1
                            }
                        } label: {
                            Text(L10n.tr("Continue"))
                                .font(AppTypography.sectionHeader)
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(ThemeColors.brandPrimary, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                    } else {
                        Button {
                            HapticEngine.success()
                            startLiveBluetoothScan()
                        } label: {
                            Label(L10n.tr("Start Live Bluetooth Scan"), systemImage: "dot.radiowaves.left.and.right")
                                .font(AppTypography.sectionHeader)
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(ThemeColors.brandPrimary, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }

                        Button {
                            HapticEngine.impact(.light)
                            launchWithDemoRadar()
                        } label: {
                            Text(L10n.tr("Try Interactive Demo Radar"))
                                .font(AppTypography.cardTitle)
                                .foregroundStyle(ThemeColors.textPrimary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(ThemeColors.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .strokeBorder(ThemeColors.subtleBorder, lineWidth: 1)
                                )
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 28)
            }
        }
    }

    private var welcomePage: some View {
        VStack(spacing: 24) {
            Spacer()
            ZStack {
                Circle()
                    .fill(ThemeColors.brandPrimary.opacity(0.16))
                    .frame(width: 120, height: 120)
                Image(systemName: "dot.radiowaves.left.and.right")
                    .font(.system(size: 52, weight: .semibold))
                    .foregroundStyle(ThemeColors.brandPrimary)
            }

            VStack(spacing: 12) {
                Text(L10n.tr("Find Lost Bluetooth Devices Without Ads"))
                    .font(.system(.title, design: .rounded).weight(.bold))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(ThemeColors.textPrimary)

                Text(L10n.tr("Track down misplaced AirPods, Apple Pencil, Fitbit, headphones, and tags with live signal sonar — no weekly subscription trap."))
                    .font(AppTypography.body)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(ThemeColors.textSecondary)
                    .padding(.horizontal, 8)
            }
            Spacer()
        }
        .padding(24)
    }

    private var privacyPage: some View {
        VStack(alignment: .leading, spacing: 18) {
            Spacer()
            Text(L10n.tr("Built Around Honest Privacy"))
                .font(.system(.title2, design: .rounded).weight(.bold))
                .foregroundStyle(ThemeColors.textPrimary)

            onboardingRow(
                icon: "checkmark.seal.fill",
                color: ThemeColors.zoneFound,
                title: L10n.tr("Unlimited Live Scan Free Forever"),
                detail: L10n.tr("Scan nearby Bluetooth signals, view distance in meters or feet, use Geiger audio/haptics, and save up to 2 devices free.")
            )
            onboardingRow(
                icon: "location.slash.fill",
                color: ThemeColors.brandPrimary,
                title: L10n.tr("No Location Required to Scan"),
                detail: L10n.tr("SignalPing scans BLE radios directly without GPS. Location is strictly optional only when you choose to drop a Last-Seen Map Pin.")
            )
            onboardingRow(
                icon: "shield.checkered",
                color: ThemeColors.zoneWarm,
                title: L10n.tr("Offline-First & Zero Ads"),
                detail: L10n.tr("All device data, RSSI history, and Unknown Tracker Watch checks stay 100% on your iPhone.")
            )
            Spacer()
        }
        .padding(24)
    }

    private var startPage: some View {
        VStack(spacing: 22) {
            Spacer()
            ZStack {
                Circle()
                    .fill(ThemeColors.brandSecondary.opacity(0.16))
                    .frame(width: 112, height: 112)
                Image(systemName: "antenna.radiowaves.left.and.right")
                    .font(.system(size: 46, weight: .semibold))
                    .foregroundStyle(ThemeColors.brandPrimary)
            }

            VStack(spacing: 12) {
                Text(L10n.tr("Ready to Ping Your Gear"))
                    .font(.system(.title2, design: .rounded).weight(.bold))
                    .foregroundStyle(ThemeColors.textPrimary)

                Text(L10n.tr("Tap Start Live Bluetooth Scan to allow Bluetooth access and detect nearby devices immediately, or try Demo Radar without hardware."))
                    .font(AppTypography.body)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(ThemeColors.textSecondary)
            }

            CardSurface {
                HStack(spacing: 12) {
                    Image(systemName: "info.circle.fill")
                        .foregroundStyle(ThemeColors.brandPrimary)
                    Text(L10n.tr("Keep your lost earbuds or stylus awake within ~30 ft (10 m) while walking slowly."))
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                }
            }
            Spacer()
        }
        .padding(24)
    }

    private func onboardingRow(icon: String, color: Color, title: String, detail: String) -> some View {
        CardSurface(padding: 14, cornerRadius: 16) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundStyle(color)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(AppTypography.sectionHeader)
                        .foregroundStyle(ThemeColors.textPrimary)
                    Text(detail)
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                }
                Spacer(minLength: 0)
            }
        }
    }

    private func startLiveBluetoothScan() {
        preferences.isDemoModeEnabled = false
        preferences.hasCompletedOnboarding = true
        router.selectedTab = .radar
        bleScanner.startScanning()
        SignalPingSyncService.syncAll(
            preferences: preferences,
            isPro: storeManager.isPro,
            nearbyCount: bleScanner.discoveredDevices.count,
            modelContext: modelContext
        )
    }

    private func launchWithDemoRadar() {
        preferences.isDemoModeEnabled = true
        preferences.hasCompletedOnboarding = true
        simulatedScanner.start()
        router.selectedTab = .radar
        SignalPingSyncService.syncAll(
            preferences: preferences,
            isPro: storeManager.isPro,
            nearbyCount: simulatedScanner.discoveredDevices.count,
            modelContext: modelContext
        )
    }
}
