/* TSTFRTE.C
** Tests for http_find_route() (src/httpfcgi.c) -- which route a request path
** resolves to.  AUTH= and RES= hang on the route that is found, so a path
** that resolves to another route, or to none, is served under another policy.
**
** The host tests stand in for this function with the reduced matcher of
** routepat.h.  Here the server's own function runs against a table built with
** http_add_route(), so wildcard patterns go through __patmat() of the linked
** libc370.
**
** Reached through httpd.h, so this is an MVS-target test (mbt test --mvs).
** HTTPFCGI and HTTPACGI resolve from the [internal] autocall archive, so only
** the test root is listed in mbt.toml.
**
** HTTP_PRIVATE selects the real entries (called directly) instead of the
** httpx-vector macros.
*/
#define HTTP_PRIVATE
#include "httpd.h"
#include <mbtcheck.h>

static const char *const pattern[] = {
    "/zosmf/info",              /* exact, in front of the catch-all */
    "/zosmf/*",
    "/a/*/end",
    "/b/*.srv",
    "/c/?x",
    "*.lua",
    "/zosmf/late",              /* never reached: /zosmf/ * is first */
};

#define NROUTE  (sizeof(pattern) / sizeof(pattern[0]))

/* path must resolve to the route of pattern want, or to none for NULL */
static void
resolves(HTTPD *httpd, const char *path, const char *want)
{
    HTTPROUTE   *route = http_find_route(httpd, path);
    const char  *got   = route ? route->path : NULL;
    int         ok;

    if (want) ok = got && strcmp(got, want) == 0;
    else      ok = got == NULL;

    printf("  %-20s -> %s\n", path, got ? got : "(none)");
    CHECK(ok, path);
}

int main(void)
{
    HTTPD       httpd;
    unsigned    n;

    memset(&httpd, 0, sizeof(httpd));
    __grtget()->grtapp1 = &httpd;

    printf("=== HTTPD http_find_route tests ===\n");

    resolves(&httpd, "/zosmf/info", NULL);      /* empty table */

    for (n = 0; n < NROUTE; n++) {
        CHECK(http_add_route(&httpd, "TSTPGM", pattern[n], 0) != NULL,
              "the route is added");
    }

    /* the first match wins */
    resolves(&httpd, "/zosmf/info", "/zosmf/info");
    resolves(&httpd, "/zosmf/infos", "/zosmf/*");
    resolves(&httpd, "/zosmf/late", "/zosmf/*");

    /* '*' at the end: any rest, also an empty one */
    resolves(&httpd, "/zosmf/restfiles/ds", "/zosmf/*");
    resolves(&httpd, "/zosmf/", "/zosmf/*");
    resolves(&httpd, "/zosmf", NULL);
    resolves(&httpd, "/zosmfx", NULL);

    /* '*' in the middle, also across a slash */
    resolves(&httpd, "/a/1/end", "/a/*/end");
    resolves(&httpd, "/a/1/2/end", "/a/*/end");
    resolves(&httpd, "/a/end/1/end", "/a/*/end");
    resolves(&httpd, "/a/1/en", NULL);
    resolves(&httpd, "/a/1/endx", NULL);
    resolves(&httpd, "/b/x.srv", "/b/*.srv");
    resolves(&httpd, "/b/x.srw", NULL);

    /* '?' is exactly one character */
    resolves(&httpd, "/c/1x", "/c/?x");
    resolves(&httpd, "/c/x", NULL);
    resolves(&httpd, "/c/12x", NULL);
    resolves(&httpd, "/c/1y", NULL);

    /* '*' in front */
    resolves(&httpd, "/dir/page.lua", "*.lua");
    resolves(&httpd, "/dir/page.luax", NULL);

    CHECK(http_find_route(&httpd, NULL) == NULL, "no path, no route");
    CHECK(http_find_route(NULL, "/zosmf/info") == NULL, "no server, no route");

    return mbt_test_summary("TSTFRTE");
}
