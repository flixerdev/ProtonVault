import Foundation
import Darwin

struct CommunitySessionStore {
    var directory: URL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/ProtonVault Community Session", isDirectory: true)
    private func failure() -> POSIXError { POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
    private func withDirectory<T>(create: Bool, _ body: (Int32) throws -> T) throws -> T? {
        if create && mkdir(directory.path, 0o700) != 0 && errno != EEXIST { throw failure() }
        let fd = open(directory.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        if fd < 0 { if !create && errno == ENOENT { return nil }; throw failure() }
        defer { close(fd) }
        var st = stat()
        guard fstat(fd, &st) == 0, st.st_uid == getuid(), st.st_mode & 0o777 == 0o700 else { throw POSIXError(.EACCES) }
        return try body(fd)
    }
    func load() throws -> String? {
        try withDirectory(create: false) { dir -> String? in
            let fd = openat(dir, "session", O_RDONLY | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK)
            if fd < 0 { if errno == ENOENT { return nil }; throw failure() }
            defer { close(fd) }
            var st = stat()
            guard fstat(fd, &st) == 0, st.st_uid == getuid(), st.st_mode & S_IFMT == S_IFREG, st.st_mode & 0o777 == 0o600, st.st_nlink == 1, st.st_size > 0, st.st_size <= 8192 else { throw POSIXError(.EACCES) }
            let data = try FileHandle(fileDescriptor: fd, closeOnDealloc: false).read(upToCount: 8193) ?? Data()
            guard data.count <= 8192, let value = String(data: data, encoding: .utf8), !value.isEmpty else { throw POSIXError(.EINVAL) }
            return value
        } ?? nil
    }
    func save(_ value: String) throws {
        let data = Data(value.utf8)
        guard !data.isEmpty, data.count <= 8192 else { throw POSIXError(.EINVAL) }
        _ = try withDirectory(create: true) { dir in
            let temporary = UUID().uuidString
            let fd = openat(dir, temporary, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o600)
            guard fd >= 0 else { throw failure() }
            defer { close(fd); _ = unlinkat(dir, temporary, 0) }
            try FileHandle(fileDescriptor: fd, closeOnDealloc: false).write(contentsOf: data)
            guard fsync(fd) == 0, renameat(dir, temporary, dir, "session") == 0 else { throw failure() }
        }
    }
    func remove() throws {
        _ = try withDirectory(create: false) { dir in
            if unlinkat(dir, "session", 0) != 0 && errno != ENOENT { throw failure() }
        }
    }
}
