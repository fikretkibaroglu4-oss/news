#!/usr/bin/env python3
"""patch.py LLAMA_CPP_DIR: adds one weight type to llama.cpp for measuring only: ternary weights, five to a byte, one scale for 128 (1.75 bits each instead of 2.25 of Q2_0). Same numbers, a fifth less memory.
Written from the public Q2_0 and TQ1_0 code of llama.cpp (MIT). Model makers ship a format of this size (PTQ1_0) for their own build; this one is ours, so that the real total can be measured without it."""
import sys, pathlib; R = pathlib.Path(sys.argv[1])
def sub(f, a, b, every=False):
    p = R / f; s = p.read_text(); assert a in s, (f, a); p.write_text(s.replace(a, b) if every else s.replace(a, b, 1))
sub("ggml/include/ggml.h", "GGML_TYPE_COUNT   = 44,", "GGML_TYPE_T5_128  = 44,\n        GGML_TYPE_COUNT   = 45,")
sub("ggml/src/ggml-common.h", "#define QK2_0 64", "typedef struct { ggml_half d; uint8_t qs[26]; } block_t5; // 128 ternary weights: weight i is digit i/26 of byte i%26\n#define QK2_0 64")
sub("ggml/src/ggml-quants.h", "GGML_API void dequantize_row_q2_0(", "GGML_API void dequantize_row_t5(const block_t5 * GGML_RESTRICT x, float * GGML_RESTRICT y, int64_t k);\nGGML_API void dequantize_row_q2_0(")
sub("ggml/src/ggml-quants.c", "void dequantize_row_q2_0(", """void dequantize_row_t5(const block_t5 * GGML_RESTRICT x, float * GGML_RESTRICT y, int64_t k) {
    static const uint8_t p3[5] = {1, 3, 9, 27, 81};
    for (int64_t i = 0; i < k / 128; i++) {
        const float d = GGML_FP16_TO_FP32(x[i].d);
        for (int j = 0; j < 128; ++j) { const uint8_t q = x[i].qs[j % 26] * p3[j / 26]; y[i*128 + j] = ((int)(((uint16_t) q * 3) >> 8) - 1) * d; }
    }
}

void dequantize_row_q2_0(""")
sub("ggml/src/ggml-quants.c", "        case GGML_TYPE_Q2_0:\n            {", "        case GGML_TYPE_T5_128:\n            {\n                VALIDATE_ROW_DATA_D_F16_IMPL(block_t5, data, nb);\n            } break;\n        case GGML_TYPE_Q2_0:\n            {")
sub("ggml/src/ggml.c", "    [GGML_TYPE_Q2_0] = {", "    [GGML_TYPE_T5_128] = { .type_name = \"t5_128\", .blck_size = 128, .type_size = sizeof(block_t5), .is_quantized = true, .to_float = (ggml_to_float_t) dequantize_row_t5, },\n    [GGML_TYPE_Q2_0] = {")
sub("ggml/src/ggml-cpu/ggml-cpu.c", "    [GGML_TYPE_Q2_0] = {", "    [GGML_TYPE_T5_128] = { .vec_dot = ggml_vec_dot_t5_q8_0, .vec_dot_type = GGML_TYPE_Q8_0, .nrows = 1, },\n    [GGML_TYPE_Q2_0] = {")
sub("ggml/src/ggml-cpu/quants.h", "void ggml_vec_dot_q2_0_q8_0(", "void ggml_vec_dot_t5_q8_0(int n, float * GGML_RESTRICT s, size_t bs, const void * GGML_RESTRICT vx, size_t bx, const void * GGML_RESTRICT vy, size_t by, int nrc);\nvoid ggml_vec_dot_q2_0_q8_0(")
sub("ggml/src/ggml-cpu/ops.cpp", "        case GGML_TYPE_Q2_0:", "        case GGML_TYPE_T5_128:\n        case GGML_TYPE_Q2_0:", True)
p = R / "ggml/src/ggml-cpu/arch/x86/quants.c"; p.write_text(p.read_text() + r'''
// five ternary digits per byte, 128 weights per scale, against four blocks of q8_0
void ggml_vec_dot_t5_q8_0(int n, float * GGML_RESTRICT s, size_t bs, const void * GGML_RESTRICT vx, size_t bx, const void * GGML_RESTRICT vy, size_t by, int nrc) {
    UNUSED(bs); UNUSED(bx); UNUSED(by); UNUSED(nrc);
    const block_t5 * GGML_RESTRICT x = vx; const block_q8_0 * GGML_RESTRICT y = vy; const int nb = n / 128; float sum = 0;
#if defined(__AVX2__)
    const __m256i one = _mm256_set1_epi8(1), three = _mm256_set1_epi8(3), zero = _mm256_setzero_si256(), w1 = _mm256_set1_epi16(1); __m256 acc[4] = {_mm256_setzero_ps(), _mm256_setzero_ps(), _mm256_setzero_ps(), _mm256_setzero_ps()};
    uint8_t buf[16 * 128 + 64];                                                                           // unpacked in batches: reading back at once what was just written stalls the processor
    for (int i0 = 0; i0 < nb; i0 += 16) { const int i1 = i0 + 16 < nb ? i0 + 16 : nb;
    for (int i = i0; i < i1; i++) { uint8_t * u = buf + 128 * (i - i0);
        __m256i q = _mm256_castsi128_si256(_mm_loadu_si128((const __m128i *) x[i].qs)); q = _mm256_inserti128_si256(q, _mm_srli_si128(_mm_loadu_si128((const __m128i *) (x[i].qs + 10)), 6), 1);
        for (int k = 0; k < 5; k++) {
            __m256i h = _mm256_subs_epu8(q, one); h = _mm256_avg_epu8(h, _mm256_avg_epu8(h, zero));             // top two bits of 3q: the digit
            _mm256_storeu_si256((__m256i *) (u + 26 * k), _mm256_and_si256(_mm256_srli_epi16(h, 6), three));
            q = _mm256_add_epi8(q, _mm256_add_epi8(q, q));
        }
    }
    for (int i = i0; i < i1; i++) { const uint8_t * u = buf + 128 * (i - i0);
        const float d = GGML_CPU_FP16_TO_FP32(x[i].d);
        for (int b = 0; b < 4; b++) {
            const __m256i v = _mm256_loadu_si256((const __m256i *) y[4*i + b].qs), a = _mm256_loadu_si256((const __m256i *) (u + 32 * b));
#if defined(__AVX512VNNI__) && defined(__AVX512VL__)
            const __m256i p = _mm256_sub_epi32(_mm256_dpbusd_epi32(zero, a, v), _mm256_dpbusd_epi32(zero, one, v));
#else
            const __m256i p = _mm256_madd_epi16(_mm256_sub_epi16(_mm256_maddubs_epi16(a, v), _mm256_maddubs_epi16(one, v)), w1);
#endif
            acc[b] = _mm256_fmadd_ps(_mm256_set1_ps(d * GGML_CPU_FP16_TO_FP32(y[4*i + b].d)), _mm256_cvtepi32_ps(p), acc[b]);
        }
    } }
    sum = hsum_float_8(_mm256_add_ps(_mm256_add_ps(acc[0], acc[1]), _mm256_add_ps(acc[2], acc[3])));
#else
    static const uint8_t p3[5] = {1, 3, 9, 27, 81};
    for (int i = 0; i < nb; i++) for (int b = 0; b < 4; b++) { int t = 0; for (int j = 0; j < 32; j++) { const int w = 32*b + j; const uint8_t q = x[i].qs[w % 26] * p3[w / 26]; t += ((int)(((uint16_t) q * 3) >> 8) - 1) * y[4*i + b].qs[j]; } sum += t * GGML_CPU_FP16_TO_FP32(x[i].d) * GGML_CPU_FP16_TO_FP32(y[4*i + b].d); }
#endif
    *s = sum;
}
''')
