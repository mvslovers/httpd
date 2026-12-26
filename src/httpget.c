/* HTTPGET.C
** Process GET request
** Transitions to next state as needed.
*/
#include "httpd.h"
#include "httpdmsg.h"

typedef enum ctype  CTYPE;
enum ctype {
    CTYPE_UNKNOWN=0,
    CTYPE_BINARY,
    CTYPE_TEXT
};

/* UFSD answered the open with "not you": the user of the request has no right
   to the file (EACCES) or the session may not do it at all (EPERM).  That is
   a 403, not a missing file (#507). */
static int
open_denied(HTTPC *httpc, const UCHAR *path)
{
    int urc;

    /* http_open() turns a path with ".." or one that does not fit away
       before it asks UFSD, so the last code of the session is not this
       open's */
    if (!httpc->ufs || strstr(path, "..") ||
        strlen(httpc->httpd->docroot) + strlen(path) >= UFS_PATH_MAX)
        return 0;
    urc = ufs_last_rc(httpc->ufs);
    return urc == UFSD_RC_EACCES || urc == UFSD_RC_PERM;
}

static int
forbidden(HTTPC *httpc)
{
    int rc;

    rc = http_resp(httpc, 403);
    if (rc) return rc;
    rc = http_printf(httpc, "Cache-Control: no-store\r\n");
    if (rc) return rc;
    rc = http_printf(httpc, "Content-Type: text/plain\r\n");
    if (rc) return rc;
    rc = http_printf(httpc, "\r\n");
    if (rc) return rc;
    return http_printf(httpc, "403 Forbidden\n");
}

/* an index file of a module route is not sent as a static file, and one under
   a route with a policy of its own is served only as a request of that route */
static int
index_served(HTTPC *httpc, const UCHAR *dir, const UCHAR *index)
{
    const HTTPROUTE *own = http_find_route(httpc->httpd, (const char *)index);

    if (!own) return 1;
    if (own->pgm) return 0;
    return own->auth == HTTP_AUTH_NONE ||
           own == http_find_route(httpc->httpd, (const char *)dir);
}

/* The document could not be looked up because the UFS session did not open
** (#505): UFSD is not running or it is another level.  That is not a missing
** document, and it is not for this side to say which of the two it is. */
static int
resp_ufs_unavailable(HTTPC *httpc)
{
    int rc;

    rc = http_resp(httpc, 503);
    if (rc) return rc;
    rc = http_printf(httpc, "Cache-Control: no-store\r\n");
    if (rc) return rc;
    rc = http_printf(httpc, "Content-Type: text/plain\r\n");
    if (rc) return rc;
    rc = http_printf(httpc, "\r\n");
    if (rc) return rc;
    return http_printf(httpc, "503 file system not available: "
                              "UFSD not reachable or a different level\n");
}

