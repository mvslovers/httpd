/* TSTQSTR.C
** Tests for httppars(): a request parameter named STRING (issue #535) and a
** POST body that arrives in pieces (issue #634).
**
** The parser stores the whole query string as QUERY_STRING (the whole form
** body as POST_STRING) and then one variable QUERY_<name> (POST_<name>) per
** parameter.  Variable names are compared without case, so a parameter named
** "string", however written, replaced the whole string with its own value.
**
** httppars() is driven with a query and with a form body.  The real sources
** are included below with httpd.h replaced by the few declarations they need;
** the variable store replaces by name without case, as http_set_env() does.
**
** The socket is scripted: each piece of a body has the time it arrives at, on
** a clock that only the reader's own waits move.
** Host only (mvs = false in mbt.toml).
*/
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <ctype.h>
#include <errno.h>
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
typedef struct httpd {
    char    version[16];
    UCHAR   cfg_client_timeout;
    UCHAR   flag;
} HTTPD;

#define HTTPD_FLAG_QUIESCE  0x40
#define HTTPD_FLAG_SHUTDOWN 0x80

typedef long long time64_t;
#define __64_SMALLER    (-1)
#define __64_EQUAL      0
#define __64_LARGER     1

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

/* ---- the socket and the clock ------------------------------------------ */

#define CLOSED      ((const char *)1)       /* the client closed           */
#define BROKEN      ((const char *)2)       /* the socket failed           */

#define MAXPIECES   16

static struct { long at; const char *data; } pieces[MAXPIECES];
static int      npieces;
static int      piece;          /* the one recv() is at                     */
static int      offset;         /* bytes of it already delivered            */
static long     ms;             /* the clock                                */
static int      recvs;          /* recv() calls                             */
static int      longest;        /* the most one recv() asked for            */

static void
arrives(long at, const char *data)
{
    pieces[npieces].at   = at;
    pieces[npieces].data = data;
    npieces++;
}

static int
fake_recv(int s, void *buf, int len, int flags)
{
    const char  *data;
    int         n;

    (void)s;
    (void)flags;
    recvs++;
    if (len > longest) longest = len;

    if (piece == npieces || pieces[piece].at > ms) {
        errno = EWOULDBLOCK;
        return -1;
    }
    data = pieces[piece].data;
    if (data == CLOSED) return 0;
    if (data == BROKEN) {
        errno = ECONNRESET;
        return -1;
    }

    n = (int)strlen(data + offset);
    if (n > len) n = len;
    memcpy(buf, data + offset, n);
    offset += n;
    if (!data[offset]) {
        piece++;
        offset = 0;
    }
    return n;
}

static time64_t
time64(time64_t *t)
{
    time64_t    now = ms / 1000;

    if (t) *t = now;
    return now;
}

static void
__64_add_u32(time64_t *a, unsigned b, time64_t *c)
{
    *c = *a + b;
}

static int
__64_cmp(time64_t *a, time64_t *b)
{
    if (*a < *b) return __64_SMALLER;
    return *a > *b ? __64_LARGER : __64_EQUAL;
}

static int
cthread_timed_wait(unsigned *ecb, unsigned bintvl, unsigned code)
{
    (void)ecb;
    (void)code;
    ms += (long)bintvl * 10;
    if (ms > 3600 * 1000L) {
        printf("FAIL: the reader waits for more than an hour\n");
        exit(8);
    }
    return 0;
}

/* ---- the other server functions ---------------------------------------- */

static int          status;             /* 0 = no response of its own */
static int          translated;         /* http_atoe() calls          */
static int          translated_len;
static UCHAR        identity[256];

static int http_resp(HTTPC *httpc, int code) { (void)httpc; status = code; return 0; }
static int http_printf(HTTPC *httpc, const char *fmt, ...) { (void)httpc; (void)fmt; return 0; }
static void http_atoe(UCHAR *buf, int len) { (void)buf; translated++; translated_len = len; }

#define HTTP_TRACING(httpc)     0
#define httptrc_poll(httpc)     ((void)0)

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
    memset(&httpd, 0, sizeof(httpd));
    httpd.cfg_client_timeout = 10;
    memset(&httpc, 0, sizeof(httpc));
    httpc.httpd = &httpd;
    httpc.keepalive = 1;
    nvars   = 0;
    status  = 0;
    npieces = piece = offset = 0;
    ms      = 0;
    recvs   = longest = 0;
    translated = translated_len = 0;
    http_set_env(&httpc, "REQUEST_METHOD", method);
}

static void
get(const char *uri)
{
    reset("GET");
    http_set_env(&httpc, "REQUEST_URI", uri);
    httppars(&httpc);
}

#define FORM    "application/x-www-form-urlencoded"
#define JSON    "application/json"

/* a POST that announces clen bytes; the pieces follow with arrives() */
static void
request(const char *type, unsigned clen)
{
    char    len[16];

    reset("POST");
    snprintf(len, sizeof(len), "%u", clen);
    http_set_env(&httpc, "REQUEST_URI", "/x");
    http_set_env(&httpc, "HTTP_CONTENT-LENGTH", len);
    if (type) http_set_env(&httpc, "HTTP_CONTENT-TYPE", type);
}

