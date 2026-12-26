/* TSTUFSGN.C
** Tests for a static file request when there is no UFS session -- issue #505.
**
** libufs 2.0 reaches UFSD through an SVC.  A UFSD that is not running and a
** UFSD of the other line end the same way: ufsnew() returns NULL, and the
** caller cannot tell the two apart.  httpget() used to answer such a request
** with 404, as if the document were missing, and wrote nothing to the console.
** Now it answers 503, with a text that names neither cause, and writes
** HTTPD043W.
**
** A session that UFSD gives and then refuses an identity for (HTTPD046E, #507)
** is a different thing: UFSD is there.  That request stays a 404, and nothing
** may tell the client or the operator that UFSD cannot be reached.
**
** Nor may a session outlive its request (#514).  A stop or a restart of UFSD
** ends every session, and one kept for the connection answered the next
** request 404, with HTTPD046E when the request had a login.  httprese() runs
** between the requests here as it does in the server.  The per-task alias
** crt->crtufs must not outlive the session either (#578).
**
** The real sources are included below with httpd.h replaced by the few
** declarations they need, and libufs replaced by a server that can be down or
** refuse an identity.  Host only (mvs = false in mbt.toml).
*/
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdarg.h>
#include <stddef.h>
#include <time.h>
#include <mbtcheck.h>

/* ---- what httpd.h and httpuid.h would declare -------------------------- */

#define HTTPD_H                         /* the real headers stay out */
#define HTTPUID_H

typedef unsigned char UCHAR;

#define UFS_PATH_MAX        256
#define UFSGONE_INTERVAL    60
#define LOCK_EXC            1

#define CBUFSIZE            64
#define HTTP_TRACING(httpc) 0

enum cstate {
    CSTATE_IN, CSTATE_GET, CSTATE_HEAD, CSTATE_DONE, CSTATE_RESET,
    CSTATE_CLOSE
};

typedef struct ufs {
    void        *acee;          /* ufs_set_acee(): the client-side note     */
    int         last_rc;
    unsigned    gen;            /* the start of UFSD that opened it         */
} UFS;
typedef struct ufsfile  { int unused; } UFSFILE;
typedef struct          { unsigned filesize; } UFSDLIST;

#define UFSD_RC_BADSESS     16              /* values of ufsdrc.h */
#define UFSD_RC_INVALID     20
#define UFSD_RC_NOFILE      28
#define UFSD_RC_EACCES      72
#define UFSD_RC_PERM        84

typedef struct httpm {
    const char  *ext;
    const char  *type;
    int         binary;
} HTTPM;

#define HTTP_AUTH_NONE      0

typedef struct httproute {
    unsigned char   auth;
    const char      *pgm;
} HTTPROUTE;

typedef struct { char aceeuser[9]; char aceegrp[9]; } ACEE;
typedef struct { struct { unsigned addr; } id; ACEE *acee; } CRED;
typedef struct { UFS *crtufs; } CLIBCRT;

typedef struct httpd {
    char        docroot[128];
    void        *ufssys;
    unsigned    ufsgone_last;
    UCHAR       ufsid_msg;
} HTTPD;

typedef struct httpc {
    enum cstate state;
    UCHAR       subtype;
    UCHAR       ssi;
    FILE        *fp;
    UFSFILE     *ufp;
    UFS         *ufs;
    int         len;
    int         pos;
    int         sent;
    HTTPD       *httpd;
    CRED        *cred;
    unsigned    addr;
    int         content_length_set;
    char        **env;
    int         resp;
    UCHAR       substate;
    UCHAR       chunked;
    UCHAR       rdw;
    UCHAR       keepalive;
    unsigned    request_count;
    double      start;
    double      end;
    char        buf[CBUFSIZE];
} HTTPC;

/* ---- the server behind libufs ------------------------------------------ */

static int      ufsd_up;            /* 0: ufsnew() answers NULL             */
static int      setids_rc;          /* answer of SETUSER with the numbers   */
static int      setuser_rc;         /* answer of SETUSER with a user id     */
static int      opened;             /* ufsnew() calls                       */
static int      live;               /* sessions not yet given back          */
static UFSFILE  file;
static unsigned generation;         /* counts the starts of UFSD            */

