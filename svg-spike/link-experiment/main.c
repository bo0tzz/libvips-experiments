#include <dlfcn.h>
#include <stdio.h>
int main(int argc, char **argv) {
    setvbuf(stdout, NULL, _IONBF, 0);
    void *h = dlopen(argv[1], RTLD_NOW);
    if (!h) { printf("dlopen failed: %s\n", dlerror()); return 1; }
    unsigned (*f)(unsigned) = dlsym(h, "outer_call");
    printf("outer_call(5)=%u\n", f(5));
    printf("outer_call(7)=%u (panics caught on both sides)\n", f(7));
    return 0;
}
