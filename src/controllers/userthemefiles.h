#pragma once

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QMap>

class UserThemeFiles
{
public:
    void clear() { m_paths.clear(); }
    QStringList keys() const { return m_paths.keys(); }

    void record(const QString &key, const QFileInfo &entry)
    {
        if (isUserEntry(entry))
            m_paths.insert(key, entry.absoluteFilePath());
    }

    bool moveToTrash(const QString &key) const
    {
        const auto it = m_paths.constFind(key);
        return it != m_paths.cend() && isUserEntry(QFileInfo(it.value())) && QFile::moveToTrash(it.value());
    }

private:
    static bool isUserEntry(const QFileInfo &entry)
    {
        const QString home = QDir::home().canonicalPath();
        return !home.isEmpty() && home != QDir::rootPath() && !entry.isSymLink()
            && entry.absoluteFilePath().startsWith(QDir::homePath() + '/')
            && entry.canonicalFilePath().startsWith(home + '/');
    }

    QMap<QString, QString> m_paths;
};
