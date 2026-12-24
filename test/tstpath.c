/* TSTPATH.C
** Tests for static paths that do not fit UFS_PATH_MAX -- issue #501 -- and for
** which name httpget() opens for a path ending in "/".
**
** docroot + request path used to be cut at 255 characters, and whatever the
** cut name named was served.  A path of 256 or more must be refused instead;
** 255 still goes to UFS unchanged.  Driven through the three ways in:
** http_open(), httpget() (with its index.html / default.html candidates and
** the ufs_stat() for Content-Length) and <!--#include --> in httpfile.c.
**
** The real sources are included below with httpd.h replaced by the few
** declarations they need, and UFS replaced by a list of file names that takes
** paths of up to 255 characters and, as UFSD does, ignores a trailing "/".
** Host only (mvs = false in mbt.toml).
*/
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdarg.h>
#include <ctype.h>
#include <time.h>
#include <mbtcheck.h>
#include "routepat.h"

/* ---- what httpd.h would declare ---------------------------------------- */

#define HTTPD_H                         /* the real header stays out */

typedef unsigned char UCHAR;

#define UFS_PATH_MAX        256
#define CBUFSIZE            4000
#define SSI_LEVEL_MAX       10
#define READERR_INTERVAL    60
#define LOCK_EXC            1

enum cstate {
    CSTATE_GET, CSTATE_HEAD, CSTATE_DONE, CSTATE_CLOSE
};

typedef struct ufs      { int unused; } UFS;
typedef struct ufsfile {
    const char  *name;                  /* the entry that was opened */
    const char  *data;
    unsigned    pos;
} UFSFILE;
typedef struct { unsigned filesize; } UFSDLIST;

#define UFSD_RC_NOFILE      28              /* values of ufsdrc.h */
#define UFSD_RC_EACCES      72
#define UFSD_RC_PERM        84

typedef struct httpm {
    const char  *ext;
    const char  *type;
    int         binary;
} HTTPM;

#define HTTP_AUTH_NONE      0
#define HTTP_AUTH_BASIC     2

typedef struct httproute {
    const char      *pattern;           /* a name, "prefix*" or "*suffix" */
    unsigned char   auth;
    const char      *pgm;               /* module name, NULL for LOC= */
} HTTPROUTE;

typedef struct httpv {
    char        *value;
    char        name[64];
} HTTPV;

typedef struct httpd {
    char        docroot[128];
    unsigned    readerr_last;
    unsigned    readerr_held;
} HTTPD;

typedef struct httpc {
    enum cstate state;
    UCHAR       subtype;
    UCHAR       substate;
    UCHAR       ssi;
    int         ssilevel;
    FILE        *fp;
    UFSFILE     *ufp;
    UFS         *ufs;
    UCHAR       buf[CBUFSIZE];
    int         len;
    int         pos;
    int         sent;
    HTTPD       *httpd;
    HTTPV       **env;
    int         chunked;
    int         keepalive;
    int         content_length_set;
} HTTPC;

typedef struct { UCHAR *etoa; } FAKECP;
typedef struct { FAKECP *xlate_1047; } HTTPX;

static FAKECP   fakecp;
static HTTPX    fakex = { &fakecp };
HTTPX           *httpx = &fakex;

FILE *http_open(HTTPC *, const UCHAR *, const HTTPM *);
int   http_send_file(HTTPC *, int);

/* ---- UFS: a list of names ---------------------------------------------- */

#define MAXFILES    8

static struct { char name[512]; const char *data; } files[MAXFILES];
static int      nfiles;
static int      fopen_calls;
static UFS      fakeufs;
static int      last_rc;

static void
add_file(const char *name, const char *data)
{
    strcpy(files[nfiles].name, name);
    files[nfiles].data = data;
    nfiles++;
}

static int
find_file(const char *path)
{
    int     n;
    size_t  len = strlen(path);

    if (len >= UFS_PATH_MAX) return -1;             /* as libufs does */
    while (len > 1 && path[len - 1] == '/') len--;  /* as UFSD does */
    for (n = 0; n < nfiles; n++) {
        if (strlen(files[n].name) == len &&
            strncmp(files[n].name, path, len) == 0) return n;
    }
    return -1;
}

static UFSFILE *
ufs_fopen(UFS *ufs, const char *path, const char *mode)
{
    UFSFILE *fp;
    int     n;

    (void)ufs;
    (void)mode;
    fopen_calls++;
    n = find_file(path);
    last_rc = 0;
    if (n < 0)              last_rc = UFSD_RC_NOFILE;
    else if (!files[n].data) last_rc = UFSD_RC_EACCES;
    if (last_rc) return NULL;
    fp = calloc(1, sizeof(UFSFILE));
    if (!fp) return NULL;
    fp->name = files[n].name;
    fp->data = files[n].data;
    return fp;
}

