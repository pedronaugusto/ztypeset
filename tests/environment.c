/* HarfBuzz's three environment variables at values that change what it does,
 * set by a test before its first use of HarfBuzz, which reads them once.
 * HB_NO_GETENV in build.zig is what makes them inert. */
#if !defined(_WIN32)
#define _POSIX_C_SOURCE 200112L
#endif
#include <stdlib.h>

static void set(const char* name, const char* value) {
#if defined(_WIN32)
  _putenv_s(name, value);
#else
  setenv(name, value, 1);
#endif
}

void ztypesetTestHostileEnvironment(void);
void ztypesetTestHostileEnvironment(void) {
  set("HB_SHAPER_LIST", "fallback");
  set("HB_FONT_FUNCS", "ft");
  set("HB_FACE_LOADER", "no-such-loader");
}
