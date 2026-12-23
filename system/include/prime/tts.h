/* Prime OS - libprime-tts: offline voices for the Prime-1 model.
 * Voices live in /usr/share/prime/voices/<id>/ with a voice.conf file and
 * the model files. No network is used when a voice is selected.
 */
#ifndef PRIME_TTS_H
#define PRIME_TTS_H

#include <stddef.h>

#define PRIME_VOICE_DIR "/usr/share/prime/voices"

struct prime_voice {
    char id[48];
    char name[64];
    char lang[16];
    char gender[16];
    char engine[24];
    char model[256];
    char dir[256];
    unsigned long long model_bytes;
    int ready; /* 1 when the model file is on disk */
};

/* Find an installed voice by language ("en" or "tw"). gender may be NULL.
 * Returns 0 when found, -1 when no voice matches. */
int prime_voice_find(const char *dir, const char *lang, const char *gender,
                     struct prime_voice *out);

/* JSON: {"ok":true,"voices":[{"id":"...","name":"...","lang":"...","gender":"...","model":"...","bytes":N,"ready":true}]} */
int prime_voice_list_json(const char *dir, char *out, size_t cap);

#endif /* PRIME_TTS_H */
