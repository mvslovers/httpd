/* HTTPPC.C
** Process client
*/
#include "httpd.h"
#include "httpdmsg.h"
#include "httpracf.h"
#include "httppchk.h"

static void auth_gate(HTTPC *httpc, HTTPROUTE *route);
static int  auth_required_response(HTTPC *httpc, UCHAR mode);
static int  forbidden_response(HTTPC *httpc);
static int  noprofile_response(HTTPC *httpc);
static void bad_path_response(HTTPC *httpc);
static int  is_asset_exempt(const char *path);

/* http_process_client() */
int
httppc(HTTPC *httpc)
{
	HTTPD 	*httpd 		= httpc->httpd;
    int     rc  		= 0;
    char    *path;
    HTTPROUTE	*route;

#if 0
    http_enter("http_process_client()\n");
#endif
    if (!httpc) goto quit;

    /* check for busy client */
    if (http_is_busy(httpc)) {
        goto quit;
    }

    /* mark this client as busy */
    if (http_set_busy(httpc)) {
        wtof(MSG_SET_BUSY_FAILED);
        goto quit;
    }

    if (httpc->state==CSTATE_IN) {
        http_in(httpc);
        if (HTTP_TRACING(httpc)) httptrc_mark(httpc, TM_REQ);
    }
    if (httpc->state==CSTATE_PARSE) {
        http_parse(httpc);
        if (HTTP_TRACING(httpc)) httptrc_mark(httpc, TM_PARSE);
    }

    /* the state should be GET, HEAD, PUT, or POST at this point */
    switch(httpc->state) {
    case CSTATE_GET:    /* process GET request          */
    case CSTATE_HEAD:   /* process HEAD request         */
    case CSTATE_PUT:    /* process PUT request          */
    case CSTATE_POST:   /* process POST request         */
    case CSTATE_DELETE: /* process DELETE request       */
        path = http_get_env(httpc, "REQUEST_PATH");
#if 0
		wtof("httpc.c: path=\"%s\"", path ? path : "(null)");
#endif
        /* resolve the client credential for this request into httpc->cred:
           Sec-Token / LtpaToken2 cookie, Bearer, or Basic (see
           http_resolve_credential) */
        http_resolve_credential(httpc);
        if (HTTP_TRACING(httpc)) httptrc_mark(httpc, TM_CRED);

        /* find the route (MOD= CGI or LOC= static prefix) owning this path */
        route = path ? http_find_route(httpd, path) : NULL;

        /* only a path in plain form goes on (httppchk.h) */
        if (path && !httppchk(path, route && route->pgm ? route->path : NULL)) {
            bad_path_response(httpc);
            goto check_done;
        }

        /* /login and /logout are the auth UI endpoints: always dispatch them,
           in every mode, so an AUTH=FORM challenge can never lock itself out */
        if (path && (http_cmp(path, "/login")==0 ||
                     http_cmp(path, "/logout")==0)) {
            rc = httpcred(httpc);
            goto check_done;
        }

        /* 2-stage gate (authenticate -> 401, authorize -> 403), applied
           uniformly to CGI and static routes before anything is served.
           Login-page assets (/login.*, /favicon.*) stay reachable on a read
           request so an AUTH=FORM challenge can load its own page. */
        {
            int exempt = is_asset_exempt(path) &&
                         (httpc->state == CSTATE_GET ||
                          httpc->state == CSTATE_HEAD);
            if (!exempt) {
                auth_gate(httpc, route);
                if (httpc->state == CSTATE_DONE) goto check_done;
            }
        }

        if (HTTP_TRACING(httpc)) httptrc_mark(httpc, TM_ROUTE);

        /* CGI dispatch -- only routes that carry a program (pgm != NULL).
           A LOC= route has pgm == NULL and falls through to static serving. */
        if (route && route->pgm) {
            /* extension-based CGI (pattern starts with "*."):
               set SCRIPT_FILENAME = docroot + request path */
            if (route->path[0] == '*' && route->path[1] == '.') {
                char scriptfile[384];
                snprintf(scriptfile, sizeof(scriptfile), "%s%s",
                         httpd->docroot, path);
                /* every other http_set_env() caller checks; dispatching the
                   CGI without SCRIPT_FILENAME would run it against no file at
                   all, so fail the request instead of guessing (#162) */
                if (http_set_env(httpc, "SCRIPT_FILENAME", scriptfile)) {
                    http_resp_internal_error(httpc);
                    httpc->state = CSTATE_DONE;
                    goto check_done;
                }
            }

            /* path needs to be processed by external program */
            rc = http_process_route(httpc, route);
            goto check_done;
        }

        /* not a CGI: serve statically (route was NULL or a LOC policy route,
           already gated above) */
        if (httpc->state == CSTATE_GET) {
            /* process GET request          */
            http_get(httpc);
        }
        else if (httpc->state == CSTATE_HEAD) {
            /* process HEAD request         */
            http_head(httpc);
        }
        else if (httpc->state == CSTATE_PUT) {
            /* process PUT request          */
            http_put(httpc);
        }
        else if (httpc->state == CSTATE_POST) {
            /* process POST request         */
            http_put(httpc);
        }
        else if (httpc->state == CSTATE_DELETE) {
            /* process DELETE request       */
            http_delete(httpc);
        }
        break;
    }

check_done:
    if (httpc->state==CSTATE_DONE) {
        http_done(httpc);
    }
    if (httpc->state==CSTATE_REPORT) {
        http_report(httpc);
    }
    if (httpc->state==CSTATE_RESET) {
        http_reset(httpc);
    }

    /* remove client from busy array */
    if (http_reset_busy(httpc)) {
        http_dbgf("Error removing client from busy array\n");
    }

quit:
#if 0
    http_exit("http_process_client()\n");
#endif
    return rc;
}

