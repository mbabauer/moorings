import XCTest
@testable import Moorings

final class FileProfileStoreTests: XCTestCase {
    private var testDirectoryURL: URL!
    private var fileManager: FileManager!

    override func setUp() {
        super.setUp()
        fileManager = FileManager.default
        let tempBaseURL = fileManager.temporaryDirectory
        let testFolderName = "moorings-test-\(UUID().uuidString)"
        testDirectoryURL = tempBaseURL.appendingPathComponent(testFolderName)

        // Create the test directory
        try? fileManager.createDirectory(at: testDirectoryURL, withIntermediateDirectories: true)
    }

    override func tearDown() {
        // Clean up test directory
        try? fileManager.removeItem(at: testDirectoryURL)
        super.tearDown()
    }

    // MARK: - Load Tests

    func test_loadProfiles_whenFileDoesNotExist_returnsEmptyArray() throws {
        let store = FileProfileStore(directoryURL: testDirectoryURL, fileManager: fileManager)
        let profiles = try store.loadProfiles()
        XCTAssertEqual(profiles, [])
    }

    // MARK: - Round-Trip Tests

    func test_roundTrip_saveThenLoad_preservesProfiles() throws {
        let store = FileProfileStore(directoryURL: testDirectoryURL, fileManager: fileManager)

        let originalProfiles = try [
            DisplayConfigProfile(
                id: XCTUnwrap(UUID(uuidString: "11111111-1111-1111-1111-111111111111")),
                name: "Profile A",
                signature: DisplayConfigurationSignature(
                    displays: [
                        DisplaySignature(
                            uuidString: "UUID-1",
                            vendorNumber: 100,
                            modelNumber: 200,
                            serialNumber: 300,
                            widthPx: 1920,
                            heightPx: 1080
                        ),
                    ]
                ),
                windowRules: [
                    WindowRule(
                        bundleIdentifier: "com.apple.Safari",
                        matchTitleRegex: nil,
                        targetDisplayUUID: "UUID-1",
                        position: CGPoint(x: 10, y: 20),
                        size: CGSize(width: 500, height: 600),
                        shouldBeRunning: true,
                        launchIfMissing: false
                    ),
                ]
            ),
        ]

        try store.save(profiles: originalProfiles)
        let loadedProfiles = try store.loadProfiles()

        XCTAssertEqual(loadedProfiles.count, 1)
        XCTAssertEqual(loadedProfiles[0].id, originalProfiles[0].id)
        XCTAssertEqual(loadedProfiles[0].name, originalProfiles[0].name)
        XCTAssertEqual(loadedProfiles[0].windowRules.count, 1)
    }

    func test_roundTrip_multipleProfiles() throws {
        let store = FileProfileStore(directoryURL: testDirectoryURL, fileManager: fileManager)

        let profiles = try [
            DisplayConfigProfile(
                id: XCTUnwrap(UUID(uuidString: "11111111-1111-1111-1111-111111111111")),
                name: "Profile 1",
                signature: DisplayConfigurationSignature(
                    displays: [DisplaySignature(uuidString: "UUID-A", vendorNumber: 1, modelNumber: 2, serialNumber: 3)]
                ),
                windowRules: []
            ),
            DisplayConfigProfile(
                id: XCTUnwrap(UUID(uuidString: "22222222-2222-2222-2222-222222222222")),
                name: "Profile 2",
                signature: DisplayConfigurationSignature(
                    displays: [
                        DisplaySignature(uuidString: "UUID-B", vendorNumber: 10, modelNumber: 20, serialNumber: 30),
                    ]
                ),
                windowRules: []
            ),
            DisplayConfigProfile(
                id: XCTUnwrap(UUID(uuidString: "33333333-3333-3333-3333-333333333333")),
                name: "Profile 3",
                signature: DisplayConfigurationSignature(
                    displays: [
                        DisplaySignature(uuidString: "UUID-A", vendorNumber: 1, modelNumber: 2, serialNumber: 3),
                        DisplaySignature(uuidString: "UUID-B", vendorNumber: 10, modelNumber: 20, serialNumber: 30),
                    ]
                ),
                windowRules: []
            ),
        ]

        try store.save(profiles: profiles)
        let loadedProfiles = try store.loadProfiles()

        XCTAssertEqual(loadedProfiles.count, 3)
        XCTAssertEqual(loadedProfiles[0].id, profiles[0].id)
        XCTAssertEqual(loadedProfiles[1].id, profiles[1].id)
        XCTAssertEqual(loadedProfiles[2].id, profiles[2].id)
    }