static void
post(const char *form)
{
    request(FORM, (unsigned)strlen(form));
    arrives(0, form);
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

/* the body as the tests of #634 send it, whole and cut after 10 bytes */
static struct body {
    const char  *type;
    const char  *whole;
    const char  *head;
    const char  *tail;
} bodies[] = {
    { FORM, "one=first&two=second", "one=first&", "two=second" },
    { JSON, "{\"one\":1,\"two\":22}", "{\"one\":1,", "\"two\":22}" },
};

static char what[100];

static const char *
label(const struct body *b, const char *text)
{
    snprintf(what, sizeof(what), "%s, %s",
             strcmp(b->type, FORM) ? "json" : "form", text);
    return what;
}

/* the module gets the whole body, translated once */
static void
complete(const struct body *b, const char *text)
{
    label(b, text);
    CHECK(httpc.state == CSTATE_POST, what);
    CHECK_EQ(status, 0, what);
    check_var("POST_STRING", b->whole, what);
    CHECK_EQ(translated, 1, what);
    CHECK_EQ(translated_len, (int)strlen(b->whole), what);
    if (strcmp(b->type, FORM) == 0) {
        check_var("POST_one", "first", what);
        check_var("POST_two", "second", what);
    }
}

/* 408 and close, the module is not called, after lo..hi milliseconds */
static void
timed_out(const struct body *b, const char *text, long lo, long hi)
{
    label(b, text);
    CHECK_EQ(status, 408, what);
    CHECK(httpc.state == CSTATE_DONE, what);
    CHECK(!httpc.keepalive, what);
    CHECK(!http_get_env(&httpc, "POST_STRING"), what);
    CHECK(ms >= lo && ms <= hi, what);
}

/* closed without an answer, the module is not called */
static void
dropped(const struct body *b, const char *text)
{
    label(b, text);
    CHECK_EQ(status, 0, what);
    CHECK(httpc.state == CSTATE_RESET, what);
    CHECK(!httpc.keepalive, what);
    CHECK(!http_get_env(&httpc, "POST_STRING"), what);
}

static void
run(void)
{
    httppars(&httpc);
}

static void
pieces_of_a_body(const struct body *b)
{
    unsigned    len = (unsigned)strlen(b->whole);

    request(b->type, len);
    arrives(0, b->whole);
    run();
    complete(b, "one piece");

    request(b->type, len);
    arrives(0, b->head);
    arrives(1000, b->tail);
    run();
    complete(b, "two pieces 1 s apart");

    request(b->type, len);
    arrives(1000, b->whole);
    run();
    complete(b, "headers alone, the body 1 s later");

    /* each piece resets the time without a byte */
    request(b->type, len);
    arrives(9000, b->head);
    arrives(18000, b->tail);
    run();
    complete(b, "9 s before each piece");

    request(b->type, len);
    arrives(0, b->head);
    run();
    timed_out(b, "the rest never comes", 10000, 11100);

    request(b->type, len);
    run();
    timed_out(b, "nothing ever comes", 10000, 11100);

    request(b->type, len);
    arrives(0, b->head);
    arrives(2000, CLOSED);
    run();
    dropped(b, "the client closes in the middle");

    request(b->type, len);
    arrives(0, CLOSED);
    run();
    dropped(b, "the client closes before the body");

    request(b->type, len);
    arrives(0, b->head);
    arrives(1000, BROKEN);
    run();
    dropped(b, "the socket fails");

    /* a byte every 9 s never runs into the first limit */
    request(b->type, len);
    arrives(0, "1");
    arrives(9000, "2");
    arrives(18000, "3");
    arrives(27000, "4");
    arrives(36000, "5");
    run();
    timed_out(b, "a byte every 9 s", 30000, 31100);

    request(b->type, len);
    httpd.cfg_client_timeout = 3;
    arrives(0, b->head);
    run();
    timed_out(b, "CLIENT_TIMEOUT=3", 3000, 4100);

    request(b->type, len);
    httpd.cfg_client_timeout = 0;
    arrives(0, b->head);
    run();
    timed_out(b, "CLIENT_TIMEOUT=0 is 10 s", 10000, 11100);

    /* a stopping server does not wait for a body */
    request(b->type, len);
    httpd.flag = HTTPD_FLAG_QUIESCE;
    arrives(0, b->head);
    run();
    dropped(b, "the server is stopping");
    CHECK_EQ((int)ms, 0, "a stopping server does not wait");
}

static void
post_bodies(void)
{
    static char large[CBUFSIZE];
    unsigned    n;

    for (n = 0; n < sizeof(bodies) / sizeof(bodies[0]); n++)
        pieces_of_a_body(&bodies[n]);

    /* the largest body the server reads itself, never more than 256 bytes
       in one recv() (mvslovers/libc370#154) */
    memset(large, 'x', CBUFSIZE - 1);
    request(JSON, CBUFSIZE - 1);
    arrives(0, large);
    run();
    check_var("POST_STRING", large, "3999 bytes");
    CHECK_EQ(translated_len, CBUFSIZE - 1, "3999 bytes, translated length");
    CHECK(longest <= 256, "3999 bytes, no recv() above 256");

    /* not more than the Content-Length, whatever else has arrived */
    request(JSON, 4);
    arrives(0, "bodyGET / HTTP/1.1");
    run();
    check_var("POST_STRING", "body", "bytes after the body stay unread");

    /* without a Content-Type the body is the module's */
    request(NULL, 4);
    arrives(0, "body");
    run();
    CHECK_EQ(recvs, 0, "no Content-Type: no byte is read");
    CHECK(httpc.state == CSTATE_POST, "no Content-Type: state");
    CHECK(!http_get_env(&httpc, "POST_STRING"), "no Content-Type: no POST_STRING");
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

    printf("=== HTTPD POST body in pieces ===\n");
    post_bodies();

    return mbt_test_summary("TSTQSTR");
}
