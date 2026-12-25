/* TSTQSTR.C
** Tests for a request parameter named STRING -- issue #535.
**
** The parser stores the whole query string as QUERY_STRING (the whole form
** body as POST_STRING) and then one variable QUERY_<name> (POST_<name>) per
** parameter.  Variable names are compared without case, so a parameter named
** "string", however written, replaced the whole string with its own value.
**
** httppars() is driven with a query and with a form body.  The real sources
** are included below with httpd.h replaced by the few declarations they need;
** the variable store replaces by name without case, as http_set_env() does.
** Host only (mvs = false in mbt.toml).
*/
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <ctype.h>
#include <mbtcheck.h>

/* ---- what httpd.h would declare ---------------------------------------- */

#define HTTPD_H                         /* the real header stays out */

typedef unsigned char UCHAR;

/* the socket API is replaced too: no system header is needed */
struct sockaddr { unsigned short sa_family; char sa_data[14]; };

#define CBUFSIZE    4000

enum cstate {
    CSTATE_IN, CSTATE_PARSE, CSTATE_GET, CSTATE_HEAD, CSTATE_PUT,
    CSTATE_POST, CSTATE_DELETE, CSTATE_DONE, CSTATE_RESET
};

typedef struct { void *pgm; } HTTPROUTE;
typedef struct httpd { char version[16]; } HTTPD;

typedef struct httpc {
    enum cstate state;
    int         socket;
    UCHAR       buf[CBUFSIZE];
    int         len;
    int         pos;
    int         keepalive;
    UCHAR       subtype;
    UCHAR       substate;
    HTTPD       *httpd;
} HTTPC;

#include "../include/httpbody.h"

#define strcpyp(dst, size, src, pad)    snprintf((char *)(dst), (size), "%s", (const char *)(src))

/* ---- the variable store ------------------------------------------------ */

#define MAXVARS     600

static struct { char name[64]; char value[CBUFSIZE]; } vars[MAXVARS];
static int      nvars;

static int
http_cmp(const void *a, const void *b)
{
    const UCHAR *x = a;
    const UCHAR *y = b;

    while (*x && tolower(*x) == tolower(*y)) {
        x++;
        y++;
    }
    return tolower(*x) - tolower(*y);
}

static int
find_var(const void *name)
{
    int n;

    for (n = 0; n < nvars; n++) {
        if (http_cmp(vars[n].name, name) == 0) return n;
    }
    return -1;
}

static int
http_set_env(HTTPC *httpc, const void *name, const void *value)
{
    int n = find_var(name);

    (void)httpc;
    if (n < 0) {
        if (nvars == MAXVARS) return -1;
        n = nvars++;
    }
    snprintf(vars[n].name, sizeof(vars[n].name), "%s", (const char *)name);
    snprintf(vars[n].value, sizeof(vars[n].value), "%s", (const char *)value);
    return 0;
}

static UCHAR *
http_get_env(HTTPC *httpc, const void *name)
{
    int n = find_var(name);

    (void)httpc;
    return n < 0 ? NULL : (UCHAR *)vars[n].value;
}

static int
http_set_query_env(HTTPC *httpc, const void *name, const void *value)
{
    char    newname[256];

    snprintf(newname, sizeof(newname), "QUERY_%s", (const char *)name);
    return http_set_env(httpc, newname, value);
}

/* ---- the other server functions ---------------------------------------- */

static int          status;             /* 0 = no response of its own */
static const char   *body;              /* what recv() delivers */
static UCHAR        identity[256];

static int http_resp(HTTPC *httpc, int code) { (void)httpc; status = code; return 0; }
static int http_printf(HTTPC *httpc, const char *fmt, ...) { (void)httpc; (void)fmt; return 0; }
static void http_atoe(UCHAR *buf, int len) { (void)buf; (void)len; }

static const HTTPROUTE *
http_find_route(HTTPD *httpd, const char *path)
{
    (void)httpd;
    (void)path;
    return NULL;
}

static int
fake_getsockname(int s, struct sockaddr *sa, int *len)
{
    (void)s;
    (void)sa;
    (void)len;
    return -1;
}

