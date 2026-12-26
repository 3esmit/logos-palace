#pragma once

#include <string>
#include <vector>

namespace palace {

struct SocialBookmarks
{
    std::vector<std::string> rooms;
    std::string avatar;
};

class SocialStore
{
public:
    explicit SocialStore(std::string root);

    SocialBookmarks load(const std::string& accountScope, const std::string& parentId) const;
    bool save(const std::string& accountScope, const std::string& parentId, const SocialBookmarks& data) const;

private:
    std::string root_;
};

} // namespace palace
