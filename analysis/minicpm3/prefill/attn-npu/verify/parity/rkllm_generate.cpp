// Parity continuation generator for the local RKLLM W8A8 baseline (task-29 continuation).
// Based on the recorded stock runner (qwen3-bench/rkllm_bench.cpp) with the SAME sampling
// recipe used by the benchmark: greedy top_k=1, temperature=0, ignore_eos=true, context 512,
// 4 CPUs (mask 0xf0). Prints one JSON line and writes <out_json> with the generated token
// ids (RKLLMResult.token_id per callback) plus <out_json>.txt with the decoded text, so the
// competitor-parity NLL can be computed from ids and benchmark.md can quote text.
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <string>
#include <vector>

#include "rkllm.h"

static std::vector<int32_t> g_ids;
static std::string g_text;
static int g_rc = 0;

static int callback(RKLLMResult *result, void *, LLMCallState state) {
    if (state == RKLLM_RUN_NORMAL) {
        if (result->token_id >= 0) g_ids.push_back(result->token_id);
        if (result->text) g_text += result->text;
    } else if (state == RKLLM_RUN_FINISH) {
        // Do not append result->token_id here: some runtimes repeat the last generated token in the
        // FINISH callback, which produced 129 ids for new_tokens=128 on the r1_wikitext run.
        if (result->text) g_text += result->text;
    } else if (state == RKLLM_RUN_ERROR) {
        g_rc = 1;
        std::fprintf(stderr, "RKLLM_RUN_ERROR\n");
    }
    return 0;
}

int main(int argc, char **argv) {
    if (argc < 5) {
        std::fprintf(stderr, "Usage: %s model.rkllm token_file new_tokens out_json\n", argv[0]);
        return 2;
    }
    std::ifstream f(argv[2]);
    std::vector<int32_t> ids;
    int32_t id;
    while (f >> id) ids.push_back(id);
    if (ids.empty()) { std::fprintf(stderr, "empty token file\n"); return 2; }
    const int new_tokens = std::atoi(argv[3]);
    if (new_tokens < 1) { std::fprintf(stderr, "bad new_tokens\n"); return 2; }
    LLMHandle handle = nullptr;
    RKLLMParam param = rkllm_createDefaultParam();
    param.model_path = argv[1];
    param.max_context_len = 512;
    param.max_new_tokens = new_tokens;
    param.top_k = 1;
    param.top_p = 1.0f;
    param.temperature = 0.0f;
    param.repeat_penalty = 1.0f;
    param.frequency_penalty = 0.0f;
    param.presence_penalty = 0.0f;
    param.ignore_eos_token = true;
    param.skip_special_token = true;
    param.extend_param.enabled_cpus_num = 4;
    param.extend_param.enabled_cpus_mask = 0xf0;
    param.extend_param.embed_flash = 1;
    param.extend_param.n_batch = 1;
    RKLLMCallback callbacks{};
    callbacks.result_callback = callback;
    int rc = rkllm_init(&handle, &param, &callbacks);
    if (rc != 0) { std::fprintf(stderr, "rkllm_init returned %d\n", rc); return 1; }
    rc = rkllm_set_chat_template(handle, "", "", "");
    if (rc != 0) { rkllm_destroy(handle); return 1; }
    RKLLMInput input{};
    input.input_type = RKLLM_INPUT_TOKEN;
    input.token_input.input_ids = ids.data();
    input.token_input.n_tokens = ids.size();
    input.role = nullptr;
    RKLLMInferParam infer{};
    infer.mode = RKLLM_INFER_GENERATE;
    infer.keep_history = 0;
    g_ids.clear(); g_text.clear(); g_rc = 0;
    rc = rkllm_run(handle, &input, &infer, nullptr);
    rkllm_destroy(handle);
    if (rc != 0 || g_rc != 0) { std::fprintf(stderr, "rkllm_run rc=%d\n", rc); return 1; }
    const std::string out = argv[4];
    const std::string txt = out + ".txt";
    std::ofstream tf(txt, std::ios::binary); tf.write(g_text.data(), (std::streamsize)g_text.size()); tf.close();
    std::ofstream jf(out);
    jf << "{\"mode\":\"parity_rkllm\",\"model\":\"" << argv[1] << "\",\"tokens_file\":\"" << argv[2]
       << "\",\"prompt_tokens\":" << ids.size() << ",\"new_tokens\":" << new_tokens
       << ",\"n_ids\":" << g_ids.size() << ",\"ids\":[";
    for (size_t i = 0; i < g_ids.size(); i++) jf << (i ? "," : "") << g_ids[i];
    jf << "],\"text_file\":\"" << txt << "\"}\n";
    jf.close();
    std::printf("{\"mode\":\"parity_rkllm\",\"n_ids\":%zu,\"out\":\"%s\",\"text\":\"%s\"}\n",
                g_ids.size(), out.c_str(), txt.c_str());
    if ((int)g_ids.size() != new_tokens)
        std::fprintf(stderr, "WARNING: collected %zu ids, expected %d\n", g_ids.size(), new_tokens);
    return 0;
}
