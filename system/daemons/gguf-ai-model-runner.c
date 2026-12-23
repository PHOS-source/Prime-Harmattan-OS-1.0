/* .gguf ai model runner - offline GGUF model runner for Prime AOS.
 *
 * Loads a Phi-4-mini-instruct (architecture phi3) or a
 * Ministral-3-3B-Instruct (architecture mistral3) GGUF file and runs
 * CPU inference with no network and no external libraries. Supports the
 * F32, Q4_K, Q5_K and Q6_K tensor types and the GPT-2 byte-level BPE
 * tokenizer used by both Q4_K_M files.
 *
 * Usage:
 *   gguf-ai-model-runner [model.gguf] --info
 *   gguf-ai-model-runner [model.gguf] -p "Hello" -n 128
 *   gguf-ai-model-runner [model.gguf] -i
 *
 * Default model paths:
 *   /sdcard/PrimeOS/models/phi-4-mini-instruct/microsoft_Phi-4-mini-instruct-Q4_K_M.gguf
 *   /sdcard/PrimeOS/models/ministral-3-3b-instruct/Ministral-3-3B-Instruct-2512-Q4_K_M.gguf
 */
#define _POSIX_C_SOURCE 200809L

#include <errno.h>
#include <fcntl.h>
#include <math.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <time.h>
#ifdef _WIN32
#include <windows.h>
#include <io.h>
#ifndef R_OK
#define R_OK 4
#endif
#else
#include <sys/mman.h>
#include <unistd.h>
#endif

#define DEFAULT_MODEL "/sdcard/PrimeOS/models/phi-4-mini-instruct/microsoft_Phi-4-mini-instruct-Q4_K_M.gguf"
#define LOCAL_MODEL "Phi-4-mini-instruct/microsoft_Phi-4-mini-instruct-Q4_K_M.gguf"
#define DEFAULT_MINISTRAL "/sdcard/PrimeOS/models/ministral-3-3b-instruct/Ministral-3-3B-Instruct-2512-Q4_K_M.gguf"
#define LOCAL_MINISTRAL "Ministral 3 3b instruct/Ministral-3-3B-Instruct-2512-Q4_K_M.gguf"
#define QK_K 256

/* GGUF value types (GGUF v3). */
enum {
    G_UINT8 = 0, G_INT8 = 1, G_UINT16 = 2, G_INT16 = 3, G_UINT32 = 4,
    G_INT32 = 5, G_FLOAT32 = 6, G_BOOL = 7, G_STRING = 8, G_ARRAY = 9,
    G_UINT64 = 10, G_INT64 = 11, G_FLOAT64 = 12
};

/* ggml tensor types used by Phi-4-mini Q4_K_M. */
enum { T_F32 = 0, T_Q4_K = 12, T_Q5_K = 13, T_Q6_K = 14 };

typedef struct {
    char *name;
    uint32_t ndim;
    uint64_t ne[4];
    uint32_t type;
    uint64_t offset;
    const uint8_t *data;
} tensor_t;

/* One transformer block, cached once at load time. Phi-4 (phi3) uses a
 * fused attn_qkv and a fused ffn_up; Ministral (mistral3) uses separate
 * attn_q / attn_k / attn_v and separate ffn_gate / ffn_up. */
typedef struct {
    tensor_t *attn_norm, *attn_qkv, *attn_out;
    tensor_t *attn_q, *attn_k, *attn_v;
    tensor_t *ffn_norm, *ffn_up, *ffn_down, *ffn_gate;
    int fused_qkv;
} layer_t;

typedef struct {
    const uint8_t *base;
    size_t size;
    size_t data_off;
    uint32_t gguf_version;
    tensor_t *tensors;
    uint64_t n_tensors;
    layer_t *layers;

    char arch[32];
    char model_name[128];
    int is_mistral;
    uint32_t n_embd, n_ff, n_layers, n_head, n_head_kv, rot_dim;
    uint32_t head_dim, kv_head_dim, q_dim, kv_dim;
    uint32_t n_ctx_train, n_ctx_orig, sliding_window;
    float rms_eps, rope_freq_base, attn_factor;
    float rope_yarn_factor, rope_beta_fast, rope_beta_slow;
    float rope_short[256], rope_long[256];
    uint32_t bos_id, eos_id, unk_id;
    int add_bos, add_eos;

    char **tokens;          /* id -> token string */
    int32_t *token_type;    /* id -> type */
    uint32_t n_vocab;
    char *token_buf;
    size_t token_buf_len;

    int32_t *vocab_slots;   /* open address hash: id + 1, 0 = empty */
    size_t vocab_mask;
    char **merge_keys;      /* "a b" -> rank */
    int32_t *merge_rank;
    size_t merge_slots;
    size_t merge_mask;

    tensor_t *tok_embd, *out_norm, *rope_short_t, *rope_long_t;
} model_t;

typedef struct {
    int n_ctx;
    int n_threads;
} run_opts;

static int g_threads = 0;

static void die(const char *msg)
{
    fprintf(stderr, "gguf-ai-model-runner: %s\n", msg);
    exit(1);
}

/* ---- read helpers -------------------------------------------------------- */

static void need(const uint8_t *p, const uint8_t *end, size_t n)
{
    if ((size_t)(end - p) < n)
        die("unexpected end of GGUF header");
}

static uint32_t rd_u32(const uint8_t **pp, const uint8_t *end)
{
    uint32_t v;
    need(*pp, end, 4);
    memcpy(&v, *pp, 4);
    *pp += 4;
    return v;
}

static uint64_t rd_u64(const uint8_t **pp, const uint8_t *end)
{
    uint64_t v;
    need(*pp, end, 8);
    memcpy(&v, *pp, 8);
    *pp += 8;
    return v;
}

static void skip_field(const uint8_t **pp, const uint8_t *end, uint32_t t)
{
    switch (t) {
    case G_UINT8: case G_INT8: case G_BOOL: need(*pp, end, 1); *pp += 1; break;
    case G_UINT16: case G_INT16: need(*pp, end, 2); *pp += 2; break;
    case G_UINT32: case G_INT32: case G_FLOAT32: need(*pp, end, 4); *pp += 4; break;
    case G_UINT64: case G_INT64: case G_FLOAT64: need(*pp, end, 8); *pp += 8; break;
    case G_STRING: {
        uint64_t n = rd_u64(pp, end);
        need(*pp, end, (size_t)n);
        *pp += n;
        break;
    }
    case G_ARRAY: {
        uint32_t et = rd_u32(pp, end);
        uint64_t n = rd_u64(pp, end);
        for (uint64_t i = 0; i < n; i++)
            skip_field(pp, end, et);
        break;
    }
    default:
        die("bad GGUF value type");
    }
}

/* ---- FP16 ---------------------------------------------------------------- */

static float fp16_to_f32(uint16_t h)
{
    uint32_t s = (uint32_t)(h >> 15) << 31;
    uint32_t e = (h >> 10) & 0x1f;
    uint32_t m = h & 0x3ff;
    uint32_t bits;

    if (e == 0) {
        if (m == 0) {
            bits = s;
        } else {
            e = 1;
            while ((m & 0x400) == 0) { m <<= 1; e--; }
            m &= 0x3ff;
            bits = s | ((e + 112) << 23) | (m << 13);
        }
    } else if (e == 31) {
        bits = s | 0x7f800000u | (m << 13);
    } else {
        bits = s | ((e + 112) << 23) | (m << 13);
    }
    float f;
    memcpy(&f, &bits, 4);
    return f;
}

/* ---- block dequantization (llama.cpp layouts) ---------------------------- */

static void get_scale_min_k4(int j, const uint8_t *q, uint8_t *d, uint8_t *m)
{
    if (j < 4) {
        *d = q[j] & 63;
        *m = q[j + 4] & 63;
    } else {
        *d = (uint8_t)((q[j + 4] & 0x0f) | ((q[j - 4] >> 6) << 4));
        *m = (uint8_t)((q[j + 4] >> 4) | ((q[j] >> 6) << 4));
    }
}

static void dequant_q4_k(const uint8_t *blk, float *y)
{
    uint16_t dh, dm;
    memcpy(&dh, blk, 2);
    memcpy(&dm, blk + 2, 2);
    float d = fp16_to_f32(dh), min = fp16_to_f32(dm);
    const uint8_t *scales = blk + 4;
    const uint8_t *q = blk + 16;
    int is = 0;

    for (int j = 0; j < QK_K; j += 64) {
        uint8_t sc, m;
        get_scale_min_k4(is, scales, &sc, &m);
        float d1 = d * sc, m1 = min * m;
        get_scale_min_k4(is + 1, scales, &sc, &m);
        float d2 = d * sc, m2 = min * m;
        for (int l = 0; l < 32; l++) *y++ = d1 * (q[l] & 0x0f) - m1;
        for (int l = 0; l < 32; l++) *y++ = d2 * (q[l] >> 4) - m2;
        q += 32;
        is += 2;
    }
}

static void dequant_q5_k(const uint8_t *blk, float *y)
{
    uint16_t dh, dm;
    memcpy(&dh, blk, 2);
    memcpy(&dm, blk + 2, 2);
    float d = fp16_to_f32(dh), min = fp16_to_f32(dm);
    const uint8_t *scales = blk + 4;
    const uint8_t *qh = blk + 16;
    const uint8_t *ql = blk + 48;
    int is = 0;
    uint8_t u1 = 1, u2 = 2;

    for (int j = 0; j < QK_K; j += 64) {
        uint8_t sc, m;
        get_scale_min_k4(is, scales, &sc, &m);
        float d1 = d * sc, m1 = min * m;
        get_scale_min_k4(is + 1, scales, &sc, &m);
        float d2 = d * sc, m2 = min * m;
        for (int l = 0; l < 32; l++)
            *y++ = d1 * ((ql[l] & 0x0f) + ((qh[l] & u1) ? 16 : 0)) - m1;
        for (int l = 0; l < 32; l++)
            *y++ = d2 * ((ql[l] >> 4) + ((qh[l] & u2) ? 16 : 0)) - m2;
        ql += 32;
        is += 2;
        u1 <<= 2;
        u2 <<= 2;
    }
}

