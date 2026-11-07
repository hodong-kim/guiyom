/* Test-only ELF linker fixture; never part of Guiyom or normal test links. */
#include <stddef.h>
extern int __real_skiada_surface_peek_pixels(void *, void *, int *);
extern const void *skiada_pixmap_get_addr(void *);
static int armed;
static int hits;
static int empty_on_entry;
void guiyom_test_arm_peek_failure(void) { armed = 1; }
int guiyom_test_peek_hits(void) { return hits; }
int guiyom_test_peek_empty(void) { return empty_on_entry; }
int __wrap_skiada_surface_peek_pixels(void *surface, void *pixmap, int *observed)
{
  if (armed) {
    armed = 0;
    ++hits;
    empty_on_entry = skiada_pixmap_get_addr(pixmap) == NULL;
    *observed = 0;
    return 0;
  }
  return __real_skiada_surface_peek_pixels(surface, pixmap, observed);
}

/* Construction failures are distinct from native exception transport. */
extern int __real_skiada_surface_raster(const void *, size_t,
                                      const void *, void **);
extern int __real_skiada_surface_get_canvas(void *, void **);
static int creation_failure;
void guiyom_test_arm_creation_failure(int mode) { creation_failure = mode; }
int __wrap_skiada_surface_raster(const void *info, size_t stride,
                                const void *props, void **result)
{
  if (creation_failure == 1) {
    creation_failure = 0;
    *result = NULL;
    return 0;
  }
  return __real_skiada_surface_raster(info, stride, props, result);
}
int __wrap_skiada_surface_get_canvas(void *surface, void **result)
{
  if (creation_failure == 2) {
    creation_failure = 0;
    *result = NULL;
    return 0;
  }
  return __real_skiada_surface_get_canvas(surface, result);
}