/* what a call on a session gets: no answer (-1) while UFSD is down, and no
   session once UFSD has been started again */
static int
dead(const UFS *ufs)
{
    if (!ufsd_up) return -1;
    return ufs->gen == generation ? 0 : UFSD_RC_BADSESS;
}

static UFS *
ufsnew(void)
{
    UFS *ufs;

    opened++;
    if (!ufsd_up) return NULL;
    ufs = calloc(1, sizeof(UFS));
    if (ufs) {
        ufs->gen = generation;
        live++;
    }
    return ufs;
}

static void
ufsfree(UFS **ufs)
{
    free(*ufs);
    *ufs = NULL;
    live--;
}

static int
ufs_setids(UFS *ufs, const char *userid, const char *group,
           unsigned uid, unsigned gid, const unsigned *groups,
           unsigned ngroups)
{
    (void)userid; (void)group; (void)uid; (void)gid;
    (void)groups; (void)ngroups;
    if (dead(ufs)) return dead(ufs);
    if (setids_rc >= 0) ufs->last_rc = setids_rc;   /* -1: no answer */
    return setids_rc;
}

static int
ufs_setuser(UFS *ufs, const char *userid, const char *group)
{
    (void)userid; (void)group;
    if (dead(ufs)) return dead(ufs);
    if (setuser_rc >= 0) ufs->last_rc = setuser_rc;
    return setuser_rc;
}

static void *ufs_get_acee(UFS *ufs) { return ufs->acee; }

static void *
ufs_set_acee(UFS *ufs, void *acee)
{
    void *old = ufs->acee;

    ufs->acee = acee;
    return old;
}

/* one file, /www/here.txt */
static UFSFILE *
ufs_fopen(UFS *ufs, const char *path, const char *mode)
{
    (void)mode;
    if (dead(ufs)) {
        ufs->last_rc = dead(ufs);
        return NULL;
    }
    if (strcmp(path, "/www/here.txt") == 0) {
        ufs->last_rc = 0;
        return &file;
    }
    ufs->last_rc = UFSD_RC_NOFILE;
    return NULL;
}

static int ufs_last_rc(const UFS *ufs) { return ufs->last_rc; }

static int
ufs_stat(UFS *ufs, const char *path, UFSDLIST *out)
{
    (void)ufs; (void)path;
    out->filesize = 5;
    return 0;
}

static void ufs_fclose(UFSFILE **fp) { *fp = NULL; }

/* ---- the server functions the sources call ----------------------------- */

static int          status;             /* 200, 404, 503, 0 = none */
static char         headers[1024];
static const char   *request_path;
static int          gone_msgs;          /* HTTPD043W */
static int          ident_msgs;         /* HTTPD046E */
static int          ident_msg_rc;
static const HTTPM  mime_text = { "txt", "text/plain", 0 };
static CLIBCRT      crt;

static void
fake_wtof(const char *fmt, ...)
{
    va_list args;

    if (strncmp(fmt, "HTTPD043W ", 10) == 0) gone_msgs++;
    if (strncmp(fmt, "HTTPD046E ", 10) == 0) {
        ident_msgs++;
        va_start(args, fmt);
        ident_msg_rc = va_arg(args, int);
        va_end(args);
    }
}

static const HTTPM *http_mime(const void *path) { (void)path; return &mime_text; }
static int http_cmp(const void *a, const void *b) { return strcmp(a, b); }

static int
http_printf(HTTPC *httpc, const char *fmt, ...)
{
    size_t  used = strlen(headers);
    va_list args;

    (void)httpc;
    va_start(args, fmt);
    vsnprintf(&headers[used], sizeof(headers) - used, fmt, args);
    va_end(args);
    return 0;
}

static UCHAR *
http_get_env(HTTPC *httpc, const void *name)
{
    (void)httpc; (void)name;
    return (UCHAR *)request_path;
}

static HTTPROUTE *
http_find_route(HTTPD *httpd, const char *path)
{
    (void)httpd; (void)path;
    return NULL;
}

static int http_resp(HTTPC *httpc, int code) { (void)httpc; status = code; return 0; }

static int
http_resp_not_found(HTTPC *httpc, const void *path)
{
    (void)path;
    return http_resp(httpc, 404);
}

