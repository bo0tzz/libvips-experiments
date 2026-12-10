/* Minimal N-API addon with no TLS and no threads, to see whether Node dlcloses addons. */
typedef void *napi_env, *napi_value;
__attribute__((visibility("default"))) napi_value napi_register_module_v1(napi_env env, napi_value exports) { (void)env; return exports; }
__attribute__((visibility("default"))) int node_api_module_get_api_version_v1(void) { return 8; }
