/*
 * Correctness and edge-case tests for the Perflab rotate / smooth kernels.
 *
 * The test compares the optimized kernels against the naive baselines for
 * small, block-boundary, and odd dimensions.  It also verifies that the
 * source image is not modified.
 */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "defs.h"

/* kernels.c registers functions with the driver; tests do not link the driver. */
void add_rotate_function(lab_test_func f, char *s) { (void)f; (void)s; }
void add_smooth_function(lab_test_func f, char *s) { (void)f; (void)s; }

/* Exported by kernels.c but not declared by defs.h. */
void naive_rotate(int dim, pixel *src, pixel *dst);
void naive_smooth(int dim, pixel *src, pixel *dst);

static const int test_dims[] = {
    1, 2, 3, 4, 5,
    15, 16, 17,
    31, 32, 33,
    63, 64, 65,
    95, 96, 97,
    127, 128, 129,
    255, 256
};

static size_t pixel_bytes(int dim)
{
    return (size_t)dim * (size_t)dim * sizeof(pixel);
}

static pixel *allocate_pixels(int dim)
{
    void *p = NULL;
    if (posix_memalign(&p, 64, pixel_bytes(dim)) != 0)
        return NULL;
    return (pixel *)p;
}

static void fill_pixels(pixel *p, int dim, unsigned pattern)
{
    size_t n = (size_t)dim * (size_t)dim;
    uint32_t state = 0x9e3779b9u ^ (uint32_t)dim ^ (pattern * 0x85ebca6bu);

    for (size_t i = 0; i < n; ++i) {
        state = state * 1664525u + 1013904223u;
        switch (pattern) {
        case 0:
            p[i] = (pixel){
                (unsigned short)(state >> 16),
                (unsigned short)(state & 0xffffu),
                (unsigned short)((state >> 8) & 0xffffu)
            };
            break;
        case 1:
            p[i] = (pixel){0, 0, 0};
            break;
        case 2:
            p[i] = (pixel){65535, 65535, 65535};
            break;
        default:
            p[i] = (pixel){
                (unsigned short)((i & 1u) ? 65535u : 0u),
                (unsigned short)((i & 2u) ? 65535u : 0u),
                (unsigned short)((i & 4u) ? 65535u : 0u)
            };
            break;
        }
    }
}

static int run_dimension(int dim)
{
    size_t bytes = pixel_bytes(dim);
    pixel *src = allocate_pixels(dim);
    pixel *original = allocate_pixels(dim);
    pixel *reference = allocate_pixels(dim);
    pixel *output = allocate_pixels(dim);

    if (!src || !original || !reference || !output) {
        fprintf(stderr, "image test dim=%d: allocation failed\n", dim);
        free(src);
        free(original);
        free(reference);
        free(output);
        return 1;
    }

    for (unsigned pattern = 0; pattern < 4; ++pattern) {
        fill_pixels(src, dim, pattern);
        memcpy(original, src, bytes);

        memset(reference, 0xa5, bytes);
        memset(output, 0x5a, bytes);
        naive_rotate(dim, src, reference);
        rotate(dim, src, output);
        if (memcmp(output, reference, bytes) != 0) {
            fprintf(stderr, "rotate mismatch: dim=%d pattern=%u\n", dim, pattern);
            goto fail;
        }
        if (memcmp(src, original, bytes) != 0) {
            fprintf(stderr, "rotate modified source: dim=%d pattern=%u\n", dim, pattern);
            goto fail;
        }

        memset(reference, 0xa5, bytes);
        memset(output, 0x5a, bytes);
        naive_smooth(dim, src, reference);
        smooth(dim, src, output);
        if (memcmp(output, reference, bytes) != 0) {
            fprintf(stderr, "smooth mismatch: dim=%d pattern=%u\n", dim, pattern);
            goto fail;
        }
        if (memcmp(src, original, bytes) != 0) {
            fprintf(stderr, "smooth modified source: dim=%d pattern=%u\n", dim, pattern);
            goto fail;
        }
    }

    free(src);
    free(original);
    free(reference);
    free(output);
    return 0;

fail:
    free(src);
    free(original);
    free(reference);
    free(output);
    return 1;
}

int main(void)
{
    int failed = 0;
    size_t count = sizeof(test_dims) / sizeof(test_dims[0]);

    for (size_t i = 0; i < count; ++i) {
        if (run_dimension(test_dims[i]) != 0)
            failed = 1;
    }

    if (failed) {
        fprintf(stderr, "image tests: FAIL\n");
        return 1;
    }
    printf("image tests: PASS (%zu dimensions, rotate + smooth)\n", count);
    return 0;
}