static void dequant_q6_k(const uint8_t *blk, float *y)
{
    const uint8_t *ql = blk;
    const uint8_t *qh = blk + 128;
    const int8_t *scales = (const int8_t *)(blk + 192);
    uint16_t dh;
    memcpy(&dh, blk + 208, 2);
    float d = fp16_to_f32(dh);

    for (int n = 0; n < QK_K; n += 128) {
        for (int l = 0; l < 32; l++) {
            int is = l / 16;
            int8_t q1 = (int8_t)((ql[l] & 0x0f) | (((qh[l] >> 0) & 3) << 4)) - 32;
            int8_t q2 = (int8_t)((ql[l + 32] & 0x0f) | (((qh[l] >> 2) & 3) << 4)) - 32;
            int8_t q3 = (int8_t)((ql[l] >> 4) | (((qh[l] >> 4) & 3) << 4)) - 32;
            int8_t q4 = (int8_t)((ql[l + 32] >> 4) | (((qh[l] >> 6) & 3) << 4)) - 32;
            y[l + 0] = d * scales[is + 0] * q1;
            y[l + 32] = d * scales[is + 2] * q2;
            y[l + 64] = d * scales[is + 4] * q3;
            y[l + 96] = d * scales[is + 6] * q4;
        }
        y += 128;
        ql += 64;
        qh += 32;
        scales += 8;
    }
}

static size_t row_bytes(const tensor_t *t)
{
    uint64_t n = t->ne[0];
    switch (t->type) {
    case T_F32: return (size_t)n * 4;
    case T_Q4_K: return (size_t)(n / QK_K) * 144;
    case T_Q5_K: return (size_t)(n / QK_K) * 176;
    case T_Q6_K: return (size_t)(n / QK_K) * 210;
    default: return 0;
    }
}

/* Fused dequant-and-dot: no temporary row buffer, so less memory traffic on
 * slow laptops. Each function returns one block dot product with x. */
static inline float dot_q4_k_block(const uint8_t *blk, const float *x)
{
    uint16_t dh, dm;
    memcpy(&dh, blk, 2);
    memcpy(&dm, blk + 2, 2);
    float d = fp16_to_f32(dh), min = fp16_to_f32(dm);
    const uint8_t *scales = blk + 4;
    const uint8_t *q = blk + 16;
    int is = 0;
    float s = 0.0f;
    for (int j = 0; j < QK_K; j += 64) {
        uint8_t sc, m;
        get_scale_min_k4(is, scales, &sc, &m);
        float d1 = d * sc, m1 = min * m;
        get_scale_min_k4(is + 1, scales, &sc, &m);
        float d2 = d * sc, m2 = min * m;
        for (int l = 0; l < 32; l++) s += (d1 * (q[l] & 0x0f) - m1) * x[j + l];
        for (int l = 0; l < 32; l++) s += (d2 * (q[l] >> 4) - m2) * x[j + 32 + l];
        q += 32;
        is += 2;
    }
    return s;
}

static inline float dot_q5_k_block(const uint8_t *blk, const float *x)
{
    uint16_t dh, dm;
    memcpy(&dh, blk, 2);
    memcpy(&dm, blk + 2, 2);
    float d = fp16_to_f32(dh), min = fp16_to_f32(dm);
    const uint8_t *scales = blk + 4;
    const uint8_t *qh = blk + 16;
    const uint8_t *ql = blk + 48;
    int is = 0;
    uint8_t u1 = 1, u2 = 2;
    float s = 0.0f;
    for (int j = 0; j < QK_K; j += 64) {
        uint8_t sc, m;
        get_scale_min_k4(is, scales, &sc, &m);
        float d1 = d * sc, m1 = min * m;
        get_scale_min_k4(is + 1, scales, &sc, &m);
        float d2 = d * sc, m2 = min * m;
        for (int l = 0; l < 32; l++)
            s += (d1 * ((ql[l] & 0x0f) + ((qh[l] & u1) ? 16 : 0)) - m1) * x[j + l];
        for (int l = 0; l < 32; l++)
            s += (d2 * ((ql[l] >> 4) + ((qh[l] & u2) ? 16 : 0)) - m2) * x[j + 32 + l];
        ql += 32;
        is += 2;
        u1 <<= 2;
        u2 <<= 2;
    }
    return s;
}

static inline float dot_q6_k_block(const uint8_t *blk, const float *x)
{
    const uint8_t *ql = blk;
    const uint8_t *qh = blk + 128;
    const int8_t *scales = (const int8_t *)(blk + 192);
    uint16_t dh;
    memcpy(&dh, blk + 208, 2);
    float d = fp16_to_f32(dh);
    float s = 0.0f;
    for (int n = 0; n < QK_K; n += 128) {
        for (int l = 0; l < 32; l++) {
            int is = l / 16;
            int8_t q1 = (int8_t)((ql[l] & 0x0f) | (((qh[l] >> 0) & 3) << 4)) - 32;
            int8_t q2 = (int8_t)((ql[l + 32] & 0x0f) | (((qh[l] >> 2) & 3) << 4)) - 32;
            int8_t q3 = (int8_t)((ql[l] >> 4) | (((qh[l] >> 4) & 3) << 4)) - 32;
            int8_t q4 = (int8_t)((ql[l + 32] >> 4) | (((qh[l] >> 6) & 3) << 4)) - 32;
            s += d * scales[is + 0] * q1 * x[n + l + 0];
            s += d * scales[is + 2] * q2 * x[n + l + 32];
            s += d * scales[is + 4] * q3 * x[n + l + 64];
            s += d * scales[is + 6] * q4 * x[n + l + 96];
        }
        ql += 64;
        qh += 32;
        scales += 8;
    }
    return s;
}

/* y[0..n-1] = W_row . x, where one row of W has ne[0] values. */
static void matvec_row(const tensor_t *t, uint64_t row, const float *x, float *out, int n_out)
{
    size_t rb = row_bytes(t);
    const uint8_t *rowp;
    if (!rb) {
        for (int i = 0; i < n_out; i++) out[i] = 0.0f;
        return;
    }
    rowp = t->data + row * rb;
    uint64_t in = t->ne[0];

    if (t->type == T_F32) {
        const float *w = (const float *)rowp;
        for (int i = 0; i < n_out; i++) {
            float s = 0.0f;
            const float *r = w + (uint64_t)i * in;
            for (uint64_t k = 0; k < in; k++) s += r[k] * x[k];
            out[i] = s;
        }
        return;
    }

    size_t blocks = in / QK_K;
    size_t blk_size = rb / blocks;

    for (int i = 0; i < n_out; i++) {
        const uint8_t *p = rowp + (uint64_t)i * rb;
        float s = 0.0f;
        for (size_t b = 0; b < blocks; b++) {
            const uint8_t *bp = p + b * blk_size;
            const float *xb = x + b * QK_K;
            if (t->type == T_Q4_K) s += dot_q4_k_block(bp, xb);
            else if (t->type == T_Q5_K) s += dot_q5_k_block(bp, xb);
            else if (t->type == T_Q6_K) s += dot_q6_k_block(bp, xb);
        }
        out[i] = s;
    }
}

/* Persistent worker pool: threads are created once, not for every matrix.
 * On slow laptops this removes most thread start and stop costs. */
typedef struct {
    const tensor_t *t;
    const float *x;
    float *out;
    int n_out;
    int nthreads;
} mt_job;

static mt_job g_jobs[64];
static pthread_t g_pool_th[64];
static int g_pool_n = 0;
static pthread_mutex_t g_pool_mu = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t g_pool_go = PTHREAD_COND_INITIALIZER;
static pthread_cond_t g_pool_done = PTHREAD_COND_INITIALIZER;
static int g_pool_gen = 0, g_pool_done_cnt = 0, g_pool_quit = 0;

static void *pool_worker(void *arg)
{
    int id = (int)(intptr_t)arg;
    int seen = 0;
    for (;;) {
        pthread_mutex_lock(&g_pool_mu);
        while (!g_pool_quit && g_pool_gen == seen)
            pthread_cond_wait(&g_pool_go, &g_pool_mu);
        if (g_pool_quit) { pthread_mutex_unlock(&g_pool_mu); return NULL; }
        seen = g_pool_gen;
        int nt = g_jobs[0].nthreads;
        pthread_mutex_unlock(&g_pool_mu);
        if (id < nt) {
            mt_job *j = &g_jobs[id];
            int per = j->n_out / nt;
            int start = id * per;
            int count = (id == nt - 1) ? (j->n_out - start) : per;
            if (count > 0) matvec_row(j->t, (uint64_t)start, j->x, j->out + start, count);
            pthread_mutex_lock(&g_pool_mu);
            g_pool_done_cnt++;
            if (g_pool_done_cnt >= nt) pthread_cond_signal(&g_pool_done);
            pthread_mutex_unlock(&g_pool_mu);
        }
    }
}

static void pool_ensure(int nt)
{
    while (g_pool_n < nt) {
        pthread_t th;
        if (pthread_create(&th, NULL, pool_worker, (void *)(intptr_t)g_pool_n) != 0) break;
        g_pool_th[g_pool_n] = th;
        g_pool_n++;
    }
}

static void matvec_par(const tensor_t *t, const float *x, float *out, int n_out)
{
    int nt = g_threads;
    if (nt < 1) nt = 1;
    if (nt > n_out) nt = n_out;
    if (nt > 64) nt = 64;
    if (nt <= 1 || n_out < 64) {
        matvec_row(t, 0, x, out, n_out);
        return;
    }
    pool_ensure(nt);
    if (g_pool_n == 0) { matvec_row(t, 0, x, out, n_out); return; }
    if (nt > g_pool_n) nt = g_pool_n;
    int per = n_out / nt;
    int done = 0;
    for (int i = 0; i < nt; i++) {
        int count = (i == nt - 1) ? (n_out - done) : per;
        g_jobs[i].t = t;
        g_jobs[i].x = x;
        g_jobs[i].out = out;
        g_jobs[i].n_out = n_out;
        g_jobs[i].nthreads = nt;
        done += count;
    }
    pthread_mutex_lock(&g_pool_mu);
    g_pool_done_cnt = 0;
    g_pool_gen++;
    pthread_cond_broadcast(&g_pool_go);
    while (g_pool_done_cnt < nt) pthread_cond_wait(&g_pool_done, &g_pool_mu);
    pthread_mutex_unlock(&g_pool_mu);
}

