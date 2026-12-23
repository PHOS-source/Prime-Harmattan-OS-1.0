/* Prime OS - libprime-apps: stored data for the built-in apps.
 * Web history, Mail, Contacts, Messaging and Weather keep their data in
 * small text files under <root> (default /var/lib/prime/apps). The files
 * work offline and use one record per line with tab separated fields.
 */
#ifndef PRIME_APPS_H
#define PRIME_APPS_H

#include <stddef.h>

#define PRIME_APPS_ROOT "/var/lib/prime/apps"
#define PRIME_APPS_FIELD 1024

/* ---- Contacts ---- */

/* Add or update a contact. Returns 0 on success. */
int prime_contacts_add(const char *root, const char *name, const char *phone);
int prime_contacts_remove(const char *root, const char *name);
int prime_contacts_count(const char *root);
/* JSON: {"ok":true,"contacts":[{"name":"...","phone":"..."}]} */
int prime_contacts_json(const char *root, const char *query, char *out, size_t cap);

/* ---- Messaging ---- */

/* Append one message to a thread. mine = 1 for an outgoing message. */
int prime_messages_send(const char *root, const char *thread, int mine, const char *text);
/* JSON: {"ok":true,"threads":[{"id":"...","name":"...","last":"...","count":N}]} */
int prime_threads_json(const char *root, char *out, size_t cap);
/* JSON: {"ok":true,"thread":"...","messages":[{"me":true,"text":"...","time":"..."}]} */
int prime_messages_json(const char *root, const char *thread, char *out, size_t cap);

/* ---- Mail ---- */

/* Store a new message in the inbox and return its id. Returns 0 on success. */
int prime_mail_send(const char *root, const char *to, const char *subject,
                    const char *body, char *id_out, size_t id_cap);
int prime_mail_mark(const char *root, const char *id, int read);
int prime_mail_unread(const char *root);
/* JSON: {"ok":true,"unread":N,"mail":[{"id":"...","from":"...","subject":"...","time":"...","read":true,"body":"..."}]} */
int prime_mail_json(const char *root, const char *query, char *out, size_t cap);

/* ---- Weather (offline cache) ---- */

/* Save the weather cache as one JSON object without newlines. */
int prime_weather_set(const char *root, const char *json);
/* Returns 0 and fills out with the cached JSON, or -1 when there is no cache. */
int prime_weather_json(const char *root, char *out, size_t cap);

/* ---- Web ---- */

int prime_web_history_add(const char *root, const char *url, const char *title, int ok);
/* JSON: {"ok":true,"history":[{"url":"...","title":"...","time":"...","ok":true}]} */
int prime_web_history_json(const char *root, char *out, size_t cap);

/* ---- Notes ---- */

/* Save a note. An empty id creates a new note and returns its id in id_out.
 * Returns 0 on success. */
int prime_notes_save(const char *root, const char *id, const char *title,
                     const char *body, char *id_out, size_t id_cap);
int prime_notes_delete(const char *root, const char *id);
/* JSON: {"ok":true,"notes":[{"id":"...","title":"...","body":"...","time":"..."}]} */
int prime_notes_json(const char *root, const char *query, char *out, size_t cap);

/* ---- Saved map places ---- */

int prime_maps_place_save(const char *root, const char *name, double lat, double lon);
int prime_maps_place_remove(const char *root, const char *name);
/* JSON: {"ok":true,"places":[{"name":"...","lat":5.6,"lon":-0.18}]} */
int prime_maps_places_json(const char *root, char *out, size_t cap);

#endif /* PRIME_APPS_H */
