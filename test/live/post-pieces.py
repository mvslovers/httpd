#!/usr/bin/env python3
"""Live check for a POST body that arrives in pieces (issue #634).

Sends the same two requests in several ways: a form (POST /login, answered by
HTTPD itself) and a JSON body (POST /zosmf/restfiles/ds/DSN, mvsMF creates a
data set, which the script deletes again).  Then it holds more connections
open than the server has workers and asks for /zosmf/info.  Run against a
throwaway system only, with CLIENT_TIMEOUT at its default of 10.

    post-pieces.py URL USER PASSWORD HLQ

URL is http://host:port.  Each line gives the status ('-' = closed without an
answer), the seconds from the headers to the answer, and whether the request
took effect: a session token for the form, the data set for the JSON.
"""
import base64, json, socket, sys, time
from urllib.parse import urlparse

url, user, pw, hlq = sys.argv[1:5]
u = urlparse(url)
AUTH = 'Basic ' + base64.b64encode(('%s:%s' % (user, pw)).encode()).decode()

FORM = ('userid=%s&password=%s' % (user, pw)).encode()
ATTR = json.dumps({'dsorg': 'PS', 'recfm': 'FB', 'lrecl': 80, 'blksize': 3120,
                   'alcunit': 'TRK', 'primary': 1, 'secondary': 1}).encode()


def head(method, path, ctype, length, auth=True):
    h = ['%s %s HTTP/1.1' % (method, path), 'Host: %s' % u.netloc,
         'X-CSRF-ZOSMF-HEADER: x', 'Connection: close']
    if auth:
        h.append('Authorization: ' + AUTH)
    if ctype:
        h.append('Content-Type: ' + ctype)
    if length is not None:
        h.append('Content-Length: %d' % length)
    return ('\r\n'.join(h) + '\r\n\r\n').encode()


def connect():
    s = socket.socket()
    s.settimeout(60)
    s.connect((u.hostname, u.port))
    return s


def answer(s, data=b''):
    """read to the end of the connection"""
    try:
        while True:
            b = s.recv(65536)
            if not b:
                break
            data += b
    except OSError:
        pass
    s.close()
    return data


def status(data):
    return data.split(b' ')[1].decode() if data.startswith(b'HTTP/') else '-'


def send(s, data):
    try:
        s.sendall(data)
    except OSError:
        pass                            # the server has already closed


def exchange(headers, body, how):
    """returns (response, seconds from the headers to its end)"""
    s = connect()
    half = len(body) // 2
    if how == 'one piece':
        t0 = time.time()
        send(s, headers + body)
    elif how == 'two pieces, 1 s apart':
        t0 = time.time()
        send(s, headers + body[:half])
        time.sleep(1)
        send(s, body[half:])
    elif how == 'headers alone, body 1 s later':
        t0 = time.time()
        send(s, headers)
        time.sleep(1)
        send(s, body)
    elif how == 'the rest never comes':
        t0 = time.time()
        send(s, headers + body[:half])
    elif how == 'client closes in the middle':
        t0 = time.time()
        send(s, headers + body[:half])
        time.sleep(1)
        s.shutdown(socket.SHUT_WR)
    elif how == 'a byte every 4 s':
        t0 = time.time()
        send(s, headers)
        s.settimeout(4)
        for i in range(len(body)):
            send(s, body[i:i + 1])
            try:
                b = s.recv(65536)
            except socket.timeout:
                continue
            except OSError:
                b = b''
            s.settimeout(60)
            data = answer(s, b) if b else b
            return data, time.time() - t0
        s.settimeout(60)
    data = answer(s)
    return data, time.time() - t0


def rest(method, path, body=b''):
    s = connect()
    send(s, head(method, path, 'application/json' if body else None,
                 len(body) if body else None) + body)
    return answer(s)


def exists(dsn):
    r = rest('GET', '/zosmf/restfiles/ds?dslevel=' + dsn)
    return ('"%s"' % dsn).encode() in r


CASES = ['one piece', 'two pieces, 1 s apart', 'headers alone, body 1 s later',
         'the rest never comes', 'client closes in the middle',
         'a byte every 4 s']

print('%-6s %-32s %-6s %-7s %s' % ('body', 'case', 'status', 'seconds',
                                   'took effect'))
for n, how in enumerate(CASES):
    data, secs = exchange(head('POST', '/login',
                               'application/x-www-form-urlencoded',
                               len(FORM), auth=False), FORM, how)
    print('%-6s %-32s %-6s %-7.1f %s' % (
        'form', how, status(data), secs,
        'yes' if b'Set-Cookie: Sec-Token=' in data else 'no'))

    dsn = '%s.PIECES.C%d' % (hlq, n)
    rest('DELETE', '/zosmf/restfiles/ds/' + dsn)
    data, secs = exchange(head('POST', '/zosmf/restfiles/ds/' + dsn,
                               'application/json', len(ATTR)), ATTR, how)
    made = exists(dsn)
    print('%-6s %-32s %-6s %-7.1f %s' % ('json', how, status(data), secs,
                                         'yes' if made else 'no'))
    if made:
        rest('DELETE', '/zosmf/restfiles/ds/' + dsn)
    sys.stdout.flush()

# more silent clients than the server has workers, then a plain request
held = []
for i in range(12):
    s = connect()
    send(s, head('POST', '/login', 'application/x-www-form-urlencoded',
                 len(FORM), auth=False) + FORM[:5])
    held.append(s)
time.sleep(1)
t0 = time.time()
r = rest('GET', '/zosmf/info')
print('GET /zosmf/info behind 12 unfinished POSTs: status %s after %.1f s'
      % (status(r), time.time() - t0))
answers = [status(answer(s)) for s in held]
print('the 12 unfinished POSTs: ' + ', '.join(
    '%d x %s' % (answers.count(a), a) for a in sorted(set(answers))))
r = rest('GET', '/zosmf/info')
print('GET /zosmf/info afterwards: status %s' % status(r))