static int
fake_recv(int s, void *buf, int len, int flags)
{
    int n = (int)strlen(body);

    (void)s;
    (void)flags;
    if (n > len) n = len;
    memcpy(buf, body, n);
    return n;
}

#define getsockname     fake_getsockname
#define recv            fake_recv
#define http_enter(...) ((void)0)
#define http_exit(...)  ((void)0)

/* ---- the code under test ----------------------------------------------- */

#include "../src/httpdecx.c"

static UCHAR *http_decode(UCHAR *str)      { return httpdecx(str, identity, 1); }
static UCHAR *http_decode_path(UCHAR *str) { return httpdecx(str, identity, 0); }

#include "../src/httpbody.c"
#include "../src/httpform.c"
#include "../src/httppars.c"

/* ---- tests ------------------------------------------------------------- */

static HTTPD    httpd;
static HTTPC    httpc;

static void
reset(const char *method)
{
    memset(&httpc, 0, sizeof(httpc));
    httpc.httpd = &httpd;
    nvars  = 0;
    status = 0;
    body   = "";
    http_set_env(&httpc, "REQUEST_METHOD", method);
}

static void
get(const char *uri)
{
    reset("GET");
    http_set_env(&httpc, "REQUEST_URI", uri);
    httppars(&httpc);
}

static void
post(const char *form)
{
    char    len[16];

    reset("POST");
    body = form;
    snprintf(len, sizeof(len), "%u", (unsigned)strlen(form));
    http_set_env(&httpc, "REQUEST_URI", "/x");
    http_set_env(&httpc, "HTTP_CONTENT-LENGTH", len);
    http_set_env(&httpc, "HTTP_CONTENT-TYPE",
                 "application/x-www-form-urlencoded");
    httppars(&httpc);
}

static void
check_var(const char *name, const char *want, const char *what)
{
    const char  *got = (const char *)http_get_env(&httpc, name);
    char        msg[200];

    snprintf(msg, sizeof(msg), "%s: %s is \"%s\"", what, name, want);
    CHECK(got && strcmp(got, want) == 0, msg);
}

/* params as a query and as a form body: the whole string stays */
static void
whole(const char *params)
{
    char    uri[256];

    snprintf(uri, sizeof(uri), "/x?%s", params);
    get(uri);
    check_var("QUERY_STRING", params, uri);
    check_var("QUERY_a", "b", uri);

    post(params);
    check_var("POST_STRING", params, params);
    check_var("POST_a", "b", params);
}

/* count parameters named STRING, joined by "&" */
static const char *
many(int count)
{
    static char buf[CBUFSIZE];
    int         n;

    buf[0] = 0;
    for (n = 0; n < count; n++) strcat(buf, n ? "&string" : "string");
    return buf;
}

int
main(void)
{
    char    uri[CBUFSIZE];
    int     n;

    for (n = 0; n < 256; n++) identity[n] = (UCHAR)n;

    printf("=== HTTPD parameter STRING tests ===\n");

    whole("STRING=x&a=b");
    whole("string=x&a=b");
    whole("String=x&a=b");
    whole("a=b&STRING=x");
    whole("STRING&a=b");                /* no "=" */
    whole("a=b");

    /* only that one name: a longer or shorter one keeps its variable */
    get("/x?strings=1&strin=2");
    check_var("QUERY_STRING", "strings=1&strin=2", "other names");
    check_var("QUERY_strings", "1", "other names");
    check_var("QUERY_strin", "2", "other names");
    post("strings=1&strin=2");
    check_var("POST_strings", "1", "other names, form");
    check_var("POST_strin", "2", "other names, form");

    /* such a parameter still counts towards the limit of 256 */
    snprintf(uri, sizeof(uri), "/x?%s", many(256));
    get(uri);
    CHECK_EQ(status, 0, "query: 256 parameters are accepted");
    snprintf(uri, sizeof(uri), "/x?%s", many(257));
    get(uri);
    CHECK_EQ(status, 400, "query: 257 parameters are refused");
    post(many(256));
    CHECK_EQ(status, 0, "form: 256 parameters are accepted");
    post(many(257));
    CHECK_EQ(status, 400, "form: 257 parameters are refused");

    return mbt_test_summary("TSTQSTR");
}
