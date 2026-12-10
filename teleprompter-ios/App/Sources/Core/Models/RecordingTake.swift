import Foundation
import SwiftData

@Model
public final class RecordingTake {
    public var id: UUID = UUID()
    public var scriptID: UUID = UUID()
    public var scriptTitleSnapshot: String = ""
    public var recordedAt: Date = Date()
    public var durationSeconds: Double = 0
    public var resolutionRaw: String = VideoResolutionPreset.hd1080p.rawValue
    public var cameraPositionRaw: String = CameraLensPosition.front.rawValue
    public var scrollModeRaw: String = PrompterScrollMode.constantWPM.rawValue
    public var wpmUsed: Double = AppConstants.defaultWPM
    public var videoFileName: String = ""
    public var fileSizeBytes: Int64 = 0
    public var savedToPhotos: Bool = false
    public var isSimulatedTake: Bool = false
    public var notes: String = ""

    public var script: TeleprompterScript? = nil

    public init(
        id: UUID = UUID(),
        scriptID: UUID,
        scriptTitleSnapshot: String,
        recordedAt: Date = Date(),
        durationSeconds: Double = 0,
        resolution: VideoResolutionPreset = .hd1080p,
        cameraPosition: CameraLensPosition = .front,
        scrollMode: PrompterScrollMode = .constantWPM,
        wpmUsed: Double = AppConstants.defaultWPM,
        videoFileName: String = "",
        fileSizeBytes: Int64 = 0,
        savedToPhotos: Bool = false,
        isSimulatedTake: Bool = false,
        notes: String = "",
        script: TeleprompterScript? = nil
    ) {
        self.id = id
        self.scriptID = scriptID
        self.scriptTitleSnapshot = scriptTitleSnapshot.trimmingCharacters(in: .whitespacesAndNewlines)
        self.recordedAt = recordedAt
        self.durationSeconds = max(0, durationSeconds)
        self.resolutionRaw = resolution.rawValue
        self.cameraPositionRaw = cameraPosition.rawValue
        self.scrollModeRaw = scrollMode.rawValue
        self.wpmUsed = TeleprompterScript.clampWPM(wpmUsed)
        self.videoFileName = videoFileName
        self.fileSizeBytes = max(0, fileSizeBytes)
        self.savedToPhotos = savedToPhotos
        self.isSimulatedTake = isSimulatedTake
        self.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        self.script = script
    }

    public var resolution: VideoResolutionPreset {
        get { VideoResolutionPreset(rawValue: resolutionRaw) ?? .hd1080p }
        set { resolutionRaw = newValue.rawValue }
    }

    public var cameraPosition: CameraLensPosition {
        get { CameraLensPosition(rawValue: cameraPositionRaw) ?? .front }
        set { cameraPositionRaw = newValue.rawValue }
    }

    public var scrollMode: PrompterScrollMode {
        get { PrompterScrollMode(rawValue: scrollModeRaw) ?? .constantWPM }
        set { scrollModeRaw = newValue.rawValue }
    }

    public var localFileURL: URL? {
        guard !videoFileName.isEmpty else { return nil }
        return Self.takesDirectoryURL().appendingPathComponent(videoFileName)
    }

    public var hasLocalVideoFile: Bool {
        guard let url = localFileURL else { return false }
        return FileManager.default.fileExists(atPath: url.path)
    }

    public var formattedDuration: String {
        let total = max(0, Int(durationSeconds.rounded()))
        let mins = total / 60
        let secs = total % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    public var formattedFileSize: String {
        guard fileSizeBytes > 0 else { return "—" }
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter.string(fromByteCount: fileSizeBytes)
    }

    public func deleteLocalVideoFile() {
        guard let url = localFileURL else { return }
        try? FileManager.default.removeItem(at: url)
    }

    public static func takesDirectoryURL() -> URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = docs.appendingPathComponent(AppConstants.takesDirectoryName, isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }
}