/*
** bad_path_response() - the request path is not in plain form.  400 and close,
** as httppars() answers a request it cannot take.
*/
static void
bad_path_response(HTTPC *httpc)
{
	httpc->keepalive = 0;
	http_resp(httpc, 400);
	http_printf(httpc, "Cache-Control: no-store\r\n");
	http_printf(httpc, "Content-Type: text/plain\r\n");
	http_printf(httpc, "\r\n");
	http_printf(httpc, "400 Bad Request\n");
	httpc->state = CSTATE_DONE;
}

/*
** is_asset_exempt() - login-page assets that must load even when a wildcard
** route would otherwise gate them, so an AUTH=FORM challenge can render its
** page.  (/login and /logout themselves are dispatched before the gate.)
*/
static int
is_asset_exempt(const char *path)
{
	if (!path) return 0;
	if (__patmat(path, "/login.*"))   return 1;
	if (__patmat(path, "/favicon.*")) return 1;
	return 0;
}

/*
** auth_gate() - per-route 2-stage authorization gate, run in the pipeline
** before a file is served or a CGI is dispatched (uniform for both):
**   Stage 1 (authenticate): does the route require an identity?  If so and the
**     client is not authenticated -> 401 (challenge per the route's AUTH mode).
**   Stage 2 (authorize): if the route sets RES=class:resource, RACHECK it under
**     the client's ACEE (racf_auth, see Stage 2) -> 403 on deny.
** On 401/403 the response is emitted and httpc->state is set to CSTATE_DONE;
** the caller detects that and stops.
**
** route == NULL is a path no MOD=/LOC= line claimed, and it is public: since
** #105 a request is gated because a route says so and for no other reason.
** There is no global policy left to fall back to, and nothing to fall back
** FROM either -- an unmatched path never carried a policy to lose.  Serving a
** docroot that should not be public is a LOC= line with a wildcard path and an
** AUTH= mode, which is a route and therefore visible in /.dsrv, unlike the
** LOGIN bitmask it replaces.
*/
static void
auth_gate(HTTPC *httpc, HTTPROUTE *route)
{
	UCHAR	mode   = route ? route->auth : HTTP_AUTH_NONE;
	int		authed = (httpc->cred && httpc->cred->id.addr == httpc->addr);
	int		need_authn;

	/* Stage 1: does this route require authentication?  Four concrete modes,
	   no "unset" -- httpprm resolves a line that named no AUTH= before the
	   policy ever reaches the route (see ROUTE_POLICY.has_auth). */
	need_authn = (mode != HTTP_AUTH_NONE);

	/* a RACF resource gate (RES=) always needs an identity to check against.
	   Redundant for a route the Parmlib built -- parse_kv_tail() already gave
	   a RES=-without-AUTH= route a challenge mode -- but kept because a route
	   can also be registered through the httpx vector, where nothing does. */
	if (route && route->resclass && mode != HTTP_AUTH_NONE) {
		need_authn = 1;
	}

	if (need_authn && !authed) {
		auth_required_response(httpc, mode);
		return;
	}

	/* Stage 2: authorize the resource under the client's ACEE.  Skipped for
	   AUTH=NONE (a public route has no identity to check -> NONE wins).

	   The rc is read raw (not through http_check_auth(), which folds SAF's
	   "no profile" rc 4 into 0 for the modules that call it) because the
	   gate must be able to tell rc 4 from rc 0: with RES_NOPROFILE=DENY a
	   missing profile refuses (#351).  httpracr() holds the table; with the
	   default it allows 0 and 4 and denies the rest, as the gate always has,
	   and -1 (no ACEE) is a denial.  Do NOT replace it with a <= 4 test --
	   that reads -1 as allowed. */
	if (route && route->resclass && route->resname && authed &&
	    mode != HTTP_AUTH_NONE) {
		ACEE	*acee    = httpc->cred->acee;
		int		noprof   = httpc->httpd->cfg_res_noprof;
		int		rc       = acee ? racf_auth(acee, route->resclass,
		                                    route->resname, route->resattr)
		                        : -1;
		int		verdict  = httpracr(rc, noprof);

		if (verdict == HTTP_RACF_V_NOPROF) {
			http_dbgf("auth_gate(%s:%s) rc=4: no profile, RES_NOPROFILE=DENY,"
			          " refused\n", route->resclass, route->resname);
			noprofile_response(httpc);
		}
		else if (verdict != HTTP_RACF_V_ALLOW) {
			forbidden_response(httpc);
		}
		else if (rc == HTTP_RACF_NOTPROT) {
			http_dbgf("auth_gate(%s:%s) rc=4: resource not protected,"
			          " access allowed\n", route->resclass, route->resname);
		}
	}
}

