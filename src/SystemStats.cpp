#include "SystemStats.h"
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QTextStream>

static QByteArray readAll(const QString &path)
{
    QFile f(path);
    return f.open(QIODevice::ReadOnly) ? f.readAll() : QByteArray();
}

static QString rate(double bytesPerSec)
{
    if (bytesPerSec < 1024)
        return QString::number(int(bytesPerSec)) + " B/s";
    if (bytesPerSec < 1024 * 1024)
        return QString::number(bytesPerSec / 1024, 'f', 0) + " KB/s";
    return QString::number(bytesPerSec / 1024 / 1024, 'f', 1) + " MB/s";
}

SystemStats::SystemStats(QObject *parent)
    : QObject(parent)
{
    findSensors();
    connect(&m_timer, &QTimer::timeout, this, &SystemStats::sample);
    m_timer.setTimerType(Qt::VeryCoarseTimer);
    m_timer.start(5000);
    sample();
}

void SystemStats::setFast(bool f)
{
    if (f == m_fast)
        return;
    m_fast = f;
    m_timer.setTimerType(f ? Qt::CoarseTimer : Qt::VeryCoarseTimer);
    m_timer.start(f ? 1000 : 5000);
    if (f)
        sample();
    emit fastChanged();
}

void SystemStats::findSensors()
{
    for (const QString &d : QDir("/sys/class/power_supply").entryList(QDir::Dirs | QDir::NoDotAndDotDot)) {
        const QString base = "/sys/class/power_supply/" + d;
        if (readAll(base + "/type").trimmed() == "Battery" && QFile::exists(base + "/capacity")) {
            m_batteryDir = base;
            break;
        }
    }
    // CPU package temperature: prefer coretemp / k10temp / zenpower, else the first thermal zone.
    for (const QString &d : QDir("/sys/class/hwmon").entryList(QDir::Dirs | QDir::NoDotAndDotDot)) {
        const QString base = "/sys/class/hwmon/" + d;
        const QByteArray name = readAll(base + "/name").trimmed();
        if ((name == "coretemp" || name == "k10temp" || name == "zenpower") && QFile::exists(base + "/temp1_input")) {
            m_tempFile = base + "/temp1_input";
            break;
        }
    }
    if (m_tempFile.isEmpty() && QFile::exists("/sys/class/thermal/thermal_zone0/temp"))
        m_tempFile = "/sys/class/thermal/thermal_zone0/temp";
    for (const QString &d : QDir("/sys/class/drm").entryList({"card?"}, QDir::Dirs | QDir::System)) {
        const QString f = "/sys/class/drm/" + d + "/device/gpu_busy_percent";
        if (QFile::exists(f)) {
            m_gpuFile = f;
            break;
        }
    }
}

void SystemStats::sample()
{
    // CPU
    const QList<QByteArray> cpu = readAll("/proc/stat").split('\n').value(0).simplified().split(' ');
    if (cpu.size() > 5) {
        quint64 total = 0;
        for (int i = 1; i < cpu.size(); ++i)
            total += cpu[i].toULongLong();
        const quint64 idle = cpu[4].toULongLong() + cpu.value(5).toULongLong();
        if (m_prevTotal && total > m_prevTotal)
            m_cpu = qBound(0, int(100.0 * (1.0 - double(idle - m_prevIdle) / double(total - m_prevTotal)) + 0.5), 100);
        m_prevTotal = total;
        m_prevIdle = idle;
    }
    m_history.append(m_cpu);
    while (m_history.size() > 40)
        m_history.removeFirst();

    // Memory
    quint64 memTotal = 0, memAvail = 0;
    for (const QByteArray &line : readAll("/proc/meminfo").split('\n')) {
        if (line.startsWith("MemTotal:"))
            memTotal = line.simplified().split(' ').value(1).toULongLong();
        else if (line.startsWith("MemAvailable:"))
            memAvail = line.simplified().split(' ').value(1).toULongLong();
    }
    if (memTotal) {
        const double used = double(memTotal - memAvail) / 1024 / 1024, total = double(memTotal) / 1024 / 1024;
        m_memPercent = int(100.0 * used / total + 0.5);
        m_memText = QString::number(used, 'f', 1) + " / " + QString::number(total, 'f', 0) + " GB";
    }

    // Network (all interfaces except loopback and virtual bridges)
    quint64 rx = 0, tx = 0;
    const QList<QByteArray> lines = readAll("/proc/net/dev").split('\n');
    for (int i = 2; i < lines.size(); ++i) {
        const QList<QByteArray> parts = lines[i].simplified().replace(':', ' ').split(' ');
        if (parts.size() < 10)
            continue;
        const QByteArray ifname = parts[0];
        if (ifname == "lo" || ifname.startsWith("veth") || ifname.startsWith("docker") || ifname.startsWith("br-") || ifname.startsWith("virbr"))
            continue;
        rx += parts[1].toULongLong();
        tx += parts[9].toULongLong();
    }
    const qint64 now = QDateTime::currentMSecsSinceEpoch();
    if (m_prevNetMs && now > m_prevNetMs && rx >= m_prevRx && tx >= m_prevTx) {
        const double secs = (now - m_prevNetMs) / 1000.0;
        m_netDown = rate((rx - m_prevRx) / secs);
        m_netUp = rate((tx - m_prevTx) / secs);
    }
    m_prevRx = rx;
    m_prevTx = tx;
    m_prevNetMs = now;

    // Battery
    if (!m_batteryDir.isEmpty()) {
        m_battery = readAll(m_batteryDir + "/capacity").trimmed().toInt();
        const QByteArray st = readAll(m_batteryDir + "/status").trimmed();
        m_charging = st == "Charging" || st == "Full";
    }
    if (!m_tempFile.isEmpty())
        m_temp = readAll(m_tempFile).trimmed().toInt() / 1000;
    if (!m_gpuFile.isEmpty())
        m_gpu = readAll(m_gpuFile).trimmed().toInt();

    const qint64 up = qint64(readAll("/proc/uptime").split(' ').value(0).toDouble());
    m_uptime = up >= 86400 ? QString("%1d %2h").arg(up / 86400).arg((up % 86400) / 3600)
                           : QString("%1h %2m").arg(up / 3600).arg((up % 3600) / 60);
    updateCritical();
    emit updated();
}

void SystemStats::updateCritical()
{
    const qint64 now = QDateTime::currentMSecsSinceEpoch();
    if (m_cpu >= 85) {
        if (!m_cpuHighSince)
            m_cpuHighSince = now;
    } else if (m_cpu < 75) {
        m_cpuHighSince = 0;
    }
    const bool cpu = m_cpuCrit ? m_cpu >= 75 : (m_cpuHighSince && now - m_cpuHighSince >= 10000);
    const bool mem = m_memCrit ? m_memPercent >= 86 : m_memPercent >= 90;
    const bool bat = m_battery >= 0 && !m_charging && (m_batCrit ? m_battery <= 17 : m_battery <= 15);
    if (cpu == m_cpuCrit && mem == m_memCrit && bat == m_batCrit)
        return;
    const bool newCpu = cpu && !m_cpuCrit, newMem = mem && !m_memCrit, newBat = bat && !m_batCrit;
    m_cpuCrit = cpu;
    m_memCrit = mem;
    m_batCrit = bat;
    emit criticalChanged();
    if (newBat)
        emit criticalStarted("battery");
    if (newMem)
        emit criticalStarted("memory");
    if (newCpu)
        emit criticalStarted("cpu");
}
