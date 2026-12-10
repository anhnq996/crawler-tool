import SwiftData
import SwiftUI

private struct PrompterContentHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        let next = nextValue()
        if next > 0 {
            value = next
        }
    }
}

public struct PrompterStudioView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(CLStoreManager.self) private var storeManager
    @Environment(CameraRecorderEngine.self) private var cameraEngine
    @Environment(VoiceTrackingEngine.self) private var voiceEngine

    @Query(sort: [SortDescriptor(\TeleprompterScript.isPinned, order: .reverse), SortDescriptor(\TeleprompterScript.updatedAt, order: .reverse)])
    private var scripts: [TeleprompterScript]

    // Active studio runtime state
    @State private var scrollOffset: CGFloat = 0
    @State private var dragStartOffset: CGFloat? = nil
    @State private var measuredTextHeight: CGFloat = 520
    @State private var viewportHeight: CGFloat = 340
    @State private var isPlaying: Bool = false
    @State private var activeScrollMode: PrompterScrollMode = .constantWPM
    @State private var activeWPM: Double = AppConstants.defaultWPM
    @State private var activeFontSize: Double = AppConstants.defaultFontSize
    @State private var activeTextOpacity: Double = AppConstants.defaultTextOpacity
    @State private var activeBackgroundOpacity: Double = AppConstants.defaultBackgroundOpacity
    @State private var activeHorizontalMargin: Double = AppConstants.defaultHorizontalMargin
    @State private var activeFocalGuideRatio: Double = AppConstants.defaultFocalGuideRatio
    @State private var showFocalGuide: Bool = true
    @State private var mirrorHorizontal: Bool = false
    @State private var mirrorVertical: Bool = false
    @State private var activeCountdown: CountdownDurationOption = .three
    @State private var dockMode: PrompterDockMode = .lensDock
    @State private var selectedLens: CameraLensPosition = .front
    @State private var selectedResolution: VideoResolutionPreset = .hd1080p
    @State private var orientationLock: StudioOrientationLock = .unlocked

    @State private var showLiveControls: Bool = false
    @State private var countdownRemaining: Int? = nil
    @State private var countdownTask: Task<Void, Never>? = nil
    @State private var scrollLoopTask: Task<Void, Never>? = nil
    @State private var loadedScriptID: UUID? = nil
    @State private var cachedWordCount: Int = 1

    @State private var lastSavedTake: RecordingTake? = nil
    @State private var savedTakeBannerMessage: String? = nil
    @State private var studioErrorMessage: String? = nil

    public init() {}

    private var activeScript: TeleprompterScript? {
        let targetID = router.selectedScriptID ?? preferences.activeScriptID
        if let targetID, let matched = scripts.first(where: { $0.id == targetID }) {
            return matched
        }
        return scripts.first
    }

    private var maxScrollOffset: CGFloat {
        max(40, measuredTextHeight - CGFloat(activeFontSize))
    }

    private var isRemoteListeningEnabled: Bool {
        storeManager.canUseBluetoothRemote()
            && preferences.bluetoothRemoteEnabled
            && !router.showPaywall
            && !showLiveControls
    }

    public var body: some View {
        ZStack {
            cameraLayer
                .ignoresSafeArea()

            VStack(spacing: 0) {
                topEyeContactHUD
                    .padding(.horizontal, 12)
                    .padding(.top, 6)

                prompterOverlayViewport

                if dockMode == .lensDock {
                    Spacer(minLength: 0)
                }

                if let banner = savedTakeBannerMessage ?? voiceEngine.statusBannerMessage ?? studioErrorMessage {
                    statusToastBanner(message: banner)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 6)
                }

                if showLiveControls {
                    liveControlsDrawer
                        .padding(.horizontal, 12)
                        .padding(.bottom, 8)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                bottomTransportBar
                    .padding(.horizontal, 14)
                    .padding(.bottom, 12)
            }

            if let count = countdownRemaining {
                countdownOverlay(number: count)
            }

            // Invisible hardware Bluetooth keyboard / clicker listener
            RemoteKeyCommandBridge(isEnabled: isRemoteListeningEnabled) { action in
                handleRemoteAction(action)
            }
            .frame(width: 0, height: 0)
            .allowsHitTesting(false)
        }
        .background(Color.black)
        .onAppear {
            syncStateFromActiveScript(force: loadedScriptID == nil)
            selectedLens = preferences.preferredCameraLens
            selectedResolution = storeManager.canRecord4K() ? preferences.preferredResolution : .hd1080p
            orientationLock = preferences.preferredOrientationLock
            dockMode = preferences.preferredDockMode
            OrientationLockHelper.apply(orientationLock)
            let angle = OrientationLockHelper.currentVideoRotationAngle(for: orientationLock)
            cameraEngine.updateVideoRotationAngle(angle)

            Task { @MainActor in
                await restartStudioCameraPreviewIfNeeded()
            }
        }
        .onDisappear {
            stopAllPlaybackAndCountdown()
            OrientationLockHelper.apply(.unlocked)
            if cameraEngine.isRecording {
                let engine = cameraEngine
                let context = modelContext
                let prefs = preferences
                let isPro = storeManager.isPro
                let targetScript = activeScript
                let fallbackTitle = L10n.tr("Studio Take", locale: locale)
                Task { @MainActor in
                    _ = await engine.finalizeAndSaveTake(
                        into: context,
                        targetScript: targetScript,
                        fallbackTitle: fallbackTitle
                    )
                    engine.attachAudioSampleConsumer(nil)
                    engine.stopPreviewSession()
                    CLSyncService.syncAll(preferences: prefs, isPro: isPro, modelContext: context)
                }
            } else {
                cameraEngine.attachAudioSampleConsumer(nil)
                cameraEngine.stopPreviewSession()
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase != .active {
                stopAllPlaybackAndCountdown()
            } else {
                Task { @MainActor in
                    await restartStudioCameraPreviewIfNeeded()
                }
            }
        }
        .onChange(of: cameraEngine.isSessionRunning) { _, isRunning in
            if isRunning && !cameraEngine.isDemoCameraMode && isPlaying && activeScrollMode == .voiceSync && !voiceEngine.isUsingExternalCameraAudio {
                restartActiveScrollLoop()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIDevice.orientationDidChangeNotification)) { _ in
            let angle = OrientationLockHelper.currentVideoRotationAngle(for: orientationLock)
            cameraEngine.updateVideoRotationAngle(angle)
        }
        .onChange(of: activeScript?.id) { _, newID in
            if newID != loadedScriptID {
                syncStateFromActiveScript(force: true)
            }
        }
        .onChange(of: activeScript?.bodyText) { _, newBody in
            let text = newBody ?? ""
            cachedWordCount = max(1, VoiceSyncMatcher.tokenize(text).count)
            voiceEngine.configureScript(text, resetIndex: false)
        }
        .onChange(of: voiceEngine.currentWordIndex) { _, newWordIndex in
            guard isPlaying, activeScrollMode == .voiceSync else { return }
            let fraction = VoiceSyncMatcher.progressFraction(wordIndex: newWordIndex, totalWords: cachedWordCount)
            let target = CGFloat(fraction) * maxScrollOffset
            let clamped = min(maxScrollOffset, max(0, target))
            if reduceMotion {
                scrollOffset = clamped
            } else {
                withAnimation(.easeOut(duration: 0.25)) {
                    scrollOffset = clamped
                }
            }
        }
    }

    @ViewBuilder
    private var cameraLayer: some View {
        if cameraEngine.isDemoCameraMode {
            StudioDemoCameraBackdrop(
                isRecording: cameraEngine.isRecording,
                cameraPosition: selectedLens,
                resolution: selectedResolution
            )
        } else {
            CameraPreviewRepresentable(
                session: cameraEngine.previewSession,
                rotationAngle: OrientationLockHelper.currentVideoRotationAngle(for: orientationLock)
            )
        }
    }

    private var topEyeContactHUD: some View {
        HStack(spacing: 8) {
            // Script selector right beneath the Dynamic Island / front lens
            Menu {
                ForEach(scripts) { script in
                    Button {
                        selectScript(script)
                    } label: {
                        if script.id == activeScript?.id {
                            Label(script.title, systemImage: "checkmark")
                        } else {
                            Text(script.title)
                        }
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "text.alignleft")
                        .font(.caption.weight(.bold))
                    Text(activeScript?.title ?? L10n.tr("No Script", locale: locale))
                        .font(AppTypography.captionBold)
                        .lineLimit(1)
                    Image(systemName: "chevron.down")
                        .font(.caption2)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(.ultraThinMaterial, in: Capsule())
                .environment(\.colorScheme, .dark)
            }

            Spacer(minLength: 0)

            // Live telemetry pill
            HStack(spacing: 6) {
                if cameraEngine.isRecording {
                    Circle()
                        .fill(ThemeColors.recordCrimson)
                        .frame(width: 8, height: 8)
                    Text(formatTimer(cameraEngine.recordingElapsedSeconds))
                        .font(AppTypography.monoDigit)
                        .foregroundStyle(.white)
                } else if activeScrollMode == .voiceSync {
                    Circle()
                        .fill(voiceEngine.isPausedForSilence ? ThemeColors.cueAmber : ThemeColors.voiceEmerald)
                        .frame(width: 8, height: 8)
                    Text(
                        voiceEngine.isPausedForSilence
                            ? L10n.tr("Paused", locale: locale)
                            : L10n.tr("Voice", locale: locale)
                    )
                    .font(AppTypography.badge)
                    .foregroundStyle(.white)
                } else {
                    Text(String(format: "%.1f WPM", activeWPM))
                        .font(AppTypography.badge.monospacedDigit())
                        .foregroundStyle(.white)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                cameraEngine.isRecording ? ThemeColors.recordCrimson.opacity(0.45) : Color.black.opacity(0.55),
                in: Capsule()
            )

            // Resolution toggle (1080p free / 4K Pro)
            Button {
                toggleResolution()
            } label: {
                Text(selectedResolution.badgeLabel)
                    .font(AppTypography.badge)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(
                        selectedResolution == .uhd4k ? ThemeColors.brandPrimary : Color.black.opacity(0.55),
                        in: Capsule()
                    )
            }

            // Flip Front/Back lens
            Button {
                flipCameraLens()
            } label: {
                Image(systemName: "arrow.triangle.2.circlepath.camera.fill")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(7)
                    .background(Color.black.opacity(0.55), in: Circle())
            }
            .disabled(cameraEngine.isRecording)
            .accessibilityLabel(L10n.tr("Switch Camera Lens", locale: locale))

            // Orientation lock toggle
            Button {
                cycleOrientationLock()
            } label: {
                Image(systemName: orientationLock.sfSymbol)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(orientationLock == .unlocked ? .white : ThemeColors.cueAmber)
                    .padding(7)
                    .background(Color.black.opacity(0.55), in: Circle())
            }
            .accessibilityLabel(orientationLock.localizedTitle(locale: locale))
        }
    }

    private var prompterOverlayViewport: some View {
        GeometryReader { geo in
            let height = geo.size.height
            let guideY = height * CGFloat(activeFocalGuideRatio)

            ZStack(alignment: .top) {
                // Dark glass overlay behind script for high contrast over live video
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color.black.opacity(activeBackgroundOpacity))
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                    )

                // Scrolling script text container inside fixed-size viewport overlay so long scripts
                // expand to full natural height without truncating, and Mirror X/Y transforms pivot
                // accurately around the viewport center.
                Color.clear
                    .frame(width: geo.size.width, height: geo.size.height)
                    .overlay(alignment: .top) {
                        VStack(alignment: .leading, spacing: 0) {
                            Spacer()
                                .frame(height: max(20, guideY - 12))

                            Group {
                                if let script = activeScript {
                                    Text(renderedScriptAttributedString(for: script.bodyText))
                                        .font(.system(size: activeFontSize, weight: .semibold, design: .rounded))
                                        .lineSpacing(activeFontSize * 0.28)
                                        .multilineTextAlignment(.leading)
                                        .fixedSize(horizontal: false, vertical: true)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                } else {
                                    Text(L10n.tr("Create or select a script in the Scripts tab to begin prompting.", locale: locale))
                                        .font(.title2.weight(.medium))
                                        .foregroundStyle(.white.opacity(0.85))
                                        .fixedSize(horizontal: false, vertical: true)
                                        .frame(maxWidth: .infinity, alignment: .center)
                                }
                            }
                            .background(
                                GeometryReader { textGeo in
                                    Color.clear.preference(key: PrompterContentHeightKey.self, value: textGeo.size.height)
                                }
                            )

                            Spacer()
                                .frame(height: max(120, height * 0.72))
                        }
                        .frame(width: geo.size.width, alignment: .topLeading)
                        .padding(.horizontal, activeHorizontalMargin)
                        .offset(y: -scrollOffset)
                    }
                    .scaleEffect(
                        x: mirrorHorizontal ? -1 : 1,
                        y: mirrorVertical ? -1 : 1
                    )

                // Focal Guide Line positioned high near the front lens
                if showFocalGuide {
                    HStack(spacing: 4) {
                        Image(systemName: "arrowtriangle.right.fill")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(ThemeColors.brandAccent)
                        Rectangle()
                            .fill(ThemeColors.brandAccent.opacity(0.55))
                            .frame(height: 1.5)
                        Image(systemName: "arrowtriangle.left.fill")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(ThemeColors.brandAccent)
                    }
                    .padding(.horizontal, 6)
                    .offset(y: guideY)
                    .allowsHitTesting(false)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .mask(
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0.0),
                        .init(color: .white, location: 0.08),
                        .init(color: .white, location: 0.88),
                        .init(color: .clear, location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 4)
                    .onChanged { value in
                        if dragStartOffset == nil {
                            dragStartOffset = scrollOffset
                        }
                        let base = dragStartOffset ?? scrollOffset
                        let verticalDelta = mirrorVertical ? -value.translation.height : value.translation.height
                        let nextOffset = min(maxScrollOffset, max(0, base - verticalDelta))
                        scrollOffset = nextOffset
                        if activeScrollMode == .voiceSync && cachedWordCount > 0 {
                            let fraction = Double(nextOffset / maxScrollOffset)
                            let targetWord = Int((fraction * Double(max(0, cachedWordCount - 1))).rounded())
                            voiceEngine.seekToWordIndex(targetWord)
                        }
                    }
                    .onEnded { _ in
                        dragStartOffset = nil
                    }
            )
            .onAppear {
                viewportHeight = max(200, height)
            }
            .onChange(of: height) { _, newHeight in
                viewportHeight = max(200, newHeight)
            }
            .onPreferenceChange(PrompterContentHeightKey.self) { newHeight in
                if newHeight > 0 {
                    measuredTextHeight = newHeight
                }
            }
        }
        .frame(maxHeight: dockMode == .lensDock ? 320 : .infinity)
        .padding(.horizontal, 10)
        .padding(.top, 8)
    }

    private var liveControlsDrawer: some View {
        VStack(spacing: 12) {
            HStack {
                Picker(L10n.tr("Scroll Mode", locale: locale), selection: $activeScrollMode) {
                    ForEach(PrompterScrollMode.allCases) { mode in
                        Text(mode.localizedTitle(locale: locale)).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: activeScrollMode) { _, newMode in
                    if newMode == .voiceSync && !storeManager.canUseVoiceSync() {
                        activeScrollMode = .constantWPM
                        router.presentPaywallSafely()
                        return
                    }
                    persistActiveScriptSettings()
                    if isPlaying {
                        restartActiveScrollLoop()
                    }
                }

                Spacer(minLength: 8)

                Button {
                    dockMode = (dockMode == .lensDock) ? .fullCanvas : .lensDock
                    preferences.preferredDockMode = dockMode
                } label: {
                    Image(systemName: dockMode == .lensDock ? "arrow.up.left.and.arrow.down.right" : "rectangle.topthird.inset.filled")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(8)
                        .background(Color.white.opacity(0.14), in: Circle())
                }
                .accessibilityLabel(dockMode.localizedTitle(locale: locale))
            }

            // Ultra-fine 1 WPM speed slider & +/- buttons
            VStack(spacing: 4) {
                HStack {
                    Text(L10n.tr("Scroll Pace", locale: locale))
                        .font(AppTypography.captionBold)
                        .foregroundStyle(.white.opacity(0.88))
                    Spacer()
                    Button {
                        adjustWPM(by: -1)
                    } label: {
                        Image(systemName: "minus.circle.fill")
                            .foregroundStyle(.white.opacity(0.9))
                    }
                    .accessibilityLabel(L10n.tr("Decrease Scroll Pace", locale: locale))
                    Text(String(format: "%.1f WPM", activeWPM))
                        .font(AppTypography.monoDigit)
                        .foregroundStyle(ThemeColors.brandAccent)
                        .frame(minWidth: 88)
                    Button {
                        adjustWPM(by: 1)
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .foregroundStyle(.white.opacity(0.9))
                    }
                    .accessibilityLabel(L10n.tr("Increase Scroll Pace", locale: locale))
                }
                Slider(
                    value: $activeWPM,
                    in: AppConstants.minWPM...AppConstants.maxWPM,
                    step: AppConstants.wpmStep
                )
                .tint(ThemeColors.brandAccent)
                .onChange(of: activeWPM) { _, _ in
                    persistActiveScriptSettings()
                }
            }

            // Live Font Size + Margins row
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(L10n.tr("Font", locale: locale))
                        Spacer()
                        Text("\(Int(activeFontSize)) pt")
                            .monospacedDigit()
                    }
                    .font(AppTypography.badge)
                    .foregroundStyle(.white.opacity(0.85))
                    Slider(value: $activeFontSize, in: AppConstants.minFontSize...AppConstants.maxFontSize, step: 1)
                        .tint(ThemeColors.brandPrimary)
                        .onChange(of: activeFontSize) { _, _ in persistActiveScriptSettings() }
                }

                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(L10n.tr("Margins", locale: locale))
                        Spacer()
                        Text("\(Int(activeHorizontalMargin)) pt")
                            .monospacedDigit()
                    }
                    .font(AppTypography.badge)
                    .foregroundStyle(.white.opacity(0.85))
                    Slider(value: $activeHorizontalMargin, in: AppConstants.minHorizontalMargin...AppConstants.maxHorizontalMargin, step: 2)
                        .tint(ThemeColors.brandPrimary)
                        .onChange(of: activeHorizontalMargin) { _, _ in persistActiveScriptSettings() }
                }
            }

            // Live Text & BG Opacity row
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(L10n.tr("Text Alpha", locale: locale))
                        Spacer()
                        Text("\(Int((activeTextOpacity * 100).rounded()))%")
                            .monospacedDigit()
                    }
                    .font(AppTypography.badge)
                    .foregroundStyle(.white.opacity(0.85))
                    Slider(value: $activeTextOpacity, in: AppConstants.minTextOpacity...AppConstants.maxTextOpacity, step: 0.02)
                        .tint(ThemeColors.brandAccent)
                        .onChange(of: activeTextOpacity) { _, _ in persistActiveScriptSettings() }
                }

                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(L10n.tr("BG Alpha", locale: locale))
                        Spacer()
                        Text("\(Int((activeBackgroundOpacity * 100).rounded()))%")
                            .monospacedDigit()
                    }
                    .font(AppTypography.badge)
                    .foregroundStyle(.white.opacity(0.85))
                    Slider(value: $activeBackgroundOpacity, in: AppConstants.minBackgroundOpacity...AppConstants.maxBackgroundOpacity, step: 0.02)
                        .tint(ThemeColors.brandAccent)
                        .onChange(of: activeBackgroundOpacity) { _, _ in persistActiveScriptSettings() }
                }
            }

            // Focal Guide, Countdown, and Mirror X/Y pills
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    drawerTogglePill(
                        title: L10n.tr("Guide Line", locale: locale),
                        icon: "scope",
                        isActive: showFocalGuide
                    ) {
                        showFocalGuide.toggle()
                        persistActiveScriptSettings()
                    }

                    drawerTogglePill(
                        title: L10n.tr("Mirror X", locale: locale),
                        icon: "arrow.left.and.right.righttriangle.left.righttriangle.right.fill",
                        isActive: mirrorHorizontal,
                        isProLocked: !storeManager.canUseMirrorMode()
                    ) {
                        toggleMirrorX()
                    }

                    drawerTogglePill(
                        title: L10n.tr("Mirror Y", locale: locale),
                        icon: "arrow.up.and.down.righttriangle.up.righttriangle.down.fill",
                        isActive: mirrorVertical,
                        isProLocked: !storeManager.canUseMirrorMode()
                    ) {
                        toggleMirrorY()
                    }

                    Menu {
                        ForEach(CountdownDurationOption.allCases) { option in
                            Button(option.localizedTitle(locale: locale)) {
                                activeCountdown = option
                                persistActiveScriptSettings()
                            }
                        }
                    } label: {
                        Label(
                            L10n.tr("Timer: %@", locale: locale, arguments: [activeCountdown.localizedTitle(locale: locale)]),
                            systemImage: "timer"
                        )
                        .font(AppTypography.badge)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.white.opacity(0.14), in: Capsule())
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
        .padding(14)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .environment(\.colorScheme, .dark)
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Color.white.opacity(0.16), lineWidth: 1)
        )
    }

    private func drawerTogglePill(
        title: String,
        icon: String,
        isActive: Bool,
        isProLocked: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            HapticEngine.selection()
            action()
        } label: {
            HStack(spacing: 5) {
                Image(systemName: isProLocked ? "lock.fill" : icon)
                Text(title)
            }
            .font(AppTypography.badge)
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(isActive ? ThemeColors.brandPrimary : Color.white.opacity(0.14), in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private var bottomTransportBar: some View {
        HStack(spacing: 14) {
            Button {
                HapticEngine.impact(.light)
                restartScriptFromTop()
            } label: {
                Image(systemName: "backward.end.fill")
                    .font(.title3)
                    .foregroundStyle(.white)
                    .frame(width: 46, height: 46)
                    .background(.ultraThinMaterial, in: Circle())
                    .environment(\.colorScheme, .dark)
            }
            .accessibilityLabel(L10n.tr("Restart Script", locale: locale))

            Button {
                HapticEngine.impact(.medium)
                togglePlayPause()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    Text(isPlaying ? L10n.tr("Pause", locale: locale) : L10n.tr("Scroll", locale: locale))
                        .font(AppTypography.cardTitle)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .frame(height: 46)
                .background(ThemeColors.brandPrimary, in: Capsule())
            }

            // Record / Stop Video Take Button
            Button {
                HapticEngine.impact(.heavy)
                Task { @MainActor in
                    await handleRecordButtonTap()
                }
            } label: {
                ZStack {
                    Circle()
                        .strokeBorder(.white, lineWidth: 3)
                        .frame(width: 64, height: 64)

                    if cameraEngine.isRecording {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(ThemeColors.recordCrimson)
                            .frame(width: 26, height: 26)
                    } else {
                        Circle()
                            .fill(ThemeColors.recordCrimson)
                            .frame(width: 50, height: 50)
                    }
                }
            }
            .accessibilityLabel(
                cameraEngine.isRecording
                    ? L10n.tr("Stop Recording", locale: locale)
                    : L10n.tr("Start Recording", locale: locale)
            )

            // Live Settings Toggle WITHOUT leaving prompter
            Button {
                HapticEngine.selection()
                if reduceMotion {
                    showLiveControls.toggle()
                } else {
                    withAnimation(.spring(duration: 0.25)) {
                        showLiveControls.toggle()
                    }
                }
            } label: {
                Image(systemName: showLiveControls ? "xmark" : "slider.horizontal.3")
                    .font(.title3)
                    .foregroundStyle(showLiveControls ? ThemeColors.brandAccent : .white)
                    .frame(width: 46, height: 46)
                    .background(.ultraThinMaterial, in: Circle())
                    .environment(\.colorScheme, .dark)
            }
            .accessibilityLabel(L10n.tr("Live Controls", locale: locale))

            // Voice Sync quick toggle
            Button {
                HapticEngine.selection()
                toggleVoiceSyncMode()
            } label: {
                Image(systemName: activeScrollMode == .voiceSync ? "waveform.badge.mic" : "mic.fill")
                    .font(.title3)
                    .foregroundStyle(
                        activeScrollMode == .voiceSync ? ThemeColors.voiceEmerald : .white.opacity(0.88)
                    )
                    .frame(width: 46, height: 46)
                    .background(.ultraThinMaterial, in: Circle())
                    .environment(\.colorScheme, .dark)
            }
            .accessibilityLabel(L10n.tr("Toggle Voice Sync", locale: locale))
        }
    }

    private func countdownOverlay(number: Int) -> some View {
        VStack {
            Spacer()
                .frame(height: 110)
            ZStack {
                Circle()
                    .fill(Color.black.opacity(0.72))
                    .frame(width: 112, height: 112)
                Circle()
                    .strokeBorder(ThemeColors.brandAccent, lineWidth: 4)
                    .frame(width: 112, height: 112)
                Text("\(number)")
                    .font(.largeTitle.weight(.bold).monospacedDigit())
                    .foregroundStyle(.white)
            }
            Spacer()
        }
        .allowsHitTesting(false)
    }

    private func statusToastBanner(message: String) -> some View {
        HStack(spacing: 10) {
            Text(message)
                .font(AppTypography.captionBold)
                .foregroundStyle(.white)
                .lineLimit(2)

            Spacer(minLength: 0)

            if let take = lastSavedTake,
               !take.isDeleted,
               let exportURL = take.localFileURL,
               take.hasLocalVideoFile,
               !take.savedToPhotos {
                Button(L10n.tr("Save to Photos", locale: locale)) {
                    Task { @MainActor in
                        let saved = await cameraEngine.exportVideoToPhotos(fileURL: exportURL)
                        if saved {
                            take.savedToPhotos = true
                            try? modelContext.save()
                            savedTakeBannerMessage = L10n.tr("Exported take to Photo Library.", locale: locale)
                        } else if let err = cameraEngine.lastErrorMessage {
                            studioErrorMessage = err
                        }
                    }
                }
                .font(AppTypography.badge)
                .foregroundStyle(ThemeColors.brandAccent)
            }

            Button {
                savedTakeBannerMessage = nil
                studioErrorMessage = nil
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.white.opacity(0.7))
            }
            .accessibilityLabel(L10n.tr("Dismiss", locale: locale))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .environment(\.colorScheme, .dark)
    }

    // MARK: - Helpers & Actions

    private func renderedScriptAttributedString(for bodyText: String) -> AttributedString {
        let baseColor = Color.white.opacity(activeTextOpacity)
        var attributed = AttributedString(bodyText)
        attributed.foregroundColor = baseColor

        guard activeScrollMode == .voiceSync, cachedWordCount > 0 else {
            return attributed
        }

        let targetWordIdx = voiceEngine.currentWordIndex
        var wordCounter = 0
        let nsRange = bodyText.startIndex..<bodyText.endIndex
        bodyText.enumerateSubstrings(in: nsRange, options: [.byWords]) { substring, subRange, _, _ in
            guard let raw = substring,
                  !raw.trimmingCharacters(in: .punctuationCharacters.union(.symbols)).isEmpty else {
                return
            }
            if let attrRange = Range(subRange, in: attributed) {
                if wordCounter < targetWordIdx {
                    attributed[attrRange].foregroundColor = Color.white.opacity(max(0.28, activeTextOpacity * 0.45))
                } else if wordCounter == targetWordIdx {
                    attributed[attrRange].foregroundColor = ThemeColors.brandAccent
                }
            }
            wordCounter += 1
        }
        return attributed
    }

    private func syncStateFromActiveScript(force: Bool) {
        guard let script = activeScript else {
            if force {
                loadedScriptID = nil
                cachedWordCount = 1
                scrollOffset = 0
                activeWPM = preferences.defaultWPM
                activeFontSize = preferences.defaultFontSize
                activeTextOpacity = preferences.defaultTextOpacity
                activeBackgroundOpacity = preferences.defaultBackgroundOpacity
                activeHorizontalMargin = preferences.defaultHorizontalMargin
                activeCountdown = preferences.defaultCountdown
                showFocalGuide = true
                mirrorHorizontal = false
                mirrorVertical = false
                activeScrollMode = .constantWPM
                voiceEngine.configureScript("", resetIndex: true)
            }
            return
        }

        loadedScriptID = script.id
        preferences.activeScriptID = script.id
        cachedWordCount = max(1, VoiceSyncMatcher.tokenize(script.bodyText).count)
        activeWPM = script.targetWPM
        activeFontSize = script.fontSize
        activeTextOpacity = script.textOpacity
        activeBackgroundOpacity = script.backgroundOpacity
        activeHorizontalMargin = script.horizontalMargin
        activeFocalGuideRatio = script.focalGuideRatio
        showFocalGuide = script.showFocalGuide
        mirrorHorizontal = storeManager.canUseMirrorMode() ? script.mirrorHorizontal : false
        mirrorVertical = storeManager.canUseMirrorMode() ? script.mirrorVertical : false
        activeCountdown = script.countdownOption
        activeScrollMode = (script.voiceScrollPreferred && storeManager.canUseVoiceSync()) ? .voiceSync : .constantWPM

        scrollOffset = 0
        voiceEngine.configureScript(script.bodyText, resetIndex: true)
    }

    @MainActor
    private func restartStudioCameraPreviewIfNeeded() async {
        guard !cameraEngine.isRecording else { return }
        cameraEngine.attachAudioSampleConsumer(voiceEngine)
        await cameraEngine.startPreviewSession(
            position: selectedLens,
            resolution: selectedResolution,
            preferDemoIfUnavailable: true
        )
    }

    private func selectScript(_ script: TeleprompterScript) {
        stopAllPlaybackAndCountdown()
        router.selectedScriptID = script.id
        preferences.activeScriptID = script.id
        syncStateFromActiveScript(force: true)
        CLSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
    }

    private func persistActiveScriptSettings() {
        guard let script = activeScript else {
            preferences.defaultWPM = activeWPM
            preferences.defaultFontSize = activeFontSize
            preferences.defaultTextOpacity = activeTextOpacity
            preferences.defaultBackgroundOpacity = activeBackgroundOpacity
            preferences.defaultHorizontalMargin = activeHorizontalMargin
            preferences.defaultCountdown = activeCountdown
            return
        }
        script.targetWPM = TeleprompterScript.clampWPM(activeWPM)
        script.fontSize = TeleprompterScript.clampFontSize(activeFontSize)
        script.textOpacity = TeleprompterScript.clampTextOpacity(activeTextOpacity)
        script.backgroundOpacity = TeleprompterScript.clampBackgroundOpacity(activeBackgroundOpacity)
        script.horizontalMargin = TeleprompterScript.clampHorizontalMargin(activeHorizontalMargin)
        script.focalGuideRatio = TeleprompterScript.clampFocalGuideRatio(activeFocalGuideRatio)
        script.showFocalGuide = showFocalGuide
        script.mirrorHorizontal = mirrorHorizontal
        script.mirrorVertical = mirrorVertical
        script.voiceScrollPreferred = (activeScrollMode == .voiceSync)
        script.countdownOption = activeCountdown
        script.updatedAt = Date()
        try? modelContext.save()
    }

    private func adjustWPM(by delta: Double) {
        HapticEngine.selection()
        activeWPM = TeleprompterScript.clampWPM(activeWPM + delta)
        persistActiveScriptSettings()
    }

    private func toggleMirrorX() {
        guard storeManager.canUseMirrorMode() else {
            router.presentPaywallSafely()
            return
        }
        mirrorHorizontal.toggle()
        persistActiveScriptSettings()
    }

    private func toggleMirrorY() {
        guard storeManager.canUseMirrorMode() else {
            router.presentPaywallSafely()
            return
        }
        mirrorVertical.toggle()
        persistActiveScriptSettings()
    }

    private func toggleVoiceSyncMode() {
        if activeScrollMode == .voiceSync {
            activeScrollMode = .constantWPM
            voiceEngine.stop()
            persistActiveScriptSettings()
            if isPlaying {
                restartActiveScrollLoop()
            }
        } else {
            guard storeManager.canUseVoiceSync() else {
                router.presentPaywallSafely()
                return
            }
            activeScrollMode = .voiceSync
            persistActiveScriptSettings()
            if isPlaying {
                restartActiveScrollLoop()
            }
        }
    }

    private func toggleResolution() {
        guard !cameraEngine.isRecording else { return }
        if selectedResolution == .hd1080p {
            guard storeManager.canRecord4K() else {
                router.presentPaywallSafely()
                return
            }
            selectedResolution = .uhd4k
        } else {
            selectedResolution = .hd1080p
        }
        preferences.preferredResolution = selectedResolution
        Task { @MainActor in
            await cameraEngine.switchResolution(to: selectedResolution)
        }
    }

    private func flipCameraLens() {
        guard !cameraEngine.isRecording else { return }
        selectedLens = (selectedLens == .front) ? .back : .front
        preferences.preferredCameraLens = selectedLens
        Task { @MainActor in
            await cameraEngine.switchCameraPosition(to: selectedLens)
        }
    }

    private func cycleOrientationLock() {
        switch orientationLock {
        case .unlocked: orientationLock = .portrait
        case .portrait: orientationLock = .landscape
        case .landscape: orientationLock = .unlocked
        }
        preferences.preferredOrientationLock = orientationLock
        OrientationLockHelper.apply(orientationLock)
        cameraEngine.updateVideoRotationAngle(
            OrientationLockHelper.currentVideoRotationAngle(for: orientationLock)
        )
    }

    private func restartScriptFromTop() {
        scrollOffset = 0
        voiceEngine.seekToWordIndex(0)
    }

    private func togglePlayPause() {
        if countdownRemaining != nil {
            cancelCountdownOnly()
            return
        }
        if isPlaying {
            pauseScrolling()
        } else {
            startScrolling()
        }
    }

    @MainActor
    private func handleRecordButtonTap() async {
        if countdownRemaining != nil {
            cancelCountdownOnly()
            return
        }
        if cameraEngine.isRecording {
            await finishRecordingAndSaveTake()
            return
        }

        let seconds = activeCountdown.rawValue
        if seconds > 0 {
            countdownTask?.cancel()
            countdownTask = Task { @MainActor in
                for step in stride(from: seconds, through: 1, by: -1) {
                    guard !Task.isCancelled else { return }
                    countdownRemaining = step
                    HapticEngine.impact(.light)
                    try? await Task.sleep(for: .seconds(1))
                }
                guard !Task.isCancelled else { return }
                countdownRemaining = nil
                beginRecordingAndScrolling()
            }
        } else {
            beginRecordingAndScrolling()
        }
    }

    private func beginRecordingAndScrolling() {
        savedTakeBannerMessage = nil
        studioErrorMessage = nil
        let script = activeScript
        let title = script?.title ?? L10n.tr("Studio Take", locale: locale)
        let started = cameraEngine.startRecording(
            scriptID: script?.id ?? UUID(),
            scriptTitle: title,
            resolution: selectedResolution,
            cameraPosition: selectedLens,
            scrollMode: activeScrollMode,
            wpmUsed: activeWPM
        )
        guard started else {
            studioErrorMessage = cameraEngine.lastErrorMessage
            return
        }
        HapticEngine.success()
        if !isPlaying {
            startScrolling()
        }
    }

    @MainActor
    private func finishRecordingAndSaveTake() async {
        pauseScrolling()
        let context = modelContext
        let prefs = preferences
        let store = storeManager
        let targetScript = activeScript
        let fallbackTitle = L10n.tr("Studio Take", locale: locale)

        guard let take = await cameraEngine.finalizeAndSaveTake(
            into: context,
            targetScript: targetScript,
            fallbackTitle: fallbackTitle
        ) else {
            if let err = cameraEngine.lastErrorMessage {
                studioErrorMessage = err
            }
            return
        }

        lastSavedTake = take
        savedTakeBannerMessage = L10n.tr("Saved take (%@) locally.", locale: prefs.effectiveLocale, arguments: [take.formattedDuration])
        CLSyncService.syncAll(preferences: prefs, isPro: store.isPro, modelContext: context)
        HapticEngine.success()
    }

    private func startScrolling() {
        isPlaying = true
        restartActiveScrollLoop()
    }

    private func pauseScrolling() {
        isPlaying = false
        scrollLoopTask?.cancel()
        scrollLoopTask = nil
        voiceEngine.stop()
    }

    private func stopAllPlaybackAndCountdown() {
        cancelCountdownOnly()
        pauseScrolling()
    }

    private func cancelCountdownOnly() {
        countdownTask?.cancel()
        countdownTask = nil
        countdownRemaining = nil
    }

    private func restartActiveScrollLoop() {
        scrollLoopTask?.cancel()
        scrollLoopTask = nil

        if activeScrollMode == .voiceSync {
            let body = activeScript?.bodyText ?? ""
            let currentIdx = voiceEngine.currentWordIndex
            let useExternalCam = cameraEngine.isSessionRunning && !cameraEngine.isDemoCameraMode
            let simDemo = cameraEngine.isDemoCameraMode
            let autoPause = preferences.autoPauseOnSilence
            let loc = preferences.effectiveLocale

            scrollLoopTask = Task { @MainActor in
                let started = await voiceEngine.start(
                    scriptText: body,
                    startWordIndex: currentIdx,
                    locale: loc,
                    useExternalCameraAudio: useExternalCam,
                    simulateInDemoMode: simDemo,
                    autoPauseOnSilence: autoPause,
                    onFallbackToConstantWPM: {
                        activeScrollMode = .constantWPM
                        if isPlaying {
                            restartActiveScrollLoop()
                        }
                    }
                )
                if started && (!isPlaying || Task.isCancelled) {
                    voiceEngine.stop()
                }
            }
            return
        }

        voiceEngine.stop()
        scrollLoopTask = Task { @MainActor in
            var lastTick = Date()
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(16))
                guard !Task.isCancelled, isPlaying, activeScrollMode == .constantWPM else { return }

                let now = Date()
                let dt = min(0.1, max(0.001, now.timeIntervalSince(lastTick)))
                lastTick = now

                let words = Double(max(1, cachedWordCount))
                let totalSeconds = (words / max(AppConstants.minWPM, activeWPM)) * 60.0
                let ptsPerSecond = maxScrollOffset / CGFloat(max(1.0, totalSeconds))

                let next = scrollOffset + (ptsPerSecond * CGFloat(dt))
                if next >= maxScrollOffset {
                    scrollOffset = maxScrollOffset
                    isPlaying = false
                    return
                } else {
                    scrollOffset = next
                }
            }
        }
    }

    private func handleRemoteAction(_ action: RemoteShortcutAction) {
        switch action {
        case .togglePlayPause:
            togglePlayPause()
        case .increaseWPM:
            adjustWPM(by: 1)
        case .decreaseWPM:
            adjustWPM(by: -1)
        case .nudgeForward:
            scrollOffset = min(maxScrollOffset, scrollOffset + 80)
        case .nudgeBackward:
            scrollOffset = max(0, scrollOffset - 80)
        case .toggleRecord:
            Task { @MainActor in
                await handleRecordButtonTap()
            }
        case .toggleMirror:
            toggleMirrorX()
        case .toggleVoiceSync:
            toggleVoiceSyncMode()
        case .restartScript:
            restartScriptFromTop()
        }
    }

    private func formatTimer(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded()))
        let mins = total / 60
        let secs = total % 60
        return String(format: "%02d:%02d", mins, secs)
    }
}
