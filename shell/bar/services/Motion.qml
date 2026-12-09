// Shared motion tokens: every animation in the bar picks one of these instead of its own duration and easing.
// Curves are the public Material 3 (expressive) values. Rule of thumb: things that move or change size use a
// `spatial` token (slight overshoot), opacity and colour use an `effects` token, and exits use an accelerate
// curve and are shorter than entries. Use them through core/Anim.qml (numbers) and core/CAnim.qml (colours).
pragma Singleton
import QtQuick
import Quickshell

Singleton {
    readonly property var tokens: ({
        spatialFast:     { duration: 350, curve: [0.42, 1.67, 0.21, 0.90, 1, 1] },
        spatial:         { duration: 500, curve: [0.38, 1.21, 0.22, 1.00, 1, 1] },
        spatialSlow:     { duration: 650, curve: [0.39, 1.29, 0.35, 0.98, 1, 1] },
        effectsFast:     { duration: 150, curve: [0.31, 0.94, 0.34, 1.00, 1, 1] },
        effects:         { duration: 200, curve: [0.34, 0.80, 0.34, 1.00, 1, 1] },
        effectsSlow:     { duration: 300, curve: [0.34, 0.88, 0.34, 1.00, 1, 1] },
        standard:        { duration: 300, curve: [0.2, 0, 0, 1, 1, 1] },
        standardAccel:   { duration: 200, curve: [0.3, 0, 1, 1, 1, 1] },
        standardDecel:   { duration: 250, curve: [0, 0, 0, 1, 1, 1] },
        emphasized:      { duration: 500, curve: [0.05, 0, 0.133, 0.06, 0.167, 0.4, 0.208, 0.82, 0.25, 1, 1, 1] },
        emphasizedAccel: { duration: 200, curve: [0.3, 0, 0.8, 0.15, 1, 1] },
        emphasizedDecel: { duration: 400, curve: [0.05, 0.7, 0.1, 1, 1, 1] }
    })
    function token(kind) { return tokens[kind] || tokens.spatial }
}
