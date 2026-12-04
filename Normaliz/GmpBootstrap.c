/*
 * GmpBootstrap - a small helper library for Wolfram.
 *
 * Why this exists
 * ---------------
 * The Wolfram kernel ships its *own* build of libgmp inside
 * SystemFiles/Libraries.  That build may lack classic GMP internal
 * symbols (e.g. __gmpn_add_nc) that system libraries such as
 * libflint (a dependency of libnormaliz) require.  When the dynamic
 * loader resolves "libgmp.so.10" against the kernel's copy, loading
 * libnormaliz/libflint inside the kernel fails with
 * "undefined symbol: __gmpn_add_nc".
 *
 * What it does
 * ------------
 * At load time (constructor) it preloads the *system* libgmp and
 * libgmpxx with RTLD_NOW | RTLD_GLOBAL, so that any library loaded
 * afterwards in the same process resolves GMP symbols against the
 * system copy.  It scans the standard system library directories and
 * prefers a libgmp that actually exports the classic symbol that
 * libflint needs; if none is found it falls back to the first libgmp
 * it can load.
 *
 * Usage
 * -----
 * Load GmpBootstrap *before* any library that depends on libnormaliz
 * (in particular before ConvexHullNormaliz):
 *
 *     LibraryLoad[FindLibrary["GmpBootstrap"]]
 *     LibraryLoad[FindLibrary["ConvexHullNormaliz"]]
 *
 * The library exposes a trivial function GmpBootstrapOK[] -> 1 that
 * can be used to verify it was loaded.
 */
#include "WolframLibrary.h"
#include <dlfcn.h>
#include <stdio.h>

/* Standard system library directories, most specific first. */
static const char *kDirs[] = {
    "/usr/lib/x86_64-linux-gnu",
    "/usr/lib/aarch64-linux-gnu",
    "/usr/lib/arm-linux-gnueabihf",
    "/usr/lib64",
    "/usr/lib",
    "/lib/x86_64-linux-gnu",
    "/lib/aarch64-linux-gnu",
    "/lib64",
    "/lib",
    "/usr/local/lib",
    "/opt/homebrew/lib",
    "/opt/homebrew/opt/gmp/lib",
    NULL
};

/* Classic internal GMP symbol required by libflint built against
 * GMP 6.x.  GMP master builds provide only CPU-dispatched variants
 * (__gmpn_add_nc_x86_64 etc.) and are therefore not suitable for
 * libflint. */
#define WANT_GMP_SYMBOL "__gmpn_add_nc"

static void *preloadFile(const char *dir, const char *file) {
    char path[512];
    snprintf(path, sizeof(path), "%s/%s", dir, file);
    return dlopen(path, RTLD_NOW | RTLD_GLOBAL);
}

/* A usable GMP is one that loads and exports the classic symbol. */
static int gmpHasClassicSymbol(void *handle) {
    return handle != NULL && dlsym(handle, WANT_GMP_SYMBOL) != NULL;
}

/* Preload the gmpxx that belongs to the directory where we loaded gmp. */
static void preloadGmpxx(const char *dir, const char **gmpxxNames) {
    for (int k = 0; gmpxxNames[k] != NULL; k++)
        if (preloadFile(dir, gmpxxNames[k]) != NULL) break;
}

__attribute__((constructor))
static void gmpBootstrap(void) {
    static const char *gmpNames[] =
        {"libgmp.so.10", "libgmp.so.11", "libgmp.dylib", NULL};
    static const char *gmpxxNames[] =
        {"libgmpxx.so.4", "libgmpxx.so.6", "libgmpxx.dylib", NULL};

    /* Pass 1: prefer a GMP that exports the classic symbol
     * libflint needs (i.e. not the kernel's bundled build). */
    for (int i = 0; kDirs[i] != NULL; i++)
        for (int j = 0; gmpNames[j] != NULL; j++)
            if (gmpHasClassicSymbol(preloadFile(kDirs[i], gmpNames[j]))) {
                preloadGmpxx(kDirs[i], gmpxxNames);
                return;
            }

    /* Pass 2: fall back to the first GMP we can load at all. */
    for (int i = 0; kDirs[i] != NULL; i++)
        for (int j = 0; gmpNames[j] != NULL; j++)
            if (preloadFile(kDirs[i], gmpNames[j]) != NULL) {
                preloadGmpxx(kDirs[i], gmpxxNames);
                return;
            }
}

/* ------------------------- WolframLibrary interface ------------------------- */

EXTERN_C DLLEXPORT mint WolframLibrary_getVersion() { return WolframLibraryVersion; }
EXTERN_C DLLEXPORT int WolframLibrary_initialize(WolframLibraryData libData) {
    (void) libData;
    return LIBRARY_NO_ERROR;
}
EXTERN_C DLLEXPORT void WolframLibrary_uninitialize(WolframLibraryData libData) {
    (void) libData;
}

/* Trivial callable so the library can be verified from Wolfram. */
EXTERN_C DLLEXPORT int GmpBootstrapOK(WolframLibraryData libData, mint Argc, MArgument *Args, MArgument Res) {
    (void) libData; (void) Argc; (void) Args;
    MArgument_setInteger(Res, 1);
    return LIBRARY_NO_ERROR;
}
