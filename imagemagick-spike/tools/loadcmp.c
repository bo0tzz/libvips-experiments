/* loadcmp dump LOADER FAILON IN OUT.v  -- load IN with LOADER (memory=true, fail_on=FAILON), print the
 *                                          header, autorot it (as native_core does) and save as OUT.v
 *                                          (the ICC profile goes along as metadata).
 * loadcmp cmp A.v B.v                    -- normalise both to 8-bit sRGB (embedded ICC if any, else
 *                                          colourspace) and print dims/bands plus mean/max abs diff. */
#include <vips/vips.h>
#include <stdio.h>
#include <string.h>

static void header(VipsImage *im) {
  printf("%dx%d bands=%d fmt=%s interp=%s pages=%d page_h=%d icc=%d orient=%d", im->Xsize, im->Ysize, im->Bands,
    vips_enum_nick(VIPS_TYPE_BAND_FORMAT, im->BandFmt), vips_enum_nick(VIPS_TYPE_INTERPRETATION, im->Type),
    vips_image_get_n_pages(im), vips_image_get_page_height(im),
    vips_image_get_typeof(im, VIPS_META_ICC_NAME) != 0, vips_image_get_orientation(im));
}

static VipsImage *to_srgb8(VipsImage *in) {
  VipsImage *t = NULL, *u = NULL;
  if (vips_image_get_typeof(in, VIPS_META_ICC_NAME)) {
    if (vips_icc_transform(in, &t, "srgb", "embedded", TRUE, "intent", VIPS_INTENT_RELATIVE, NULL)) return NULL;
  } else if (vips_colourspace(in, &t, VIPS_INTERPRETATION_sRGB, NULL)) return NULL;
  if (t->BandFmt != VIPS_FORMAT_UCHAR) {
    if (vips_cast(t, &u, VIPS_FORMAT_UCHAR, NULL)) return NULL;
    g_object_unref(t); t = u;
  }
  return t;
}

int main(int argc, char **argv) {
  if (VIPS_INIT(argv[0])) vips_error_exit(NULL);
  if (argc == 6 && !strcmp(argv[1], "dump")) {
    VipsImage *im = NULL, *r = NULL;
    int fail = !strcmp(argv[3], "error") ? VIPS_FAIL_ON_ERROR : !strcmp(argv[3], "warning") ? VIPS_FAIL_ON_WARNING : VIPS_FAIL_ON_NONE;
    if (vips_call(argv[2], argv[4], &im, "memory", TRUE, "fail_on", fail, NULL)) {
      char *e = vips_error_buffer_copy();
      for (char *p = e; *p; p++) if (*p == '\n') *p = ' ';
      printf("FAIL %.200s\n", e);
      return 1;
    }
    header(im);
    if (vips_autorot(im, &r, NULL) || vips_image_write_to_file(r, argv[5], NULL)) {
      printf(" DECODE-FAIL %.200s\n", vips_error_buffer());
      return 1;
    }
    printf(" -> %dx%d\n", r->Xsize, r->Ysize);
    return 0;
  }
  if (argc == 4 && !strcmp(argv[1], "cmp")) {
    VipsImage *a = vips_image_new_from_file(argv[2], NULL), *b = vips_image_new_from_file(argv[3], NULL);
    if (!a || !b) vips_error_exit(NULL);
    VipsImage *na = to_srgb8(a), *nb = to_srgb8(b);
    if (!na || !nb) { printf("NORMALISE-FAIL %s\n", vips_error_buffer()); return 1; }
    if (na->Xsize != nb->Xsize || na->Ysize != nb->Ysize) {
      printf("DIMS %dx%d vs %dx%d\n", na->Xsize, na->Ysize, nb->Xsize, nb->Ysize);
      return 0;
    }
    int bands = VIPS_MIN(na->Bands, nb->Bands);
    VipsImage *ea, *eb, *d, *ad;
    vips_extract_band(na, &ea, 0, "n", bands, NULL);
    vips_extract_band(nb, &eb, 0, "n", bands, NULL);
    vips_subtract(ea, eb, &d, NULL);
    vips_abs(d, &ad, NULL);
    double avg, mx;
    vips_avg(ad, &avg, NULL);
    vips_max(ad, &mx, NULL);
    /* per-band max for alpha reporting */
    printf("bands %d/%d mean=%.3f max=%.0f", na->Bands, nb->Bands, avg, mx);
    if (bands == 4 || bands == 2) {
      VipsImage *al; double amx;
      vips_extract_band(ad, &al, bands - 1, NULL);
      vips_max(al, &amx, NULL);
      printf(" alpha_max=%.0f", amx);
    }
    printf("\n");
    return 0;
  }
  fprintf(stderr, "usage: see source\n");
  return 2;
}