static void pool_shutdown(void)
{
    if (g_pool_n <= 0) return;
    pthread_mutex_lock(&g_pool_mu);
    g_pool_quit = 1;
    pthread_cond_broadcast(&g_pool_go);
    pthread_mutex_unlock(&g_pool_mu);
    for (int i = 0; i < g_pool_n; i++) pthread_join(g_pool_th[i], NULL);
    g_pool_n = 0;
    g_pool_quit = 0;
}

static tensor_t *find_tensor(model_t *m, const char *name)
{
    for (uint64_t i = 0; i < m->n_tensors; i++)
        if (strcmp(m->tensors[i].name, name) == 0)
            return &m->tensors[i];
    return NULL;
}

/* ---- GGUF load ----------------------------------------------------------- */

static uint64_t str_hash(const char *s)
{
    uint64_t h = 1469598103934665603ULL;
    while (*s) { h ^= (uint8_t)*s++; h *= 1099511628211ULL; }
    return h;
}

static void vocab_insert(model_t *m, int id)
{
    const char *s = m->tokens[id];
    size_t pos = (size_t)str_hash(s) & m->vocab_mask;
    while (m->vocab_slots[pos] != 0) pos = (pos + 1) & m->vocab_mask;
    m->vocab_slots[pos] = id + 1;
}

static int vocab_find(model_t *m, const char *s)
{
    size_t pos = (size_t)str_hash(s) & m->vocab_mask;
    while (m->vocab_slots[pos] != 0) {
        int id = m->vocab_slots[pos] - 1;
        if (strcmp(m->tokens[id], s) == 0) return id;
        pos = (pos + 1) & m->vocab_mask;
    }
    return -1;
}

static void merge_insert(model_t *m, const char *key, int rank)
{
    size_t pos = (size_t)str_hash(key) & m->merge_mask;
    while (m->merge_keys[pos] != NULL) pos = (pos + 1) & m->merge_mask;
    m->merge_keys[pos] = (char *)key;
    m->merge_rank[pos] = rank;
}

static int merge_find(model_t *m, const char *a, const char *b, size_t la, size_t lb)
{
    size_t n = la + 1 + lb;
    char stack[256];
    char *k = n < sizeof stack ? stack : (char *)malloc(n + 1);
    if (!k) return -1;
    memcpy(k, a, la);
    k[la] = ' ';
    memcpy(k + la + 1, b, lb);
    k[n] = 0;
    size_t pos = (size_t)str_hash(k) & m->merge_mask;
    int rank = -1;
    while (m->merge_keys[pos] != NULL) {
        if (strcmp(m->merge_keys[pos], k) == 0) { rank = m->merge_rank[pos]; break; }
        pos = (pos + 1) & m->merge_mask;
    }
    if (k != stack) free(k);
    return rank;
}

static float read_f32(const uint8_t **pp, const uint8_t *end)
{
    uint32_t u = rd_u32(pp, end);
    float f;
    memcpy(&f, &u, 4);
    return f;
}

#ifdef _WIN32
/* Read-only file mapping on Windows. The mapping stays open for the process. */
static const uint8_t *map_model_windows(const char *path, size_t *out_size)
{
    HANDLE h = CreateFileA(path, GENERIC_READ, FILE_SHARE_READ, NULL,
                           OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, NULL);
    if (h == INVALID_HANDLE_VALUE) {
        fprintf(stderr, "gguf-ai-model-runner: cannot open %s (Win32 error %lu)\n",
                path, (unsigned long)GetLastError());
        exit(1);
    }
    LARGE_INTEGER sz;
    if (!GetFileSizeEx(h, &sz)) { CloseHandle(h); die("cannot stat model file"); }
    HANDLE map = CreateFileMappingA(h, NULL, PAGE_READONLY, 0, 0, NULL);
    CloseHandle(h);
    if (!map) die("cannot map model file");
    void *view = MapViewOfFile(map, FILE_MAP_READ, 0, 0, 0);
    if (!view) { CloseHandle(map); die("cannot map model file"); }
    *out_size = (size_t)sz.QuadPart;
    return (const uint8_t *)view;
}
#endif