static int ufs_last_rc(const UFS *ufs) { (void)ufs; return last_rc; }

static int
ufs_stat(UFS *ufs, const char *path, UFSDLIST *out)
{
    int n;

    (void)ufs;
    n = find_file(path);
    if (n < 0) return 8;
    out->filesize = (unsigned)strlen(files[n].data);
    return 0;
}

static int
ufs_fread(void *buf, unsigned size, unsigned count, UFSFILE *fp)
{
    size_t  left = strlen(&fp->data[fp->pos]);
    size_t  len  = (size_t)size * count;

    if (len > left) len = left;
    memcpy(buf, &fp->data[fp->pos], len);
    fp->pos += (unsigned)len;
    return (int)len;
}

static char *
ufs_fgets(char *buf, int size, UFSFILE *fp)
{
    int n = 0;

    if (!fp->data[fp->pos]) return NULL;
    while (n < size - 1 && fp->data[fp->pos]) {
        buf[n] = fp->data[fp->pos++];
        if (buf[n++] == '\n') break;
    }
    buf[n] = 0;
    return buf;
}

static int ufs_feof(UFSFILE *fp)   { return fp->data[fp->pos] == 0; }
static int ufs_ferror(UFSFILE *fp) { (void)fp; return 0; }

static void
ufs_fclose(UFSFILE **fp)
{
    free(*fp);
    *fp = NULL;
}

/* ---- the server functions the three sources call ----------------------- */

static HTTPROUTE    routes[4];
static int          nroutes;

static void
add_route(const char *pattern, unsigned char auth)
{
    routes[nroutes].pattern = pattern;
    routes[nroutes].auth    = auth;
    routes[nroutes].pgm     = NULL;
    nroutes++;
}

static void
add_module_route(const char *pattern, unsigned char auth)
{
    add_route(pattern, auth);
    routes[nroutes - 1].pgm = "XYZ";
}

static HTTPROUTE *
http_find_route(HTTPD *unused, const char *path)
{
    int n;

    (void)unused;
    for (n = 0; n < nroutes; n++) {
        if (route_matches(routes[n].pattern, path)) return &routes[n];
    }
    return NULL;
}

static int      status;                 /* 200, 404, 0 = none */
static char     out[8192];
static int      outlen;
static char     headers[1024];
static const char *request_path;

static const HTTPM mime_html = { "html", "text/html", 0 };
static const HTTPM mime_text = { "txt", "text/plain", 0 };

static const HTTPM *
http_mime(const void *path)
{
    const char *ext = strrchr(path, '.');

    return ext && strcmp(ext, ".html") == 0 ? &mime_html : &mime_text;
}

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

static int
http_send(HTTPC *httpc, const UCHAR *buf, int len)
{
    (void)httpc;
    if (outlen + len < (int)sizeof(out)) {
        memcpy(&out[outlen], buf, len);
        outlen += len;
        out[outlen] = 0;
    }
    return len;
}

