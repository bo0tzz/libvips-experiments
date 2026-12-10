/* Read with MagickCore alone (no libvips) and write the first frame as PPM: imconvert IN OUT.ppm */
#include <MagickCore/MagickCore.h>
#include <stdio.h>
#include <string.h>
int main(int argc, char **argv) {
  MagickCoreGenesis(argv[0], MagickFalse);
  ExceptionInfo *e = AcquireExceptionInfo();
  ImageInfo *ii = CloneImageInfo(NULL);
  strcpy(ii->filename, argv[1]);
  Image *im = ReadImage(ii, e);
  if (!im) { CatchException(e); return 1; }
  printf("%s %zux%zu frames=%zu colorspace=%d\n", im->magick, im->columns, im->rows, GetImageListLength(im), im->colorspace);
  strcpy(im->filename, argv[2]);
  ImageInfo *wi = CloneImageInfo(NULL);
  strcpy(wi->magick, "PPM");
  if (!WriteImage(wi, im, e)) { CatchException(e); return 1; }
  return 0;
}
