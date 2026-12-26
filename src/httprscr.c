/* HTTPRSCR.C
** Set httpc->cred from the credentials a request carries.  Moved out of
** httppc.c so the order of the sources can be tested without the request
** pipeline (test/mvs/tstfadr.c).
*/
#include "httpd.h"

/*
** scrub() - overwrite a password buffer that is about to go out of scope.  A
** compiler may drop a memset() there; stores through a volatile pointer are
** observable, so they stay.
*/
static void
scrub(void *buf, size_t len)
{
	volatile unsigned char *p = buf;

	while (len--) *p++ = 0;
}

/*
** maxage_secs() - the configured hard credential max-age in seconds, 0 when
** it is switched off (#118).  Parmlib carries it in minutes.
*/
static unsigned
maxage_secs(HTTPD *httpd)
{
	return httpd ? (unsigned) httpd->cfg_session_maxage * 60 : 0;
}

/*
** token_to_cred() - resolve a session-token string for this request (NULL on
** a miss).  The decision is httptkcr()'s; this adds the configured max-age.
*/
static CRED *
token_to_cred(HTTPC *httpc, const char *b64)
{
	return httptkcr(b64, maxage_secs(httpc->httpd), httpc->addr);
}

/*
** http_resolve_credential() - set httpc->cred from the request, trying each
** credential source in turn (an accepted token and cred_login() refresh
** cred->last, M2, so activity keeps the session alive):
**   1. Sec-Token cookie                       (form / POST login)
**   2. LtpaToken2 cookie                       (z/OSMF token; mvsMF's authenticate
**                                               endpoint hands back our token)
**   3. Authorization: Bearer <token>           (optional; the z/OSMF standard is
**                                               the LtpaToken2 cookie above)
**   4. Authorization: Basic <b64(user:pass)>   (find-or-create; a token hit
**      reuses the cached CRED+ACEE, so no per-request racf_login)
*/
void
http_resolve_credential(HTTPC *httpc)
{
	char	*authhdr;

	httpc->cred = NULL;

	/* 1. Sec-Token cookie */
	httpc->cred = token_to_cred(httpc, http_get_env(httpc, "HTTP_Cookie-Sec-Token"));
	if (httpc->cred) return;

	/* 2. LtpaToken2 cookie (our token under the z/OSMF cookie name) */
	httpc->cred = token_to_cred(httpc, http_get_env(httpc, "HTTP_Cookie-LtpaToken2"));
	if (httpc->cred) return;

	authhdr = http_get_env(httpc, "HTTP_Authorization");
	if (!authhdr) return;

	/* 3. Authorization: Bearer <token> */
	if (http_cmpn(authhdr, "Bearer ", 7) == 0) {
		httpc->cred = token_to_cred(httpc, authhdr + 7);
		return;
	}

	/* 4. HTTP Basic auth: Authorization: Basic <base64(user:pass)> */
	if (http_cmpn(authhdr, "Basic ", 6) == 0) {
		size_t	dlen = 0;
		char	*dec = base64_decode(authhdr + 6, strlen(authhdr + 6), &dlen);

		if (dec) {
			char	creds[256];
			char	*colon;
			size_t	n = dlen;

			/* base64_decode() does not NUL-terminate; copy bounded + terminate.
			   The decoded user:pass is ASCII on the wire -> translate to EBCDIC. */
			if (n >= sizeof(creds)) n = sizeof(creds) - 1;
			memcpy(creds, dec, n);
			creds[n] = 0;
			free(dec);
			http_atoe(creds, n);

			colon = strchr(creds, ':');
			if (colon) {
				*colon = 0;

				/* A Basic client carries its password on every request, so the
				   max-age cannot log it out -- what the limit buys here is
				   REVALIDATION, and cred_login() applies it: past the limit it
				   drops the cached credential and checks the password against
				   RACF again (#118). */
				if (!httpc->httpd->sec_open &&   /* start probe: HTTPD042W */
				    !http_stcuser(creds)) {
					httpc->cred = cred_login(httpc->addr,
					                         (UCHAR *)creds, (UCHAR *)(colon + 1),
					                         maxage_secs(httpc->httpd));
				}
			}
			scrub(creds, sizeof(creds));       /* the password */
		}
	}
}
