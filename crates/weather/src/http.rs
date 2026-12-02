//! Injected HTTP GET: tests pass a fake, the daemon passes `system_http()`.

use std::io::ErrorKind;
use std::sync::Arc;
use std::time::Duration;

use spectra_core::rt::BoxFuture;

/// URL in, body out. The error string never contains the URL.
pub type Http = Arc<dyn Fn(String) -> BoxFuture<'static, Result<String, String>> + Send + Sync>;

/// Blocking ureq on the blocking pool; 15 s global timeout; non-2xx is an error,
/// redirects included, so a tampered plain-http reply can't send us elsewhere.
pub fn system_http() -> Http {
    Arc::new(|url: String| {
        Box::pin(async move {
            spectra_core::rt::spawn_blocking(move || {
                let config = ureq::Agent::config_builder()
                    .timeout_global(Some(Duration::from_secs(15)))
                    .max_redirects(0)
                    .build();
                let agent = ureq::Agent::from(config);
                let mut resp = agent
                    .get(&url)
                    .call()
                    .map_err(|e| format!("request failed: {}", error_kind(&e)))?;
                // With no redirects left, ureq returns a 3xx as a plain response.
                let status = resp.status();
                if !status.is_success() {
                    return Err(format!("request failed: HTTP status {}", status.as_u16()));
                }
                resp.body_mut()
                    .read_to_string()
                    .map_err(|e| format!("read failed: {}", error_kind(&e)))
            })
            .await
            .map_err(|_| "request task failed".to_string())?
        })
    })
}

/// Error text without the URL, host or anything else from the request: only
/// our own words, never the text of `e` (ureq errors can embed the URL).
fn error_kind(e: &ureq::Error) -> String {
    let kind = match e {
        ureq::Error::StatusCode(code) => return format!("HTTP status {code}"),
        ureq::Error::Timeout(_) => "timeout",
        ureq::Error::HostNotFound => "DNS error",
        ureq::Error::ConnectionFailed => "connection error",
        ureq::Error::Tls(_)
        | ureq::Error::Rustls(_)
        | ureq::Error::Pem(_)
        | ureq::Error::TlsRequired => "TLS error",
        ureq::Error::Protocol(_) => "protocol error",
        ureq::Error::Io(io) => io_kind(io),
        _ => "error",
    };
    kind.to_string()
}

fn io_kind(e: &std::io::Error) -> &'static str {
    match e.kind() {
        ErrorKind::ConnectionRefused
        | ErrorKind::ConnectionReset
        | ErrorKind::ConnectionAborted
        | ErrorKind::NotConnected
        | ErrorKind::BrokenPipe
        | ErrorKind::UnexpectedEof
        | ErrorKind::AddrNotAvailable
        | ErrorKind::HostUnreachable
        | ErrorKind::NetworkUnreachable
        | ErrorKind::NetworkDown => "connection error",
        // rustls reports a failed handshake as this; so does a bad body.
        ErrorKind::InvalidData => "TLS or invalid data",
        // A failed name lookup has no kind of its own, only std's message.
        // Read here to classify it, never passed on.
        _ if e.to_string().contains("failed to lookup address") => "DNS error",
        _ => "network error",
    }
}

// Real requests, but only to a listener on 127.0.0.1.
#[cfg(test)]
mod tests {
    use std::io::{self, Read, Write};
    use std::net::TcpListener;
    use std::thread;

    use super::*;

    /// A proxy from the environment would carry these requests off the machine.
    fn proxied() -> bool {
        ureq::Proxy::try_from_env().is_some()
    }

    /// Answers one request with `response`; returns a URL full of things that
    /// must not show up in an error.
    fn serve(response: String) -> String {
        let listener = TcpListener::bind("127.0.0.1:0").unwrap();
        let port = listener.local_addr().unwrap().port();
        thread::spawn(move || {
            let (mut stream, _) = listener.accept().unwrap();
            let mut request = Vec::new();
            let mut buf = [0; 1024];
            while !request.windows(4).any(|w| w == b"\r\n\r\n") {
                match stream.read(&mut buf) {
                    Ok(0) | Err(_) => return,
                    Ok(n) => request.extend_from_slice(&buf[..n]),
                }
            }
            stream.write_all(response.as_bytes()).unwrap();
        });
        format!("http://127.0.0.1:{port}/secret-place?latitude=48.2")
    }

