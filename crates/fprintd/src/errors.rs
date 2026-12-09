//! What a failed call to fprintd means, from its D-Bus error name.

/// Why fprintd (or the bus) said no.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Failure {
    /// No fprintd on the bus (not installed, not activatable).
    NoService,
    /// fprintd runs but has no reader.
    NoReader,
    /// No finger enrolled for this user.
    NoFingers,
    /// Another client has the reader claimed (a login prompt, fprintd-enroll).
    Busy,
    /// polkit said no (no agent, a dismissed prompt, an inactive session),
    /// or the bus policy did.
    Denied,
    /// Anything else: a timeout, an internal error, a bad reply.
    Other,
}

/// A D-Bus error name as fprintd (or the bus) sends it.
pub fn failure_name(name: &str) -> Failure {
    match name {
        "org.freedesktop.DBus.Error.ServiceUnknown"
        | "org.freedesktop.DBus.Error.NameHasNoOwner" => Failure::NoService,
        "net.reactivated.Fprint.Error.NoSuchDevice" => Failure::NoReader,
        "net.reactivated.Fprint.Error.NoEnrolledPrints" => Failure::NoFingers,
        "net.reactivated.Fprint.Error.AlreadyInUse" => Failure::Busy,
        "net.reactivated.Fprint.Error.PermissionDenied"
        | "org.freedesktop.DBus.Error.AccessDenied"
        | "org.freedesktop.DBus.Error.AuthFailed"
        | "org.freedesktop.DBus.Error.InteractiveAuthorizationRequired" => Failure::Denied,
        _ => Failure::Other,
    }
}

/// What a zbus error means.
pub fn failure(e: &zbus::Error) -> Failure {
    match e {
        zbus::Error::MethodError(name, _, _) => failure_name(name.as_str()),
        zbus::Error::FDO(f) => match **f {
            zbus::fdo::Error::ServiceUnknown(_) | zbus::fdo::Error::NameHasNoOwner(_) => {
                Failure::NoService
            }
            zbus::fdo::Error::AccessDenied(_)
            | zbus::fdo::Error::AuthFailed(_)
            | zbus::fdo::Error::InteractiveAuthorizationRequired(_) => Failure::Denied,
            _ => Failure::Other,
        },
        _ => Failure::Other,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn names() {
        let f = |s| failure_name(s);
        assert_eq!(
            f("net.reactivated.Fprint.Error.NoEnrolledPrints"),
            Failure::NoFingers
        );
        assert_eq!(
            f("net.reactivated.Fprint.Error.NoSuchDevice"),
            Failure::NoReader
        );
        assert_eq!(
            f("org.freedesktop.DBus.Error.ServiceUnknown"),
            Failure::NoService
        );
        assert_eq!(
            f("net.reactivated.Fprint.Error.AlreadyInUse"),
            Failure::Busy
        );
        assert_eq!(
            f("net.reactivated.Fprint.Error.PermissionDenied"),
            Failure::Denied
        );
        assert_eq!(
            f("org.freedesktop.DBus.Error.AccessDenied"),
            Failure::Denied
        );
        assert_eq!(f("net.reactivated.Fprint.Error.Internal"), Failure::Other);
    }
}
