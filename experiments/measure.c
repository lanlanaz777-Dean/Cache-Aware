/* Build via run_benchmark.sh. Each Cachegrind process measures one call. */
#include <stdint.h>
#include <time.h>
#include <valgrind/cachegrind.h>
#include "defs.h"
/* Keep the static PolyBench kernels accessible without editing their source. */
#define main polybench_original_main
#include "deriche.c"
#undef main

_Static_assert(sizeof(pixel)==6 && sizeof(DATA_TYPE)==4, "unexpected data layout");
void naive_rotate(int, pixel *, pixel *);
void naive_smooth(int, pixel *, pixel *);
/* The original driver normally supplies these registration hooks. */
void add_rotate_function(lab_test_func f, char *s) { (void)f; (void)s; }
void add_smooth_function(lab_test_func f, char *s) { (void)f; (void)s; }

static pixel *src, *dst;
static DATA_TYPE (*in)[H], (*out)[H], (*a)[H], (*b)[H], alpha;
static lab_test_func image_fn;
static deriche_func filter_fn;

static void *allocate(size_t bytes) {
    void *p;
    if (posix_memalign(&p, 4096, bytes)) { perror("allocation"); exit(1); }
    memset(p, 0, bytes);
    return p;
}
static void select_version(int kernel, int opt) {
    image_fn = NULL;
    if (kernel == 0) image_fn = opt ? rotate : naive_rotate;
    if (kernel == 1) image_fn = opt ? smooth : naive_smooth;
    filter_fn = opt ? kernel_deriche : naive_kernel_deriche;
}
static __attribute__((noinline)) void invoke(void) {
    if (image_fn) image_fn(H, src, dst);
    else filter_fn(W,H,alpha,in,out,a,b);
}
static int64_t now_ns(void) {
    struct timespec t;
    if (clock_gettime(CLOCK_MONOTONIC, &t)) exit(1);
    return (int64_t)t.tv_sec * 1000000000 + t.tv_nsec;
}
int main(int argc, char **argv) {
    if (argc != 3) return 2;
    int k = !strcmp(argv[1],"rotate") ? 0 : !strcmp(argv[1],"smooth") ? 1 :
            !strcmp(argv[1],"deriche") ? 2 : -1;
    if (k < 0) return 2;
    size_t count = k==2 ? W*H : H*H;
    size_t bytes = count * (k==2 ? sizeof(DATA_TYPE) : sizeof(pixel));
    if (k==2) {
        in=allocate(bytes); out=allocate(bytes); a=allocate(bytes); b=allocate(bytes);
        init_array(W,H,&alpha,in,out);
    } else {
        src=allocate(bytes); dst=allocate(bytes);
        for (size_t i=0; i<count; ++i)
            src[i]=(pixel){i*313u+7u,i*991u+13u,i*61u+17u};
    }
    void *result = k==2 ? (void *)out : (void *)dst;
    if (!strcmp(argv[2],"check")) {
        void *ref=allocate(bytes);
        select_version(k,0); invoke(); memcpy(ref,result,bytes);
        memset(result,0xff,bytes);
        if (k==2) { memset(a,0xff,bytes); memset(b,0xff,bytes); }
        select_version(k,1); invoke();
        if (memcmp(ref,result,bytes)) { fprintf(stderr,"output mismatch\n"); return 1; }
        if (k==2) for (size_t i=0;i<count;i++)
            if (!isfinite(((float *)ref)[i])) return 1;
        free(ref);
        puts("exact");
    } else if (!strcmp(argv[2],"time")) {
        /* Warm up each variant, alternate order, amortize timer overhead. */
        int reps = H==32 ? 1000 : 1;
        for (int r=0;r<15;r++) for (int j=0;j<2;j++) {
            int opt=(r+j)%2;
            select_version(k,opt); invoke();
            int64_t start=now_ns();
            for (int i=0;i<reps;i++) invoke();
            int64_t elapsed=now_ns()-start;
            printf("%d %d %.6f\n",r,opt,elapsed/(1e6*reps));
        }
    } else {
        int opt=!strcmp(argv[2],"optimized");
        if (!opt && strcmp(argv[2],"baseline")) return 2;
        select_version(k,opt);
        CACHEGRIND_START_INSTRUMENTATION;
        invoke();
        CACHEGRIND_STOP_INSTRUMENTATION;
        printf("%u\n", ((unsigned char *)result)[bytes/2]);
    }
    free(src); free(dst); free(in); free(out); free(a); free(b);
    return 0;
}
