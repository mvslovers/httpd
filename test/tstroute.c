/* TSTROUTE.C
** Tests for the request dispatch in httppc(): which requests reach a module,
** a static file or the login handler, and which are answered 400 or 401.
**
** The real src/httppc.c is included below with httpd.h replaced by the few
** declarations it needs.  Host only (mvs = false in mbt.toml).
*/
#include <stdio.h>
#include <string.h>
#include <stdarg.h>
#include <ctype.h>
#include <mbtcheck.h>

/* ---- what httpd.h would declare ---------------------------------------- */

#define HTTPD_H                         /* the real header stays out */

typedef unsigned char UCHAR;
typedef struct acee { int unused; } ACEE;

enum cstate {
    CSTATE_IN, CSTATE_PARSE, CSTATE_GET, CSTATE_HEAD, CSTATE_PUT,
    CSTATE_POST, CSTATE_DELETE, CSTATE_DONE, CSTATE_REPORT, CSTATE_RESET
};

#define HTTP_AUTH_NONE      0
#define HTTP_AUTH_FORM      1
#define HTTP_AUTH_BASIC     2
#define HTTP_AUTH_TOKEN     3

typedef struct httproute {
    const char      *path;              /* a name, "prefix*" or "*suffix" */
    const char      *pgm;               /* module name, NULL for LOC= */
    unsigned char   auth;
    const char      *resclass;
    const char      *resname;
    int             resattr;
} HTTPROUTE;

typedef struct httpd {
    char            docroot[128];
    int             cfg_res_noprof;
    const char      *cfg_realm;
} HTTPD;

typedef struct httpcred {
    struct { unsigned addr; } id;
    ACEE            *acee;
} HTTPCRED;

typedef struct httpc {
    enum cstate     state;
    int             keepalive;
    unsigned        addr;
    HTTPD           *httpd;
    HTTPCRED        *cred;
} HTTPC;

#define TM_REQ      0
#define TM_PARSE    1
#define TM_CRED     2
#define TM_ROUTE    3
#define HTTP_TRACING(c)     0
#define httptrc_mark(c, m)  ((void)0)
#define http_dbgf(...)      ((void)0)
#define wtof(...)           ((void)0)

/* ---- the server functions httppc() calls ------------------------------- */

static const char   *request_path;
static HTTPROUTE    routes[4];
static int          nroutes;
static int          status;             /* 400, 401, ...; 0 = none */
static int          module_started;
static int          file_served;
static int          login_handled;

static int  http_is_busy(HTTPC *c)      { (void)c; return 0; }
static int  http_set_busy(HTTPC *c)     { (void)c; return 0; }
static int  http_reset_busy(HTTPC *c)   { (void)c; return 0; }
static void http_in(HTTPC *c)           { (void)c; }
static void http_parse(HTTPC *c)        { (void)c; }
static void http_resolve_credential(HTTPC *c) { (void)c; }
static void http_done(HTTPC *c)         { (void)c; }
static void http_report(HTTPC *c)       { (void)c; }
static void http_reset(HTTPC *c)        { (void)c; }

static char *
http_get_env(HTTPC *c, const char *name)
{
    (void)c;
    return strcmp(name, "REQUEST_PATH") == 0 ? (char *)request_path : NULL;
}

static int
http_set_env(HTTPC *c, const char *name, const char *value)
{
    (void)c;
    (void)name;
    (void)value;
    return 0;
}

/* first match wins, as httpfcgi() does */
static HTTPROUTE *
http_find_route(HTTPD *unused, const char *path)
{
    int n;

    (void)unused;
    for (n = 0; n < nroutes; n++) {
        const char  *pat = routes[n].path;
        size_t      len  = strlen(pat);
        size_t      plen = strlen(path);

        if (pat[0] == '*') {
            if (plen >= len - 1 && strcmp(path + plen - (len - 1), pat + 1) == 0)
                return &routes[n];
        }
        else if (pat[len - 1] == '*' ? strncmp(path, pat, len - 1) == 0
                                     : strcmp(path, pat) == 0) return &routes[n];
    }
    return NULL;
}

static int
http_cmp(const char *a, const char *b)
{
    while (*a && tolower((UCHAR)*a) == tolower((UCHAR)*b)) {
        a++;
        b++;
    }
    return tolower((UCHAR)*a) - tolower((UCHAR)*b);
}

static int
http_printf(HTTPC *c, const char *fmt, ...)
{
    (void)c;
    (void)fmt;
    return 0;
}

static int http_resp(HTTPC *c, int code) { (void)c; status = code; return 0; }
static int http_resp_internal_error(HTTPC *c) { return http_resp(c, 500); }

static int
httpcred(HTTPC *c)
{
    login_handled = 1;
    c->state = CSTATE_DONE;
    return 0;
}

static int
http_process_route(HTTPC *c, HTTPROUTE *route)
{
    (void)route;
    module_started = 1;
    c->state = CSTATE_DONE;
    return 0;
}

