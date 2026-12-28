// A C consumer of all three artifacts, through the headers they install and
// under the spelling each library documents. What ztypeset reports of the
// upstreams has to be what the libraries linked beside it say of themselves.
#include <ft2build.h>
#include FT_FREETYPE_H
#include <hb.h>
#include <stdio.h>
#include <ztypeset.h>

static uint32_t packed(unsigned major, unsigned minor, unsigned patch) {
  return (uint32_t)(major << 16 | minor << 8 | patch);
}

int main(void) {
  FT_Library library;
  if (FT_Init_FreeType(&library) != 0) {
    printf("  FAIL could not start FreeType\n");
    return 1;
  }
  int major = 0, minor = 0, patch = 0;
  FT_Library_Version(library, &major, &minor, &patch);
  FT_Done_FreeType(library);
  unsigned hb_major = 0u, hb_minor = 0u, hb_patch = 0u;
  hb_version(&hb_major, &hb_minor, &hb_patch);

  if (ztypesetFreetypeVersion() !=
      packed((unsigned)major, (unsigned)minor, (unsigned)patch)) {
    printf("  FAIL ztypeset reports another FreeType than the one linked\n");
    return 1;
  }
  if (ztypesetHarfbuzzVersion() != packed(hb_major, hb_minor, hb_patch)) {
    printf("  FAIL ztypeset reports another HarfBuzz than the one linked\n");
    return 1;
  }
  return 0;
}
