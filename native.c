#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/wait.h>
#include <time.h>

typedef struct {
	const uint8_t *data;
	int64_t len;
} GsSlice;

int32_t lnd_today_month_day(int32_t *month, int32_t *day) {
	time_t ts = time(NULL);
	struct tm t;
	if (!localtime_r(&ts, &t)) {
		return 0;
	}
	*month = (int32_t)(t.tm_mon + 1);
	*day = (int32_t)t.tm_mday;
	return 1;
}

int64_t lnd_unix_now(void) {
	return (int64_t)time(NULL);
}

static char *dup_slice(GsSlice s) {
	char *p = malloc((size_t)s.len + 1);
	if (!p) {
		return NULL;
	}
	memcpy(p, s.data, (size_t)s.len);
	p[s.len] = '\0';
	return p;
}

int32_t lnd_curl_to_file(GsSlice url, GsSlice path) {
	char *u = dup_slice(url);
	char *p = dup_slice(path);
	if (!u || !p) {
		free(u);
		free(p);
		return 0;
	}

	size_t n = strlen(u) + strlen(p) + 96;
	char *cmd = malloc(n);
	if (!cmd) {
		free(u);
		free(p);
		return 0;
	}

	/* Put -o before the URL. Quote both paths for the shell. */
	snprintf(cmd, n, "curl -fsSL --max-time 60 -o '%s' '%s'", p, u);
	int rc = system(cmd);
	free(cmd);
	free(u);
	free(p);

	if (rc == -1) {
		return 0;
	}
	if (!WIFEXITED(rc)) {
		return 0;
	}
	return WEXITSTATUS(rc) == 0 ? 1 : 0;
}
