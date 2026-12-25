#include "audiocontroller.h"

#include <QHash>
#include <QMap>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QJsonParseError>
#include <QJsonValue>
#include <QProcess>
#include <QSettings>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QtMath>
#include <utility>

AudioController::AudioController(QObject *parent)
    : QObject(parent)
{
    m_hiddenDevices = QSettings().value(QStringLiteral("audio/hiddenDevices")).toStringList();
    m_refreshTimer.setInterval(1000);
    connect(&m_refreshTimer, &QTimer::timeout, this, &AudioController::refresh);
}

void AudioController::start()
{
    if (m_started)
        return;

    m_started = true;
    refresh();
    m_refreshTimer.start();
}

void AudioController::stop()
{
    m_refreshTimer.stop();
    m_started = false;
}

QVariantList AudioController::sinks() const { return m_sinks; }
QVariantList AudioController::sources() const { return m_sources; }
QVariantList AudioController::playbackStreams() const { return m_playbackStreams; }
QVariantList AudioController::captureStreams() const { return m_captureStreams; }
QStringList AudioController::hiddenDevices() const { return m_hiddenDevices; }

QString AudioController::run(const QStringList &arguments)
{
    const QString executable = QStandardPaths::findExecutable(QStringLiteral("wpctl"));
    if (executable.isEmpty())
        return {};

    QProcess process;
    process.start(executable, arguments);
    if (!process.waitForFinished(2500) || process.exitStatus() != QProcess::NormalExit || process.exitCode() != 0)
        return {};

    return QString::fromUtf8(process.readAllStandardOutput());
}

bool AudioController::runCommandWithExecutable(const QString &name, const QStringList &arguments)
{
    const QString executable = QStandardPaths::findExecutable(name);
    if (executable.isEmpty())
        return false;

    QProcess process;
    process.start(executable, arguments);
    return process.waitForFinished(2500) && process.exitStatus() == QProcess::NormalExit && process.exitCode() == 0;
}

bool AudioController::runCommand(const QStringList &arguments)
{
    return runCommandWithExecutable(QStringLiteral("wpctl"), arguments);
}

