#include "../Vendor/PrayerASR/c-api.h"
static inline const SherpaOnnxOnlineRecognizer *PrayerRecognizer(const char *encoder, const char *decoder, const char *joiner, const char *tokens) {
    SherpaOnnxOnlineRecognizerConfig config = {0};
    config.feat_config.sample_rate = 16000;
    config.feat_config.feature_dim = 80;
    config.model_config.transducer.encoder = encoder;
    config.model_config.transducer.decoder = decoder;
    config.model_config.transducer.joiner = joiner;
    config.model_config.tokens = tokens;
    config.model_config.num_threads = 2;
    config.model_config.provider = "cpu";
    config.decoding_method = "greedy_search";
    return SherpaOnnxCreateOnlineRecognizer(&config);
}