static void load_model(model_t *m, const char *path)
{
#ifdef _WIN32
    m->size = 0;
    m->base = map_model_windows(path, &m->size);
#else
    int fd = open(path, O_RDONLY);
    if (fd < 0) {
        fprintf(stderr, "gguf-ai-model-runner: cannot open %s: %s\n", path, strerror(errno));
        exit(1);
    }
    struct stat st;
    if (fstat(fd, &st) != 0) die("cannot stat model file");
    m->size = (size_t)st.st_size;
    void *map = mmap(NULL, m->size, PROT_READ, MAP_PRIVATE, fd, 0);
    close(fd);
    if (map == MAP_FAILED) die("cannot map model file");
    m->base = (const uint8_t *)map;
#endif

    const uint8_t *p = m->base, *end = m->base + m->size;
    need(p, end, 4);
    if (memcmp(p, "GGUF", 4) != 0) die("not a GGUF file");
    p += 4;
    uint32_t version = rd_u32(&p, end);
    if (version < 2 || version > 3) die("unsupported GGUF version");
    m->gguf_version = version;
    uint64_t n_tensors = rd_u64(&p, end);
    uint64_t n_kv = rd_u64(&p, end);
    m->n_tensors = n_tensors;

    m->n_embd = 0;
    m->n_ff = 0;
    m->n_layers = 0;
    m->n_head = 0;
    m->n_head_kv = 0;
    m->rot_dim = 0;
    m->head_dim = 0;
    m->kv_head_dim = 0;
    m->q_dim = 0;
    m->kv_dim = 0;
    m->is_mistral = 0;
    m->model_name[0] = 0;
    m->n_ctx_train = 4096;
    m->n_ctx_orig = 4096;
    m->sliding_window = 0;
    m->rms_eps = 1e-5f;
    m->rope_freq_base = 10000.0f;
    m->attn_factor = 1.0f;
    m->rope_yarn_factor = 1.0f;
    m->rope_beta_fast = 32.0f;
    m->rope_beta_slow = 1.0f;
    m->bos_id = 1; m->eos_id = 2; m->unk_id = 0;
    m->add_bos = 1; m->add_eos = 0;
    uint32_t kv_n_ctx = 0;

    char *tokens_raw = NULL;
    uint64_t tokens_len = 0;
    uint32_t tokens_et = 0;
    uint64_t tokens_count = 0;
    char *merges_raw = NULL;
    uint64_t merges_len = 0;
    uint64_t merges_count = 0;
    uint32_t *token_types = NULL;

    for (uint64_t i = 0; i < n_kv; i++) {
        uint64_t klen = rd_u64(&p, end);
        need(p, end, (size_t)klen + 1);
        char *key = (char *)malloc(klen + 1);
        if (!key) die("out of memory");
        memcpy(key, p, klen);
        key[klen] = 0;
        p += klen;
        uint32_t t = rd_u32(&p, end);

        if (strcmp(key, "tokenizer.ggml.tokens") == 0 && t == G_ARRAY) {
            tokens_et = rd_u32(&p, end);
            tokens_count = rd_u64(&p, end);
            const uint8_t *start = p;
            for (uint64_t j = 0; j < tokens_count; j++) skip_field(&p, end, tokens_et);
            tokens_len = (size_t)(p - start);
            tokens_raw = (char *)malloc(tokens_len + 1);
            if (!tokens_raw) die("out of memory");
            memcpy(tokens_raw, start, tokens_len);
            free(key);
            continue;
        }
        if (strcmp(key, "tokenizer.ggml.token_type") == 0 && t == G_ARRAY) {
            uint32_t et = rd_u32(&p, end);
            uint64_t n = rd_u64(&p, end);
            if (et == G_INT32) {
                token_types = (uint32_t *)malloc((size_t)n * 4);
                if (!token_types) die("out of memory");
                for (uint64_t j = 0; j < n; j++) {
                    uint32_t v = rd_u32(&p, end);
                    token_types[j] = (int32_t)v;
                }
            } else {
                for (uint64_t j = 0; j < n; j++) skip_field(&p, end, et);
            }
            free(key);
            continue;
        }
        if (strcmp(key, "tokenizer.ggml.merges") == 0 && t == G_ARRAY) {
            uint32_t et = rd_u32(&p, end);
            merges_count = rd_u64(&p, end);
            const uint8_t *start = p;
            for (uint64_t j = 0; j < merges_count; j++) skip_field(&p, end, et);
            merges_len = (size_t)(p - start);
            merges_raw = (char *)malloc(merges_len + 1);
            if (!merges_raw) die("out of memory");
            memcpy(merges_raw, start, merges_len);
            free(key);
            continue;
        }

        if (t == G_STRING) {
            uint64_t n = rd_u64(&p, end);
            need(p, end, (size_t)n);
            char *val = (char *)malloc(n + 1);
            memcpy(val, p, n);
            val[n] = 0;
            if (strcmp(key, "general.architecture") == 0) {
                snprintf(m->arch, sizeof m->arch, "%s", val);
            } else if (strcmp(key, "general.name") == 0) {
                snprintf(m->model_name, sizeof m->model_name, "%s", val);
            } else if (strcmp(key, "tokenizer.ggml.model") == 0) {
                if (strcmp(val, "gpt2") != 0) die("unsupported tokenizer model");
            }
            free(val);
            p += n;
        } else if (t == G_UINT32 || t == G_INT32) {
            uint32_t v = rd_u32(&p, end);
            const char *sub = NULL;
            if (strncmp(key, "phi3.", 5) == 0) sub = key + 5;
            else if (strncmp(key, "mistral3.", 9) == 0) sub = key + 9;
            if (sub && strcmp(sub, "context_length") == 0) kv_n_ctx = v;
            else if (sub && strcmp(sub, "embedding_length") == 0) m->n_embd = v;
            else if (sub && strcmp(sub, "feed_forward_length") == 0) m->n_ff = v;
            else if (sub && strcmp(sub, "block_count") == 0) m->n_layers = v;
            else if (sub && strcmp(sub, "attention.head_count") == 0) m->n_head = v;
            else if (sub && strcmp(sub, "attention.head_count_kv") == 0) m->n_head_kv = v;
            else if (sub && strcmp(sub, "rope.dimension_count") == 0) m->rot_dim = v;
            else if (sub && strcmp(sub, "rope.scaling.original_context_length") == 0) m->n_ctx_orig = v;
            else if (sub && strcmp(sub, "attention.sliding_window") == 0) m->sliding_window = v;
            else if (sub && strcmp(sub, "attention.key_length") == 0) m->head_dim = v;
            else if (sub && strcmp(sub, "attention.value_length") == 0) m->kv_head_dim = v;
            else if (strcmp(key, "tokenizer.ggml.bos_token_id") == 0) m->bos_id = v;
            else if (strcmp(key, "tokenizer.ggml.eos_token_id") == 0) m->eos_id = v;
            else if (strcmp(key, "tokenizer.ggml.unknown_token_id") == 0) m->unk_id = v;
        } else if (t == G_FLOAT32) {
            float v = read_f32(&p, end);
            const char *sub = NULL;
            if (strncmp(key, "phi3.", 5) == 0) sub = key + 5;
            else if (strncmp(key, "mistral3.", 9) == 0) sub = key + 9;
            if (sub && strcmp(sub, "attention.layer_norm_rms_epsilon") == 0) m->rms_eps = v;
            else if (sub && strcmp(sub, "rope.freq_base") == 0) m->rope_freq_base = v;
            else if (sub && strcmp(sub, "rope.scaling.attn_factor") == 0) m->attn_factor = v;
            else if (sub && strcmp(sub, "rope.scaling.factor") == 0) m->rope_yarn_factor = v;
            else if (sub && strcmp(sub, "rope.scaling.yarn_beta_fast") == 0) m->rope_beta_fast = v;
            else if (sub && strcmp(sub, "rope.scaling.yarn_beta_slow") == 0) m->rope_beta_slow = v;
        } else if (t == G_BOOL) {
            uint8_t v;
            need(p, end, 1);
            v = *p++;
            if (strcmp(key, "tokenizer.ggml.add_bos_token") == 0) m->add_bos = v;
            else if (strcmp(key, "tokenizer.ggml.add_eos_token") == 0) m->add_eos = v;
        } else {
            skip_field(&p, end, t);
        }
        free(key);
    }
    if (kv_n_ctx) m->n_ctx_train = kv_n_ctx;

    /* Tensor info. */
    m->tensors = (tensor_t *)calloc((size_t)n_tensors, sizeof(tensor_t));
    if (!m->tensors) die("out of memory");
    uint64_t max_off = 0;
    for (uint64_t i = 0; i < n_tensors; i++) {
        tensor_t *tt = &m->tensors[i];
        uint64_t nlen = rd_u64(&p, end);
        need(p, end, (size_t)nlen);
        tt->name = (char *)malloc(nlen + 1);
        memcpy(tt->name, p, nlen);
        tt->name[nlen] = 0;
        p += nlen;
        tt->ndim = rd_u32(&p, end);
        tt->ne[0] = tt->ne[1] = tt->ne[2] = tt->ne[3] = 1;
        for (uint32_t d = 0; d < tt->ndim && d < 4; d++) tt->ne[d] = rd_u64(&p, end);
        tt->type = rd_u32(&p, end);
        tt->offset = rd_u64(&p, end);
        if (tt->offset > max_off) max_off = tt->offset;
    }
    /* Tensor data starts at the next 32-byte aligned offset. */
    size_t pos = (size_t)(p - m->base);
    m->data_off = (pos + 31) & ~(size_t)31;
    for (uint64_t i = 0; i < n_tensors; i++) {
        tensor_t *tt = &m->tensors[i];
        if (tt->offset > m->size - m->data_off) die("tensor outside model file");
        tt->data = m->base + m->data_off + tt->offset;
    }

    if (strcmp(m->arch, "phi3") == 0) {
        m->is_mistral = 0;
    } else if (strcmp(m->arch, "mistral3") == 0) {
        m->is_mistral = 1;
    } else {
        die("unsupported model architecture (need phi3 or mistral3)");
    }
    if (!m->n_embd || !m->n_layers || !m->n_head || !m->n_head_kv)
        die("model header is missing dimensions");
    if (m->is_mistral) {
        if (m->head_dim == 0) m->head_dim = m->rot_dim ? m->rot_dim : m->n_embd / m->n_head;
        if (m->kv_head_dim == 0) m->kv_head_dim = m->head_dim;
        if (m->rot_dim == 0 || m->rot_dim > 128) m->rot_dim = m->head_dim;
        m->q_dim = m->n_head * m->head_dim;
        m->kv_dim = m->n_head_kv * m->kv_head_dim;
    } else {
        if (m->rot_dim == 0 || m->rot_dim > 128) m->rot_dim = m->n_embd / m->n_head;
        if (m->n_head == 0 || m->n_embd % m->n_head != 0)
            die("head count does not divide the embedding size");
        m->head_dim = m->n_embd / m->n_head;
        m->kv_head_dim = m->head_dim;
        m->q_dim = m->n_embd;
        m->kv_dim = m->n_head_kv * m->head_dim;
    }

    if (!tokens_raw || tokens_count == 0 || tokens_et != G_STRING)
        die("model has no tokenizer vocabulary");
    if (m->n_embd % QK_K != 0)
        die("embedding size is not a multiple of 256; Q4_K/Q5_K/Q6_K cannot load");
    if (m->n_ff % QK_K != 0)
        die("feed-forward size is not a multiple of 256");

    /* Token table. */
    m->n_vocab = (uint32_t)tokens_count;
    m->tokens = (char **)calloc(tokens_count + 1, sizeof(char *));
    if (!m->tokens) die("out of memory");
    if (tokens_raw) {
        const uint8_t *tp = (const uint8_t *)tokens_raw;
        const uint8_t *tend = tp + tokens_len;
        for (uint64_t j = 0; j < tokens_count; j++) {
            if (tokens_et != G_STRING) { skip_field(&tp, tend, tokens_et); m->tokens[j] = ""; continue; }
            uint64_t len = rd_u64(&tp, tend);
            m->tokens[j] = (char *)malloc((size_t)len + 1);
            if (!m->tokens[j]) die("out of memory");
            memcpy(m->tokens[j], tp, (size_t)len);
            m->tokens[j][len] = 0;
            tp += len;
        }
        free(tokens_raw);
    }
    m->token_type = (int32_t *)calloc(tokens_count + 1, sizeof(int32_t));
    if (token_types) {
        for (uint64_t j = 0; j < tokens_count; j++) m->token_type[j] = (int32_t)token_types[j];
        free(token_types);
    }

    size_t vcap = 1;
    while (vcap < (size_t)tokens_count * 2) vcap <<= 1;
    m->vocab_slots = (int32_t *)calloc(vcap, sizeof(int32_t));
    m->vocab_mask = vcap - 1;
    for (uint32_t j = 0; j < m->n_vocab; j++) vocab_insert(m, (int)j);

    size_t mcap = 1;
    while (mcap < (size_t)merges_count * 2 + 16) mcap <<= 1;
    m->merge_keys = (char **)calloc(mcap, sizeof(char *));
    m->merge_rank = (int32_t *)calloc(mcap, sizeof(int32_t));
    m->merge_mask = mcap - 1;
    if (merges_raw) {
        const uint8_t *mp = (const uint8_t *)merges_raw;
        const uint8_t *mend = mp + merges_len;
        for (uint64_t j = 0; j < merges_count; j++) {
            uint64_t len = rd_u64(&mp, mend);
            char *s = (char *)malloc((size_t)len + 1);
            if (!s) die("out of memory");
            memcpy(s, mp, (size_t)len);
            s[len] = 0;
            mp += len;
            merge_insert(m, s, (int)j);
        }
        free(merges_raw);
    }

    /* Bind tensors. */
    m->tok_embd = find_tensor(m, "token_embd.weight");
    m->out_norm = find_tensor(m, "output_norm.weight");
    m->rope_short_t = find_tensor(m, "rope_factors_short.weight");
    m->rope_long_t = find_tensor(m, "rope_factors_long.weight");
    if (!m->tok_embd || !m->out_norm) die("model is missing embedding or norm tensors");

    /* Cache the six tensors of each transformer block once, not on every token. */
    m->layers = (layer_t *)calloc(m->n_layers, sizeof(layer_t));
    if (!m->layers) die("out of memory");
    for (uint32_t l = 0; l < m->n_layers; l++) {
        char name[64];
        layer_t *ly = &m->layers[l];
        snprintf(name, sizeof name, "blk.%u.attn_norm.weight", l);
        ly->attn_norm = find_tensor(m, name);
        snprintf(name, sizeof name, "blk.%u.attn_output.weight", l);
        ly->attn_out = find_tensor(m, name);
        snprintf(name, sizeof name, "blk.%u.attn_qkv.weight", l);
        ly->attn_qkv = find_tensor(m, name);
        if (ly->attn_qkv) {
            ly->fused_qkv = 1;
        } else {
            ly->fused_qkv = 0;
            snprintf(name, sizeof name, "blk.%u.attn_q.weight", l);
            ly->attn_q = find_tensor(m, name);
            snprintf(name, sizeof name, "blk.%u.attn_k.weight", l);
            ly->attn_k = find_tensor(m, name);
            snprintf(name, sizeof name, "blk.%u.attn_v.weight", l);
            ly->attn_v = find_tensor(m, name);
        }
        snprintf(name, sizeof name, "blk.%u.ffn_norm.weight", l);
        ly->ffn_norm = find_tensor(m, name);
        snprintf(name, sizeof name, "blk.%u.ffn_up.weight", l);
        ly->ffn_up = find_tensor(m, name);
        snprintf(name, sizeof name, "blk.%u.ffn_gate.weight", l);
        ly->ffn_gate = find_tensor(m, name);
        snprintf(name, sizeof name, "blk.%u.ffn_down.weight", l);
        ly->ffn_down = find_tensor(m, name);
        int qkv_ok = ly->fused_qkv || (ly->attn_q && ly->attn_k && ly->attn_v);
        if (!ly->attn_norm || !qkv_ok || !ly->attn_out ||
            !ly->ffn_norm || !ly->ffn_up || !ly->ffn_down) {
            fprintf(stderr, "gguf-ai-model-runner: model is missing a tensor in block %u\n", l);
            die("incomplete layer tensors");
        }
    }

    for (int i = 0; i < 128; i++) {
        m->rope_short[i] = 1.0f;
        m->rope_long[i] = 1.0f;
    }
    if (m->rope_short_t && m->rope_short_t->type == T_F32) {
        uint32_t n = (uint32_t)m->rope_short_t->ne[0];
        if (n > 128) n = 128;
        memcpy(m->rope_short, m->rope_short_t->data, (size_t)n * 4);
    }
    if (m->rope_long_t && m->rope_long_t->type == T_F32) {
        uint32_t n = (uint32_t)m->rope_long_t->ne[0];
        if (n > 128) n = 128;
        memcpy(m->rope_long, m->rope_long_t->data, (size_t)n * 4);
    }

}