    fn reply(status: &str, headers: &str, body: &str) -> String {
        format!(
            "HTTP/1.1 {status}\r\n{headers}Content-Length: {}\r\nConnection: close\r\n\r\n{body}",
            body.len()
        )
    }

    fn assert_no_url(err: &str, url: &str) {
        let port = url.split(':').nth(2).unwrap().split('/').next().unwrap();
        for part in ["http:", "127.0.0.1", port, "secret-place", "48.2"] {
            assert!(!err.contains(part), "{err:?} contains {part:?}");
        }
    }

    #[spectra_core::rt::test]
    async fn ok_returns_body() {
        if proxied() {
            return;
        }
        let url = serve(reply("200 OK", "", "the body"));
        assert_eq!(system_http()(url).await.unwrap(), "the body");
    }

    #[spectra_core::rt::test]
    async fn server_error_is_err_with_status_and_no_url() {
        if proxied() {
            return;
        }
        let url = serve(reply("500 Internal Server Error", "", "oops"));
        let err = system_http()(url.clone()).await.unwrap_err();
        assert_eq!(err, "request failed: HTTP status 500");
        assert_no_url(&err, &url);
    }

    #[spectra_core::rt::test]
    async fn redirect_is_refused_and_not_followed() {
        if proxied() {
            return;
        }
        let elsewhere = TcpListener::bind("127.0.0.1:0").unwrap();
        elsewhere.set_nonblocking(true).unwrap();
        let target = format!("http://{}/moved", elsewhere.local_addr().unwrap());
        let headers = format!("Location: {target}\r\n");
        let url = serve(reply("302 Found", &headers, "redirect body"));

        let err = system_http()(url.clone()).await.unwrap_err();

        assert_eq!(err, "request failed: HTTP status 302");
        assert_no_url(&err, &url);
        assert_eq!(
            elsewhere.accept().unwrap_err().kind(),
            io::ErrorKind::WouldBlock,
            "the redirect target was contacted"
        );
    }

    #[spectra_core::rt::test]
    async fn refused_connection_says_so_without_the_url() {
        if proxied() {
            return;
        }
        // Bound and released: nothing listens on this port any more.
        let port = {
            let listener = TcpListener::bind("127.0.0.1:0").unwrap();
            listener.local_addr().unwrap().port()
        };
        let url = format!("http://127.0.0.1:{port}/secret-place?latitude=48.2");
        let err = system_http()(url.clone()).await.unwrap_err();
        assert_eq!(err, "request failed: connection error");
        assert_no_url(&err, &url);
    }

    #[test]
    fn kinds_are_told_apart_and_drop_the_error_text() {
        let secret = "https://example.invalid/?latitude=48.2";
        let cases = [
            (ureq::Error::StatusCode(404), "HTTP status 404"),
            (ureq::Error::HostNotFound, "DNS error"),
            (ureq::Error::ConnectionFailed, "connection error"),
            (ureq::Error::Tls("bad certificate"), "TLS error"),
            (ureq::Error::BadUri(secret.into()), "error"),
            (ureq::Error::Timeout(ureq::Timeout::Global), "timeout"),
            (
                ureq::Error::Io(io::Error::new(io::ErrorKind::ConnectionRefused, secret)),
                "connection error",
            ),
            (
                ureq::Error::Io(io::Error::new(io::ErrorKind::InvalidData, secret)),
                "TLS or invalid data",
            ),
            (
                ureq::Error::Io(io::Error::other(format!(
                    "failed to lookup address information: {secret}"
                ))),
                "DNS error",
            ),
            (ureq::Error::Io(io::Error::other(secret)), "network error"),
        ];
        for (error, want) in cases {
            assert_eq!(error_kind(&error), want);
        }
    }
}
