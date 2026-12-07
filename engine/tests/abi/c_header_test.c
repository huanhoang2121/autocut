/* Compiles the public header as plain C (what ffigen parses) and exercises a
 * full engine lifecycle through the shared library from C. Exit code 0 = pass. */
#include "autocut_engine.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define CHECK(cond)                                              \
  do {                                                           \
    if (!(cond)) {                                               \
      fprintf(stderr, "%s:%d: CHECK failed: %s\n", __FILE__, __LINE__, #cond); \
      return 1;                                                  \
    }                                                            \
  } while (0)

static void on_wakeup(void* user_data) { (void)user_data; }

int main(void) {
  ac_engine_config cfg;
  ac_engine* engine = NULL;
  char* caps = NULL;
  ac_event ev;
  ac_task_id task = 99;
  char base[512];
  char app[600], cache[600], temp[600];
  const char* tmp = getenv("TEMP");
  if (tmp == NULL) tmp = getenv("TMPDIR");
  if (tmp == NULL) tmp = "/tmp";
  snprintf(base, sizeof(base), "%s/autocut_c_header_test", tmp);
  snprintf(app, sizeof(app), "%s/app", base);
  snprintf(cache, sizeof(cache), "%s/cache", base);
  snprintf(temp, sizeof(temp), "%s/temp", base);

  CHECK((ac_get_abi_version() >> 16) == AC_ABI_VERSION_MAJOR);
  printf("engine %s, ABI 0x%08x\n", ac_get_version_string(), ac_get_abi_version());

  memset(&cfg, 0, sizeof(cfg));
  cfg.struct_size = (uint32_t)sizeof(cfg);
  cfg.app_data_dir = app;
  cfg.cache_dir = cache;
  cfg.temp_dir = temp;
  cfg.log_level = AC_LOG_INFO;
  CHECK(ac_engine_create(&cfg, &engine) == AC_OK);
  CHECK(engine != NULL);
  CHECK(ac_engine_set_wakeup_callback(engine, on_wakeup, NULL) == AC_OK);
  CHECK(ac_engine_get_capabilities(engine, &caps) == AC_OK);
  printf("capabilities: %s\n", caps);
  ac_string_free(caps);
  CHECK(ac_engine_poll_event(engine, &ev) == 0);
  CHECK(ac_media_probe_start(engine, "missing.mp4", &task) == AC_ERR_NOT_IMPLEMENTED);
  CHECK(task == 0);
  printf("probe: %s\n", ac_last_error_message());
  CHECK(ac_task_cancel(engine, 1) == AC_ERR_NOT_FOUND);
  ac_engine_destroy(engine);
  printf("ok\n");
  return 0;
}
