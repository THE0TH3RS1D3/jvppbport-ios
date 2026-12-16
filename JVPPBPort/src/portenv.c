// JVPPBPort, iOS: getenv() for the whole port.
//
// On iOS a table picture is drawn by a private image of the program that
// runs on a thread of the app (gamedata.c), not by a process of its own, so
// it can't be given an environment. The Makefile builds the game and port
// files with -Dgetenv=PortGetenv: in the app itself that is the real getenv;
// in a table job it reads the job's own list of "NAME=value" settings (and
// ignores every other JVPPBPORT_ variable, as the other systems' jobs do).
// Not built on other systems.
#ifdef PORT_IOS
#include <stdlib.h>
#include <string.h>

#undef getenv  // this file is where the real one is called
extern char *getenv(const char *name);  // (stdlib.h's copy was renamed by the macro)

extern int gPortJobActive;

#define MAX_JOB_SETTINGS 16
static const char *sSettings[MAX_JOB_SETTINGS];
static int sSettingCount;

// The strings must stay where they are while the job runs.
void PortJobSettings(const char *const *list, int count)
{
    sSettingCount = 0;
    while (sSettingCount < count && sSettingCount < MAX_JOB_SETTINGS)
    {
        sSettings[sSettingCount] = list[sSettingCount];
        sSettingCount++;
    }
}

char *PortGetenv(const char *name)
{
    size_t len;
    int i;

    if (!gPortJobActive)
        return getenv(name);
    len = strlen(name);
    for (i = 0; i < sSettingCount; i++)
    {
        if (strncmp(sSettings[i], name, len) == 0 && sSettings[i][len] == '=')
            return (char *)sSettings[i] + len + 1;
    }
    if (strncmp(name, "JVPPBPORT_", 10) == 0)
        return NULL;
    return getenv(name);
}
#endif