extern int
httpget(HTTPC *httpc)
{
    int         rc      = 0;
    UCHAR       *path;
    UCHAR       *open_path = NULL;
    const HTTPM *mime;
    FILE        *fp;
    int 		len;
    int         denied = 0;
    UCHAR       buf[300];

    http_enter("httpget()\n");
    // wtof("%s: enter", __func__);

    if (httpc->subtype!=CTYPE_UNKNOWN) goto known;

    /* first time here, get the mime for this document */
    path = http_get_env(httpc, "REQUEST_PATH");
    http_dbgf("Path:\"%s\"\n", path);

    // wtof("%s: path=\"%s\"", __func__, path);

    /* REQUEST_PATH may be absent (NULL) or empty; http_cmp() and the
       path[len-1] index below both assume a non-empty string, so reject
       here before touching it */
    if (!path || !*path) {
        rc = http_resp_not_found(httpc, path);
        httpc->state = CSTATE_DONE;
        goto quit;
    }

    /* A path ending in "/" names a directory: try index.html / default.html,
       never the name itself (UFS would take "file/" for the file) */
    len = strlen(path);
    if (path[len-1]!='/') {
        /* try to open path from UFS */
        mime = http_mime(path);
        open_path = path;
        fp = http_open(httpc, path, mime);
        if (fp || httpc->ufp) goto okay;
        if (open_denied(httpc, open_path)) denied = 1;
    }
    else {
        /* path is client-controlled and bounded only by CBUFSIZE (4000),
           not by sizeof(buf); reject candidates that would not fit the
           appended index filename rather than overflowing buf[] */
        if (len + sizeof("default.html") > sizeof(buf)) {
            rc = http_resp_not_found(httpc, path);
            httpc->state = CSTATE_DONE;
            goto quit;
        }
        memcpy(buf, path, len);
        strcpy(&buf[len], "index.html");
        if (index_served(httpc, path, buf)) {
            mime = http_mime(buf);
            open_path = buf;
            fp = http_open(httpc, buf, mime);
            if (fp || httpc->ufp) goto okay;
            if (open_denied(httpc, open_path)) denied = 1;
        }

        strcpy(&buf[len], "default.html");
        if (index_served(httpc, path, buf)) {
            mime = http_mime(buf);
            open_path = buf;
            fp = http_open(httpc, buf, mime);
            if (fp || httpc->ufp) goto okay;
            if (open_denied(httpc, open_path)) denied = 1;
        }
    }

    /* a file the user may not read: 403, whatever the other candidates said */
    if (denied) {
        rc = forbidden(httpc);
        httpc->state = CSTATE_DONE;
        goto quit;
    }

    /* No session to be had: the lookup never happened, so this is not "file
       not found".  A session whose identity UFSD refuses stays a 404
       (HTTPD046E, #507), and so does a server started without UFS. */
    if (http_ufs_gone(httpc)) {
        rc = resp_ufs_unavailable(httpc);
        httpc->state = CSTATE_DONE;
        goto quit;
    }

    /* file not found */
    rc = http_resp_not_found(httpc, path);
    httpc->state = CSTATE_DONE;
    goto quit;

okay:
    httpc->fp = fp;
    httpc->len = 0;
    httpc->pos = 0;
    httpc->sent = 0;

    /* Successful request */
    rc = http_resp(httpc,200);
    if (rc) goto die;
#if 1
	/* don't allow the browser to cache our html documents */
	if (strstr(mime->type, "html") ||
		__patmat(path, "*.html")) {
		rc = http_printf(httpc, "Cache-Control: no-store\r\n");
		if (rc) goto die;
	}
#endif
    rc = http_printf(httpc, "Content-Type: %s\r\n", mime->type);
    if (rc) goto die;

    /* the mvsMF Desktop runs from this DOCROOT; keep the browser from
    ** second-guessing the declared type (#209) */
    rc = http_printf(httpc, "X-Content-Type-Options: nosniff\r\n");
    if (rc) goto die;

    /* Content-Length for static UFS files, chunked for SSI */
    if (!httpc->ssi && httpc->ufp) {
        UFS *ufs = http_get_ufs(httpc);
        if (ufs) {
            UFSDLIST st;
            UCHAR ufspath[UFS_PATH_MAX];
            /* open_path is the name http_open() accepted, so it fits */
            snprintf((char *)ufspath, sizeof(ufspath), "%s%s",
                     httpc->httpd->docroot, open_path);
            if (ufs_stat(ufs, (const char *)ufspath, &st) == 0
                && st.filesize > 0) {
                rc = http_printf(httpc, "Content-Length: %u\r\n",
                                 st.filesize);
                if (rc) goto die;
                httpc->content_length_set = 1;
            }
        }
    }

    /* end of headers — httpprtv auto-injects Transfer-Encoding: chunked
       for HTTP/1.1 clients when Content-Length was not set */
    rc = http_printf(httpc, "\r\n");
    if (rc) goto die;

    /* indicate type of document being sent */
    if (mime->binary) {
        httpc->subtype=CTYPE_BINARY;
    }
    else {
        httpc->subtype=CTYPE_TEXT;
    }

    /* HEAD gets the headers GET would send and nothing after them; the
       caller moves the client on to CSTATE_DONE (#399) */
    if (httpc->state == CSTATE_HEAD) goto quit;

known:
    switch(httpc->subtype) {
    case CTYPE_BINARY:
        rc = http_send_binary(httpc);
        break;
    case CTYPE_TEXT:
        rc = http_send_text(httpc);
        break;
    default:
        wtof(MSG_BAD_SUBTYPE, httpc->subtype);
        rc = http_resp_internal_error(httpc);
        if (!rc) {
            rc = http_printf(httpc,
                "Unexpected subtype %d in httpget()", httpc->subtype);
        }
        httpc->state = CSTATE_DONE;
        break;
    }
    goto quit;

die:
    httpc->state = CSTATE_CLOSE;

quit:
    http_exit("httpget()\n");
    return rc;
}
