/* HTTPPARS.C
** Parse received headers from client.
** Transitions to next state as needed.
*/
#include "httpd.h"
#include "httpform.h"

/* cap on the combined query + POST parameter count (memory-exhaustion DoS):
   each parameter allocates an HTTPV and grows the env array */
#define HTTP_MAX_PARAMS 256

/* QUERY_STRING and POST_STRING hold the query and the form body as received.
   A parameter of this name, in any case, gets no variable of its own: it
   would replace them, variable names being compared without case (#535). */
#define PARAM_RESERVED  "STRING"

static int http_set_post_env(HTTPC *httpc, const UCHAR *name, const UCHAR *value);

/* http_parse() - client state CSTATE_PARSE
** Parse header in the client buffer and create variables from
** the values we encounter.
** Transition to the next state depending on the HTTP method
** we find in the request headers (GET, HEAD, POST, ...).
*/
extern int
httppars(HTTPC *httpc)
{
    int     rc      = 0;
    UCHAR   *buf    = httpc->buf;
    int     len     = CBUFSIZE-1;
    int     pos     = 0;
    int     datalen = 0;
    int     nparam  = 0;
    UCHAR   *p;
    int     salen;
    struct sockaddr sa;
    UCHAR   tmp[80];

    http_enter("httppars()\n");

    /* parse the REQUEST_URI */
    p = http_get_env(httpc, "REQUEST_URI");
    if (!p) goto failed;

    // wtof("%s: REQUEST_URI=\"%s\"", __func__, p);

    /* prepare for query variables */
    strcpyp(buf, CBUFSIZE, p, 0);
    // wtof("%s: buf=\"%s\"", __func__, buf);

    p = strchr(buf, '?');   /* any query variables? */
    if (p) {
        /* we have query variables */
        /* create "QUERY_STRING" environment variable */
        if (http_set_env(httpc, "QUERY_STRING", p+1)) goto failed;

        /* append a trailing "&" so the loop terminates the last field
           (position-based, no strcat rescan) */
        {
            size_t qn = strlen(buf);
            if (qn < CBUFSIZE - 1) { buf[qn] = '&'; buf[qn+1] = 0; }
        }
        *p++ = 0;           /* "?" -> 0 byte */
        buf = p;            /* start of query variables */
        for (p=strchr(buf,'&'); p; buf=&buf[pos], p=strchr(buf,'&')) {
            *p++ = 0;
            pos = (int)(p - buf);
            if (!buf[0]) continue;  /* "&&" or trailing "&" */
            if (++nparam > HTTP_MAX_PARAMS) goto badrequest;

            p = strchr(buf,'=');
            if (p) *p++=0;  /* "=" -> 0 byte */
            if (http_cmp(buf, PARAM_RESERVED)==0) continue;
            if (!p) {
                if (http_set_query_env(httpc, buf, "")) goto failed;
            }
            else {
				p = http_decode(p);
                if (http_set_query_env(httpc, buf, p)) goto failed;
            }
        }
    }

    /* decode the uri and create REQUEST_PATH.  The path has its own decoder:
       a "+" in it is a plus, not the space it means in a query value. */
    buf = http_decode_path(httpc->buf);
    
    // wtof("%s: REQUEST_PATH=\"%s\"", __func__, buf);
    
    if (http_set_env(httpc, "REQUEST_PATH", buf)) goto failed;

    /* create server variables for this client */
    salen = sizeof(sa);
    memset(&sa, 0, sizeof(sa));
    if (getsockname(httpc->socket, &sa, &salen)==0) {

        p = sa.sa_data;
        sprintf(tmp, "%d.%d.%d.%d", p[2], p[3], p[4], p[5]);
        if (http_set_env(httpc, "SERVER_ADDR", tmp)) goto failed;

        sprintf(tmp, "%d", ((p[0] << 8) + p[1]));
        if (http_set_env(httpc, "SERVER_PORT", tmp)) goto failed;
    }

    if (http_set_env(httpc, "SERVER_PROTOCOL", "HTTP/1.1")) goto failed;
    
    snprintf(tmp, sizeof(tmp), "HTTPD/%s", httpc->httpd->version);
    if (http_set_env(httpc, "SERVER_SOFTWARE", tmp)) goto failed;

    /* select next state based on request method.  A method is case
       sensitive (RFC 9110 9.1): "get" is not "GET", and falls through to the
       405 below. */
    p = http_get_env(httpc, "REQUEST_METHOD");
    if (!p) goto failed;

    if (strcmp(p, "DELETE")==0) {
        httpc->state = CSTATE_DELETE;
        goto nodata;
    }
    if (strcmp(p, "GET")==0) {
        httpc->state = CSTATE_GET;
        goto nodata;
    }
    if (strcmp(p, "HEAD")==0) {
        httpc->state = CSTATE_HEAD;
        goto nodata;
    }
    if (strcmp(p, "PUT")==0) {
        httpc->state = CSTATE_PUT;
        /* Technically there is more data but we don't process that 
         * data in the HTTPD server. Instead we allow CGI programs
         * that allow the PUT method to processes the remaining
         * data still unread from the socket.
         */
        goto nodata;
    }
    if (strcmp(p, "POST")==0) {
        httpc->state = CSTATE_POST;
        goto postdata;
    }

    /* method not allowed — RFC 7231 §6.5.5 */
    httpc->keepalive = 0; /* unread body would poison next request */
    http_resp(httpc, 405);
    http_printf(httpc, "Cache-Control: no-store\r\n");
    http_printf(httpc, "Content-Type: text/plain\r\n");
    http_printf(httpc, "\r\n");
    http_printf(httpc, "405 Method Not Allowed\n");
    httpc->state = CSTATE_DONE;
    goto quit;

failed:
    /* most likely a bad request, reset the connection */
    httpc->state = CSTATE_RESET;
    goto quit;

badrequest:
    /* malformed request (bad Content-Length) or too many parameters: emit a
       proper 400 and close (the connection state may be inconsistent) */
    httpc->keepalive = 0;
    http_resp(httpc, 400);
    http_printf(httpc, "Cache-Control: no-store\r\n");
    http_printf(httpc, "Content-Type: text/plain\r\n");
    http_printf(httpc, "\r\n");
    http_printf(httpc, "400 Bad Request\n");
    httpc->state = CSTATE_DONE;
    goto quit;

postdata:
    /* classify the request body (RFC 7230 §3.3.3) before reading it */
    {
        const UCHAR *cl = http_get_env(httpc, "HTTP_CONTENT-LENGTH");
        int          te = (http_get_env(httpc, "HTTP_TRANSFER-ENCODING") != NULL);
        long         clen = 0;

        switch (httpbody(cl, te, CBUFSIZE-1, &clen)) {
        case HTTP_BODY_TOO_LARGE:
            /* A module route reads its own body off the socket (the same way
               it reads a PUT body), so a body larger than this buffer is not
               ours to refuse: leave it unread.  The auth gate still runs
               before the module does, and keep-alive is off (nodata), so an
               unauthenticated client gets its 401 and the connection closes. */
            {
                const char *rpath = http_get_env(httpc, "REQUEST_PATH");
                const HTTPROUTE *route = rpath ?
                    http_find_route(httpc->httpd, rpath) : NULL;

                if (route && route->pgm) goto nodata;
            }

            /* any other route: reject, leave it unread, close */
            httpc->keepalive = 0;
            http_resp(httpc, 413);
            http_printf(httpc, "Cache-Control: no-store\r\n");
            http_printf(httpc, "Content-Type: text/plain\r\n");
            http_printf(httpc, "\r\n");
            http_printf(httpc, "413 Payload Too Large\n");
            httpc->state = CSTATE_DONE;
            goto quit;
        case HTTP_BODY_BAD:
            goto badrequest;        /* malformed Content-Length */
        case HTTP_BODY_NONE:
            /* no body to read (no CL & no TE, CL 0, or a chunked body we do
               not decode here) -- don't block on a recv that won't complete */
            goto nodata;
        default:                    /* HTTP_BODY_READ */
            datalen = (int)clen;    /* bytes to read (1..CBUFSIZE-1) */
            break;
        }
    }

    /* what type of POST data do we have */
    p = http_get_env(httpc, "HTTP_CONTENT-TYPE");
    if (!p) goto nodata;

    // wtof("%s: HTTP_CONTENT-TYPE=\"%s\"", __func__, p);

    /* if not form data then leav it alone */
    if (!httpform(p)) goto postother;

    /* retrieve the form data and decode into "POST_..." variables.  Read at
       most the declared Content-Length so we never slurp bytes belonging to a
       pipelined next request (single non-blocking recv -- see S7 scope). */
    memset(httpc->buf, 0, CBUFSIZE);
    buf = httpc->buf;
    len = datalen;
    rc = recv(httpc->socket, buf, len, 0);
    if (rc < 0) goto failed;
    
    // wtodumpf(buf, rc, "%s recv()", __func__);
    
    http_atoe(buf, rc);
    buf[rc] = 0;

    // wtof("%s: recv() rc=%d buf=\"%s\"", __func__, rc, buf);
    
    /* create "POST_STRING" environment variable */
    if (http_set_env(httpc, "POST_STRING", buf)) goto failed;

    /* parse string into "POST_..." variables; append a trailing "&" so the
       loop terminates the last field (position-based, no strcat rescan) */
    {
        size_t pn = strlen(buf);
        if (pn < CBUFSIZE - 1) { buf[pn] = '&'; buf[pn+1] = 0; }
    }
    for (p=strchr(buf,'&'); p; buf=&buf[pos], p=strchr(buf,'&')) {
        *p++ = 0;
        pos = (int)(p - buf);
        if (!buf[0]) continue;  /* "&&" or trailing "&" */
        if (++nparam > HTTP_MAX_PARAMS) goto badrequest;

        p = strchr(buf,'=');
        if (p) *p++=0;      /* "=" -> 0 byte */
        if (http_cmp(buf, PARAM_RESERVED)==0) continue;
        if (!p) {
            if (http_set_post_env(httpc, buf, "")) goto failed;
        }
        else {
            http_decode(p);
            if (http_set_post_env(httpc, buf, p)) goto failed;
        }
    }
    goto nodata;

postother:
    /* some other POST data to be received -- read at most Content-Length */
    memset(httpc->buf, 0, CBUFSIZE);
    buf = httpc->buf;
    len = datalen;
    rc = recv(httpc->socket, buf, len, 0);
    if (rc < 0) goto failed;
    
    // wtodumpf(buf, rc, "%s recv()", __func__);
    
    http_atoe(buf, rc);
    buf[rc] = 0;

    // wtof("%s: recv() rc=%d buf=\"%s\"", __func__, rc, buf);
    
    /* create "POST_STRING" environment variable */
    if (http_set_env(httpc, "POST_STRING", buf)) goto failed;

nodata:
    /* if the request had a body we didn't read, disable keep-alive
       to prevent body data from poisoning the next request */
    if (http_get_env(httpc, "HTTP_CONTENT-LENGTH") ||
        http_get_env(httpc, "HTTP_TRANSFER-ENCODING"))
        httpc->keepalive = 0;

    /* no more expected data from client */
    memset(httpc->buf, 0, CBUFSIZE);
    httpc->len = 0;
    httpc->pos = 0;
    rc = 0;

quit:
    httpc->subtype = 0;
    httpc->substate = 0;
    http_exit("httppars(), rc=%d\n", rc);
    return rc;
}


static int
http_set_post_env(HTTPC *httpc, const UCHAR *name, const UCHAR *value)
{
    char        newname[256];

    snprintf(newname, sizeof(newname), "POST_%s", name);

    return http_set_env(httpc, newname, value);
}
