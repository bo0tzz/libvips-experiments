/* Stand-in for libheif's dav1d decoder plugin: C code in the bundle calling the real dav1d. */
extern const char *dav1d_version(void);
const char *vips_stub_dav1d_version(void) { return dav1d_version(); }