static int http_resp_internal_error(HTTPC *httpc) { return http_resp(httpc, 500); }
static int http_send_binary(HTTPC *httpc) { (void)httpc; return 0; }
static int http_send_text(HTTPC *httpc)   { (void)httpc; return 0; }
static int __patmat(const void *s, const void *p) { (void)s; (void)p; return 0; }
static CLIBCRT *__crtget(void) { return &crt; }
static unsigned array_count(void *a)   { (void)a; return 0; }
static void array_free(void *a)        { (void)a; }
static void httpsecs(double *secs)     { *secs = 1.0; }
static void httptrc_next(HTTPC *httpc, int keepalive)
{
    (void)httpc; (void)keepalive;
}
static int lock(void *what, int how)   { (void)what; (void)how; return 0; }
static int unlock(void *what, int how) { (void)what; (void)how; return 0; }

#define __asm__(x)
#define __setsp(sp)     ((UCHAR)(sp))
#define wtof(...)       fake_wtof(__VA_ARGS__)
#define http_enter(...) ((void)0)
#define http_exit(...)  ((void)0)
#define http_dbgf(...)  ((void)0)

FILE *http_open(HTTPC *, const UCHAR *, const HTTPM *);
UFS  *http_get_ufs(HTTPC *);
int   http_ufs_gone(HTTPC *);
void  http_drop_ufs(HTTPC *);
int   httprese(HTTPC *);

void *httpuid_acee(void *, unsigned, unsigned);
int   httpuid_nobody(UFS *);
int   httpuid_begin(UFS *, void *, const char *, const char *);

/* ---- the code under test ----------------------------------------------- */

#include "../src/httpuid.c"
#include "../src/httpdufs.c"
#include "../src/httpgufs.c"
#include "../src/httpopen.c"
#include "../src/httpget.c"
#include "../src/httprese.c"

/* ---- tests ------------------------------------------------------------- */

static HTTPD    httpd;
static HTTPC    httpc;
static ACEE     acee = { "\007IBMUSER", "\004SYS1" };
static CRED     cred = { { 1 }, &acee };

/* a new server and a new connection; UFSD runs and refuses nothing */
static void
reset(void)
{
    if (httpc.ufs) ufsfree(&httpc.ufs);
    memset(&httpd, 0, sizeof(httpd));
    memset(&httpc, 0, sizeof(httpc));
    strcpy(httpd.docroot, "/www");
    httpd.ufssys = &httpd;
    httpc.httpd  = &httpd;
    httpc.addr   = 1;
    ufsd_up      = 1;
    setids_rc    = 0;
    setuser_rc   = 0;
    opened       = 0;
    gone_msgs    = 0;
    ident_msgs   = 0;
    ident_msg_rc = 0;
}

/* one request on the connection */
static void
get(const char *path)
{
    request_path = path;
    httpc.state  = CSTATE_GET;
    httpc.subtype = 0;                  /* httpreset() does this */
    httpc.ufp    = NULL;
    status       = 0;
    headers[0]   = 0;
    httpget(&httpc);
}

/* ufsnew() answers NULL */
static void
no_session(void)
{
    reset();
    ufsd_up = 0;
    get("/here.txt");
    CHECK_EQ(status, 503, "no session: 503");
    CHECK_EQ((int)httpc.state, CSTATE_DONE, "no session: the request is done");
    CHECK(strstr(headers, "Cache-Control: no-store\r\n") != NULL,
          "no session: not to be cached");
    CHECK(strstr(headers, "503 file system not available: "
                          "UFSD not reachable or a different level\n") != NULL,
          "no session: the text names neither cause");
    CHECK_EQ(gone_msgs, 1, "no session: HTTPD043W is written");
    CHECK_EQ(ident_msgs, 0, "no session: no HTTPD046E");

    get("/nope.txt");
    CHECK_EQ(status, 503, "no session: an unknown name is 503 too");
    CHECK_EQ(gone_msgs, 1, "no session: one message per interval");

    get("/");
    CHECK_EQ(status, 503, "no session: a directory is 503");

    ufsd_up = 1;
    get("/here.txt");
    CHECK_EQ(status, 200, "UFSD is back: the next request is served");
}