static void served(HTTPC *c)    { file_served = 1; c->state = CSTATE_DONE; }
static void http_get(HTTPC *c)    { served(c); }
static void http_head(HTTPC *c)   { served(c); }
static void http_put(HTTPC *c)    { served(c); }
static void http_delete(HTTPC *c) { served(c); }

static int
racf_auth(ACEE *acee, const char *cls, const char *res, int attr)
{
    (void)acee;
    (void)cls;
    (void)res;
    (void)attr;
    return 8;                           /* denied */
}

/* ---- the code under test ----------------------------------------------- */

#include "../src/httppc.c"

/* ---- tests ------------------------------------------------------------- */

static HTTPD    httpd;
static HTTPC    httpc;

static void
config(void)
{
    nroutes = 0;
}

static void
add_route(const char *path, const char *pgm, unsigned char auth)
{
    memset(&routes[nroutes], 0, sizeof(routes[0]));
    routes[nroutes].path = path;
    routes[nroutes].pgm  = pgm;
    routes[nroutes].auth = auth;
    nroutes++;
}

static void
request(enum cstate method, const char *path)
{
    memset(&httpc, 0, sizeof(httpc));
    httpd.cfg_realm = "TEST";
    strcpy(httpd.docroot, "/www");
    httpc.httpd     = &httpd;
    httpc.state     = method;
    httpc.keepalive = 1;
    request_path    = path;
    status          = 0;
    module_started  = 0;
    file_served     = 0;
    login_handled   = 0;
    httppc(&httpc);
}

/* the answer is code, and neither a module nor a file is reached */
static void
refused(const char *path, int code)
{
    static const enum cstate methods[] = {
        CSTATE_GET, CSTATE_HEAD, CSTATE_PUT, CSTATE_POST, CSTATE_DELETE
    };
    char        msg[120];
    unsigned    n;

    for (n = 0; n < sizeof(methods) / sizeof(methods[0]); n++) {
        /* a form route answers with its login page */
        request(methods[n], path);
        snprintf(msg, sizeof(msg), "\"%s\" method %d -> %d",
                 path, (int)methods[n], code);
        CHECK_EQ(status, code, msg);
        CHECK_EQ(module_started, 0, msg);
        CHECK_EQ(file_served, 0, msg);
    }
}

static void
module_gets(const char *path)
{
    char    msg[120];

    request(CSTATE_GET, path);
    snprintf(msg, sizeof(msg), "\"%s\" reaches the module", path);
    CHECK_EQ(module_started, 1, msg);
    CHECK_EQ(status, 0, msg);
}

static void
file_gets(const char *path)
{
    char    msg[120];

    request(CSTATE_GET, path);
    snprintf(msg, sizeof(msg), "\"%s\" is served as a file", path);
    CHECK_EQ(file_served, 1, msg);
    CHECK_EQ(status, 0, msg);
}

int
main(void)
{
    static const char *other[] = {
        "/app/a//private/s", "/app/a/./private/s", "/app//a/private/s",
        "/app/x/../a/private/s", "/app/a/private/..", "/app//"
    };
    static const char *own[] = {
        "/login.x", "/login.css", "/login.", "/favicon.x", "/favicon.ico"
    };
    unsigned    n;

    printf("=== HTTPD request dispatch tests ===\n");

    /* a module route under a path pattern */
    config();
    add_route("/app/a/private/*", "XYZ", HTTP_AUTH_BASIC);
    add_route("/app/*", "XYZ", HTTP_AUTH_NONE);
    refused("/app/a/private/s", 401);
    for (n = 0; n < sizeof(other) / sizeof(other[0]); n++) {
        refused(other[n], 400);
        CHECK_EQ(httpc.keepalive, 0, "the connection is closed");
    }
    module_gets("/app/a/public/s");
    module_gets("/app/a/public/dir/");
    module_gets("/app/a/.hidden");

    /* a module route has no login page files of its own */
    config();
    add_route("/*", "XYZ", HTTP_AUTH_BASIC);
    for (n = 0; n < sizeof(own) / sizeof(own[0]); n++) {
        refused(own[n], 401);
    }
    config();
    add_route("*.lua", "XYZ", HTTP_AUTH_BASIC);
    refused("/login.lua", 401);

    /* a public module route still starts its module for these names */
    config();
    add_route("/*", "XYZ", HTTP_AUTH_NONE);
    module_gets("/login.x");

    /* static routes: the login page and its files need no login */
    config();
    add_route("/*", NULL, HTTP_AUTH_FORM);
    file_gets("/login.css");
    file_gets("/favicon.ico");
    request(CSTATE_GET, "/login");
    CHECK_EQ(login_handled, 1, "/login reaches the login handler");
    CHECK_EQ(status, 0, "/login is not challenged");
    request(CSTATE_PUT, "/login.css");
    CHECK_EQ(file_served, 0, "writing /login.css needs a login");
    CHECK_EQ(login_handled, 1, "writing /login.css shows the login form");

    config();
    add_route("/*", NULL, HTTP_AUTH_BASIC);
    file_gets("/login.css");
    file_gets("/favicon.ico");
    refused("/index.html", 401);

    return mbt_test_summary("TSTROUTE");
}
