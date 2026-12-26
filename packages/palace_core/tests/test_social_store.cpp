#include <logos_test.h>

#include "palace_social_store.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QLockFile>
#include <QTemporaryDir>

namespace {

const std::string account(64, 'a');
const std::string otherAccount(64, 'b');

struct Fixture
{
    QTemporaryDir temporary;
    QString root;
    palace::SocialStore store;

    Fixture()
        : root(QFileInfo(temporary.path()).canonicalFilePath() + QStringLiteral("/state")),
          store(root.toStdString())
    {
        LOGOS_ASSERT_TRUE(temporary.isValid());
    }

    QString snapshot() const
    {
        return root + QStringLiteral("/social-v1/") + QString::fromStdString(account)
            + QStringLiteral(".bin");
    }
};

} // namespace

LOGOS_TEST(social_store_isolates_parent_rooms_and_shares_avatar_per_account)
{
    Fixture fixture;
    const auto attackLikeParent = "../../avatar/../other";
    const std::string opaqueRoom("room\0binary", 11);
    LOGOS_ASSERT_TRUE(fixture.store.save(account, attackLikeParent, {{opaqueRoom}, "avatar-one"}));
    LOGOS_ASSERT_TRUE(fixture.store.save(account, "parent-two", {{"other-room"}, "avatar-two"}));
    LOGOS_ASSERT_TRUE(fixture.store.save(otherAccount, attackLikeParent, {{"private-room"}, "private-avatar"}));

    palace::SocialStore reopened(fixture.root.toStdString());
    const auto first = reopened.load(account, attackLikeParent);
    LOGOS_ASSERT_TRUE(first.rooms == std::vector<std::string>{opaqueRoom});
    LOGOS_ASSERT_EQ(first.avatar, "avatar-two");
    const auto second = reopened.load(account, "parent-two");
    LOGOS_ASSERT_TRUE(second.rooms == std::vector<std::string>{"other-room"});
    LOGOS_ASSERT_EQ(second.avatar, "avatar-two");
    const auto privateAccount = reopened.load(otherAccount, attackLikeParent);
    LOGOS_ASSERT_TRUE(privateAccount.rooms == std::vector<std::string>{"private-room"});
    LOGOS_ASSERT_EQ(privateAccount.avatar, "private-avatar");
    LOGOS_ASSERT_TRUE(reopened.load(account, "missing-parent").rooms.empty());

    LOGOS_ASSERT_TRUE(reopened.save(account, attackLikeParent, {{}, ""}));
    LOGOS_ASSERT_TRUE(reopened.load(account, attackLikeParent).rooms.empty());
    LOGOS_ASSERT_TRUE(reopened.load(account, "parent-two").rooms == second.rooms);
    LOGOS_ASSERT_TRUE(reopened.load(account, "parent-two").avatar.empty());
}

LOGOS_TEST(social_store_enforces_bounds_and_preserves_previous_snapshot)
{
    Fixture fixture;
    const palace::SocialBookmarks full{std::vector<std::string>(128, std::string(640, 'x')),
                                       std::string(1792, 'g')};
    LOGOS_ASSERT_TRUE(fixture.store.save(account, "parent", full));
    LOGOS_ASSERT_FALSE(fixture.store.save("../", "parent", full));
    LOGOS_ASSERT_FALSE(fixture.store.save(account, "parent", {{}, std::string(1793, 'g')}));
    LOGOS_ASSERT_FALSE(fixture.store.save(account, "parent", {std::vector<std::string>(129, "room"), ""}));
    LOGOS_ASSERT_FALSE(fixture.store.save(account, "parent", {{std::string(641, 'x')}, ""}));

    QLockFile lock(fixture.snapshot() + QStringLiteral(".lock"));
    LOGOS_ASSERT_TRUE(lock.tryLock(0));
    LOGOS_ASSERT_FALSE(fixture.store.save(account, "parent", {{"lost"}, ""}));
    const auto persisted = fixture.store.load(account, "parent");
    LOGOS_ASSERT_TRUE(persisted.rooms == full.rooms);
    LOGOS_ASSERT_EQ(persisted.avatar, full.avatar);
    LOGOS_ASSERT_TRUE(fixture.store.load("../", "parent").rooms.empty());
}

LOGOS_TEST(social_store_rejects_corruption_and_external_symlinks)
{
    Fixture fixture;
    LOGOS_ASSERT_TRUE(fixture.store.save(account, "parent", {{"room"}, "avatar"}));
    const auto permissions = QFileInfo(fixture.snapshot()).permissions();
    LOGOS_ASSERT_FALSE(permissions & (QFileDevice::ReadOther | QFileDevice::ReadGroup));
    QFile snapshot(fixture.snapshot());
    LOGOS_ASSERT_TRUE(snapshot.open(QIODevice::Append));
    LOGOS_ASSERT_EQ(snapshot.write("truncated"), 9);
    snapshot.close();

    LOGOS_ASSERT_TRUE(fixture.store.load(account, "parent").avatar.empty());
    LOGOS_ASSERT_FALSE(fixture.store.save(account, "parent", {{"replacement"}, "replacement"}));
#ifdef Q_OS_UNIX
    const QString externalPath = fixture.temporary.filePath(QStringLiteral("unrelated"));
    QFile external(externalPath);
    LOGOS_ASSERT_TRUE(external.open(QIODevice::WriteOnly));
    LOGOS_ASSERT_EQ(external.write("keep"), 4);
    external.close();
    LOGOS_ASSERT_TRUE(snapshot.remove());
    LOGOS_ASSERT_TRUE(QFile::link(externalPath, fixture.snapshot()));
    LOGOS_ASSERT_TRUE(fixture.store.load(account, "parent").avatar.empty());
    LOGOS_ASSERT_FALSE(fixture.store.save(account, "parent", {{"replacement"}, "replacement"}));
    LOGOS_ASSERT_TRUE(external.open(QIODevice::ReadOnly));
    LOGOS_ASSERT_TRUE(external.readAll() == QByteArray("keep"));

    const QString alias = fixture.temporary.filePath(QStringLiteral("alias"));
    LOGOS_ASSERT_TRUE(QFile::link(fixture.root, alias));
    const palace::SocialStore redirected(alias.toStdString());
    LOGOS_ASSERT_FALSE(redirected.save(account, "parent", {{"replacement"}, "replacement"}));
#endif
}
