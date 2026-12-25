#pragma once

#include <filesystem>
#include <string>
#include <vector>

namespace ThemeImport
{
struct Item {
    std::filesystem::path source;
    std::filesystem::path destination;
};

std::vector<Item> prepare(const std::filesystem::path &source, const std::string &kind,
                          const std::filesystem::path &home, const std::filesystem::path &staging);
}
