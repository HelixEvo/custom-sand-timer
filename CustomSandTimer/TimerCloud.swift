import CloudKit
import Foundation

// Only the reusable part of the library leaves this device. Selection, elapsed
// time, alerts and the entire child lock implementation stay local.
struct TimerSettings: Codable, Equatable {
    var timers: [ActivityTimer]
    var showTime: Bool
    var stayAwake: Bool

    var photos: Set<UUID> { Set(timers.compactMap { $0.backdrop.photoID }) }

    // Replay changes since this device's last successful sync on top of the
    // latest server copy. An unchanged local timer never undoes a remote edit.
    func merging(into remote: Self, since previous: Self?) -> Self {
        var result = remote
        guard let previous else {
            // Older installations generated different IDs for the same examples.
            // A new iPad must not bring back examples deleted on the first one.
            var examples = ActivityTimer.examples
            for timer in timers {
                if let index = examples.firstIndex(where: { $0.matches(timer) }) {
                    examples.remove(at: index)
                    continue
                }
                guard !result.timers.contains(timer) else { continue }
                var addition = timer
                if result.timers.contains(where: { $0.id == timer.id }) {
                    // Two independently edited copies from a device backup.
                    guard !result.timers.contains(where: { $0.matches(timer) }) else { continue }
                    addition.id = UUID()
                }
                result.timers.append(addition)
            }
            return result
        }

        let removed = Set(previous.timers.map(\.id)).subtracting(timers.map(\.id))
        result.timers.removeAll { removed.contains($0.id) }
        for timer in timers where !previous.timers.contains(timer) {
            if let index = result.timers.firstIndex(where: { $0.id == timer.id }) {
                result.timers[index] = timer
            } else if !previous.timers.contains(where: { $0.id == timer.id }) {
                result.timers.append(timer)
            }
        }
        // Two devices can each delete the other's last remaining timer offline.
        if result.timers.isEmpty { result.timers = [timers[0]] }
        if showTime != previous.showTime { result.showTime = showTime }
        if stayAwake != previous.stayAwake { result.stayAwake = stayAwake }
        return result
    }
}

private extension ActivityTimer {
    func matches(_ other: ActivityTimer) -> Bool {
        name == other.name && seconds == other.seconds && backdrop == other.backdrop
    }
}

enum TimerCloud {
    enum Failure: Error { case differentAccount, unreadableLibrary, removedLibrary }

    private static let zone = CKRecordZone.ID(zoneName: "CustomSandTimer", ownerName: CKCurrentUserDefaultName)
    private static let libraryID = CKRecord.ID(recordName: "library-v1", zoneID: zone)

    static func account() async throws -> String {
        try await CKContainer.default().userRecordID().recordName
    }

    private static func photoID(_ id: UUID) -> CKRecord.ID {
        CKRecord.ID(recordName: id.uuidString, zoneID: zone)
    }

    private static func fetchLibrary(in database: CKDatabase, firstSync: Bool) async throws -> CKRecord? {
        do {
            return try await database.record(for: libraryID)
        } catch let error as CKError where error.code == .zoneNotFound || error.code == .userDeletedZone {
            guard firstSync else { throw Failure.removedLibrary }
            try Task.checkCancellation()
            _ = try await database.save(CKRecordZone(zoneID: zone))
            return nil
        } catch let error as CKError where error.code == .unknownItem {
            guard firstSync else { throw Failure.removedLibrary }
            return nil
        }
    }

    static func sync(_ local: TimerSettings, since previous: TimerSettings?, owner: String) async throws -> TimerSettings {
        guard try await account() == owner else { throw Failure.differentAccount }
        try Task.checkCancellation()
        let database = CKContainer.default().privateCloudDatabase
        let record = try await fetchLibrary(in: database, firstSync: previous == nil)
        let remote: TimerSettings?
        if let record {
            guard let data = record.encryptedValues["settings"] as? Data,
                  let settings = try? JSONDecoder().decode(TimerSettings.self, from: data),
                  !settings.timers.isEmpty,
                  settings.timers.allSatisfy({ (1...3_599_999).contains($0.seconds) }),
                  Set(settings.timers.map(\.id)).count == settings.timers.count else {
                throw Failure.unreadableLibrary
            }
            remote = settings
        } else {
            remote = nil
        }

        let merged = remote.map { local.merging(into: $0, since: previous) } ?? local
        let uploaded = remote?.photos ?? []
        // Photo IDs are immutable. Read each missing asset once, off the main
        // actor, before making a new timer visible to the app or widget.
        for id in merged.photos.intersection(uploaded) {
            guard !FileManager.default.fileExists(atPath: PhotoStore.url(for: id).path) else { continue }
            try Task.checkCancellation()
            let photo = try await database.record(for: photoID(id))
            guard let url = (photo["jpeg"] as? CKAsset)?.fileURL else { throw Failure.unreadableLibrary }
            try Task.checkCancellation()
            try PhotoStore.save(Data(contentsOf: url), id: id)
        }
        guard merged != remote else { return merged }

        let manifest = record ?? CKRecord(recordType: "TimerLibrary", recordID: libraryID)
        manifest.encryptedValues["settings"] = try JSONEncoder().encode(merged) as NSData
        var changes = [manifest]
        for id in merged.photos.subtracting(uploaded) {
            let photo = CKRecord(recordType: "TimerPhoto", recordID: photoID(id))
            let url = PhotoStore.url(for: id)
            guard FileManager.default.fileExists(atPath: url.path) else { throw CocoaError(.fileNoSuchFile) }
            photo["jpeg"] = CKAsset(fileURL: url)
            changes.append(photo)
        }

        // One transaction in a private custom zone. A simultaneous edit rejects
        // the whole batch, including photo deletions. Retry from a fresh read.
        guard try await account() == owner else { throw Failure.differentAccount }
        try Task.checkCancellation()
        let deletions = uploaded.subtracting(merged.photos).map(photoID)
        let result = try await database.modifyRecords(
            saving: changes, deleting: deletions, savePolicy: .ifServerRecordUnchanged, atomically: true
        )
        for value in result.saveResults.values { _ = try value.get() }
        for value in result.deleteResults.values { _ = try value.get() }
        try Task.checkCancellation()
        // Wake other open devices without storing any timer data in key-value storage.
        NSUbiquitousKeyValueStore.default.set(UUID().uuidString, forKey: "libraryChanged")
        return merged
    }
}
