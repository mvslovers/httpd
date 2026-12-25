/* TSTPCHK.C
** Tests for httppchk() -- which decoded request paths are in plain form --
** and httpexem() (src/httppchk.c).  Free of httpd.h: DUAL, host and MVS.
*/
#include <stdio.h>
#include "httppchk.h"
#include <mbtcheck.h>

static void
want(const char *path, const char *pgmroute, int plain)
{
    char    msg[120];

    snprintf(msg, sizeof(msg), "\"%s\" (module route %s) -> %d",
             path, pgmroute ? pgmroute : "none", plain);
    CHECK_EQ(httppchk(path, pgmroute), plain, msg);
}

int
main(void)
{
    static const char *plain[] = {
        "/", "/index.html", "/a/b/c.txt", "/dir/", "/.dsrv", "/.dm",
        "/a/.hidden", "/..a", "/a..b", "/x.", "/a/...", "/a/.../b",
        "/zosmf/restfiles/ds/SYS1.MACLIB(ABEND)"
    };
    static const char *other[] = {
        "", "private/s.txt", "https://host/s.txt",
        "//", "//private/s.txt", "/private//s.txt", "/private/s.txt//",
        "/.", "/./private/s.txt", "/private/./s.txt", "/x/.", "/x/./",
        "/..", "/../s.txt", "/a/../s.txt", "/x/..", "/x/../"
    };
    static const char *own[] = {
        "/login.html", "/login.css", "/login.js", "/login.lua", "/login.",
        "/favicon.ico", "/favicon.png"
    };
    static const char *notown[] = {
        "", "/", "/login", "/favicon", "/Login.css", "login.css",
        "/a/login.css", "/a/favicon.ico", "/login.css/",
        "/login.x/s.txt", "/login.x/", "/login./../s.txt",
        "/favicon.x/s.txt", "/favicon./s.txt"
    };
    unsigned    n;

    printf("=== HTTPD plain request path tests ===\n");

    for (n = 0; n < sizeof(plain) / sizeof(plain[0]); n++) {
        want(plain[n], NULL, 1);
    }
    for (n = 0; n < sizeof(other) / sizeof(other[0]); n++) {
        want(other[n], NULL, 0);
    }

    /* a module route given as a path takes its own */
    want("/zosmf/restfiles/fs//u/x", "/zosmf/*", 1);
    want("/zosmf/restfiles/fs//u/x", "/zosmf/restfiles/*", 1);
    want("/app/./x/../y", "/app/*", 1);

    /* an extension route does not */
    want("//x.lua", "*.lua", 0);
    want("/a/./x.rexx", "*.rexx", 0);
    want("x.lua", "*.lua", 0);
    want("/a/x.lua", "*.lua", 1);
    want("/a//x", "*hello", 0);

    /* the login page's own files */
    for (n = 0; n < sizeof(own) / sizeof(own[0]); n++) {
        CHECK_EQ(httpexem(own[n]), 1, own[n]);
    }
    for (n = 0; n < sizeof(notown) / sizeof(notown[0]); n++) {
        CHECK_EQ(httpexem(notown[n]), 0, notown[n]);
    }
    CHECK_EQ(httpexem(NULL), 0, "no path");

    return mbt_test_summary("TSTPCHK");
}
