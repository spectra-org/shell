.pragma library

// What the dialog shows for an AuthFlow's PAM state (172, FO1): pam_fprintd
// runs before pam_unix in polkit-1, so the finger is asked first and the
// password only after it times out or fails its tries. Pure, so the gallery
// and the probe can feed it fake flows.

// pam_fprintd's defaults (NixOS sets neither): its timeout and tries.
var fingerTimeoutS = 30;
var fingerTries = 3;

// A PAM text about the fingerprint reader (pam_fprintd's prompts and errors).
function isFinger(msg) {
    return /finger|swipe|reader/i.test(msg || "");
}

// "finger": PAM waits for the reader; "password": PAM asks for input;
// "wrong": it asks again after a failed attempt (until typed in);
// "waiting": PAM is working (after a submit, between modules).
function phase(flow, typedSinceFail) {
    if (!flow)
        return "waiting";
    if (flow.isResponseRequired)
        return flow.failed && !typedSinceFail ? "wrong" : "password";
    if (isFinger(flow.supplementaryMessage))
        return "finger";
    return "waiting";
}

// The field's placeholder: PAM's prompt without its colon; "Password for
// bob" when the identity was picked from several.
function placeholder(flow) {
    if (!flow || !flow.isResponseRequired)
        return isFinger(flow?.supplementaryMessage) ? "Touch the reader" : "";
    const p = (flow.inputPrompt || "").trim().replace(/:$/, "").trim() || "Password";
    const many = (flow.identities?.length ?? 0) > 1;
    return p === "Password" && many && flow.selectedIdentity ? p + " for " + flow.selectedIdentity.string : p;
}

// The line under the finger message: the wait until the password opens.
function fingerHint(leftS, triesLeft) {
    const s = Math.max(0, Math.round(leftS));
    const t = Math.max(1, triesLeft);
    return "The password opens in " + s + " s, or after " + t + (t === 1 ? " try." : " tries.");
}

// An identity's name for people: the GECOS full name before its first comma.
function displayName(identity) {
    if (!identity)
        return "";
    const full = (identity.displayName || "").split(",")[0].trim();
    return full || identity.string || String(identity.id);
}

// The identity to start with: the user running the shell when listed
// (polkit lists auth_admin's admins in its own order), else polkit's first.
function preferred(identities, user) {
    const all = identities || [];
    for (let i = 0; i < all.length; i++)
        if (!all[i].isGroup && all[i].string === user)
            return all[i];
    return all.length > 0 ? all[0] : null;
}

// The same user or group (a model copy of an identity is another object).
function same(a, b) {
    return !!a && !!b && a.string === b.string && !!a.isGroup === !!b.isGroup;
}
