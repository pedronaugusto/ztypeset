/* The C twins of the bench rows, against HarfBuzz and FreeType themselves. */
#include <stddef.h>
#include <stdint.h>

int ztypeset_baseline_open(const unsigned char* font, size_t size, int ppem);
void ztypeset_baseline_close(void);
uint64_t ztypeset_baseline_shape(const char* text, size_t length,
                                 uint64_t times);
uint64_t ztypeset_baseline_render(uint32_t glyph, uint64_t times);