/* ---- tokenizer (GPT-2 byte-level BPE) ------------------------------------ */

/* GPT-2 byte -> unicode mapping. */
static int g_byte_to_cp[256];
static int g_cp_ready = 0;

static void init_byte_map(void)
{
    if (g_cp_ready) return;
    int n = 0;
    for (int b = 0; b < 256; b++) {
        if ((b >= '!' && b <= '~') || (b >= 0xA1 && b <= 0xAC) || (b >= 0xAE && b <= 0xFF)) {
            g_byte_to_cp[b] = b;
        } else {
            g_byte_to_cp[b] = 256 + n;
            n++;
        }
    }
    g_cp_ready = 1;
}

static int cp_to_byte(int cp)
{
    if ((cp >= '!' && cp <= '~') || (cp >= 0xA1 && cp <= 0xAC) || (cp >= 0xAE && cp <= 0xFF))
        return cp;
    if (cp >= 256) {
        int n = cp - 256;
        /* Walk the unmapped byte list in order. */
        for (int b = 0; b < 256; b++) {
            if ((b >= '!' && b <= '~') || (b >= 0xA1 && b <= 0xAC) || (b >= 0xAE && b <= 0xFF)) continue;
            if (n == 0) return b;
            n--;
        }
    }
    return -1;
}

/* Append one codepoint as UTF-8. Returns bytes written. */
static int utf8_put(char *out, int cp)
{
    if (cp < 0x80) { out[0] = (char)cp; return 1; }
    if (cp < 0x800) {
        out[0] = (char)(0xC0 | (cp >> 6));
        out[1] = (char)(0x80 | (cp & 0x3F));
        return 2;
    }
    out[0] = (char)(0xE0 | (cp >> 12));
    out[1] = (char)(0x80 | ((cp >> 6) & 0x3F));
    out[2] = (char)(0x80 | (cp & 0x3F));
    return 3;
}

/* Decode one UTF-8 codepoint. */
static int utf8_get(const char *s, int *cp)
{
    const unsigned char *u = (const unsigned char *)s;
    if (u[0] < 0x80) { *cp = u[0]; return 1; }
    if ((u[0] >> 5) == 6 && u[1]) { *cp = ((u[0] & 0x1f) << 6) | (u[1] & 0x3f); return 2; }
    if ((u[0] >> 4) == 14 && u[1] && u[2]) {
        *cp = ((u[0] & 0x0f) << 12) | ((u[1] & 0x3f) << 6) | (u[2] & 0x3f);
        return 3;
    }
    if ((u[0] >> 3) == 30 && u[1] && u[2] && u[3]) {
        *cp = ((u[0] & 0x07) << 18) | ((u[1] & 0x3f) << 12) | ((u[2] & 0x3f) << 6) | (u[3] & 0x3f);
        return 4;
    }
    *cp = 0xFFFD;
    return 1;
}

static int is_letter_cp(int c)
{
    if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')) return 1;
    if (c >= 0xC0 && c != 0xD7 && c != 0xF7) return 1;
    return 0;
}

static int is_digit_cp(int c) { return c >= '0' && c <= '9'; }
static int is_space_cp(int c) { return c == ' ' || c == '\t' || c == '\n' || c == '\r'; }

/* Byte-level encode a raw UTF-8 chunk into temporary token strings, then BPE. */
static int encode_chunk(model_t *m, const char *chunk, int verbose, int *out, int max_out)
{
    init_byte_map();
    size_t clen = strlen(chunk);
    typedef struct { char bytes[16]; int len; int id; } piece_t;
    piece_t *pcs = (piece_t *)malloc((clen + 1) * sizeof(piece_t));
    if (!pcs) die("out of memory");
    size_t np = 0;
    for (size_t i = 0; i < clen; ) {
        unsigned char b = (unsigned char)chunk[i];
        int cp = g_byte_to_cp[b];
        pcs[np].len = utf8_put(pcs[np].bytes, cp);
        pcs[np].bytes[pcs[np].len] = 0;
        pcs[np].id = -1;
        np++;
        i++;
    }
    for (;;) {
        int best = -1, bi = -1;
        for (size_t i = 0; i + 1 < np; i++) {
            int r = merge_find(m, pcs[i].bytes, pcs[i + 1].bytes, (size_t)pcs[i].len, (size_t)pcs[i + 1].len);
            if (r >= 0 && (best < 0 || r < best)) { best = r; bi = (int)i; }
        }
        if (best < 0) break;
        int bl = pcs[bi].len, br = pcs[bi + 1].len;
        memcpy(pcs[bi].bytes + bl, pcs[bi + 1].bytes, (size_t)br);
        pcs[bi].len = bl + br;
        pcs[bi].bytes[bl + br] = 0;
        memmove(&pcs[bi + 1], &pcs[bi + 2], (np - (size_t)bi - 2) * sizeof(piece_t));
        np--;
    }
    int count = 0;
    for (size_t i = 0; i < np; i++) {
        int id = vocab_find(m, pcs[i].bytes);
        if (id < 0) {
            if (verbose) fprintf(stderr, "gguf-ai-model-runner: token not in vocab: %s\n", pcs[i].bytes);
            id = (int)m->unk_id;
        }
        if (count < max_out) out[count++] = id;
    }
    free(pcs);
    return count;
}

/* Split text like the GPT-4o pre-tokenizer:
 * optional space + letters, 1-3 digits, punctuation runs, whitespace runs. */
static int tokenize(model_t *m, const char *text, int *out, int max_out, int verbose)
{
    int count = 0;
    const char *p = text;
    int cp;
    int adv = utf8_get(p, &cp);
    int cat = is_letter_cp(cp) ? 1 : is_digit_cp(cp) ? 2 : is_space_cp(cp) ? 3 : 4;

    while (*p && count < max_out) {
        const char *start = p;
        int len_adv;
        int c0 = cp;
        int cat0 = cat;

        /* Ministral uses bracket special tokens ([INST], [SYSTEM_PROMPT]). */
        if (m->is_mistral) {
            static const char *sp[] = {
                "[/SYSTEM_PROMPT]", "[SYSTEM_PROMPT]", "[/INST]", "[INST]", "</s>", "<s>"
            };
            int matched = 0;
            for (int si = 0; si < 6; si++) {
                size_t sl = strlen(sp[si]);
                if (strncmp(p, sp[si], sl) == 0) {
                    int sid = vocab_find(m, sp[si]);
                    if (sid >= 0) {
                        out[count++] = sid;
                        p += sl;
                        adv = *p ? utf8_get(p, &cp) : 0;
                        cat = *p ? (is_letter_cp(cp) ? 1 : is_digit_cp(cp) ? 2 : is_space_cp(cp) ? 3 : 4) : 0;
                        matched = 1;
                        break;
                    }
                }
            }
            if (matched) continue;
        }

        if (cat0 == 3) {
            /* Whitespace run. Single space before a letter joins the word. */
            const char *q = p + adv;
            int cp2, a2 = *q ? utf8_get(q, &cp2) : 0;
            if ((c0 == ' ' || c0 == '\t') && *q && is_letter_cp(cp2)) {
                p = q;
                adv = a2;
                cp = cp2;
                cat = 1;
                goto letter_run;
            }
            if (c0 == '\r' || c0 == '\n') {
                if (*q == '\n' && c0 == '\r') { q += 1; }
                p = q;
                count += encode_chunk(m, start, verbose, out + count, max_out - count);
                adv = *p ? utf8_get(p, &cp) : 0;
                cat = *p ? (is_letter_cp(cp) ? 1 : is_digit_cp(cp) ? 2 : is_space_cp(cp) ? 3 : 4) : 0;
                continue;
            }
            while (*q) {
                int cp2, a2 = utf8_get(q, &cp2);
                if (!is_space_cp(cp2) || cp2 == '\n' || cp2 == '\r') break;
                q += a2;
            }
            len_adv = (int)(q - p);
            p = q;
            char *buf = (char *)malloc((size_t)len_adv + 1);
            memcpy(buf, start, (size_t)len_adv);
            buf[len_adv] = 0;
            count += encode_chunk(m, buf, verbose, out + count, max_out - count);
            free(buf);
            adv = *p ? utf8_get(p, &cp) : 0;
            cat = *p ? (is_letter_cp(cp) ? 1 : is_digit_cp(cp) ? 2 : is_space_cp(cp) ? 3 : 4) : 0;
            continue;
        }

        if (cat0 == 2) {
            /* 1 to 3 digits, then more digits in groups of 3. */
            int nd = 0;
            const char *q = p;
            while (*q && nd < 3) {
                int cp2, a2 = utf8_get(q, &cp2);
                if (!is_digit_cp(cp2)) break;
                q += a2;
                nd++;
            }
            len_adv = (int)(q - p);
            p = q;
            char *buf = (char *)malloc((size_t)len_adv + 1);
            memcpy(buf, start, (size_t)len_adv);
            buf[len_adv] = 0;
            count += encode_chunk(m, buf, verbose, out + count, max_out - count);
            free(buf);
            adv = *p ? utf8_get(p, &cp) : 0;
            cat = *p ? (is_letter_cp(cp) ? 1 : is_digit_cp(cp) ? 2 : is_space_cp(cp) ? 3 : 4) : 0;
            continue;
        }

        if (cat0 == 1) {
letter_run: {
            const char *q = start + (int)(p - start);
            /* p points at the first letter, or at the leading space. */
            (void)q;
            const char *q2 = p;
            while (*q2) {
                int cp2, a2 = utf8_get(q2, &cp2);
                if (!is_letter_cp(cp2)) break;
                q2 += a2;
            }
            len_adv = (int)(q2 - start);
            p = q2;
            char *buf = (char *)malloc((size_t)len_adv + 1);
            memcpy(buf, start, (size_t)len_adv);
            buf[len_adv] = 0;
            count += encode_chunk(m, buf, verbose, out + count, max_out - count);
            free(buf);
            adv = *p ? utf8_get(p, &cp) : 0;
            cat = *p ? (is_letter_cp(cp) ? 1 : is_digit_cp(cp) ? 2 : is_space_cp(cp) ? 3 : 4) : 0;
            continue;
        }
        }

        /* Punctuation / other: run of non-letter, non-digit, non-space. */
        {
            const char *q = p + adv;
            while (*q) {
                int cp2, a2 = utf8_get(q, &cp2);
                if (is_letter_cp(cp2) || is_digit_cp(cp2) || is_space_cp(cp2)) break;
                q += a2;
            }
            len_adv = (int)(q - p);
            p = q;
            char *buf = (char *)malloc((size_t)len_adv + 1);
            memcpy(buf, start, (size_t)len_adv);
            buf[len_adv] = 0;
            count += encode_chunk(m, buf, verbose, out + count, max_out - count);
            free(buf);
            adv = *p ? utf8_get(p, &cp) : 0;
            cat = *p ? (is_letter_cp(cp) ? 1 : is_digit_cp(cp) ? 2 : is_space_cp(cp) ? 3 : 4) : 0;
            continue;
        }
    }
    return count;
}

