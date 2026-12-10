#include <vips/vips.h>
#include <stdio.h>
#include <string.h>

static int roundtrip(VipsImage *in, const char *suffix) {
  void *buf; size_t len; VipsImage *out;
  if (vips_image_write_to_buffer(in, suffix, &buf, &len, NULL)) return -1;
  if (!(out = vips_image_new_from_buffer(buf, len, "", NULL))) return -1;
  double avg_in, avg_out;
  if (vips_avg(in, &avg_in, NULL) || vips_avg(out, &avg_out, NULL)) return -1;
  printf("%s: %zu bytes, loader=%s, %dx%d bands=%d, avg in=%.2f out=%.2f\n", suffix, len,
         vips_foreign_find_load_buffer(buf, len), vips_image_get_width(out), vips_image_get_height(out),
         vips_image_get_bands(out), avg_in, avg_out);
  int ok = vips_image_get_width(out) == vips_image_get_width(in) && (avg_in - avg_out) < 2 && (avg_out - avg_in) < 2;
  g_object_unref(out); g_free(buf);
  return ok ? 0 : -1;
}

int vips_smoke(void) {
  if (VIPS_INIT("smoke")) { vips_error_exit(NULL); }
  printf("libvips %s\n", vips_version_string());
  VipsImage *x, *img;
  if (vips_xyz(&x, 320, 240, NULL)) return -1;
  VipsImage *b[3]; /* make a 3-band uchar gradient */
  vips_extract_band(x, &b[0], 0, NULL); vips_extract_band(x, &b[1], 1, NULL);
  vips_add(b[0], b[1], &b[2], NULL);
  VipsImage *j; vips_bandjoin(b, &j, 3, NULL);
  if (vips_cast_uchar(j, &img, NULL)) return -1;
  int r = roundtrip(img, ".jpg[Q=90]") | roundtrip(img, ".png");
#ifdef SMOKE_FULL
  r |= roundtrip(img, ".jxl[Q=95]") | roundtrip(img, ".gif") | roundtrip(img, ".bmp");
#endif
#ifdef SMOKE_SVG
  { const char *svg = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"64\" height=\"48\"><rect width=\"64\" height=\"48\" fill=\"red\"/><text x=\"4\" y=\"30\" font-size=\"20\">Hi</text></svg>";
    VipsImage *s = vips_image_new_from_buffer(svg, strlen(svg), "", NULL); double a = 0;
    if (!s || vips_avg(s, &a, NULL)) r |= 1; else printf("svg: loader=%s %dx%d bands=%d avg=%.1f\n", vips_foreign_find_load_buffer(svg, strlen(svg)), s->Xsize, s->Ysize, s->Bands, a); }
#endif
  extern int cxx_probe(int); int c = cxx_probe(5); printf("c++ exception probe: %s\n", c ? "FAIL" : "ok"); r |= c;
  printf(r ? "SMOKE FAIL: %s\n" : "SMOKE OK%s\n", r ? vips_error_buffer() : "");
  return r;
}

#ifndef SMOKE_LIB
int main(void) { return vips_smoke() ? 1 : 0; }
#endif
