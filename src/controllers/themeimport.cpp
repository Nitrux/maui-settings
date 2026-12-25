#include "themeimport.h"

#include <archive.h>
#include <archive_entry.h>
#include <algorithm>
#include <cctype>
#include <memory>
#include <set>

namespace fs = std::filesystem;

namespace
{
bool relativePath(const fs::path &path)
{
    return !path.empty() && !path.is_absolute() && std::find(path.begin(), path.end(), "..") == path.end();
}

bool extract(const fs::path &file, const fs::path &root)
{
    std::unique_ptr<archive, decltype(&archive_read_free)> reader(archive_read_new(), archive_read_free);
    archive_read_support_filter_all(reader.get());
    archive_read_support_format_zip(reader.get());
    archive_read_support_format_tar(reader.get());
    archive_read_support_format_7zip(reader.get());
    if (archive_read_open_filename(reader.get(), file.c_str(), 65536) != ARCHIVE_OK)
        return false;

    archive_entry *entry = nullptr;
    int status;
    while ((status = archive_read_next_header(reader.get(), &entry)) == ARCHIVE_OK) {
        const auto type = archive_entry_filetype(entry);
        if (!archive_entry_pathname(entry) || !relativePath(archive_entry_pathname(entry)))
            return false;

        if (const char *link = archive_entry_hardlink(entry)) {
            // Only link to a regular file already extracted inside this archive.
            if (!relativePath(link))
                return false;
            const auto target = root / link;
            if (!fs::is_regular_file(fs::symlink_status(target)) || fs::canonical(target) != target.lexically_normal())
                return false;
            archive_entry_set_hardlink(entry, target.c_str());
        } else if (type != AE_IFDIR && type != AE_IFREG && type != AE_IFLNK) {
            return false;
        }

        const fs::path path = root / archive_entry_pathname(entry);
        if (type == AE_IFLNK) {
            const char *target = archive_entry_symlink(entry);
            if (!target || fs::path(target).is_absolute()
                || !relativePath((path.parent_path() / target).lexically_normal().lexically_relative(root)))
                return false;
        }
        archive_entry_set_pathname(entry, path.c_str());
        archive_entry_set_perm(entry, type == AE_IFDIR ? 0755 : 0644);
        if (archive_read_extract(reader.get(), entry, ARCHIVE_EXTRACT_SECURE_SYMLINKS
                | ARCHIVE_EXTRACT_SECURE_NODOTDOT | ARCHIVE_EXTRACT_NO_OVERWRITE) != ARCHIVE_OK)
            return false;
    }
    return status == ARCHIVE_EOF;
}

bool fontFile(const fs::path &path)
{
    auto suffix = path.extension().string();
    std::transform(suffix.begin(), suffix.end(), suffix.begin(), [](unsigned char c) { return std::tolower(c); });
    return suffix == ".ttf" || suffix == ".otf" || suffix == ".ttc" || suffix == ".otc";
}

bool themeDirectory(const fs::path &path, const std::string &kind)
{
    if (kind == "gtk")
        return fs::is_directory(path / "gtk-3.0") || fs::is_directory(path / "gtk-4.0");
    return fs::is_regular_file(path / "index.theme")
        && (kind == "icon" || fs::is_directory(path / "cursors"));
}
}

std::vector<ThemeImport::Item> ThemeImport::prepare(const fs::path &source, const std::string &kind,
                                                   const fs::path &home, const fs::path &staging)
try {
    if (kind != "icon" && kind != "cursor" && kind != "gtk" && kind != "font")
        return {};
    const bool fonts = kind == "font";
    const auto destination = home / (fonts ? ".fonts" : kind == "gtk" ? ".themes" : ".icons");
    if (fs::is_symlink(source) || source == home || source == source.root_path())
        return {};

    std::vector<Item> items;
    const bool directory = fs::is_directory(source);
    if (directory && !fonts) {
        if (!themeDirectory(source, kind))
            return {};
        items.push_back({source, destination / source.filename()});
    } else if (fonts && fs::is_regular_file(source) && fontFile(source)) {
        items.push_back({source, destination / source.filename()});
    } else {
        const auto root = directory ? source : staging;
        if (!directory && (!fs::is_regular_file(source) || !extract(source, root)))
            return {};
        if (!fonts && themeDirectory(root, kind)) {
            auto name = source.stem();
            if (name.extension() == ".tar")
                name = name.stem();
            items.push_back({root, destination / name});
        } else {
            for (fs::recursive_directory_iterator it(root), end; it != end; ++it) {
                if (it->is_symlink())
                    continue;
                const auto &path = it->path();
                if (fonts && it->is_regular_file() && fontFile(path))
                    items.push_back({path, destination / path.filename()});
                if (!fonts && it->is_directory() && themeDirectory(path, kind)) {
                    items.push_back({path, destination / path.filename()});
                    it.disable_recursion_pending();
                }
            }
        }
    }

    std::set<fs::path> targets;
    for (const auto &item : items) {
        if (item.destination.filename().string().front() == '.' || fs::exists(item.destination)
            || fs::is_symlink(item.destination) || !targets.insert(item.destination).second)
            return {};
        // Relative icon and cursor aliases must still resolve inside the installed theme.
        if (!fonts && !directory) {
            for (const auto &entry : fs::recursive_directory_iterator(item.source)) {
                if (entry.is_symlink() && !relativePath(fs::weakly_canonical(entry.path()).lexically_relative(item.source)))
                    return {};
            }
        }
    }
    if (!items.empty())
        fs::create_directories(destination);
    return items;
} catch (const fs::filesystem_error &) {
    return {};
}