static void print_token_piece(const char *tok, FILE *f)
{
    init_byte_map();
    for (size_t i = 0; tok[i]; ) {
        int cp, adv = utf8_get(tok + i, &cp);
        int b = cp_to_byte(cp);
        if (b >= 0) fputc(b, f);
        else fwrite(tok + i, 1, (size_t)adv, f);
        i += (size_t)adv;
    }
}

/* ---- inference ----------------------------------------------------------- */

typedef struct {
    model_t *m;
    int n_ctx;
    uint32_t head_dim, kv_dim, q_dim;
    float *kv;        /* [n_layers][2][n_ctx][kv_dim] */
    float *x, *xb, *xn, *q, *att, *gate, *gate_raw, *out, *probs;
    /* Reused scratch buffers: no malloc on the per-token hot path. */
    float *qkv_buf, *scores, *gu_buf;
    /* RoPE cos/sin table: computed once, reused for every token and layer. */
    float *rope_cos, *rope_sin;
    int rope_half, rope_cap;
} state_t;

static void rmsnorm(float *o, const float *x, const float *w, uint32_t n, float eps)
{
    float ss = 0.0f;
    for (uint32_t i = 0; i < n; i++) ss += x[i] * x[i];
    float scale = 1.0f / sqrtf(ss / (float)n + eps);
    for (uint32_t i = 0; i < n; i++) o[i] = x[i] * scale * w[i];
}

static void matvec_tensor(const tensor_t *t, const float *x, float *out, int n_out)
{
    matvec_par(t, x, out, n_out);
}

/* Fast RoPE: uses the precomputed cos/sin table from state_t. */
static void rope(state_t *st, float *v, int n_heads, int pos)
{
    model_t *m = st->m;
    uint32_t hd = st->head_dim;
    int half = st->rope_half;
    if (half <= 0 || pos < 0 || pos >= st->rope_cap) return;
    const float *cs = st->rope_cos + (size_t)pos * (size_t)half;
    const float *sn = st->rope_sin + (size_t)pos * (size_t)half;
    for (int h = 0; h < n_heads; h++) {
        float *vh = v + (uint32_t)h * hd;
        for (int i = 0; i < half; i++) {
            float c = cs[i], s = sn[i];
            float x0 = vh[i], x1 = vh[i + half];
            vh[i] = x0 * c - x1 * s;
            vh[i + half] = x0 * s + x1 * c;
        }
    }
    (void)m;
}

static void layer_forward(state_t *st, int l, int pos)
{
    model_t *m = st->m;
    uint32_t E = m->n_embd, HD = st->head_dim, KV = st->kv_dim, QD = st->q_dim;
    const layer_t *ly = &m->layers[l];
    tensor_t *an = ly->attn_norm, *ao = ly->attn_out;
    tensor_t *fn = ly->ffn_norm, *up = ly->ffn_up, *down = ly->ffn_down;

    /* Attention block. */
    rmsnorm(st->xn, st->x, (const float *)an->data, E, m->rms_eps);
    float *qkv_out = st->qkv_buf;
    float *cur_q, *cur_k, *cur_v;
    if (ly->fused_qkv) {
        int qkv_dim = (int)(E + 2 * KV);
        matvec_tensor(ly->attn_qkv, st->xn, qkv_out, qkv_dim);
        cur_q = qkv_out;
        cur_k = qkv_out + E;
        cur_v = qkv_out + E + KV;
    } else {
        cur_q = qkv_out;
        cur_k = qkv_out + QD;
        cur_v = qkv_out + QD + KV;
        matvec_tensor(ly->attn_q, st->xn, cur_q, (int)QD);
        matvec_tensor(ly->attn_k, st->xn, cur_k, (int)KV);
        matvec_tensor(ly->attn_v, st->xn, cur_v, (int)KV);
    }
    rope(st, cur_q, (int)m->n_head, pos);
    rope(st, cur_k, (int)m->n_head_kv, pos);

    float *kc = st->kv + ((size_t)l * 2) * (size_t)st->n_ctx * KV;
    float *vc = kc + (size_t)st->n_ctx * KV;
    memcpy(kc + (size_t)pos * KV, cur_k, (size_t)KV * 4);
    memcpy(vc + (size_t)pos * KV, cur_v, (size_t)KV * 4);

    int gqa = (int)(m->n_head / m->n_head_kv);
    float scale = 1.0f / sqrtf((float)HD);
    float *scores = st->scores;

    for (int h = 0; h < (int)m->n_head; h++) {
        int kvh = h / gqa;
        const float *qh = cur_q + (uint32_t)h * HD;
        const float *kh = kc + (size_t)kvh * HD;
        const float *vh = vc + (size_t)kvh * HD;
        float maxs = -1e30f;
        for (int t = 0; t <= pos; t++) {
            const float *kt = kh + (size_t)t * KV;
            float s = 0.0f;
            for (uint32_t d = 0; d < HD; d++) s += qh[d] * kt[d];
            s *= scale;
            scores[t] = s;
            if (s > maxs) maxs = s;
        }
        float sum = 0.0f;
        for (int t = 0; t <= pos; t++) {
            scores[t] = expf(scores[t] - maxs);
            sum += scores[t];
        }
        float *oh = st->att + (uint32_t)h * HD;
        memset(oh, 0, (size_t)HD * sizeof(float));
        for (int t = 0; t <= pos; t++) {
            float w = scores[t] / sum;
            const float *vt = vh + (size_t)t * KV;
            for (uint32_t d = 0; d < HD; d++) oh[d] += w * vt[d];
        }
    }

    matvec_tensor(ao, st->att, st->out, (int)E);
    for (uint32_t i = 0; i < E; i++) st->x[i] += st->out[i];

    /* Feed-forward block. Phi-4 fuses gate and up into ffn_up; Ministral
     * has separate ffn_gate and ffn_up tensors. */
    rmsnorm(st->xn, st->x, (const float *)fn->data, E, m->rms_eps);
    float *gu = st->gu_buf;
    if (ly->ffn_gate) {
        matvec_tensor(up, st->xn, st->gate_raw, (int)m->n_ff);
        matvec_tensor(ly->ffn_gate, st->xn, gu, (int)m->n_ff);
        for (uint32_t i = 0; i < m->n_ff; i++) {
            float g = gu[i];
            float u = st->gate_raw[i];
            st->gate[i] = (g / (1.0f + expf(-g))) * u;
        }
    } else {
        matvec_tensor(up, st->xn, gu, (int)(2 * m->n_ff));
        for (uint32_t i = 0; i < m->n_ff; i++) {
            float g = gu[i];
            float u = gu[i + m->n_ff];
            st->gate[i] = (g / (1.0f + expf(-g))) * u;
        }
    }
    matvec_tensor(down, st->gate, st->out, (int)E);
    for (uint32_t i = 0; i < E; i++) st->x[i] += st->out[i];
}

static int forward_token(state_t *st, int token, int pos, int want_logits, float *logits)
{
    model_t *m = st->m;
    uint32_t E = m->n_embd;

    /* Token embedding (row = token). */
    if (token < 0 || (uint32_t)token >= m->tok_embd->ne[1]) token = 0;
    if (m->tok_embd->ne[0] != E) die("embedding width does not match model");
    {
        size_t rb = row_bytes(m->tok_embd);
        const uint8_t *rowp = m->tok_embd->data + (uint64_t)token * rb;
        if (m->tok_embd->type == T_F32) {
            memcpy(st->x, rowp, (size_t)E * 4);
        } else {
            size_t blocks = E / QK_K;
            size_t blk_size = rb / blocks;
            for (size_t b = 0; b < blocks; b++) {
                const uint8_t *bp = rowp + b * blk_size;
                if (m->tok_embd->type == T_Q4_K) dequant_q4_k(bp, st->x + b * QK_K);
                else if (m->tok_embd->type == T_Q5_K) dequant_q5_k(bp, st->x + b * QK_K);
                else dequant_q6_k(bp, st->x + b * QK_K);
            }
        }
    }

    for (uint32_t l = 0; l < m->n_layers; l++)
        layer_forward(st, (int)l, pos);

    if (!want_logits) return 0;
    rmsnorm(st->xn, st->x, (const float *)m->out_norm->data, E, m->rms_eps);
    matvec_par(m->tok_embd, st->xn, logits, (int)m->n_vocab);
    return 0;
}