    // MARK: - Atomic Write Tests

    func test_atomicWrite_noTempFileLeftover() throws {
        let store = FileProfileStore(directoryURL: testDirectoryURL, fileManager: fileManager)
        let profiles = [
            DisplayConfigProfile(
                id: UUID(),
                name: "Test Profile",
                signature: DisplayConfigurationSignature(displays: []),
                windowRules: []
            ),
        ]

        try store.save(profiles: profiles)

        let files = try fileManager.contentsOfDirectory(at: testDirectoryURL, includingPropertiesForKeys: nil)
        let tmpFiles = files.filter { $0.lastPathComponent.contains(".tmp") }

        XCTAssertEqual(tmpFiles.count, 0, "No temporary files should remain after save")

        // Verify that profiles.json exists
        let profilesFile = testDirectoryURL.appendingPathComponent("profiles.json")
        XCTAssertTrue(fileManager.fileExists(atPath: profilesFile.path))
    }

    func test_atomicWrite_firstSave_createsProfilesFile() throws {
        let store = FileProfileStore(directoryURL: testDirectoryURL, fileManager: fileManager)
        let profiles = [
            DisplayConfigProfile(
                id: UUID(),
                name: "Profile",
                signature: DisplayConfigurationSignature(displays: []),
                windowRules: []
            ),
        ]

        try store.save(profiles: profiles)

        let profilesFile = testDirectoryURL.appendingPathComponent("profiles.json")
        XCTAssertTrue(fileManager.fileExists(atPath: profilesFile.path))
    }

    // MARK: - Corruption Recovery Tests

    private var profilesFile: URL {
        testDirectoryURL.appendingPathComponent("profiles.json")
    }

    /// Backup files by contract: `profiles.json.<anything>.bak`. The exact
    /// name format is deliberately not pinned.
    private func backupFiles() throws -> [URL] {
        try fileManager.contentsOfDirectory(at: testDirectoryURL, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasPrefix("profiles.json.") && $0.lastPathComponent.hasSuffix(".bak") }
    }

    private func backupContents() throws -> Set<Data> {
        try Set(backupFiles().map { try Data(contentsOf: $0) })
    }

    func test_corruptionRecovery_malformedJSON_recoversAndBacksUp() throws {
        let store = FileProfileStore(directoryURL: testDirectoryURL, fileManager: fileManager)
        let corruptData = Data("{ this is not valid json }".utf8)
        try corruptData.write(to: profilesFile)

        let loadedProfiles = try store.loadProfiles()

        XCTAssertEqual(loadedProfiles, [], "Corrupt file should result in empty array")
        XCTAssertEqual(try backupContents(), [corruptData])
        XCTAssertEqual(try backupFiles().count, 1)
    }

    func test_corruptionRecovery_existingBackup_isPreservedAlongsideNewBackup() throws {
        let store = FileProfileStore(directoryURL: testDirectoryURL, fileManager: fileManager)
        let oldBackupContent = Data("old backup content".utf8)
        try oldBackupContent.write(to: testDirectoryURL.appendingPathComponent("profiles.json.bak"))
        let newCorruptContent = Data("new corrupt content".utf8)
        try newCorruptContent.write(to: profilesFile)

        let loadedProfiles = try store.loadProfiles()

        XCTAssertEqual(loadedProfiles, [])
        XCTAssertEqual(try backupFiles().count, 2, "Both backups should exist as distinct files")
        XCTAssertEqual(try backupContents(), [oldBackupContent, newCorruptContent])
    }