static UCHAR *
http_get_env(HTTPC *httpc, const void *name)
{
    (void)httpc;
    return strcmp(name, "REQUEST_PATH") == 0 ? (UCHAR *)request_path : NULL;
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
static int http_send_pause(HTTPC *httpc, int *stall) { (void)httpc; (void)stall; return -1; }
static UFS *
http_get_ufs(HTTPC *httpc)
{
    httpc->ufs = &fakeufs;
    return httpc->ufs;
}
/* a session is always to be had here; TSTUFSGN has the other case (#505) */
static int http_ufs_gone(HTTPC *httpc) { (void)httpc; return 0; }
static void http_xlate(UCHAR *buf, int len, const UCHAR *tbl) { (void)buf; (void)len; (void)tbl; }
static void http_etoa(UCHAR *buf, int len) { (void)buf; (void)len; }
static unsigned array_count(void *a) { (void)a; return 0; }
static int __patmat(const void *s, const void *p) { (void)s; (void)p; return 0; }
static int lock(void *what, int how)   { (void)what; (void)how; return 0; }
static int unlock(void *what, int how) { (void)what; (void)how; return 0; }

#define __setsp(sp)     ((UCHAR)(sp))
#define wtof(...)       ((void)0)
#define http_enter(...) ((void)0)
#define http_exit(...)  ((void)0)
#define http_dbgf(...)  ((void)0)

/* ---- the code under test ----------------------------------------------- */

#include "../src/httpopen.c"
#include "../src/httpget.c"
#include "../src/httpfile.c"       /* last: it redefines http_printf */

/* ---- tests ------------------------------------------------------------- */

static HTTPD    httpd;
static HTTPC    httpc;

static void
reset(const char *docroot)
{
    if (httpc.ufp) ufs_fclose(&httpc.ufp);
    memset(&httpc, 0, sizeof(httpc));
    httpc.httpd = &httpd;
    httpc.state = CSTATE_GET;
    strcpy(httpd.docroot, docroot);
    nfiles      = 0;
    nroutes     = 0;
    fopen_calls = 0;
    last_rc     = 0;
    status      = 0;
    outlen      = 0;
    out[0]      = 0;
    headers[0]  = 0;
}

/* a path of len characters that begins with "/" and ends in tail */
static const char *
mkpath(char *buf, size_t len, const char *tail)
{
    size_t  tlen = strlen(tail);
    size_t  n;

    for (n = 0; n < len - tlen; n++) buf[n] = n % 40 ? 'a' : '/';
    strcpy(&buf[len - tlen], tail);
    return buf;
}

/* an entry under the first 255 characters of docroot + path: what a cut
 * name would open */
static void
add_prefix(const char *docroot, const char *path, const char *data)
{
    char    full[4096];

    snprintf(full, sizeof(full), "%s%s", docroot, path);
    full[UFS_PATH_MAX - 1] = 0;
    add_file(full, data);
}

static void
get(const char *path)
{
    request_path = path;
    httpget(&httpc);
}

/* docroot + path of 255 is opened and served, 256 is refused */
static void
boundary(const char *docroot)
{
    char    path[3001];
    size_t  dlen = strlen(docroot);

    printf("--- docroot \"%s\"\n", docroot);

    reset(docroot);
    mkpath(path, 255 - dlen, ".txt");
    add_prefix(docroot, path, "short");
    http_open(&httpc, (const UCHAR *)path, NULL);
    CHECK(httpc.ufp != NULL, "http_open: 255 is opened");

    reset(docroot);
    mkpath(path, 255 - dlen, ".txt");
    add_prefix(docroot, path, "short");
    get(path);
    CHECK_EQ(status, 200, "GET: 255 is served");
    CHECK(strstr(headers, "Content-Length: 5\r\n") != NULL,
          "GET: 255 carries its Content-Length");

    reset(docroot);
    mkpath(path, 256 - dlen, ".txt");
    add_prefix(docroot, path, "short");
    httpc.ssi = 7;
    CHECK(http_open(&httpc, (const UCHAR *)path, &mime_html) == NULL
          && httpc.ufp == NULL, "http_open: 256 is not opened");
    CHECK_EQ(fopen_calls, 0, "http_open: 256 does not reach UFS");
    CHECK_EQ(httpc.ssi, 7, "http_open: 256 leaves the SSI flag alone");

    reset(docroot);
    mkpath(path, 256 - dlen, ".txt");
    add_prefix(docroot, path, "short");
    get(path);
    CHECK_EQ(status, 404, "GET: 256 is not found");

    reset(docroot);
    mkpath(path, 3000, ".txt");
    add_prefix(docroot, path, "short");
    get(path);
    CHECK_EQ(status, 404, "GET: a 3000 character path is not found");
}

/* GET of a directory whose candidate name makes docroot + path full long */
static void
directory(const char *name, size_t full, int want)
{
    const char  *docroot = "/www";
    char        dir[512];
    char        cand[600];
    char        msg[80];

    reset(docroot);
    mkpath(dir, full - strlen(docroot) - strlen(name), "/");
    snprintf(cand, sizeof(cand), "%s%s", dir, name);
    add_prefix(docroot, cand, "page");
    get(dir);
    snprintf(msg, sizeof(msg), "GET directory: %s at %u gives %d",
             name, (unsigned)full, want);
    CHECK_EQ(status, want, msg);
}

/* "name/" names a directory: the file of that name is not opened for it */
static void
trailing_slash(void)
{
    reset("/www");
    add_file("/www/hello.txt", "hello");
    get("/hello.txt/");
    CHECK_EQ(status, 404, "GET: a file name with a slash is not found");
    CHECK(httpc.ufp == NULL, "GET: a file name with a slash opens nothing");
    CHECK_EQ(fopen_calls, 2, "GET: only the two index files are tried");

    reset("/www");
    httpc.state = CSTATE_HEAD;
    add_file("/www/hello.txt", "hello");
    get("/hello.txt/");
    CHECK_EQ(status, 404, "HEAD: a file name with a slash is not found");
}

/* GET "/g/" with the two index files present as given; data is the content
   of the file that must be open, NULL for none */
static void
get_index(int have_index, int have_default, const char *data,
          const char *msg)
{
    if (have_index)   add_file("/www/g/index.html", "index");
    if (have_default) add_file("/www/g/default.html", "default");
    get("/g/");
    CHECK_EQ(status, data ? 200 : 404, msg);
    if (data) {
        CHECK(httpc.ufp != NULL && strcmp(httpc.ufp->data, data) == 0, msg);
    }
    else {
        CHECK(httpc.ufp == NULL, msg);
    }
}

/* an index file under a route of its own */
static void
index_route(void)
{
    reset("/www");
    add_route("/g/index.html", HTTP_AUTH_BASIC);
    get_index(1, 0, NULL, "index file of another route is not served");

    reset("/www");
    add_route("/g/index.html", HTTP_AUTH_BASIC);
    get_index(1, 1, "default", "the next index file is served instead");

    reset("/www");
    add_route("/g/default.html", HTTP_AUTH_BASIC);
    get_index(0, 1, NULL, "default.html of another route is not served");

    reset("/www");
    add_route("/g/index.html", HTTP_AUTH_BASIC);
    add_route("/g/*", HTTP_AUTH_BASIC);
    get_index(1, 0, NULL, "its own route differs from the directory's");

    reset("/www");
    add_route("/g/*", HTTP_AUTH_BASIC);
    get_index(1, 0, "index", "one route for directory and index file");

    reset("/www");
    add_route("/g/index.html", HTTP_AUTH_NONE);
    get_index(1, 0, "index", "a public route of its own");

    /* a module's file is not sent as a static one */
    reset("/www");
    add_module_route("*.html", HTTP_AUTH_NONE);
    get_index(1, 1, NULL, "index files of a module route are not served");
    CHECK_EQ(fopen_calls, 0, "index files of a module route are not opened");

    reset("/www");
    add_module_route("/g/index.html", HTTP_AUTH_NONE);
    get_index(1, 1, "default", "a module's index file is passed over");
}

/* a file UFSD refuses (data NULL) is 403, not 404 (#507) */
static void
refused(void)
{
    char    path[512];

    reset("/www");
    add_file("/www/priv.txt", NULL);
    get("/priv.txt");
    CHECK_EQ(status, 403, "a refused file is 403");

    reset("/www");
    add_file("/www/g/index.html", NULL);
    get("/g/");
    CHECK_EQ(status, 403, "a refused index file is 403");

    reset("/www");
    add_file("/www/g/index.html", NULL);
    add_file("/www/g/default.html", "default");
    get("/g/");
    CHECK_EQ(status, 200, "the next index file is served past a refused one");

    /* http_open() turns these away without asking UFSD: the code of an
       earlier open must not answer for them */
    reset("/www");
    last_rc = UFSD_RC_EACCES;
    httpc.ufs = &fakeufs;
    get("/../priv.txt");
    CHECK_EQ(status, 404, "a path with .. is 404 after a refusal");

    reset("/www");
    last_rc = UFSD_RC_EACCES;
    httpc.ufs = &fakeufs;
    mkpath(path, 300, ".txt");
    get(path);
    CHECK_EQ(status, 404, "a path that does not fit is 404 after a refusal");
}

/* serve a page that includes path; the result is in out[] */
static void
include(const char *path)
{
    static char page[1024];
    int         pass;

    snprintf(page, sizeof(page),
             "[<!--#include virtual=\"%s\" -->]\n", path);
    add_file("/www/page.html", page);
    http_open(&httpc, (const UCHAR *)"/page.html", &mime_html);
    for (pass = 0; pass < 100 && httpc.ufp && httpc.state != CSTATE_DONE; pass++) {
        http_send_file(&httpc, 0);
    }
}

int
main(void)
{
    char    path[512];

    printf("=== HTTPD long static path tests ===\n");

    boundary("/www");
    boundary("");

    directory("index.html", 255, 200);
    directory("index.html", 256, 404);
    directory("default.html", 255, 200);
    directory("default.html", 256, 404);

    trailing_slash();
    index_route();
    refused();

    reset("/www");
    mkpath(path, 251, ".txt");
    add_prefix("/www", path, "INCLUDED");
    include(path);
    CHECK(strstr(out, "INCLUDED") != NULL, "include: 255 is included");

    reset("/www");
    mkpath(path, 252, ".txt");
    add_prefix("/www", path, "INCLUDED");
    include(path);
    CHECK(strstr(out, "INCLUDED") == NULL, "include: 256 is not included");
    CHECK(strstr(out, "we didn't find") != NULL,
          "include: 256 is reported as not found");

    reset("/www");
    return mbt_test_summary("TSTPATH");
}