/* ---- sampling ------------------------------------------------------------ */

static uint32_t g_rng = 0x12345678u;
static float rnd(void)
{
    g_rng ^= g_rng << 13;
    g_rng ^= g_rng >> 17;
    g_rng ^= g_rng << 5;
    return (float)(g_rng & 0xffffff) / 16777216.0f;
}

/* Special tokens in the Phi-4 vocabulary (padding, reserved, unused) must
 * not be sampled as text. Allow normal, byte and EOS tokens only. */
static int token_is_selectable(model_t *m, int id)
{
    if (id == (int)m->eos_id) return 1;
    if (id < 0 || (uint32_t)id >= m->n_vocab) return 0;
    int32_t t = m->token_type ? m->token_type[id] : 0;
    if (t == 2 || t == 3 || t == 4 || t == 5) return 0;
    const char *s = m->tokens[id] ? m->tokens[id] : "";
    if (s[0] == '[' && s[0] != 0) {
        size_t n = strlen(s);
        if (n > 2 && s[n - 1] == ']') return 0;   /* [PAD...], [UNK], etc. */
    }
    if (s[0] == '<' && s[1] == '|') return 0;
    return 1;
}

static int cmp_desc(const void *pa, const void *pb)
{
    float a = *(const float *)pa, b = *(const float *)pb;
    return a < b ? 1 : (a > b ? -1 : 0);
}

static int sample_token(model_t *m, float *logits, float temp, float top_p, const int *recent, int n_recent)
{
    int n = (int)m->n_vocab;
    if (temp <= 0.0f) {
        int best = -1;
        for (int i = 0; i < n; i++) {
            if (!token_is_selectable(m, i)) continue;
            if (best < 0 || logits[i] > logits[best]) best = i;
        }
        return best >= 0 ? best : 0;
    }
    for (int i = 0; i < n; i++)
        if (!token_is_selectable(m, i)) logits[i] = -1e30f;
    /* Repeat penalty on recent tokens. */
    for (int r = 0; r < n_recent; r++) {
        int id = recent[r];
        if (id >= 0 && id < n && logits[id] > 0.0f) logits[id] /= 1.1f;
    }
    for (int i = 0; i < n; i++) logits[i] /= temp;
    /* Softmax. */
    float maxv = logits[0];
    for (int i = 1; i < n; i++) if (logits[i] > maxv) maxv = logits[i];
    double sum = 0.0;
    for (int i = 0; i < n; i++) { logits[i] = expf(logits[i] - maxv); sum += logits[i]; }
    for (int i = 0; i < n; i++) logits[i] = (float)(logits[i] / sum);

    /* Top-p token cut. Sort once (qsort) instead of an O(n^2) scan: this
     * keeps sampling fast on the 131k and 200k vocabularies. */
    if (top_p < 1.0f) {
        float *sorted = (float *)malloc((size_t)n * sizeof(float));
        if (!sorted) die("out of memory");
        memcpy(sorted, logits, (size_t)n * sizeof(float));
        qsort(sorted, (size_t)n, sizeof(float), cmp_desc);
        float cum = 0.0f;
        float thresh = 0.0f;
        for (int i = 0; i < n; i++) {
            cum += sorted[i];
            if (cum >= top_p) { thresh = sorted[i]; break; }
        }
        free(sorted);
        for (int i = 0; i < n; i++) if (logits[i] < thresh) logits[i] = 0.0f;
        sum = 0.0;
        for (int i = 0; i < n; i++) sum += logits[i];
        if (sum <= 0.0) return 0;
        for (int i = 0; i < n; i++) logits[i] = (float)(logits[i] / sum);
    }

    float r = rnd();
    float acc = 0.0f;
    for (int i = 0; i < n; i++) {
        acc += logits[i];
        if (acc >= r) return i;
    }
    return n - 1;
}

/* ---- generation ---------------------------------------------------------- */

typedef struct {
    float temp;
    float top_p;
    int n_predict;
    int n_ctx;
    int seed;
} gen_opts;

static int is_eos(model_t *m, int id)
{
    if ((uint32_t)id == m->eos_id) return 1;
    const char *s = m->tokens[id] ? m->tokens[id] : "";
    if (strcmp(s, "<|end|>") == 0 || strcmp(s, "<|endoftext|>") == 0 ||
        strcmp(s, "<|return|>") == 0) return 1;
    return 0;
}

/* Build the Phi-4 chat prompt and run one reply. Returns 0 on success. */
static int run_prompt(state_t *st, const char *system, const char *user, gen_opts *g, int chat, int verbose)
{
    model_t *m = st->m;
    size_t cap = strlen(system) + strlen(user) + 128;
    char *prompt = (char *)malloc(cap);
    if (!prompt) die("out of memory");
    if (chat) {
        if (m->is_mistral) {
            snprintf(prompt, cap, "[SYSTEM_PROMPT]%s[/SYSTEM_PROMPT][INST]%s[/INST]",
                     system && *system ? system : "You are a helpful AI assistant.", user);
        } else {
            snprintf(prompt, cap, "<|system|>\n%s<|end|>\n<|user|>\n%s<|end|>\n<|assistant|>\n",
                     system && *system ? system : "You are a helpful AI assistant.", user);
        }
    } else {
        snprintf(prompt, cap, "%s", user);
    }

    int *ids = (int *)malloc((size_t)(st->n_ctx + 16) * sizeof(int));
    if (!ids) die("out of memory");
    int n = tokenize(m, prompt, ids, st->n_ctx - 1, verbose);
    free(prompt);
    if (n > 0 && m->is_mistral && m->add_bos && ids[0] != (int)m->bos_id) {
        memmove(ids + 1, ids, (size_t)n * sizeof(int));
        ids[0] = (int)m->bos_id;
        n++;
    }
    if (n == 0) {
        fprintf(stderr, "gguf-ai-model-runner: empty prompt\n");
        free(ids);
        return -1;
    }
    if (n >= st->n_ctx) {
        fprintf(stderr, "gguf-ai-model-runner: prompt is too long for context %d\n", st->n_ctx);
        free(ids);
        return -1;
    }
    if (verbose) {
        fprintf(stderr, "gguf-ai-model-runner: prompt tokens = %d\n", n);
    }

    float *logits = (float *)malloc((size_t)m->n_vocab * sizeof(float));
    if (!logits) die("out of memory");

    struct timespec t0, t1;
    clock_gettime(CLOCK_MONOTONIC, &t0);
    int pos = 0;
    for (int i = 0; i < n; i++) {
        forward_token(st, ids[i], pos, 0, NULL);
        pos++;
    }
    clock_gettime(CLOCK_MONOTONIC, &t1);
    double pre = (t1.tv_sec - t0.tv_sec) + (t1.tv_nsec - t0.tv_nsec) / 1e9;
    if (verbose) fprintf(stderr, "gguf-ai-model-runner: prompt done in %.2fs\n", pre);

    int recent[64];
    int n_recent = 0;
    int generated = 0;
    int stop = 0;
    int ctx = st->n_ctx;
    int max_gen = g->n_predict > 0 ? g->n_predict : 128;

    int last = ids[n - 1];
    clock_gettime(CLOCK_MONOTONIC, &t0);
    while (generated < max_gen && !stop) {
        if (pos >= ctx) break;
        forward_token(st, last, pos, 1, logits);
        int next = sample_token(m, logits, g->temp, g->top_p, recent, n_recent);
        if (is_eos(m, next)) break;
        recent[n_recent++ % 64] = next;
        if (n_recent > 64) n_recent = 64;

        const char *tok = m->tokens[next] ? m->tokens[next] : "";
        /* Stop at turn markers. */
        if (strcmp(tok, "<|user|>") == 0 || strcmp(tok, "<|system|>") == 0 ||
            strcmp(tok, "<|assistant|>") == 0 || strcmp(tok, "[INST]") == 0 ||
            strcmp(tok, "[/INST]") == 0) break;
        print_token_piece(tok, stdout);
        fflush(stdout);
        generated++;
        last = next;
        pos++;
    }
    clock_gettime(CLOCK_MONOTONIC, &t1);
    double gen = (t1.tv_sec - t0.tv_sec) + (t1.tv_nsec - t0.tv_nsec) / 1e9;
    if (verbose) {
        fprintf(stderr, "\ngguf-ai-model-runner: %d tokens in %.2fs (%.2f tok/s)\n",
                generated, gen, gen > 0 ? generated / gen : 0.0);
    }
    free(logits);
    free(ids);
    return 0;
}

/* Build the RoPE cos/sin table once. This removes powf/cosf/sinf from every
 * token, head and layer, so both models run faster. */
static void build_rope_table(state_t *st)
{
    model_t *m = st->m;
    int half = (int)m->rot_dim / 2;
    if (half <= 0) { st->rope_half = 0; return; }
    int cap = st->n_ctx;
    if (cap > 32768) cap = 32768;
    st->rope_half = half;
    st->rope_cap = cap;
    st->rope_cos = (float *)calloc((size_t)cap * (size_t)half, sizeof(float));
    st->rope_sin = (float *)calloc((size_t)cap * (size_t)half, sizeof(float));
    if (!st->rope_cos || !st->rope_sin) die("out of memory for RoPE table");

    for (int pos = 0; pos < cap; pos++) {
        const float *src = ((uint32_t)pos < m->n_ctx_orig) ? m->rope_short : m->rope_long;
        float *cs = st->rope_cos + (size_t)pos * (size_t)half;
        float *sn = st->rope_sin + (size_t)pos * (size_t)half;
        for (int i = 0; i < half; i++) {
            float inv = 1.0f / powf(m->rope_freq_base, 2.0f * (float)i / (float)m->rot_dim);
            if (m->is_mistral) {
                if ((uint32_t)pos >= m->n_ctx_orig && m->rope_yarn_factor > 1.0f)
                    inv /= m->rope_yarn_factor;
            } else {
                float f = src[i];
                if (f == 0.0f) f = 1.0f;
                inv *= f;
            }
            float theta = (float)pos * inv;
            cs[i] = cosf(theta) * m->attn_factor;
            sn[i] = sinf(theta) * m->attn_factor;
        }
    }
}