/* a session that works, and a server without UFS */
static void
controls(void)
{
    reset();
    get("/here.txt");
    CHECK_EQ(status, 200, "a session: the file is served");
    get("/nope.txt");
    CHECK_EQ(status, 404, "a session: a missing document is 404");
    CHECK_EQ(gone_msgs, 0, "a session: no HTTPD043W");

    reset();
    httpd.ufssys = NULL;
    ufsd_up = 0;
    get("/here.txt");
    CHECK_EQ(status, 404, "a server without UFS answers 404");
    CHECK_EQ(opened, 0, "a server without UFS asks for no session");
    CHECK_EQ(gone_msgs, 0, "a server without UFS: no HTTPD043W");
}

/* UFSD gives the session and refuses the identity: HTTPD046E, 404 */
static void
refused_identity(void)
{
    /* HTTPD not authorized: both calls are refused with 84 */
    reset();
    setids_rc  = UFSD_RC_PERM;
    setuser_rc = UFSD_RC_PERM;
    get("/here.txt");
    CHECK_EQ(status, 404, "nobody refused: 404, not 503");
    CHECK_EQ(gone_msgs, 0, "nobody refused: UFSD is not reported gone");
    CHECK_EQ(ident_msgs, 1, "nobody refused: HTTPD046E");
    CHECK_EQ(ident_msg_rc, UFSD_RC_PERM, "nobody refused: with RC=84");
    CHECK_EQ(live, 0, "nobody refused: the sessions are given back");

    reset();
    setids_rc  = UFSD_RC_PERM;
    setuser_rc = UFSD_RC_PERM;
    httpc.cred = &cred;
    get("/here.txt");
    CHECK_EQ(status, 404, "nobody refused, with a login: 404, not 503 or 403");
    CHECK_EQ(gone_msgs, 0, "nobody refused, with a login: no HTTPD043W");

    /* the session is there, the user of the request cannot be set */
    reset();
    setuser_rc = -1;
    httpc.cred = &cred;
    get("/here.txt");
    CHECK_EQ(status, 404, "user not set: 404, not 503");
    CHECK_EQ(gone_msgs, 0, "user not set: no HTTPD043W");
    CHECK_EQ(ident_msgs, 1, "user not set: HTTPD046E");
    CHECK_EQ(ident_msg_rc, -1, "user not set: with RC=-1");
    CHECK(httpc.ufp == NULL, "user not set: nothing is opened");
}

/* a request on the kept-alive connection, run to its end */
static void
request(const char *path, CRED *login)
{
    httpc.cred = login;
    get(path);
    httpc.keepalive = 1;
    httprese(&httpc);
    CHECK(crt.crtufs == NULL, "no per-task alias is left behind");
}

/* one connection held while UFSD is stopped and started (#514) */
static void
ufsd_restart(CRED *login)
{
    reset();
    request("/here.txt", login);
    CHECK_EQ(status, 200, "before the stop: served");
    CHECK_EQ(live, 0, "no session is held between two requests");

    ufsd_up = 0;
    request("/here.txt", login);
    CHECK_EQ(status, 503, "first request after the stop: 503");
    CHECK_EQ(gone_msgs, 1, "first request after the stop: HTTPD043W");
    CHECK_EQ(ident_msgs, 0, "first request after the stop: no HTTPD046E");

    ufsd_up = 1;
    generation++;
    request("/here.txt", login);
    CHECK_EQ(status, 200, "UFSD started again: served");

    generation++;               /* restarted with no request in between */
    request("/here.txt", login);
    CHECK_EQ(status, 200, "first request after a restart: served");
    CHECK_EQ(ident_msgs, 0, "a restart writes no HTTPD046E");

    request("/nope.txt", login);
    CHECK_EQ(status, 404, "a missing document stays 404");
}

int
main(void)
{
    printf("=== HTTPD static file without a UFS session ===\n");

    no_session();
    controls();
    refused_identity();
    printf("  one connection, UFSD restarted, no login\n");
    ufsd_restart(NULL);
    printf("  one connection, UFSD restarted, with a login\n");
    ufsd_restart(&cred);

    if (httpc.ufs) ufsfree(&httpc.ufs);
    return mbt_test_summary("TSTUFSGN");
}
