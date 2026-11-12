#include <cstdint>
#include <cstddef>
#include "rkllm.h"
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <vector>
#include <chrono>

static int current_run;
static bool first_token_seen;
static double first_token_ms;
static int current_run_seen=-1;
static std::chrono::steady_clock::time_point inference_start;
static std::vector<int> gen_ids;   /* TOKEN CAPTURE: exact ids, for the reference bar */
static int callback(RKLLMResult *result, void *, LLMCallState state) {
    if (result && result->logits.logits && result->logits.num_tokens > 0) {
        std::printf("\n{\"run\":%d,\"state\":%d,\"vocab\":%d,\"ntok\":%d,\"logits\":[",
                    current_run, (int)state, result->logits.vocab_size, result->logits.num_tokens);
        int n = result->logits.vocab_size * result->logits.num_tokens;
        for (int i=0;i<n;i++) std::printf("%s%.6f", i?",":"", result->logits.logits[i]);
        std::printf("]}\n"); std::fflush(stdout);
    }
    if (state == RKLLM_RUN_NORMAL) {
        if (current_run_seen != current_run) { gen_ids.clear(); current_run_seen = current_run; }  /* per-run reset */
        gen_ids.push_back(result->token_id);   /* TOKEN CAPTURE */
        if (!first_token_seen) {
            first_token_ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - inference_start).count();
            first_token_seen = true;
        }
        if (result->text) std::fputs(result->text, stdout);
    }
    if (state == RKLLM_RUN_FINISH) {
        auto &p = result->perf;
        std::printf("\n{\"mode\":\"stock_rkllm_1.3.1\",\"run\":%d,", current_run);
        if (result->logits.logits && result->logits.num_tokens > 0) {
            std::printf("\"vocab\":%d,\"ntok\":%d,\"logits\":[", result->logits.vocab_size, result->logits.num_tokens);
            int n = result->logits.vocab_size * result->logits.num_tokens;
            for (int i=0;i<n;i++) std::printf("%s%.6f", i?",":"", result->logits.logits[i]);
            std::printf("],");
        }
        std::printf("\"gen_ids\":[");
        for (size_t i=0;i<gen_ids.size();i++) std::printf("%s%d", i?",":"", gen_ids[i]);
        std::printf("],\"prefill_tokens\":%d,"
                    "\"prefill_ms\":%.3f,\"prefill_tps\":%.3f,\"decode_steps\":%d,"
                    "\"decode_ms\":%.3f,\"decode_tps\":%.3f,\"first_token_ms\":%.3f,\"memory_mb\":%.1f}\n",
                    p.prefill_tokens, p.prefill_time_ms,
                    p.prefill_time_ms > 0 ? p.prefill_tokens * 1000.0 / p.prefill_time_ms : 0.0,
                    p.generate_tokens, p.generate_time_ms,
                    p.generate_tokens * 1000.0 / p.generate_time_ms, first_token_ms, p.memory_usage_mb);
    }
    if (state == RKLLM_RUN_ERROR) std::fprintf(stderr, "RKLLM_RUN_ERROR\n");
    return 0;
}

int main(int argc, char **argv) {
    if (argc < 4) {
        std::fprintf(stderr, "Usage: %s model.rkllm token_file new_tokens [runs]\n", argv[0]);
        return 2;
    }
    std::ifstream f(argv[2]);
    std::vector<int32_t> ids;
    int32_t id;
    while (f >> id) ids.push_back(id);
    if (ids.empty()) return 2;
    LLMHandle handle = nullptr;
    RKLLMParam param = rkllm_createDefaultParam();
    param.model_path = argv[1];
    param.max_context_len = 512;
    param.max_new_tokens = 1;
    param.top_k = 1;
    param.top_p = 0.95f;
    param.temperature = 0.8f;
    param.repeat_penalty = 1.1f;
    param.frequency_penalty = 0.0f;
    param.presence_penalty = 0.0f;
    param.ignore_eos_token = false;
    param.skip_special_token = true;
    param.extend_param.enabled_cpus_num = 4;
    param.extend_param.enabled_cpus_mask = 0xf0;
    param.extend_param.embed_flash = 1;
    param.extend_param.n_batch = 1;
    RKLLMCallback callbacks{};
    callbacks.result_callback = callback;
    auto start = std::chrono::steady_clock::now();
    int rc = rkllm_init(&handle, &param, &callbacks);
    if (rc != 0) { std::fprintf(stderr, "rkllm_init returned %d\n", rc); return 1; }
    std::printf("init_ms=%.3f\n", std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - start).count());
    rc = rkllm_set_chat_template(handle, "", "", "");
    if (rc != 0) { rkllm_destroy(handle); return 1; }
    RKLLMInput input{};
    input.input_type = RKLLM_INPUT_TOKEN;
    input.token_input.input_ids = ids.data();
    input.token_input.n_tokens = ids.size();
    input.role = nullptr;
    RKLLMInferParam infer{};
    infer.mode = RKLLM_INFER_GET_LOGITS;
    infer.keep_history = 0;
    int runs = argc > 4 ? std::atoi(argv[4]) : 3;
    for (current_run = 1; current_run <= runs; current_run++) {
        rc = rkllm_clear_kv_cache(handle, 0, nullptr, nullptr);
        if (rc != 0) break;
        first_token_seen = false;
        inference_start = std::chrono::steady_clock::now();
        rc = rkllm_run(handle, &input, &infer, nullptr);
        if (rc != 0) break;
    }
    rkllm_destroy(handle);
    return rc == 0 ? 0 : 1;
}
