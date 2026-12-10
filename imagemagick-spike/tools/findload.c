/* For each file: the loader libvips picks for the path (as native_core's vips::loader does, with "[]"
 * appended) and for its bytes (vips_foreign_find_load_buffer, as Image::new_from_buffer does), then
 * whether each actually loads, with width/height/bands/format/pages. */
#include <vips/vips.h>
#include <stdio.h>
static void report(const char *how, VipsImage *im) {
  if (!im) { printf("  %s: FAIL %s", how, vips_error_buffer()); vips_error_clear(); return; }
  int pages = vips_image_get_n_pages(im);
  printf("  %s: %dx%d bands=%d fmt=%s interp=%s pages=%d icc=%d orient=%d\n", how, im->Xsize, im->Ysize, im->Bands,
    vips_enum_nick(VIPS_TYPE_BAND_FORMAT, im->BandFmt), vips_enum_nick(VIPS_TYPE_INTERPRETATION, im->Type), pages,
    vips_image_get_typeof(im, VIPS_META_ICC_NAME) != 0, vips_image_get_orientation(im));
  g_object_unref(im);
}
int main(int argc, char **argv) {
  if (VIPS_INIT(argv[0])) vips_error_exit(NULL);
  for (int i = 1; i < argc; i++) {
    char *path = g_strdup_printf("%s[]", argv[i]);
    vips_error_clear();
    const char *fl = vips_foreign_find_load(path);
    const char *fn = fl ? vips_nickname_find(g_type_from_name(fl)) : "NONE";
    if (!fl) vips_error_clear();
    gchar *buf; gsize len;
    g_file_get_contents(argv[i], &buf, &len, NULL);
    const char *bl = vips_foreign_find_load_buffer(buf, len);
    const char *bn = bl ? vips_nickname_find(g_type_from_name(bl)) : "NONE";
    if (!bl) vips_error_clear();
    printf("%s\tfile=%s\tbuffer=%s\n", argv[i], fn, bn);
    VipsImage *a = NULL, *b = NULL;
    if (fl) vips_call(fn, argv[i], &a, "memory", TRUE, "fail_on", VIPS_FAIL_ON_NONE, NULL);
    report("file", a);
    vips_error_clear();
    b = vips_image_new_from_buffer(buf, len, "memory=true,fail_on=none", NULL);
    report("buffer", b);
    g_free(buf); g_free(path);
  }
  return 0;
}
