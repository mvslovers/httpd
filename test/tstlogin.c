/* TSTLOGIN.C
** Tests for the form login in httpcred(): which page the user gets after the
** login.  On a module route the files of the login page need a login like any
** other path, so their requests come here too and must not replace the page
** the user asked for (issue #568).
**
** The real src/httpcred.c is included below with httpd.h replaced by the few
** declarations it needs; a cookie jar of one cookie stands in for the browser.
** Host only (mvs = false in mbt.toml).
*/
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdarg.h>
#include <ctype.h>
#include <mbtcheck.h>

/* ---- what httpd.h would declare ---------------------------------------- */

#define HTTPD_H                         /* the real header stays out */

typedef unsigned char UCHAR;

enum cstate { CSTATE_GET, CSTATE_POST, CSTATE_DONE };

typedef struct { unsigned addr; char userid[9]; } CREDID;
typedef struct { unsigned char value[8]; } CREDTOK;
typedef struct cred {
    CREDID          id;
    CREDTOK         token;
    void            *acee;
} CRED;

#define CRED_SESS_NONE      (-1)
#define CRED_SESS_REFUSED   (-2)

typedef struct httpd {
    int             sec_open;
    int             cfg_session_maxage;
    char            cfg_realm[65];
    void            *credarr;
    void            *credkey;
} HTTPD;

typedef struct httpc {
    enum cstate     state;
    unsigned        addr;
    HTTPD           *httpd;
    CRED            *cred;
} HTTPC;

#define wtof(...)           ((void)0)

UCHAR *httpesc(UCHAR *out, size_t size, const UCHAR *in);
int httpsrdr(const UCHAR *uri);

#define http_html_escape(out, size, in)  httpesc((out), (size), (in))
#define http_safe_redirect(uri)          httpsrdr(uri)

/* ---- the server functions httpcred.c calls ----------------------------- */

static const char   *req_method;
static const char   *req_path;
static const char   *req_uri;
static char         jar[512];           /* the browser's Sec-Uri cookie */
static char         out[32768];         /* the response of one request */
static size_t       outlen;
static int          status;

static char *
http_get_env(HTTPC *c, const char *name)
{
    (void)c;
    if (strcmp(name, "REQUEST_METHOD") == 0) return (char *)req_method;
    if (strcmp(name, "REQUEST_PATH") == 0) return (char *)req_path;
    if (strcmp(name, "REQUEST_URI") == 0) return (char *)req_uri;
    if (strcmp(name, "HTTP_Cookie-Sec-Uri") == 0) return jar[0] ? jar : NULL;
    if (strcmp(name, "POST_userid") == 0) return (char *)"USER1";
    if (strcmp(name, "POST_password") == 0) return (char *)"SECRET";
    return NULL;
}

static int
http_printf(HTTPC *c, const char *fmt, ...)
{
    va_list     args;

    (void)c;
    va_start(args, fmt);
    outlen += vsnprintf(out + outlen, sizeof(out) - outlen, fmt, args);
    va_end(args);
    if (outlen >= sizeof(out)) outlen = sizeof(out) - 1;
    return 0;
}

static int http_resp(HTTPC *c, int code) { (void)c; status = code; return 0; }

static int
http_cmpn(const char *a, const char *b, size_t n)
{
    while (n && *a && tolower((UCHAR)*a) == tolower((UCHAR)*b)) {
        a++;
        b++;
        n--;
    }
    return n ? tolower((UCHAR)*a) - tolower((UCHAR)*b) : 0;
}

static int
http_cmp(const char *a, const char *b)
{
    return http_cmpn(a, b, strlen(a) + 1);
}

static int http_stcuser(const char *user) { (void)user; return 0; }

/* the encoding is not what is under test: both directions copy */
static char *
copy(const void *in, size_t len, size_t *outsize)
{
    char    *buf = calloc(1, len + 1);

    if (buf) {
        memcpy(buf, in, len);
        *outsize = len;
    }
    return buf;
}

#define base64_encode(in, len, outsize)  copy((in), (len), (outsize))
#define base64_decode(in, len, outsize)  copy((in), (len), (outsize))

