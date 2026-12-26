// below-notch: run a command while the built-in display uses the mode that ends below the camera housing.
// macOS puts a full-screen window under the housing (33 points shorter) while Wine reports the whole display, so
// clicks land in the wrong place. The mode is set for this process only: macOS restores it when this process ends.
// build: clang -O2 -arch arm64 -mmacosx-version-min=15.0 -framework ApplicationServices -o below-notch below-notch.c
#include <ApplicationServices/ApplicationServices.h>
#include <signal.h>
#include <spawn.h>
#include <stdio.h>
#include <sys/wait.h>
#include <unistd.h>

extern char **environ;
static pid_t child;
static void forward(int sig) { if (child > 0) kill(child, sig); }

static void use_mode_below_housing(void)
{
    CGDirectDisplayID display = CGMainDisplayID();
    CGDisplayModeRef now, best = NULL;
    const void *key = kCGDisplayShowDuplicateLowResolutionModes, *yes = kCFBooleanTrue;
    CFDictionaryRef options;
    CFArrayRef modes;

    if (!CGDisplayIsBuiltin(display) || !(now = CGDisplayCopyDisplayMode(display))) return;
    options = CFDictionaryCreate(NULL, &key, &yes, 1, &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks);
    modes = CGDisplayCopyAllDisplayModes(display, options);
    for (CFIndex i = 0; modes && i < CFArrayGetCount(modes); i++)
    {
        CGDisplayModeRef m = (CGDisplayModeRef)CFArrayGetValueAtIndex(modes, i);
        size_t h = CGDisplayModeGetHeight(m), full = CGDisplayModeGetHeight(now);
        // same width, scale and refresh rate, and only the housing's height less
        if (CGDisplayModeGetWidth(m) == CGDisplayModeGetWidth(now) && h < full && (full - h) * 20 < full &&
            CGDisplayModeGetPixelWidth(m) == CGDisplayModeGetPixelWidth(now) &&
            CGDisplayModeGetRefreshRate(m) == CGDisplayModeGetRefreshRate(now) && CGDisplayModeIsUsableForDesktopGUI(m) &&
            (!best || h > CGDisplayModeGetHeight(best))) best = m;
    }
    if (best)
    {
        CGDisplayConfigRef config;
        CGError err = CGBeginDisplayConfiguration(&config);
        if (!err) err = CGConfigureDisplayWithDisplayMode(config, display, best, NULL);
        if (!err) err = CGCompleteDisplayConfiguration(config, kCGConfigureForAppOnly);
        printf("below-notch: %zux%zu, error %d\n", CGDisplayModeGetPixelWidth(best), CGDisplayModeGetPixelHeight(best), err);
    }
    else printf("below-notch: nothing to change\n");
    fflush(stdout);
    if (modes) CFRelease(modes);
    CFRelease(options); CGDisplayModeRelease(now);
}

int main(int argc, char **argv)
{
    int status;
    if (argc < 2) { fprintf(stderr, "usage: below-notch command [args]\n"); return 2; }
    use_mode_below_housing();
    signal(SIGTERM, forward); signal(SIGINT, forward); signal(SIGHUP, forward);
    if (posix_spawnp(&child, argv[1], NULL, NULL, argv + 1, environ)) { perror(argv[1]); return 127; }
    while (waitpid(child, &status, 0) < 0) if (errno != EINTR) return 1;
    return WIFEXITED(status) ? WEXITSTATUS(status) : 128 + WTERMSIG(status);
}
