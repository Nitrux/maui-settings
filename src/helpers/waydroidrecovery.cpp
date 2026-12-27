#include "waydroid.h"
#include <QCoreApplication>
#include <cstdio>
#include <poll.h>
#include <unistd.h>

// AppFinder and HCVL invoke this recovery entry point through pkexec.
int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    const auto args = app.arguments();
    if (geteuid() || args.size() != 3 || args.at(1) != "install")
        return 1;
    const auto error = Waydroid::manage("install", args.last(), [](const QString &line) {
        std::fprintf(stdout, "\r%s", qPrintable(line));
        std::fflush(stdout);
    }, [] {
        pollfd input{STDIN_FILENO, POLLIN, 0};
        return poll(&input, 1, 0) > 0 && (input.revents & (POLLIN | POLLHUP));
    });
    if (error.isEmpty())
        return 0;
    std::fprintf(stderr, "%s\n", qPrintable(error));
    return error == "cancelled" ? 130 : 1;
}
