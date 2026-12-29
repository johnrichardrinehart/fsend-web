#ifndef FSEND_QUIRC_WASM_H
#define FSEND_QUIRC_WASM_H

#include <stddef.h>
#include <stdint.h>

uint8_t *quirc_wasm_alloc(size_t size);
void quirc_wasm_free(void *ptr);
const char *quirc_wasm_result_ptr(void);
uint32_t quirc_wasm_decode_rgba(const uint8_t *rgba, int width, int height);

#endif
