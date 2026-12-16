// JVPPBPort, iOS: the parts of ios.m that a table job image (gamedata.c)
// leaves empty. Only linked into libjvppbjobN.dylib, never into the app, so
// the app's Objective-C classes (ios.m) aren't loaded twice. A table job
// has no screen, no ROM to ask for, no motor and no folder of its own (its
// folders come in its settings, portenv.c).
#ifdef PORT_IOS
#include <stddef.h>

void PortIOSPickRom(void)
{
}

void PortIOSPickedFileDone(const char *path)
{
    (void)path;
}

void PortIOSVibrate(int on)
{
    (void)on;
}

void PortIOSDocumentsDir(char *out, size_t size)
{
    if (size)
        out[0] = '\0';
}
#endif
