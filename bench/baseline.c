#include "baseline.h"

#include <ft2build.h>
#include FT_FREETYPE_H
#include <hb-ot.h>
#include <hb.h>
#include <string.h>

static FT_Library library;
static FT_Face face;
static hb_font_t* font;
static hb_buffer_t* buffer;
static unsigned char pixels[1 << 16];

int ztypeset_baseline_open(const unsigned char* bytes, size_t size, int ppem) {
  if (FT_Init_FreeType(&library) != 0) return 1;
  if (FT_New_Memory_Face(library, bytes, (FT_Long)size, 0, &face) != 0) {
    return 1;
  }
  if (FT_Set_Char_Size(face, 0, ppem * 64, 72, 72) != 0) return 1;
  hb_blob_t* blob = hb_blob_create((const char*)bytes, (unsigned)size,
                                   HB_MEMORY_MODE_READONLY, NULL, NULL);
  hb_face_t* hb_face = hb_face_create(blob, 0);
  hb_blob_destroy(blob);
  font = hb_font_create(hb_face);
  hb_face_destroy(hb_face);
  hb_font_set_scale(font, ppem * 64, ppem * 64);
  buffer = hb_buffer_create();
  return hb_buffer_allocation_successful(buffer) ? 0 : 1;
}

void ztypeset_baseline_close(void) {
  hb_buffer_destroy(buffer);
  hb_font_destroy(font);
  FT_Done_Face(face);
  FT_Done_FreeType(library);
}

uint64_t ztypeset_baseline_shape(const char* text, size_t length,
                                 uint64_t times) {
  uint64_t glyphs = 0;
  for (uint64_t i = 0; i < times; i++) {
    hb_buffer_clear_contents(buffer);
    hb_buffer_add_utf8(buffer, text, (int)length, 0, (int)length);
    hb_buffer_set_direction(buffer, HB_DIRECTION_LTR);
    hb_buffer_set_script(buffer, HB_SCRIPT_LATIN);
    hb_shape(font, buffer, NULL, 0);
    unsigned count = 0;
    hb_buffer_get_glyph_infos(buffer, &count);
    glyphs += count;
  }
  return glyphs;
}

/* FreeType's bitmap lives in the slot the next load reuses, so a caller copies
 * it, as the binding does. */
uint64_t ztypeset_baseline_render(uint32_t glyph, uint64_t times) {
  uint64_t bytes = 0;
  for (uint64_t i = 0; i < times; i++) {
    if (FT_Load_Glyph(face, glyph, FT_LOAD_NO_HINTING | FT_LOAD_NO_BITMAP)) {
      return 0;
    }
    if (FT_Render_Glyph(face->glyph, FT_RENDER_MODE_NORMAL)) return 0;
    const FT_Bitmap* bitmap = &face->glyph->bitmap;
    const size_t size = (size_t)bitmap->rows * (size_t)bitmap->pitch;
    if (size > sizeof(pixels)) return 0;
    memcpy(pixels, bitmap->buffer, size);
    bytes += size;
  }
  return bytes;
}
