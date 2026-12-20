/*
 * Correctness test for the optimized Deriche kernel.
 *
 * Compile separately for each (W, H):
 *   gcc ... -DW=32 -DH=32 tests/test_deriche.c utilities/polybench.c -lm
 *
 * The optimized kernel is compared byte-for-byte against the repository's
 * naive baseline using the same initialized input and float32 parameters.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define main deriche_course_main
#include "deriche.c"
#undef main

int main(void)
{
    int w = W;
    int h = H;
    DATA_TYPE alpha;

    POLYBENCH_2D_ARRAY_DECL(imgIn, DATA_TYPE, W, H, w, h);
    POLYBENCH_2D_ARRAY_DECL(imgOutBaseline, DATA_TYPE, W, H, w, h);
    POLYBENCH_2D_ARRAY_DECL(imgOutOptimized, DATA_TYPE, W, H, w, h);
    POLYBENCH_2D_ARRAY_DECL(tmp1, DATA_TYPE, W, H, w, h);
    POLYBENCH_2D_ARRAY_DECL(tmp2, DATA_TYPE, W, H, w, h);

    init_array(w, h, &alpha,
               POLYBENCH_ARRAY(imgIn), POLYBENCH_ARRAY(imgOutBaseline));

    memset(POLYBENCH_ARRAY(imgOutBaseline), 0, sizeof(DATA_TYPE) * W * H);
    naive_kernel_deriche(w, h, alpha,
                         POLYBENCH_ARRAY(imgIn),
                         POLYBENCH_ARRAY(imgOutBaseline),
                         POLYBENCH_ARRAY(tmp1),
                         POLYBENCH_ARRAY(tmp2));

    memset(POLYBENCH_ARRAY(imgOutOptimized), 0, sizeof(DATA_TYPE) * W * H);
    kernel_deriche(w, h, alpha,
                   POLYBENCH_ARRAY(imgIn),
                   POLYBENCH_ARRAY(imgOutOptimized),
                   POLYBENCH_ARRAY(tmp1),
                   POLYBENCH_ARRAY(tmp2));

    if (memcmp(POLYBENCH_ARRAY(imgOutBaseline),
               POLYBENCH_ARRAY(imgOutOptimized),
               sizeof(DATA_TYPE) * W * H) != 0) {
        fprintf(stderr, "Deriche mismatch: %dx%d\n", W, H);
        return 1;
    }

    printf("Deriche test: PASS (%dx%d, byte-exact)\n", W, H);

    POLYBENCH_FREE_ARRAY(imgIn);
    POLYBENCH_FREE_ARRAY(imgOutBaseline);
    POLYBENCH_FREE_ARRAY(imgOutOptimized);
    POLYBENCH_FREE_ARRAY(tmp1);
    POLYBENCH_FREE_ARRAY(tmp2);
    return 0;
}