    func test_corruptionRecovery_twoConsecutiveCorruptLoads_preserveBoth() throws {
        let store = FileProfileStore(directoryURL: testDirectoryURL, fileManager: fileManager)
        let first = Data("first corruption".utf8)
        let second = Data("second corruption".utf8)

        try first.write(to: profilesFile)
        XCTAssertEqual(try store.loadProfiles(), [])
        try second.write(to: profilesFile)
        XCTAssertEqual(try store.loadProfiles(), [])

        XCTAssertEqual(try backupFiles().count, 2)
        XCTAssertEqual(try backupContents(), [first, second])
    }

    func test_corruptionRecovery_newerSchemaVersion_isPreservedByteForByteAndStoreStartsEmpty() throws {
        let store = FileProfileStore(directoryURL: testDirectoryURL, fileManager: fileManager)
        let newerData = Data(#"{ "schemaVersion": 999,  "profiles": [], "futureField": {"a": 1} }"#.utf8)
        try newerData.write(to: profilesFile)

        let loadedProfiles = try store.loadProfiles()

        XCTAssertEqual(loadedProfiles, [], "Unsupported schema should result in empty array")
        XCTAssertEqual(try backupContents(), [newerData])
    }

    func test_corruptionRecovery_newerSchemaVersion_doesNotOverwriteExistingBackup() throws {
        let store = FileProfileStore(directoryURL: testDirectoryURL, fileManager: fileManager)
        let oldBackupContent = Data("earlier corruption".utf8)
        try oldBackupContent.write(to: testDirectoryURL.appendingPathComponent("profiles.json.bak"))
        let newerData = Data(#"{"schemaVersion": 999, "profiles": []}"#.utf8)
        try newerData.write(to: profilesFile)

        let loadedProfiles = try store.loadProfiles()

        XCTAssertEqual(loadedProfiles, [])
        XCTAssertEqual(try backupFiles().count, 2)
        XCTAssertEqual(try backupContents(), [oldBackupContent, newerData])
    }

    // MARK: - Consecutive Save Tests

    func test_consecutiveSaves_secondSaveReflectsNewData() throws {
        let store = FileProfileStore(directoryURL: testDirectoryURL, fileManager: fileManager)

        let firstProfile = try DisplayConfigProfile(
            id: XCTUnwrap(UUID(uuidString: "11111111-1111-1111-1111-111111111111")),
            name: "First",
            signature: DisplayConfigurationSignature(displays: []),
            windowRules: []
        )

        let secondProfile = try DisplayConfigProfile(
            id: XCTUnwrap(UUID(uuidString: "22222222-2222-2222-2222-222222222222")),
            name: "Second",
            signature: DisplayConfigurationSignature(displays: []),
            windowRules: []
        )

        // First save
        try store.save(profiles: [firstProfile])
        var loaded = try store.loadProfiles()
        XCTAssertEqual(loaded.count, 1)
        XCTAssertEqual(loaded[0].name, "First")

        // Second save with different data
        try store.save(profiles: [secondProfile])
        loaded = try store.loadProfiles()
        XCTAssertEqual(loaded.count, 1)
        XCTAssertEqual(loaded[0].name, "Second")
        XCTAssertEqual(loaded[0].id, secondProfile.id)
    }

    func test_consecutiveSaves_replacesOldData() throws {
        let store = FileProfileStore(directoryURL: testDirectoryURL, fileManager: fileManager)

        let profile1 = try DisplayConfigProfile(
            id: XCTUnwrap(UUID(uuidString: "11111111-1111-1111-1111-111111111111")),
            name: "Profile 1",
            signature: DisplayConfigurationSignature(displays: []),
            windowRules: []
        )

        let profile2 = try DisplayConfigProfile(
            id: XCTUnwrap(UUID(uuidString: "22222222-2222-2222-2222-222222222222")),
            name: "Profile 2",
            signature: DisplayConfigurationSignature(displays: []),
            windowRules: []
        )

        let profile3 = try DisplayConfigProfile(
            id: XCTUnwrap(UUID(uuidString: "33333333-3333-3333-3333-333333333333")),
            name: "Profile 3",
            signature: DisplayConfigurationSignature(displays: []),
            windowRules: []
        )

        try store.save(profiles: [profile1, profile2])
        try store.save(profiles: [profile3])
        let loaded = try store.loadProfiles()

        XCTAssertEqual(loaded.count, 1)
        XCTAssertEqual(loaded[0].name, "Profile 3")
    }

    // MARK: - Directory Creation Tests

    func test_save_createsDirectoryIfMissing() throws {
        // Create a path to a directory that doesn't exist yet
        let nestedPath = testDirectoryURL.appendingPathComponent("nested/folder")
        let store = FileProfileStore(directoryURL: nestedPath, fileManager: fileManager)

        let profiles = [
            DisplayConfigProfile(
                id: UUID(),
                name: "Test",
                signature: DisplayConfigurationSignature(displays: []),
                windowRules: []
            ),
        ]

        try store.save(profiles: profiles)

        XCTAssertTrue(fileManager.fileExists(atPath: nestedPath.path))
        let profilesFile = nestedPath.appendingPathComponent("profiles.json")
        XCTAssertTrue(fileManager.fileExists(atPath: profilesFile.path))
    }

    // MARK: - Real File I/O Tests with Complex Data

    func test_roundTrip_preservesComplexWindowRules() throws {
        let store = FileProfileStore(directoryURL: testDirectoryURL, fileManager: fileManager)

        let profile = try FileProfileStoreFixtures.complexProfile()

        try store.save(profiles: [profile])
        let loaded = try store.loadProfiles()

        XCTAssertEqual(loaded.count, 1)
        let loadedProfile = loaded[0]

        XCTAssertEqual(loadedProfile.id, profile.id)
        XCTAssertEqual(loadedProfile.name, profile.name)
        XCTAssertEqual(loadedProfile.windowRules.count, 2)

        let rule1 = loadedProfile.windowRules[0]
        XCTAssertEqual(rule1.bundleIdentifier, "com.apple.Safari")
        XCTAssertEqual(rule1.matchTitleRegex, ".*GitHub.*")
        XCTAssertEqual(rule1.positionX, 100.5)
        XCTAssertEqual(rule1.positionY, 200.5)
        XCTAssertEqual(rule1.width, 1920)
        XCTAssertEqual(rule1.height, 1080)
        XCTAssertEqual(rule1.shouldBeRunning, true)
        XCTAssertEqual(rule1.launchIfMissing, true)

        let rule2 = loadedProfile.windowRules[1]
        XCTAssertEqual(rule2.matchTitleRegex, nil)
        XCTAssertEqual(rule2.bundleIdentifier, "com.jetbrains.rider")
    }

    func test_loadProfiles_whenFileExistsButIsUnreadable_throwsAndLeavesFileUntouched() throws {
        let store = FileProfileStore(directoryURL: testDirectoryURL, fileManager: fileManager)
        let profilesFile = testDirectoryURL.appendingPathComponent("profiles.json")
        let original = Data("{\"schemaVersion\":1,\"profiles\":[]}".utf8)
        try original.write(to: profilesFile)
        try fileManager.setAttributes([.posixPermissions: 0o000], ofItemAtPath: profilesFile.path)
        addTeardownBlock { [fileManager, profilesFile] in
            try? fileManager?.setAttributes([.posixPermissions: 0o644], ofItemAtPath: profilesFile.path)
        }
        try XCTSkipIf(
            (try? Data(contentsOf: profilesFile)) != nil,
            "File stays readable (e.g. running as root); cannot simulate a read failure."
        )

        XCTAssertThrowsError(try store.loadProfiles()) { error in
            XCTAssertEqual(error as? ProfileStoreError, .unreadable)
        }

        try fileManager.setAttributes([.posixPermissions: 0o644], ofItemAtPath: profilesFile.path)
        XCTAssertEqual(try Data(contentsOf: profilesFile), original)
        XCTAssertTrue(try backupFiles().isEmpty)
    }
}