/*
** auth_required_response() - the request needs a login but isn't authenticated.
** The challenge follows the route's AUTH mode:
**   TOKEN   -> bare 401, never a challenge, whatever the client sent (#121)
**   BASIC   -> 401 + WWW-Authenticate: Basic (suppressed for XHR clients that
**              send the z/OSMF CSRF marker -- see the emit below)
**   FORM    -> the interactive HTML login form
** Always ends with httpc->state == CSTATE_DONE so the pipeline stops.
**
** None of this decides which credentials are ACCEPTED -- http_resolve_credential()
** has already tried every source before the route was even looked up.  A
** TOKEN route still authenticates a plain `curl -u user:pass` exactly like a
** BASIC one; it just never advertises that it would.
*/
static int
auth_required_response(HTTPC *httpc, UCHAR mode)
{
	int	challenge;

	/* FORM is the only mode that answers with a page instead of a 401.  BASIC
	   and TOKEN are the only others that can arrive -- NONE never sets
	   need_authn, and since #105 there is no unset mode to guess for. */
	if (mode == HTTP_AUTH_FORM) {
		return httpcred(httpc);              /* renders the form, sets DONE */
	}

	/* Whether to advertise a challenge at all.
	   TOKEN is the server-declared API marker (#121): never challenge, and do
	   NOT consult the request -- an operator marked this route as machine-facing
	   and that must not depend on what a client happens to send.
	   For BASIC the older heuristic from #120 still applies: omit the
	   challenge for XHR clients identifying via the z/OSMF CSRF marker.  A
	   WWW-Authenticate makes the browser pop its native credential dialog, and
	   the Basic credentials it then caches outlive the token session, defeating
	   token logout (#119).  Genuine Basic clients (curl -u, Zowe) send
	   credentials preemptively and never needed the challenge; a plain browser
	   navigation (no marker) still gets it. */
	challenge = (mode != HTTP_AUTH_TOKEN) &&
	            (http_get_env(httpc, "HTTP_X-CSRF-ZOSMF-HEADER") == NULL);

	http_resp(httpc, 401);
	if (challenge) {
		/* The realm names the system, not the product: the SMF ID by default
		   (#191), or the Parmlib's REALM value (#193) -- settled once in
		   http_config(), so it is always non-NULL here.  It is what the
		   browser shows the user, and together with the origin it is the key it
		   caches the credentials under -- so a constant would make every httpd
		   on the network one shared protection space. */
		http_printf(httpc, "WWW-Authenticate: Basic realm=\"%s\"\r\n",
		            httpc->httpd->cfg_realm);
	}
	http_printf(httpc, "Cache-Control: no-store\r\n");
	http_printf(httpc, "Content-Type: text/plain\r\n");
	http_printf(httpc, "\r\n");
	http_printf(httpc, "401 Unauthorized\n");
	httpc->state = CSTATE_DONE;
	return 0;
}

/*
** forbidden_response() - the client is authenticated but the route's RES=
** resource check denied access.  403 + short body; ends at CSTATE_DONE.
*/
static int
forbidden_response(HTTPC *httpc)
{
	http_resp(httpc, 403);
	http_printf(httpc, "Cache-Control: no-store\r\n");
	http_printf(httpc, "Content-Type: text/plain\r\n");
	http_printf(httpc, "\r\n");
	http_printf(httpc, "403 Forbidden\n");
	httpc->state = CSTATE_DONE;
	return 0;
}

/*
** noprofile_response() - the route's RES= resource has no profile and the
** server runs with RES_NOPROFILE=DENY (#351).  403 like any other refusal
** (the client is known, the answer is "not for you"), with a body that names
** the cause for whoever operates the server -- and nothing else: the class and
** resource name stay in HTTPD426W and the DEBUG trace, not on the wire.
*/
static int
noprofile_response(HTTPC *httpc)
{
	http_resp(httpc, 403);
	http_printf(httpc, "Cache-Control: no-store\r\n");
	http_printf(httpc, "Content-Type: text/plain\r\n");
	http_printf(httpc, "\r\n");
	http_printf(httpc, "403 Forbidden: no RACF profile protects this resource\n");
	httpc->state = CSTATE_DONE;
	return 0;
}
