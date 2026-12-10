#include <dlfcn.h>
#include <stdio.h>
int main(int argc, char **argv) {
  void *h = dlopen(argv[1], RTLD_NOW);
  if (!h) { printf("dlopen: %s\n", dlerror()); return 2; }
  int (*f)(void) = (int (*)(void))dlsym(h, "rust_vips_smoke");
  return f ? f() : 3;
}
