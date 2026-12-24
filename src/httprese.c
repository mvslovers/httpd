/* HTTPRESE.C
** Reset client handle
** Transitions to next client state.
*/
#include "httpd.h"
#include "httpuid.h"

extern int
httprese(HTTPC *httpc)
{
    int         rc = 0;
    unsigned    n;
    unsigned    count;

    http_enter("httprese()\n");

    /* closes the record of the request that just ended and, on a kept-alive
       connection, opens the next one (#350) */
    if (HTTP_TRACING(httpc)) httptrc_next(httpc, httpc->keepalive);

    if (httpc->env) {
        /* free variables */
        count = array_count(&httpc->env);
        /* no NULL slot below count (internals/development.md, "Dynamic arrays"),
           and no need to blank a slot the array_free() below releases -- that
           store was the one place in the server that put a NULL inside a live
           array, which is where the belief in holes came from (#229). */
        for(n=0;n<count;n++) {
            free(httpc->env[n]);
        }
        array_free(&httpc->env);
    }

	httpc->cred = NULL;
    httpc->len = 0;
    httpc->pos = 0;
    httpc->sent = 0;
    /* httppcgi() reads resp == 0 as "no status line sent yet"; left at the
       previous request's status, a module abend on the next request of
       this connection sent its 503 text with no status line (#307). */
    httpc->resp = 0;
    httpc->subtype = 0;
    httpc->substate = 0;
    httpc->chunked = 0;
    httpc->content_length_set = 0;
    httpc->rdw = 0;
    memset(httpc->buf, 0, CBUFSIZE);

    /* The session serves the next request of this connection too, and what
       UFSD was last told about its identity stays: set it to nobody, so no
       request starts as the user of the one before (#507).  When that fails
       the identity is not known and the session goes; the next request opens
       a new one. */
    if (httpc->ufs) {
        if (httpuid_nobody(httpc->ufs) != 0) http_drop_ufs(httpc);
    }

    if (httpc->keepalive) {
        /* keep connection open for next request */
        httpc->request_count++;
        httpc->keepalive = 0;
        httpc->start = 0.0;
        httpc->end = 0.0;
        httpsecs(&httpc->start);
        httpc->state = CSTATE_IN;
    } else {
        httpc->start = 0.0;
        httpc->end = 0.0;
        httpc->state = CSTATE_CLOSE;
    }

    http_exit("httprese(), rc=%d\n", rc);
    return rc;
}
