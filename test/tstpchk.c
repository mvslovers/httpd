/* TSTPCHK.C
** Tests for httppchk() -- which decoded request paths are in plain form --
** and httpexem() (src/httppchk.c).  Free of httpd.h: DUAL, host and MVS.
*/
#include <stdio.h>
#include "httppchk.h"
#include <mbtcheck.h>

static void
want(const char *path, int plain)
{
    char    msg[120];

    snprintf(msg, sizeof(msg), "\"%s\" -> %d", path, plain);
    CHECK_EQ(httppchk(path), plain, msg);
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
        want(plain[n], 1);
    }
    for (n = 0; n < sizeof(other) / sizeof(other[0]); n++) {
        want(other[n], 0);
    }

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
