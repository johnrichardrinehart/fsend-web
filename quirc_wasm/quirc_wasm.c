#include "quirc_wasm.h"

#include <quirc.h>
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>

struct rgba_frame {
  const uint8_t *pixels;
  int width;
  int height;
};

enum pass_mode {
  PASS_NORMAL = 0,
  PASS_MIRROR = 1,
  PASS_INVERT = 2,
  PASS_MIRROR_INVERT = 3,
};

static struct quirc *g_qr = NULL;
static int g_width = 0;
static int g_height = 0;
static char g_result[QUIRC_MAX_PAYLOAD + 1];

__attribute__((export_name("quirc_wasm_alloc"))) uint8_t *quirc_wasm_alloc(size_t size) {
  if (size == 0) {
    size = 1;
  }
  return (uint8_t *)malloc(size);
}

__attribute__((export_name("quirc_wasm_free"))) void quirc_wasm_free(void *ptr) { free(ptr); }

__attribute__((export_name("quirc_wasm_result_ptr"))) const char *quirc_wasm_result_ptr(void) {
  return g_result;
}

static uint32_t extract_first_valid(struct quirc *qr) {
  int count = quirc_count(qr);
  if (count <= 0) {
    return 0;
  }
  struct quirc_code *code = (struct quirc_code *)calloc(1U, sizeof(*code));
  struct quirc_data *data = (struct quirc_data *)calloc(1U, sizeof(*data));
  if (code == NULL || data == NULL) {
    free(code);
    free(data);
    return 0;
  }
  uint32_t out_len = 0;
  for (int i = 0; i < count; i++) {
    quirc_extract(qr, i, code);
    quirc_decode_error_t err = quirc_decode(code, data);
    if (err == QUIRC_ERROR_DATA_ECC) {
      quirc_flip(code);
      err = quirc_decode(code, data);
    }
    if (err == QUIRC_SUCCESS && data->payload_len > 0 && data->payload_len <= QUIRC_MAX_PAYLOAD) {
      out_len = (uint32_t)data->payload_len;
      for (uint32_t j = 0; j < out_len; j++) {
        g_result[j] = (char)data->payload[j];
      }
      g_result[out_len] = '\0';
      break;
    }
  }
  free(code);
  free(data);
  return out_len;
}

static uint32_t try_rgba_pass(struct quirc *qr, const struct rgba_frame *frame,
                              enum pass_mode mode) {
  uint8_t *buf = quirc_begin(qr, NULL, NULL);
  if (buf == NULL) {
    return 0;
  }
  bool mirror_x = (mode == PASS_MIRROR || mode == PASS_MIRROR_INVERT);
  bool invert = (mode == PASS_INVERT || mode == PASS_MIRROR_INVERT);
  for (int y = 0; y < frame->height; y++) {
    const uint8_t *row = frame->pixels + (size_t)y * (size_t)frame->width * 4U;
    uint8_t *dst = buf + (size_t)y * (size_t)frame->width;
    for (int x = 0; x < frame->width; x++) {
      int sx = mirror_x ? (frame->width - 1 - x) : x;
      const uint8_t *px = row + (size_t)sx * 4U;
      uint32_t luma =
          ((uint32_t)px[0] * 77U + (uint32_t)px[1] * 150U + (uint32_t)px[2] * 29U) >> 8U;
      dst[x] = invert ? (uint8_t)(255U - luma) : (uint8_t)luma;
    }
  }
  quirc_end(qr);
  return extract_first_valid(qr);
}

__attribute__((export_name("quirc_wasm_decode_rgba"))) uint32_t
quirc_wasm_decode_rgba(const uint8_t *rgba, int width, int height) {
  if (rgba == NULL || width <= 0 || height <= 0 || width > 4096 || height > 4096) {
    return 0;
  }
  if (g_qr == NULL) {
    g_qr = quirc_new();
    if (g_qr == NULL) {
      return 0;
    }
  }
  if (width != g_width || height != g_height) {
    if (quirc_resize(g_qr, width, height) < 0) {
      g_width = 0;
      g_height = 0;
      return 0;
    }
    g_width = width;
    g_height = height;
  }

  struct rgba_frame frame = {
      .pixels = rgba,
      .width = width,
      .height = height,
  };
  uint32_t len = try_rgba_pass(g_qr, &frame, PASS_NORMAL);
  if (len > 0) {
    return len;
  }
  len = try_rgba_pass(g_qr, &frame, PASS_MIRROR);
  if (len > 0) {
    return len;
  }
  len = try_rgba_pass(g_qr, &frame, PASS_INVERT);
  if (len > 0) {
    return len;
  }
  return try_rgba_pass(g_qr, &frame, PASS_MIRROR_INVERT);
}