static void init_state(state_t *st, model_t *m, int n_ctx)
{
    memset(st, 0, sizeof *st);
    st->m = m;
    st->n_ctx = n_ctx;
    st->head_dim = m->head_dim;
    st->kv_dim = m->kv_dim;
    st->q_dim = m->q_dim;
    st->kv = (float *)calloc((size_t)m->n_layers * 2 * (size_t)n_ctx * st->kv_dim, sizeof(float));
    st->x = (float *)calloc(m->n_embd, sizeof(float));
    st->xn = (float *)calloc(m->n_embd, sizeof(float));
    st->q = (float *)calloc(st->q_dim, sizeof(float));
    st->att = (float *)calloc(st->q_dim, sizeof(float));
    st->gate = (float *)calloc(m->n_ff, sizeof(float));
    st->gate_raw = (float *)calloc(m->n_ff, sizeof(float));
    st->out = (float *)calloc(m->n_embd, sizeof(float));
    st->qkv_buf = (float *)calloc((size_t)st->q_dim + 2 * st->kv_dim, sizeof(float));
    st->scores = (float *)calloc((size_t)n_ctx, sizeof(float));
    st->gu_buf = (float *)calloc((size_t)2 * m->n_ff, sizeof(float));
    if (!st->kv || !st->x || !st->xn || !st->q || !st->att || !st->gate || !st->gate_raw ||
        !st->out || !st->qkv_buf || !st->scores || !st->gu_buf)
        die("out of memory for inference state");
    build_rope_table(st);
}

static void print_info(model_t *m)
{
    printf(".gguf ai model runner (gguf-ai-model-runner)\n");
    printf("  Model:       %s\n", m->model_name[0] ? m->model_name : "(unnamed GGUF model)");
    printf("  File:        GGUF v%u, %zu bytes\n", m->gguf_version, m->size);
    printf("  Architecture: %s\n", m->arch);
    printf("  Layers:      %u\n", m->n_layers);
    printf("  Embedding:   %u\n", m->n_embd);
    printf("  Feed-forward:%u\n", m->n_ff);
    printf("  Heads:       %u (KV heads %u, rotary dim %u, head dim %u)\n", m->n_head, m->n_head_kv, m->rot_dim, m->head_dim);
    printf("  Context:     %u train, %u original\n", m->n_ctx_train, m->n_ctx_orig);
    printf("  RoPE:        base %.0f, attn factor %.5f\n", m->rope_freq_base, m->attn_factor);
    printf("  Vocabulary:  %u tokens (tokenizer: gpt2 BPE)\n", m->n_vocab);
    printf("  Tensors:     %llu\n", (unsigned long long)m->n_tensors);
    printf("  BOS/EOS id:  %u / %u\n", m->bos_id, m->eos_id);
    printf("  Status:      ready for offline CPU inference (threads: %d)\n", g_threads);
}

/* ---- CLI ----------------------------------------------------------------- */

static void usage(const char *argv0)
{
    printf(".gguf ai model runner\n"
           "Runs Phi-4-mini-instruct (phi3) and Ministral-3-3B-Instruct (mistral3) GGUF files.\n"
           "Usage: %s [model.gguf] [options]\n\n"
           "Options:\n"
           "  --info, info         Show model details and exit\n"
           "  -p, --prompt TEXT    Prompt text (chat template by default)\n"
           "  --raw                Do not apply the chat template\n"
           "  --system TEXT        System prompt for chat\n"
           "  -n, --tokens N       Number of tokens to generate (default 128)\n"
           "  -c, --ctx N          Context size to allocate (default 1024)\n"
           "  -t, --temp F         Temperature, 0 = greedy (default 0.7)\n"
           "  --top-p F            Top-p (default 0.9)\n"
           "  --seed N             Random seed (default 42)\n"
           "  --threads N          CPU threads (default: all cores)\n"
           "  -i, --interactive    Chat loop on stdin\n"
           "  -h, --help           Show this help\n\n"
           "Default models:\n  %s\n  %s\n", argv0, DEFAULT_MODEL, DEFAULT_MINISTRAL);
}

int main(int argc, char **argv)
{
    const char *model_path = NULL;
    const char *prompt = NULL;
    const char *system_prompt = "You are a helpful AI assistant.";
    int info = 0, interactive = 0, raw = 0;
    gen_opts g;
    g.temp = 0.7f;
    g.top_p = 0.9f;
    g.n_predict = 128;
    g.n_ctx = 1024;
    g.seed = 42;

    for (int i = 1; i < argc; i++) {
        const char *a = argv[i];
        if (strcmp(a, "--info") == 0 || strcmp(a, "info") == 0) info = 1;
        else if (strcmp(a, "-p") == 0 || strcmp(a, "--prompt") == 0) {
            if (i + 1 >= argc) die("-p needs text");
            prompt = argv[++i];
        } else if (strcmp(a, "--raw") == 0) raw = 1;
        else if (strcmp(a, "--system") == 0) {
            if (i + 1 >= argc) die("--system needs text");
            system_prompt = argv[++i];
        } else if (strcmp(a, "-n") == 0 || strcmp(a, "--tokens") == 0) {
            if (i + 1 >= argc) die("-n needs a number");
            g.n_predict = atoi(argv[++i]);
        } else if (strcmp(a, "-c") == 0 || strcmp(a, "--ctx") == 0) {
            if (i + 1 >= argc) die("-c needs a number");
            g.n_ctx = atoi(argv[++i]);
        } else if (strcmp(a, "-t") == 0 || strcmp(a, "--temp") == 0) {
            if (i + 1 >= argc) die("-t needs a number");
            g.temp = (float)atof(argv[++i]);
        } else if (strcmp(a, "--top-p") == 0) {
            if (i + 1 >= argc) die("--top-p needs a number");
            g.top_p = (float)atof(argv[++i]);
        } else if (strcmp(a, "--seed") == 0) {
            if (i + 1 >= argc) die("--seed needs a number");
            g.seed = atoi(argv[++i]);
        } else if (strcmp(a, "-j") == 0 || strcmp(a, "--threads") == 0) {
            if (i + 1 >= argc) die("--threads needs a number");
            g_threads = atoi(argv[++i]);
            if (g_threads < 1) g_threads = 1;
            if (g_threads > 64) g_threads = 64;
        } else if (strcmp(a, "-i") == 0 || strcmp(a, "--interactive") == 0) interactive = 1;
        else if (strcmp(a, "-h") == 0 || strcmp(a, "--help") == 0) { usage(argv[0]); return 0; }
        else if (a[0] == '-') {
            fprintf(stderr, "gguf-ai-model-runner: unknown option %s\n", a);
            usage(argv[0]);
            return 2;
        } else if (!model_path) {
            model_path = a;
        } else {
            fprintf(stderr, "gguf-ai-model-runner: extra argument %s\n", a);
            return 2;
        }
    }
    if (!model_path) {
        if (access(DEFAULT_MODEL, R_OK) == 0) model_path = DEFAULT_MODEL;
        else if (access(LOCAL_MODEL, R_OK) == 0) model_path = LOCAL_MODEL;
        else if (access(DEFAULT_MINISTRAL, R_OK) == 0) model_path = DEFAULT_MINISTRAL;
        else model_path = LOCAL_MINISTRAL;
    }
    if (g_threads <= 0) {
#ifdef _WIN32
        SYSTEM_INFO si;
        GetSystemInfo(&si);
        g_threads = si.dwNumberOfProcessors > 0 ? (int)si.dwNumberOfProcessors : 1;
#else
        long nc = sysconf(_SC_NPROCESSORS_ONLN);
        g_threads = nc > 0 ? (int)nc : 1;
#endif
        if (g_threads > 64) g_threads = 64;
    }
    if (g.n_ctx < 16) g.n_ctx = 16;
    int max_ctx = 131072;
    if (g.n_ctx > max_ctx) g.n_ctx = max_ctx;
    g_rng = (uint32_t)g.seed ? (uint32_t)g.seed : 1u;

    model_t model;
    memset(&model, 0, sizeof model);
    load_model(&model, model_path);

    if (info) {
        print_info(&model);
        pool_shutdown();
        return 0;
    }

    state_t st;
    init_state(&st, &model, g.n_ctx);

    if (interactive) {
        char line[4096];
        printf(".gguf ai model runner chat with %s. Type 'exit' to quit.\n",
               model.model_name[0] ? model.model_name : model.arch);
        while (1) {
            printf("\nPrime Operator> ");
            fflush(stdout);
            if (!fgets(line, sizeof line, stdin)) break;
            size_t len = strlen(line);
            while (len && (line[len - 1] == '\n' || line[len - 1] == '\r')) line[--len] = 0;
            if (len == 0) continue;
            if (strcmp(line, "exit") == 0 || strcmp(line, "quit") == 0) break;
            printf("Model> ");
            fflush(stdout);
            run_prompt(&st, system_prompt, line, &g, !raw, 0);
            printf("\n");
        }
        pool_shutdown();
        return 0;
    }

    if (prompt) {
        int rc = run_prompt(&st, system_prompt, prompt, &g, !raw, 1);
        printf("\n");
        pool_shutdown();
        return rc == 0 ? 0 : 1;
    }

    /* No prompt: print model details and keep the CLI friendly. */
    print_info(&model);
    printf("Run a prompt: gguf-ai-model-runner %s -p \"Hello\" -n 64\n", model_path);
    pool_shutdown();
    return 0;
}
