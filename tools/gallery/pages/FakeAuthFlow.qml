import QtQuick

// A stand-in for Quickshell's AuthFlow with the properties the polkit
// dialog reads (identities as plain objects: id, string, displayName,
// isGroup); made-up users, units and commands.
QtObject {
    property string message: ""
    property string iconName: ""
    property string actionId: ""
    property string cookie: "fake"
    property var identities: []
    property var selectedIdentity: identities.length > 0 ? identities[0] : null
    property bool isResponseRequired: true
    property string inputPrompt: "Password: "
    property bool responseVisible: false
    property string supplementaryMessage: ""
    property bool supplementaryIsError: false
    property bool isCompleted: false
    property bool isSuccessful: false
    property bool isCancelled: false
    property bool failed: false

    signal authenticationFailed
    signal authenticationSucceeded
    signal authenticationRequestCancelled

    function submit(value) {
    }
    function cancelAuthenticationRequest() {
    }
}
