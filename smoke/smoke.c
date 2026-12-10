// Round-trips an image through every codec the bundle is expected to carry.
#include <stdio.h>
#include <vips/vips.h>

static int round_trip(VipsImage *in, const char *suffix) {
  void *buf = NULL;
  size_t len = 0;
  VipsImage *out;
  if (vips_image_write_to_buffer(in, suffix, &buf, &len, NULL))
    return -1;
  if (!(out = vips_image_new_from_buffer(buf, len, "", NULL))) {
    g_free(buf);
    return -1;
  }
  int ok = vips_image_get_width(out) == vips_image_get_width(in) && vips_image_wio_input(out) == 0;
  g_object_unref(out);
  g_free(buf);
  return ok ? 0 : -1;
}

int main(int argc, char **argv) {
  static const char *suffixes[] = {".jpg", ".png", ".webp", ".jxl", ".avif"};
  VipsImage *black, *image;
  if (VIPS_INIT(argv[0]))
    vips_error_exit(NULL);
  if (vips_black(&black, 64, 48, "bands", 3, NULL) || vips_linear1(black, &image, 1, 128, "uchar", TRUE, NULL))
    vips_error_exit(NULL);
  for (size_t i = 0; i < sizeof(suffixes) / sizeof(*suffixes); i++)
    if (round_trip(image, suffixes[i]))
      vips_error_exit("%s", suffixes[i]);
  printf("libvips %s round trip ok\n", vips_version_string());
  g_object_unref(image);
  g_object_unref(black);
  vips_shutdown();
  return 0;
}
