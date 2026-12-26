#include "palace_social_store.h"

#include <QByteArray>
#include <QCryptographicHash>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QLockFile>
#include <QSaveFile>

#include <algorithm>
#include <cstddef>
#include <utility>

#ifdef Q_OS_UNIX
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>
#endif

namespace palace {
namespace {

constexpr auto magic = "PSOC1";
constexpr qsizetype magicSize = 5;
constexpr qsizetype hashSize = 32;
constexpr std::size_t maxRooms = 128;
constexpr std::size_t maxRoomSize = 640;
constexpr std::size_t maxAvatarSize = 1792;
constexpr auto privateFilePermissions = QFileDevice::ReadOwner | QFileDevice::WriteOwner;
constexpr auto privateDirectoryPermissions = privateFilePermissions | QFileDevice::ExeOwner;
constexpr auto publicPermissions = QFileDevice::ReadGroup | QFileDevice::WriteGroup | QFileDevice::ExeGroup
    | QFileDevice::ReadOther | QFileDevice::WriteOther | QFileDevice::ExeOther;

bool validAccount(const std::string& scope)
{
    return scope.size() == 64 && std::all_of(scope.begin(), scope.end(), [](char ch) {
        return (ch >= '0' && ch <= '9') || (ch >= 'a' && ch <= 'f');
    });
}

bool privateEntry(const QFileInfo& info)
{
#ifdef Q_OS_UNIX
    if (info.ownerId() != getuid())
        return false;
#endif
    return !(info.permissions() & publicPermissions);
}

QString accountPath(const std::string& root, const std::string& scope, bool create)
{
    if (root.empty() || !validAccount(scope))
        return {};

    const QString rootPath = QDir::cleanPath(QFileInfo(QString::fromStdString(root)).absoluteFilePath());
    const QString directory = QDir(rootPath).filePath(QStringLiteral("social-v1"));
    std::vector<QString> components;
    for (QString current = directory; !QDir(current).isRoot();) {
        components.push_back(current);
        current = QFileInfo(current).dir().absolutePath();
    }
    for (auto current = components.rbegin(); current != components.rend(); ++current) {
        QFileInfo info(*current);
        if (info.isSymLink())
            return {};
        if (!info.exists() && create) {
            info.dir().mkdir(info.fileName(), privateDirectoryPermissions);
            info.refresh();
        }
        if (info.isSymLink() || !info.isDir())
            return {};
    }
    const auto rootPermissions = QFileInfo(rootPath).permissions();
    if (rootPermissions & (QFileDevice::WriteGroup | QFileDevice::WriteOther))
        return {};
    if (!privateEntry(QFileInfo(directory)))
        return {};
    return QDir(directory).filePath(QString::fromStdString(scope) + QStringLiteral(".bin"));
}

bool openAccount(QFile& file)
{
    const QFileInfo info(file.fileName());
    if (info.isSymLink() || !info.isFile() || !privateEntry(info))
        return false;
#ifdef Q_OS_UNIX
    const QByteArray native = QFile::encodeName(file.fileName());
    const int descriptor = ::open(native.constData(), O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK);
    if (descriptor < 0)
        return false;
    struct stat metadata {};
    if (::fstat(descriptor, &metadata) == 0 && S_ISREG(metadata.st_mode)
        && metadata.st_nlink == 1 && metadata.st_uid == getuid()
        && (metadata.st_mode & 0077) == 0
        && file.open(descriptor, QIODevice::ReadOnly, QFileDevice::AutoCloseHandle)) {
        return true;
    }
    ::close(descriptor);
    return false;
#else
    return file.open(QIODevice::ReadOnly);
#endif
}

QByteArray keyForParent(const std::string& parentId)
{
    return QCryptographicHash::hash(QByteArray::fromStdString(parentId), QCryptographicHash::Sha256);
}

bool writeSize(QIODevice& device, std::size_t size)
{
    const char bytes[] = {static_cast<char>((size >> 8) & 255), static_cast<char>(size & 255)};
    return device.write(bytes, 2) == 2;
}

bool readSize(QIODevice& device, std::size_t limit, std::size_t& size)
{
    const QByteArray bytes = device.read(2);
    if (bytes.size() != 2)
        return false;
    size = (static_cast<unsigned char>(bytes[0]) << 8) | static_cast<unsigned char>(bytes[1]);
    return size <= limit;
}

bool readString(QIODevice& device, std::size_t limit, std::string& value)
{
    std::size_t size;
    if (!readSize(device, limit, size))
        return false;
    const auto bytes = device.read(static_cast<qint64>(size));
    if (bytes.size() != static_cast<qsizetype>(size))
        return false;
    value = bytes.toStdString();
    return true;
}

bool writeString(QIODevice& device, const std::string& value)
{
    return writeSize(device, value.size())
        && device.write(value.data(), static_cast<qint64>(value.size())) == static_cast<qint64>(value.size());
}

bool readHeader(QFile& file, std::string& avatar)
{
    return file.read(magicSize) == QByteArrayView(magic, magicSize)
        && readString(file, maxAvatarSize, avatar);
}

bool readRecord(QFile& source, QByteArray& parent, std::vector<std::string>& rooms)
{
    parent = source.read(hashSize);
    std::size_t size;
    if (parent.size() != hashSize || !readSize(source, maxRooms, size))
        return false;
    rooms.resize(size);
    return std::all_of(rooms.begin(), rooms.end(), [&source](std::string& room) {
        return readString(source, maxRoomSize, room);
    });
}

bool writeRecord(QSaveFile& destination, const QByteArray& parent, const std::vector<std::string>& rooms)
{
    return destination.write(parent) == hashSize && writeSize(destination, rooms.size())
        && std::all_of(rooms.begin(), rooms.end(), [&destination](const std::string& room) {
               return writeString(destination, room);
           });
}

} // namespace

SocialStore::SocialStore(std::string root)
    : root_(std::move(root))
{
}

SocialBookmarks SocialStore::load(const std::string& accountScope, const std::string& parentId) const
{
    const QString path = accountPath(root_, accountScope, false);
    if (path.isEmpty())
        return {};

    QFile source(path);
    SocialBookmarks result;
    if (!openAccount(source) || !readHeader(source, result.avatar))
        return {};

    const auto parent = keyForParent(parentId);
    QByteArray recordParent;
    std::vector<std::string> rooms;
    bool found = false;
    while (!source.atEnd()) {
        if (!readRecord(source, recordParent, rooms))
            return {};
        if (recordParent == parent) {
            if (found)
                return {};
            result.rooms = std::move(rooms);
            found = true;
        }
    }
    return result;
}

bool SocialStore::save(const std::string& accountScope, const std::string& parentId,
                       const SocialBookmarks& data) const
{
    if (data.avatar.size() > maxAvatarSize || data.rooms.size() > maxRooms
        || std::any_of(data.rooms.begin(), data.rooms.end(), [](const std::string& room) {
               return room.size() > maxRoomSize;
           })) {
        return false;
    }

    const QString path = accountPath(root_, accountScope, true);
    if (path.isEmpty() || QFileInfo(path + QStringLiteral(".lock")).isSymLink())
        return false;
    QLockFile lock(path + QStringLiteral(".lock"));
    if (!lock.tryLock(0))
        return false;

    const QFileInfo original(path);
    if (original.isSymLink())
        return false;
    QFile source(path);
    if (original.exists()) {
        std::string oldAvatar;
        if (!openAccount(source) || !readHeader(source, oldAvatar))
            return false;
    }

    QSaveFile destination(path);
    destination.setDirectWriteFallback(false);
    if (!destination.open(QIODevice::WriteOnly) || !destination.setPermissions(privateFilePermissions)
        || destination.write(magic, magicSize) != magicSize || !writeString(destination, data.avatar)) {
        return false;
    }

    // Each snapshot commits the account-wide avatar and all parent room sets
    // together. Copy one bounded parent record at a time.
    const auto parent = keyForParent(parentId);
    QByteArray recordParent;
    std::vector<std::string> rooms;
    while (source.isOpen() && !source.atEnd()) {
        if (!readRecord(source, recordParent, rooms)
            || (recordParent != parent && !writeRecord(destination, recordParent, rooms))) {
            return false;
        }
    }
    if (!data.rooms.empty() && !writeRecord(destination, parent, data.rooms))
        return false;
    source.close();
    return destination.commit();
}

} // namespace palace