QString AudioController::nodeName(const QString &inspectOutput)
{
    static const QRegularExpression expression(QStringLiteral(R"re(node\.name\s*=\s*"([^"]+)")re"));
    const auto match = expression.match(inspectOutput);
    return match.hasMatch() ? match.captured(1) : QString();
}

void AudioController::applyVolume(QVariantMap &node)
{
    const quint32 index = node.value(QStringLiteral("index")).toUInt();
    const QString output = run({QStringLiteral("get-volume"), QString::number(index)});
    static const QRegularExpression expression(QStringLiteral(R"re(Volume:\s*([0-9]*\.?[0-9]+))re"));
    const auto match = expression.match(output);

    if (match.hasMatch())
        node[QStringLiteral("volume")] = qRound(match.captured(1).toDouble() * 100.0);

    const bool muted = output.contains(QStringLiteral("MUTED"), Qt::CaseInsensitive);
    node[QStringLiteral("muted")] = muted;

}

QVariantMap AudioController::nodeSnapshot(const QJsonObject &object, const QString &defaultSink, const QString &defaultSource)
{
    const QJsonObject info = object.value(QStringLiteral("info")).toObject();
    const QJsonObject props = info.value(QStringLiteral("props")).toObject();
    const QString mediaClass = props.value(QStringLiteral("media.class")).toString();
    const QString name = props.value(QStringLiteral("node.name")).toString();
    const QString nick = props.value(QStringLiteral("node.nick")).toString();
    const QString description = props.value(QStringLiteral("node.description")).toString();

    QVariantMap node;
    node[QStringLiteral("index")] = object.value(QStringLiteral("id")).toInt();
    node[QStringLiteral("name")] = name.isEmpty() ? nick : name;
    node[QStringLiteral("description")] = description.isEmpty() ? (nick.isEmpty() ? name : nick) : description;
    node[QStringLiteral("volume")] = 100;
    node[QStringLiteral("muted")] = false;
    node[QStringLiteral("hasVolume")] = true;
    node[QStringLiteral("volumeWritable")] = true;
    node[QStringLiteral("default")] = (mediaClass.startsWith(QStringLiteral("Audio/Sink")) && name == defaultSink)
        || (mediaClass.startsWith(QStringLiteral("Audio/Source")) && name == defaultSource);
    node[QStringLiteral("mediaClass")] = mediaClass;
    applyVolume(node);
    return node;
}

namespace
{
QString codecLabel(const QString &codec)
{
    static const QMap<QString, QString> names {
        {"sbc", "SBC"}, {"sbc_xq", "SBC-XQ"}, {"aptx", "aptX"},
        {"aptx_hd", "aptX HD"}, {"aac", "AAC"}, {"ldac", "LDAC"}
    };
    return names.value(codec, codec);
}

QString codecKey(const QString &address)
{
    return QStringLiteral("audio/bluetoothCodecs/") + address;
}

void addBluetoothDetails(QVariantMap &node, const QJsonObject &info, const QJsonObject &device)
{
    const auto props = info["props"].toObject();
    const auto deviceInfo = device["info"].toObject();
    const auto deviceProps = deviceInfo["props"].toObject();
    const auto address = props["api.bluez5.address"].toString(deviceProps["api.bluez5.address"].toString());
    const auto alias = deviceProps["device.alias"].toString();
    if (!alias.isEmpty())
        node["description"] = alias;
    node["address"] = address;
    node["deviceId"] = device["id"].toInt(-1);
    node["codec"] = codecLabel(props["api.bluez5.codec"].toString());
    const auto params = deviceInfo["params"].toObject();
    const auto active = params["Profile"].toArray();
    node["profileIndex"] = active.isEmpty() ? -1 : active.first().toObject()["index"].toInt(-1);
    const auto formats = info["params"].toObject()["Format"].toArray();
    int rate = formats.isEmpty() ? 0 : formats.first().toObject()["rate"].toInt();
    if (!rate)
        rate = props["node.rate"].toString().section('/', 1, 1).toInt();
    node["rate"] = rate;

    // PipeWire assigns the unsuffixed A2DP profile to its highest priority codec.
    // Incoming audio gateways may only expose a single, non-selectable profile.
    QVariantMap profiles;
    QStringList codecs;
    int preferred = -1;
    int priority = -1;
    for (const auto value : params["EnumProfile"].toArray()) {
        const auto profile = value.toObject();
        const auto name = profile["name"].toString();
        const int index = profile["index"].toInt(-1);
        if (node["incoming"].toBool() || address.isEmpty() || index < 0 || profile["available"].toString() == "no"
            || (name != "a2dp-sink" && !name.startsWith("a2dp-sink-")))
            continue;
        if (profile["priority"].toInt() > priority) {
            preferred = index;
            priority = profile["priority"].toInt();
        }
        QString codec = name.mid(QStringLiteral("a2dp-sink-").size());
        if (codec.isEmpty()) {
            static const QRegularExpression pattern(QStringLiteral("codec ([^,)]+)"), QRegularExpression::CaseInsensitiveOption);
            codec = pattern.match(profile["description"].toString()).captured(1);
            if (codec.isEmpty() && node["profileIndex"].toInt() == index)
                codec = node["codec"].toString();
        }
        const auto label = codecLabel(codec);
        if (!label.isEmpty() && !profiles.contains(label)) {
            profiles.insert(label, index);
            codecs << label;
        }
    }
    node["profiles"] = profiles;
    node["codecs"] = codecs;
    node["automatic"] = preferred;
    const auto saved = QSettings().value(codecKey(address)).toString();
    node["preferred"] = profiles.value(saved, -1).toInt() == node["profileIndex"].toInt() ? saved : QString();
}
}

void AudioController::setBluetoothCodec(const QString &address, const QString &codec)
{
    // Device IDs and profile indices can change after a reconnect.
    refresh();
    for (const auto &entry : std::as_const(m_bluetoothAudio)) {
        const auto device = entry.toMap();
        if (address.isEmpty() || device["address"].toString() != address)
            continue;
        const int profile = codec.isEmpty() ? device["automatic"].toInt()
            : device["profiles"].toMap().value(codec, -1).toInt();
        const int id = device["deviceId"].toInt();
        if (profile < 0 || id < 0 || !runCommand({"set-profile", QString::number(id), QString::number(profile)})) {
            Q_EMIT bluetoothCodecFailed(device["description"].toString());
            return;
        }
        // wpctl queues the change. Wait for the profile to become active before
        // recording the choice, since the transport may be recreated meanwhile.
        const auto description = device["description"].toString();
        auto *check = new QTimer(this);
        check->setInterval(1000);
        connect(check, &QTimer::timeout, this, [this, check, description, address, profile, codec, attempts = 0]() mutable {
            if (!m_started)
                refresh();
            for (const auto &value : std::as_const(m_bluetoothAudio)) {
                const auto current = value.toMap();
                if (current["address"].toString() == address && current["profileIndex"].toInt() == profile) {
                    check->deleteLater();
                    QSettings().setValue(codecKey(address), codec);
                    refresh();
                    return;
                }
            }
            if (++attempts >= 6) {
                check->deleteLater();
                Q_EMIT bluetoothCodecFailed(description);
            }
        });
        check->start();
        return;
    }
    Q_EMIT bluetoothCodecFailed(address);
}

void AudioController::refresh()
{
    const QString dump = [] {
        const QString executable = QStandardPaths::findExecutable(QStringLiteral("pw-dump"));
        if (executable.isEmpty())
            return QString();
        QProcess process;
        process.start(executable, {});
        if (!process.waitForFinished(3500) || process.exitStatus() != QProcess::NormalExit || process.exitCode() != 0)
            return QString();
        return QString::fromUtf8(process.readAllStandardOutput());
    }();

    QVariantList sinks;
    QVariantList sources;
    QVariantList bluetoothAudio;
    QVariantList playbackStreams;
    QVariantList captureStreams;
    const QString defaultSink = nodeName(run({QStringLiteral("inspect"), QStringLiteral("@DEFAULT_AUDIO_SINK@")}));
    const QString defaultSource = nodeName(run({QStringLiteral("inspect"), QStringLiteral("@DEFAULT_AUDIO_SOURCE@")}));

    QJsonParseError error;
    const QJsonDocument document = QJsonDocument::fromJson(dump.toUtf8(), &error);
    if (error.error == QJsonParseError::NoError && document.isArray()) {
        QHash<int, QJsonObject> devices;
        for (const auto value : document.array()) {
            const auto object = value.toObject();
            if (object["type"].toString() == "PipeWire:Interface:Device")
                devices.insert(object["id"].toInt(), object);
        }
        for (const QJsonValue &value : document.array()) {
            if (!value.isObject() || value.toObject().value(QStringLiteral("type")).toString() != QStringLiteral("PipeWire:Interface:Node"))
                continue;
            QVariantMap node = nodeSnapshot(value.toObject(), defaultSink, defaultSource);
            const QString mediaClass = node.value(QStringLiteral("mediaClass")).toString();
            node[QStringLiteral("hidden")] = m_hiddenDevices.contains(node.value(QStringLiteral("name")).toString());

            const auto info = value.toObject()["info"].toObject();
            const auto props = info["props"].toObject();
            const bool incoming = mediaClass.contains("Stream/Output/Audio");
            if (props["device.api"].toString() == "bluez5"
                && (incoming || mediaClass.startsWith("Audio/Sink"))) {
                const int id = props["device.id"].toVariant().toInt();
                node["incoming"] = incoming;
                addBluetoothDetails(node, info, devices.value(id));
                bluetoothAudio << node;
                if (incoming)
                    continue;
            }
            if (mediaClass.startsWith(QStringLiteral("Audio/Sink")))
                sinks << node;
            else if (mediaClass.startsWith(QStringLiteral("Audio/Source")))
                sources << node;
            else if (mediaClass.contains(QStringLiteral("Stream/Output/Audio")))
                playbackStreams << node;
            else if (mediaClass.contains(QStringLiteral("Stream/Input/Audio"))
                     && !props["node.name"].toString().startsWith(QStringLiteral("bluez_capture_internal.")))
                captureStreams << node;
        }
    }

    if (m_bluetoothAudio != bluetoothAudio) {
        m_bluetoothAudio = bluetoothAudio;
        Q_EMIT bluetoothAudioChanged();
    }
    if (m_sinks != sinks) {
        m_sinks = sinks;
        Q_EMIT sinksChanged();
    }
    m_sources = sources;
    m_playbackStreams = playbackStreams;
    m_captureStreams = captureStreams;
    Q_EMIT sourcesChanged();
    Q_EMIT playbackStreamsChanged();
    Q_EMIT captureStreamsChanged();
}

void AudioController::setVolume(quint32 index, qreal volume)
{
    const qreal normalized = qBound<qreal>(0.0, volume / 100.0, 1.5);
    runCommand({QStringLiteral("set-volume"), QString::number(index), QString::number(normalized, 'f', 2)});
}

void AudioController::setMuted(quint32 index, bool muted)
{
    if (runCommand({QStringLiteral("set-mute"), QString::number(index), muted ? QStringLiteral("1") : QStringLiteral("0")}))
        refresh();
}

void AudioController::setSourceMuted(quint32 index, bool muted)
{
    const bool ok = runCommand({QStringLiteral("set-mute"), QString::number(index), muted ? QStringLiteral("1") : QStringLiteral("0")});
    if (ok)
        refresh();
}

void AudioController::setDefault(quint32 index)
{
    if (runCommand({QStringLiteral("set-default"), QString::number(index)}))
        refresh();
}

void AudioController::setDeviceHidden(const QString &name, bool hidden)
{
    if (name.isEmpty())
        return;

    if (hidden && !m_hiddenDevices.contains(name))
        m_hiddenDevices.append(name);
    else if (!hidden)
        m_hiddenDevices.removeAll(name);
    else
        return;

    QSettings().setValue(QStringLiteral("audio/hiddenDevices"), m_hiddenDevices);
    Q_EMIT hiddenDevicesChanged();
    refresh();
}