static CRED     the_cred = { { 0, "USER1" }, { "TOKEN" }, NULL };

static CRED *
cred_login(unsigned addr, const char *user, const char *pass, unsigned maxage)
{
    (void)addr;
    (void)user;
    (void)pass;
    (void)maxage;
    return &the_cred;
}

static CRED *
cred_session(void *arr, void *key, CRED *cred, int *why)
{
    (void)arr;
    (void)key;
    (void)why;
    return cred;
}

static void credid_dec(CREDID *in, CREDID *dec) { *dec = *in; }
static int  credtok_logout(CREDTOK *token)      { (void)token; return 0; }

/* ---- the code under test ----------------------------------------------- */

#include "../src/httpcred.c"

/* ---- tests ------------------------------------------------------------- */

static HTTPD    httpd;
static HTTPC    httpc;

/* take the Sec-Uri cookie of the response into the jar, as a browser does */
static void
keep_cookie(void)
{
    static const char   set[] = "Set-Cookie: Sec-Uri=";
    const char          *p = strstr(out, set);
    size_t              len;

    if (!p) return;
    p += sizeof(set) - 1;
    len = strcspn(p, ";\r");
    if (len >= sizeof(jar)) len = sizeof(jar) - 1;
    memcpy(jar, p, len);
    jar[len] = 0;
    if (strcmp(jar, "deleted") == 0) jar[0] = 0;
}

static void
request(const char *method, const char *path, const char *uri)
{
    memset(&httpc, 0, sizeof(httpc));
    httpc.httpd = &httpd;
    req_method  = method;
    req_path    = path;
    req_uri     = uri;
    status      = 0;
    outlen      = 0;
    out[0]      = 0;
    httpcred(&httpc);
    keep_cookie();
}

/* a request without a login: what auth_gate() hands to httpcred() */
static void
get(const char *path, const char *uri)
{
    char    msg[120];

    request("GET", path, uri);
    snprintf(msg, sizeof(msg), "GET %s -> 302 to the login page", uri);
    CHECK(status == 302 && strstr(out, "Location: /login\r\n"), msg);
}

/* log in; the user is sent to target */
static void
login_ends_at(const char *target)
{
    char    line[300];
    char    msg[120];

    request("POST", "/login", "/login");
    snprintf(line, sizeof(line), "Location: %s\r\n", target);
    snprintf(msg, sizeof(msg), "the login ends at %s", target);
    CHECK_EQ(status, 303, msg);
    CHECK(strstr(out, line) != NULL, msg);
}

int
main(void)
{
    static const char *own[][2] = {     /* path, URI */
        { "/favicon.ico", "/favicon.ico" },
        { "/favicon.ico", "/favicon.ico?v=2" },
        { "/favicon.png", "/favicon.png" },
        { "/login.css",   "/login.css" },
        { "/login.js",    "/login.js" }
    };
    static const char *page[] = {
        "/app/other", "/app/favicon.ico", "/favicon", "/favicon.d/s"
    };
    unsigned    n;

    printf("=== HTTPD form login target tests ===\n");

    /* the login page loads its picture while the user has not logged in yet */
    get("/app/page", "/app/page");
    CHECK(strcmp(jar, "/app/page") == 0, "the page asked for is remembered");

    for (n = 0; n < sizeof(own) / sizeof(own[0]); n++) {
        get(own[n][0], own[n][1]);
        CHECK(strstr(out, "Set-Cookie: Sec-Uri") == NULL, own[n][1]);
        CHECK(strcmp(jar, "/app/page") == 0, own[n][1]);
    }
    login_ends_at("/app/page");

    /* any other path replaces the target */
    for (n = 0; n < sizeof(page) / sizeof(page[0]); n++) {
        jar[0] = 0;
        get("/app/page", "/app/page");
        get(page[n], page[n]);
        CHECK(strcmp(jar, page[n]) == 0, page[n]);
    }

    /* nothing but the picture was asked for: there is no target */
    jar[0] = 0;
    get("/favicon.ico", "/favicon.ico");
    login_ends_at("/");

    return mbt_test_summary("TSTLOGIN");
}
